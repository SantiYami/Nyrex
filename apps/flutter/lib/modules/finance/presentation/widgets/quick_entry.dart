// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// `FinanceQuickEntry` (`modules/finance.md` §3.4): free mode (Amount →
/// Category → Confirm) and from-item mode (one action). The same overlay
/// records debt payments / charges (D-037), savings contributions and edits
/// an existing transaction.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/organisms/dialogs/nx_name_dialog.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/finance/data/finance_repository.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/finance/domain/finance_calc.dart';
import 'package:nyrex/modules/finance/domain/finance_data.dart';
import 'package:nyrex/modules/finance/domain/money.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_ui.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart'
    show dateOnly;
import 'package:nyrex/design_system/theme/app_theme.dart';

/// What opened the quick entry.
class QuickEntryRequest {
  const QuickEntryRequest({
    this.itemId,
    this.debtId,
    this.savingsId,
    this.amount,
    this.effect,
    this.noteId,
    this.editing,
  });

  /// From-item mode (`Record` on an item card).
  final String? itemId;

  /// Debt payment / charge (`Make Payment`, `Record Payment`).
  final String? debtId;
  final DebtEffect? effect;

  /// Savings contribution (`Add contribution`, `/savings`).
  final String? savingsId;

  /// Pre-filled amount in minor units (`/expense 45`).
  final int? amount;

  /// Note to link the new transaction to (`/expense` in a note).
  final String? noteId;

  /// Transaction being edited.
  final FinanceTransaction? editing;
}

/// Currency of new transactions: the shown budget's, else the last used,
/// else the locale's.
String defaultCurrency(FinanceData d, Budget? b) {
  if (b != null) return b.currency;
  if (d.transactions.isNotEmpty) return d.transactions.first.currency;
  try {
    final code = NumberFormat.simpleCurrency(
      locale: Intl.getCurrentLocale(),
    ).currencyName;
    if (code != null && code.length == 3) return code;
  } on Object {
    // fall through
  }
  return 'USD';
}

Future<FinanceTransaction?> showQuickEntry(
  BuildContext context, {
  QuickEntryRequest request = const QuickEntryRequest(),
}) => showFinanceOverlay<FinanceTransaction>(
  context,
  builder: (_) => _QuickEntry(request: request),
);

enum _Step { amount, category, confirm }

class _QuickEntry extends ConsumerStatefulWidget {
  const _QuickEntry({required this.request});

  final QuickEntryRequest request;

  @override
  ConsumerState<_QuickEntry> createState() => _QuickEntryState();
}

class _QuickEntryState extends ConsumerState<_QuickEntry> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _capital = TextEditingController();
  final _interest = TextEditingController();
  final _catSearch = TextEditingController();
  late FinanceData _data;
  late final Budget? _budget;
  late final String _currency;
  late final DateTime _now;
  late _Step _step;
  String? _categoryId;
  String? _itemId;
  String? _methodId;
  late DateTime _date;
  DebtEffect? _effect;
  bool _advanced = false;
  bool _saving = false;
  String _categoryQuery = '';
  bool _showAllCategories = false;

  QuickEntryRequest get _req => widget.request;
  BudgetItem? get _fromItem => _req.itemId == null || _req.editing != null
      ? null
      : _data.item(_req.itemId!);
  Debt? get _debt => _req.debtId == null ? null : _data.debt(_req.debtId!);
  SavingsAccount? get _savings =>
      _req.savingsId == null ? null : _data.savingsAccount(_req.savingsId!);

  @override
  void initState() {
    super.initState();
    _data = ref.read(financeStateProvider.notifier).data;
    _budget = ref.read(currentBudgetOfProvider);
    _now = ref.read(financeClockProvider)();
    _date = dateOnly(_now);
    final edit = _req.editing;
    _currency = edit?.currency ?? _initialCurrency();
    if (edit != null) {
      _amount.text = minorToInput(edit.amount.abs(), _currency);
      _categoryId = edit.categoryId;
      _itemId = edit.budgetItemId;
      _methodId = edit.paymentMethodId;
      _date = edit.date;
      _note.text = edit.note ?? '';
      _effect = edit.debtEffect;
      if (edit.capitalPart != null) {
        _capital.text = minorToInput(edit.capitalPart!, _currency);
      }
      if (edit.interestPart != null) {
        _interest.text = minorToInput(edit.interestPart!, _currency);
      }
      _step = _Step.confirm;
      return;
    }
    final item = _fromItem;
    if (item != null) {
      _categoryId = item.categoryId;
      _itemId = item.id;
      _methodId = item.spec.defaultPaymentMethodId;
      _amount.text = minorToInput(_itemSuggested(item), _currency);
      _step = _Step.confirm;
      return;
    }
    if (_req.amount != null) {
      _amount.text = minorToInput(_req.amount!, _currency);
    }
    final debt = _debt;
    final savings = _savings;
    if (debt != null) {
      _effect = _req.effect ?? DebtEffect.payment;
      _initLinked((i) => i.spec.debtId == debt.id);
      if (_req.amount == null) _prefillDebt(debt);
    } else if (savings != null) {
      _initLinked((i) => i.spec.savingsId == savings.id);
      if (_req.amount == null && savings.monthlyContribution != null) {
        _amount.text = minorToInput(savings.monthlyContribution!, _currency);
      }
    }
    _step = _Step.amount;
  }

  String _initialCurrency() {
    final d = _debt;
    if (d != null) return d.currency;
    final s = _savings;
    if (s != null) return s.currency;
    return defaultCurrency(_data, _budget);
  }

  /// Planned minus spent, or planned (§3.4 from-item).
  int _itemSuggested(BudgetItem item) {
    final b = _data.budget(item.budgetId);
    if (b == null) return item.plannedAmount;
    final left = periodPlanned(item.spec, b) - itemSpent(_data, item, b);
    return left > 0 && left <= item.plannedAmount ? left : item.plannedAmount;
  }

  /// Debt/savings: category and item come from the linked budget item when
  /// there is one, else `Other`.
  void _initLinked(bool Function(BudgetItem) match) {
    final b = _budget;
    final item = b == null
        ? null
        : _data.itemsOf(b.id).where((i) => i.isActive && match(i)).firstOrNull;
    _itemId = item?.id;
    _categoryId =
        item?.categoryId ??
        _data.categoryNamed('Other')?.id ??
        _data.categories.firstOrNull?.id;
  }

  void _prefillDebt(Debt debt) {
    switch (debt.kind) {
      case DebtKind.creditCard:
        // Suggested = full balance (§3.5).
        final balance = debtBalance(_data, debt);
        if (_effect == DebtEffect.payment && balance > 0) {
          _amount.text = minorToInput(balance, _currency);
        }
      case DebtKind.bankLoan:
        final next = loanProgress(_data, debt).next;
        if (next != null) {
          _amount.text = minorToInput(next.payment, _currency);
          _capital.text = minorToInput(next.capital, _currency);
          _interest.text = minorToInput(next.interest, _currency);
        }
      case DebtKind.personalLoan:
        break;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _capital.dispose();
    _interest.dispose();
    _catSearch.dispose();
    super.dispose();
  }

  int get _amountMinor => parseMinor(_amount.text, _currency) ?? 0;

  FinanceCategory? get _category =>
      _categoryId == null ? null : _data.category(_categoryId!);

  bool get _isIncome =>
      _category?.kind == CategoryKind.income &&
      _debt == null &&
      _savings == null;

  int get _signed => _isIncome ? _amountMinor.abs() : -_amountMinor.abs();

  bool get _categoryPreset =>
      _req.editing != null || _debt != null || _savings != null;

  /// Active items of the shown budget in the selected category.
  List<BudgetItem> get _itemsOfCategory {
    final b = _budget;
    if (b == null || _categoryId == null) return const [];
    return [
      for (final i in _data.itemsOf(b.id))
        if (i.isActive && i.categoryId == _categoryId) i,
    ];
  }

  void _next() {
    if (_amountMinor <= 0) return;
    setState(() {
      _step = switch (_step) {
        _Step.amount => _categoryPreset ? _Step.confirm : _Step.category,
        _ => _Step.confirm,
      };
    });
  }

  void _pickCategory(FinanceCategory c) {
    setState(() {
      _categoryId = c.id;
      final mapped = _itemsOfCategory;
      _itemId = mapped.length == 1 ? mapped.single.id : null;
    });
  }

  Future<void> _save() async {
    if (_saving || _amountMinor <= 0 || _categoryId == null) return;
    setState(() => _saving = true);
    final debt = _debt;
    int? capital;
    int? interest;
    if (debt?.kind == DebtKind.bankLoan) {
      interest = parseMinor(_interest.text, _currency) ?? 0;
      capital =
          parseMinor(_capital.text, _currency) ?? (_amountMinor - interest);
    }
    final edit = _req.editing;
    final tx = FinanceTransaction(
      id: edit?.id ?? newFinanceId(),
      amount: _signed,
      currency: _currency,
      date: _date,
      categoryId: _categoryId!,
      budgetItemId: _itemId,
      paymentMethodId: _methodId,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      debtId: edit?.debtId ?? debt?.id,
      debtEffect: (edit?.debtId ?? debt?.id) == null ? null : _effect,
      capitalPart: capital ?? edit?.capitalPart,
      interestPart: interest ?? edit?.interestPart,
      savingsId: edit?.savingsId ?? _savings?.id,
      createdAt: edit?.createdAt ?? _now,
    );
    final saved = await ref
        .read(financeStateProvider.notifier)
        .saveTransaction(tx);
    if (mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final title = _req.editing != null
        ? 'Edit Transaction'
        : _fromItem != null
        ? 'From: ${_fromItem!.name}'
        : _debt != null
        ? '${_effect == DebtEffect.charge ? 'Charge' : 'Payment'}: ${_debt!.name}'
        : _savings != null
        ? 'Contribution: ${_savings!.name}'
        : 'Log Transaction';
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): () {
          if (_step == _Step.confirm) {
            _save();
          } else {
            _next();
          }
        },
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FinanceOverlayHeader(title: title),
          if (_fromItem == null && _req.editing == null) _stepDots(context),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(kSpaceXl),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                child: KeyedSubtree(
                  key: ValueKey(_step),
                  child: switch (_step) {
                    _Step.amount => _amountStep(context),
                    _Step.category => _categoryStep(context),
                    _Step.confirm =>
                      _fromItem != null && !_advanced
                          ? _fromItemStep(context)
                          : _confirmStep(context),
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepDots(BuildContext context) {
    final c = NxColors.of(context);
    final steps = [
      _Step.amount,
      if (!_categoryPreset) _Step.category,
      _Step.confirm,
    ];
    return Padding(
      padding: const EdgeInsets.only(left: kSpaceXl, top: kSpaceXs),
      child: Row(
        children: [
          for (final s in steps)
            Container(
              width: 18,
              height: 3,
              margin: const EdgeInsets.only(right: kSpaceXs),
              decoration: BoxDecoration(
                color: s.index <= _step.index ? kColorPrimary : c.border,
                borderRadius: kRadiusFull,
              ),
            ),
        ],
      ),
    );
  }

  // ── Step 1 · Amount ───────────────────────────────────────────────────

  Widget _amountField(BuildContext context, {bool autofocus = true}) {
    final c = NxColors.of(context);
    return TextField(
      key: const Key('qe-amount'),
      controller: _amount,
      autofocus: autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _step == _Step.confirm ? _save() : _next(),
      style: nxMono().copyWith(
        fontSize: 48,
        color: c.textHigh,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      decoration: InputDecoration(
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
        hintText: '0',
        hintStyle: nxMono().copyWith(fontSize: 48, color: c.textLow),
        prefixText: currencySymbol(_currency),
        prefixStyle: nxMono().copyWith(fontSize: 48, color: c.textMedium),
      ),
    );
  }

  Widget _amountStep(BuildContext context) {
    final debt = _debt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (debt?.kind == DebtKind.creditCard) ...[
          Row(
            children: [
              for (final e in DebtEffect.values) ...[
                FinanceChip(
                  key: Key('qe-effect-${e.name}'),
                  label: e == DebtEffect.charge ? 'Charge' : 'Payment',
                  selected: _effect == e,
                  onTap: () => setState(() => _effect = e),
                ),
                const SizedBox(width: kSpaceSm),
              ],
            ],
          ),
          const SizedBox(height: kSpaceMd),
        ],
        _amountField(context),
        const SizedBox(height: kSpaceMd),
        Wrap(
          spacing: kSpaceSm,
          children: [
            for (final v in const [5, 10, 20, 50])
              FinanceChip(
                label: formatMinor(
                  v * minorPerMajor(_currency),
                  _currency,
                  compact: true,
                ),
                mono: true,
                selected: _amountMinor == v * minorPerMajor(_currency),
                onTap: () => setState(
                  () => _amount.text = minorToInput(
                    v * minorPerMajor(_currency),
                    _currency,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: kSpaceXl),
        Align(
          alignment: Alignment.centerRight,
          child: NxButton(
            key: const Key('qe-continue'),
            label: 'Continue',
            onPressed: _amountMinor > 0 ? _next : null,
          ),
        ),
      ],
    );
  }

  // ── Step 2 · Category ─────────────────────────────────────────────────

  Widget _categoryStep(BuildContext context) {
    final c = NxColors.of(context);
    final all = _data.categories;
    final q = _categoryQuery.trim().toLowerCase();
    final shown = _showAllCategories
        ? [
            for (final cat in all)
              if (q.isEmpty || cat.name.toLowerCase().contains(q)) cat,
          ]
        : all.take(7).toList();
    final mapped = _itemsOfCategory;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          formatMinor(-_amountMinor, _currency),
          style: nxMonoLg().copyWith(color: c.textMedium),
        ),
        const SizedBox(height: kSpaceLg),
        if (_showAllCategories) ...[
          FinanceField(
            controller: _catSearch,
            hint: 'Search categories',
            autofocus: true,
            onChanged: (v) => setState(() => _categoryQuery = v),
          ),
          const SizedBox(height: kSpaceMd),
        ],
        Wrap(
          spacing: kSpaceSm,
          runSpacing: kSpaceSm,
          children: [
            for (final cat in shown)
              FinanceChip(
                key: Key('qe-cat-${cat.name}'),
                label: cat.name,
                icon: categoryIcon(cat.icon),
                selected: cat.id == _categoryId,
                onTap: () => _pickCategory(cat),
              ),
            if (!_showAllCategories)
              FinanceChip(
                label: 'More',
                icon: Icons.search,
                selected: false,
                onTap: () => setState(() => _showAllCategories = true),
              )
            else if (q.isNotEmpty &&
                all.every((cat) => cat.name.toLowerCase() != q))
              FinanceChip(
                label: 'Create "${_categoryQuery.trim()}"',
                icon: Icons.add,
                selected: false,
                onTap: () async {
                  final cat = await ref
                      .read(financeStateProvider.notifier)
                      .createCategory(_categoryQuery);
                  _data = ref.read(financeStateProvider.notifier).data;
                  _pickCategory(cat);
                },
              ),
          ],
        ),
        if (mapped.length == 1) ...[
          const SizedBox(height: kSpaceMd),
          Text(
            'Auto-mapped: ${mapped.single.name}',
            style: nxSecondary().copyWith(color: kColorConfirmation),
          ),
        ],
        const SizedBox(height: kSpaceXl),
        Row(
          children: [
            NxButton(
              label: 'Back',
              variant: NxButtonVariant.ghost,
              onPressed: () => setState(() => _step = _Step.amount),
            ),
            const Spacer(),
            NxButton(
              key: const Key('qe-continue'),
              label: 'Continue',
              onPressed: _categoryId == null ? null : _next,
            ),
          ],
        ),
      ],
    );
  }

  // ── From-item mode ────────────────────────────────────────────────────

  Widget _fromItemStep(BuildContext context) {
    final c = NxColors.of(context);
    final item = _fromItem!;
    final b = _data.budget(item.budgetId);
    final planned = b == null
        ? item.plannedAmount
        : periodPlanned(item.spec, b);
    final spent = b == null ? 0 : itemSpent(_data, item, b);
    final pct = percentOf(spent, planned);
    final color = levelColor(itemProgress(spent, planned));
    final exceed = spent + _amountMinor - planned;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${formatMinor(spent, _currency)} of '
          '${formatMinor(planned, _currency)} spent · $pct%',
          style: nxMonoSm().copyWith(color: color),
        ),
        const SizedBox(height: kSpaceSm),
        LevelBar(value: spent, total: planned, color: color),
        const SizedBox(height: kSpaceLg),
        _amountField(context),
        Text(
          '${_category?.name ?? ''} · ${shortDate(_date, _now)}'
          '${_methodId == null ? '' : ' · ${_data.method(_methodId!)?.label ?? ''}'}',
          style: nxSecondary().copyWith(color: c.textMedium),
        ),
        if (exceed > 0 && _amountMinor > 0) ...[
          const SizedBox(height: kSpaceMd),
          Text(
            'This will exceed the item by ${formatMinor(exceed, _currency)}.',
            style: nxSecondary().copyWith(color: kColorWarning),
          ),
        ],
        const SizedBox(height: kSpaceXl),
        Row(
          children: [
            NxButton(
              label: 'Edit Details',
              variant: NxButtonVariant.ghost,
              onPressed: () => setState(() => _advanced = true),
            ),
            const Spacer(),
            NxButton(
              key: const Key('qe-confirm'),
              label: 'Confirm ${formatMinor(_amountMinor, _currency)}',
              onPressed: _amountMinor > 0 && !_saving ? _save : null,
            ),
          ],
        ),
      ],
    );
  }

  // ── Step 3 · Confirm ──────────────────────────────────────────────────

  Widget _confirmStep(BuildContext context) {
    final c = NxColors.of(context);
    final cat = _category;
    final debt = _debt;
    final b = _budget;
    final itemChoices = b == null
        ? const <BudgetItem>[]
        : [
            for (final i in _data.itemsOf(b.id))
              if (i.isActive) i,
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_req.editing != null || _fromItem != null)
          _amountField(context, autofocus: false)
        else
          Text(
            '${formatMinor(_signed, _currency)} → ${cat?.name ?? ''} · '
            '${shortDate(_date, _now)}',
            key: const Key('qe-summary'),
            style: nxMonoLg().copyWith(
              color: _isIncome ? kColorSuccess : c.textHigh,
            ),
          ),
        if (_req.editing != null && !_categoryPreset) ...[
          const SizedBox(height: kSpaceMd),
          Wrap(
            spacing: kSpaceSm,
            runSpacing: kSpaceSm,
            children: [
              for (final cat in _data.categories)
                FinanceChip(
                  label: cat.name,
                  icon: categoryIcon(cat.icon),
                  selected: cat.id == _categoryId,
                  onTap: () => _pickCategory(cat),
                ),
            ],
          ),
        ],
        const SizedBox(height: kSpaceLg),
        Row(
          children: [
            Expanded(
              child: FinanceDateField(
                label: 'Date',
                value: _date,
                onChanged: (d) => setState(() => _date = dateOnly(d)),
              ),
            ),
            const SizedBox(width: kSpaceMd),
            Expanded(child: _methodPicker(context)),
          ],
        ),
        if (debt?.kind == DebtKind.bankLoan) ...[
          const SizedBox(height: kSpaceMd),
          Row(
            children: [
              Expanded(
                child: FinanceField(
                  label: 'Capital',
                  controller: _capital,
                  numeric: true,
                  prefix: currencySymbol(_currency),
                ),
              ),
              const SizedBox(width: kSpaceMd),
              Expanded(
                child: FinanceField(
                  label: 'Interest',
                  controller: _interest,
                  numeric: true,
                  prefix: currencySymbol(_currency),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: kSpaceMd),
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            mouseCursor: kNxClickable,
            onTap: () => setState(() => _advanced = !_advanced),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: kSpaceXs),
              child: Row(
                children: [
                  Icon(
                    _advanced ? Icons.expand_more : Icons.chevron_right,
                    size: 16,
                    color: c.textMedium,
                  ),
                  Text(
                    'Advanced',
                    style: nxSecondary().copyWith(color: c.textMedium),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_advanced || _fromItem != null) ...[
          const SizedBox(height: kSpaceSm),
          FinanceDropdown<String?>(
            label: 'Budget item',
            value: itemChoices.any((i) => i.id == _itemId) ? _itemId : null,
            items: [
              (null, 'Not linked'),
              for (final i in itemChoices) (i.id, i.name),
            ],
            onChanged: (v) => setState(() => _itemId = v),
          ),
          const SizedBox(height: kSpaceMd),
          FinanceField(label: 'Note', controller: _note, hint: 'Optional'),
        ],
        const SizedBox(height: kSpaceXl),
        Row(
          children: [
            if (_req.editing == null && _fromItem == null)
              NxButton(
                label: 'Back',
                variant: NxButtonVariant.ghost,
                onPressed: () => setState(
                  () => _step = _categoryPreset ? _Step.amount : _Step.category,
                ),
              ),
            const Spacer(),
            NxButton(
              key: const Key('qe-save'),
              label: 'Save Transaction',
              onPressed: _amountMinor > 0 && !_saving && _categoryId != null
                  ? _save
                  : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _methodPicker(BuildContext context) {
    return FinanceDropdown<String?>(
      label: 'Payment method',
      value: _data.methods.any((m) => m.id == _methodId) ? _methodId : null,
      items: [
        (null, 'None'),
        for (final m in _data.methods) (m.id, m.label),
        ('+add', '+ Add method'),
      ],
      onChanged: (v) async {
        if (v != '+add') {
          setState(() => _methodId = v);
          return;
        }
        final label = await showNxNameDialog(
          context,
          title: 'Payment method (last 4 digits only)',
        );
        if (label == null) return;
        final m = await ref
            .read(financeStateProvider.notifier)
            .addPaymentMethod(label);
        setState(() {
          _data = ref.read(financeStateProvider.notifier).data;
          _methodId = m.id;
        });
      },
    );
  }
}
