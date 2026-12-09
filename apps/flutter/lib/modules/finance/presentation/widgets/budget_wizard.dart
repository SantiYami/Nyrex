// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// `FinanceBudgetWizard` (`modules/finance.md` §3.3): Period → Source →
/// Items → Debts → Review. Nothing is written until `Create Budget` (§7.2).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/finance/data/finance_repository.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/finance/domain/finance_calc.dart';
import 'package:nyrex/modules/finance/domain/finance_data.dart';
import 'package:nyrex/modules/finance/domain/money.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_forms.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_ui.dart';
import 'package:nyrex/modules/finance/presentation/widgets/quick_entry.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart'
    show dateOnly;
import 'package:nyrex/modules/tasks/domain/task_dates.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

Future<Budget?> showBudgetWizard(BuildContext context) =>
    showFinanceOverlay<Budget>(
      context,
      maxWidth: 640,
      builder: (_) => const _BudgetWizard(),
    );

enum _Source { template, duplicate, empty }

class _WizItem {
  _WizItem(this.spec, this.badges);

  ItemSpec spec;
  final Set<ItemBadge> badges;
}

class _WizDebt {
  _WizDebt(this.inst);

  final DebtInstallment inst;
  bool on = true;
  bool open = false;
}

const _stepTitles = ['Period', 'Source', 'Items', 'Debts', 'Review'];

class _BudgetWizard extends ConsumerStatefulWidget {
  const _BudgetWizard();

  @override
  ConsumerState<_BudgetWizard> createState() => _BudgetWizardState();
}

class _BudgetWizardState extends ConsumerState<_BudgetWizard> {
  final _name = TextEditingController();
  final _income = TextEditingController();
  final _source = TextEditingController();
  final _pct = TextEditingController(text: '3');
  late FinanceData _data;
  late DateTime _now;
  int _step = 0;
  PeriodType _type = PeriodType.monthly;
  late DateTime _start;
  late DateTime _end;
  late String _currency;
  _Source _src = _Source.empty;
  String? _templateId;
  String? _duplicateId;
  bool _adjust = true;
  List<_WizItem> _items = [];
  List<_WizDebt> _debts = [];
  (int, _WizItem)? _removed;
  String? _itemsFor;
  bool _saveTemplate = false;
  bool _allocOpen = false;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _data = ref.read(financeStateProvider.notifier).data;
    _now = ref.read(financeClockProvider)();
    final p = monthlyPeriod(_now);
    _start = p.start;
    _end = p.end;
    _currency = defaultCurrency(_data, null);
    if (_data.templates.isNotEmpty) {
      _src = _Source.template;
      _templateId = _data.templates.last.id;
    } else if (_data.budgets.isNotEmpty) {
      _src = _Source.duplicate;
      _duplicateId = _data.budgets.first.id;
    }
    if (_data.budgets.isNotEmpty) {
      final last = _data.budgets.first;
      _income.text = minorToInput(last.expectedIncome, last.currency);
      _source.text = last.incomeSource ?? '';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _income.dispose();
    _source.dispose();
    _pct.dispose();
    super.dispose();
  }

  int get _incomeMinor => parseMinor(_income.text, _currency) ?? 0;

  /// The period as a (not yet saved) budget, for the calculators.
  Budget get _draft => Budget(
    id: 'draft',
    name: _name.text.trim(),
    periodType: _type,
    startDate: _start,
    endDate: _end,
    currency: _currency,
    expectedIncome: _incomeMinor,
    incomeSource: _source.text.trim().isEmpty ? null : _source.text.trim(),
    templateId: _src == _Source.template ? _templateId : null,
    createdAt: _now,
  );

  void _setType(PeriodType t) {
    setState(() {
      _type = t;
      final p = switch (t) {
        PeriodType.monthly => monthlyPeriod(_start),
        PeriodType.biweekly => biweeklyPeriod(_start),
        PeriodType.custom => (start: _start, end: _end),
      };
      _start = p.start;
      _end = p.end;
    });
  }

  void _setStart(DateTime d) {
    setState(() {
      final p = switch (_type) {
        PeriodType.monthly => monthlyPeriod(d),
        PeriodType.biweekly => biweeklyPeriod(d),
        PeriodType.custom => (
          start: dateOnly(d),
          end: _end.isBefore(d) ? dateOnly(d) : _end,
        ),
      };
      _start = p.start;
      _end = p.end;
    });
  }

  String get _otherCategory =>
      _data.categoryNamed('Other')?.id ?? _data.categories.first.id;

  /// Step 3 items from the source; rebuilt only when the source changes.
  void _loadItems() {
    final key = '$_src:$_templateId:$_duplicateId:$_adjust:${_pct.text}';
    if (_itemsFor == key) return;
    _itemsFor = key;
    final specs = <ItemSpec>[
      ...switch (_src) {
        _Source.template =>
          _data.templates
                  .where((t) => t.id == _templateId)
                  .firstOrNull
                  ?.items ??
              const <ItemSpec>[],
        _Source.duplicate => () {
          final b = _data.budget(_duplicateId ?? '');
          if (b == null) return const <ItemSpec>[];
          return duplicateItems(
            _data,
            b,
            pct: _adjust ? (int.tryParse(_pct.text.trim()) ?? 0) : 0,
          );
        }(),
        _Source.empty => const <ItemSpec>[],
      },
    ];
    final linked = {
      for (final s in specs)
        if (s.savingsId != null) s.savingsId!,
    };
    specs.addAll(
      savingsItems(
        _data,
        _otherCategory,
      ).where((s) => !linked.contains(s.savingsId)),
    );
    _items = [for (final s in specs) _WizItem(s, itemBadges(_data, s))];
    _removed = null;
  }

  void _loadDebts() {
    _debts = [
      for (final i in debtInstallments(_data, (start: _start, end: _end)))
        _WizDebt(i),
    ];
  }

  bool get _canContinue => switch (_step) {
    0 =>
      _name.text.trim().isNotEmpty &&
          _incomeMinor > 0 &&
          !_end.isBefore(_start),
    _ => true,
  };

  void _go(int step) {
    setState(() {
      if (step == 2) _loadItems();
      if (step == 3) _loadDebts();
      _step = step;
    });
  }

  List<ItemSpec> get _finalSpecs => [
    for (final i in _items) i.spec,
    for (final d in _debts)
      if (d.on)
        ItemSpec(
          name: d.inst.debt.name,
          categoryId: _otherCategory,
          plannedAmount: d.inst.amount,
          dueDay: d.inst.dueDay,
          debtId: d.inst.debt.id,
        ),
  ];

  Future<void> _create() async {
    if (_creating) return;
    setState(() => _creating = true);
    final budget = await ref
        .read(financeStateProvider.notifier)
        .createBudget(
          Budget(
            id: newFinanceId(),
            name: _draft.name,
            periodType: _type,
            startDate: _start,
            endDate: _end,
            currency: _currency,
            expectedIncome: _incomeMinor,
            incomeSource: _draft.incomeSource,
            templateId: _draft.templateId,
            createdAt: _now,
          ),
          _finalSpecs,
          saveAsTemplate: _saveTemplate,
        );
    if (mounted) Navigator.of(context).pop(budget);
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final compact = MediaQuery.sizeOf(context).width < kBreakpointCompact;
    final body = AnimatedSwitcher(
      duration: const Duration(milliseconds: 150),
      child: KeyedSubtree(
        key: ValueKey(_step),
        child: switch (_step) {
          0 => _periodStep(context),
          1 => _sourceStep(context),
          2 => _itemsStep(context),
          3 => _debtsStep(context),
          _ => _reviewStep(context),
        },
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinanceOverlayHeader(
          title: compact ? 'New Budget · ${_stepTitles[_step]}' : 'New Budget',
        ),
        if (!compact)
          Padding(
            padding: const EdgeInsets.fromLTRB(kSpaceXl, kSpaceMd, kSpaceXl, 0),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: NxWizardStepper(
                steps: [for (final t in _stepTitles) NxWizardStep(title: t)],
                currentStepIndex: _step,
              ),
            ),
          ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpaceXl),
            child: compact
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _verticalDots(c),
                      const SizedBox(width: kSpaceLg),
                      Expanded(child: body),
                    ],
                  )
                : body,
          ),
        ),
        _footer(context),
      ],
    );
  }

  /// Mobile stepper: vertical dots (§3.3).
  Widget _verticalDots(NxColors c) => Column(
    children: [
      for (var i = 0; i < _stepTitles.length; i++)
        Container(
          width: 8,
          height: 8,
          margin: const EdgeInsets.only(bottom: kSpaceSm),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < _step
                ? kColorConfirmation
                : i == _step
                ? kColorPrimary
                : const Color(0xFF555568),
          ),
        ),
    ],
  );

  Widget _footer(BuildContext context) {
    final c = NxColors.of(context);
    final total = switch (_step) {
      2 => (
        'Total planned',
        _items
            .where((i) => i.spec.isActive)
            .fold<int>(0, (s, i) => s + periodPlanned(i.spec, _draft)),
      ),
      3 => (
        'Debt total',
        _debts
            .where((d) => d.on)
            .fold<int>(
              0,
              (s, d) =>
                  s +
                  periodPlanned(
                    ItemSpec(
                      name: '',
                      categoryId: '',
                      plannedAmount: d.inst.amount,
                      dueDay: d.inst.dueDay,
                    ),
                    _draft,
                  ),
            ),
      ),
      _ => null,
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kSpaceXl,
        vertical: kSpaceMd,
      ),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.divider)),
      ),
      child: Row(
        children: [
          if (_step > 0)
            NxButton(
              label: 'Back',
              variant: NxButtonVariant.ghost,
              onPressed: () => _go(_step - 1),
            ),
          if (total != null) ...[
            const SizedBox(width: kSpaceMd),
            Flexible(
              child: Text(
                '${total.$1}: ${formatMinor(total.$2, _currency)}',
                key: const Key('wiz-total'),
                overflow: TextOverflow.ellipsis,
                style: nxMonoSm().copyWith(color: c.textHigh),
              ),
            ),
          ],
          const Spacer(),
          if (_step < 4)
            NxButton(
              key: const Key('wiz-continue'),
              label: 'Continue',
              onPressed: _canContinue ? () => _go(_step + 1) : null,
            )
          else
            NxButton(
              key: const Key('wiz-create'),
              label: 'Create Budget',
              onPressed: _creating ? null : _create,
            ),
        ],
      ),
    );
  }

  // ── 1 · Period ────────────────────────────────────────────────────────

  Widget _periodStep(BuildContext context) {
    final c = NxColors.of(context);
    final placeholder = '${kMonthNames[_now.month - 1]} ${_now.year}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinanceField(
          fieldKey: const Key('wiz-name'),
          label: 'Name',
          controller: _name,
          hint: placeholder,
          autofocus: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: kSpaceLg),
        const FieldLabel('Period'),
        Wrap(
          spacing: kSpaceSm,
          children: [
            for (final t in PeriodType.values)
              FinanceChip(
                label: t.label,
                selected: _type == t,
                onTap: () => _setType(t),
              ),
          ],
        ),
        const SizedBox(height: kSpaceMd),
        Row(
          children: [
            Expanded(
              child: FinanceDateField(
                label: _type == PeriodType.monthly ? 'Month of' : 'Start',
                value: _start,
                onChanged: _setStart,
              ),
            ),
            const SizedBox(width: kSpaceMd),
            Expanded(
              child: _type == PeriodType.custom
                  ? FinanceDateField(
                      label: 'End',
                      value: _end,
                      onChanged: (d) => setState(() => _end = dateOnly(d)),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FieldLabel('Ends'),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: kSpaceMd,
                          ),
                          child: Text(
                            formatAbsolute(_end, null),
                            style: nxBody().copyWith(color: c.textMedium),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
        if (_end.isBefore(_start))
          Padding(
            padding: const EdgeInsets.only(top: kSpaceSm),
            child: Text(
              'The end date is before the start.',
              style: nxSecondary().copyWith(color: kColorError),
            ),
          ),
        const SizedBox(height: kSpaceLg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: FinanceField(
                fieldKey: const Key('wiz-income'),
                label: 'Expected income',
                controller: _income,
                numeric: true,
                prefix: currencySymbol(_currency),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: kSpaceMd),
            SizedBox(
              width: 110,
              child: FinanceDropdown<String>(
                label: 'Currency',
                value: _currency,
                items: [
                  for (final cur in {...kCurrencies, _currency}) (cur, cur),
                ],
                onChanged: (v) => setState(() => _currency = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: kSpaceMd),
        FinanceField(
          label: 'Income source',
          controller: _source,
          hint: 'Optional',
        ),
      ],
    );
  }

  // ── 2 · Source ────────────────────────────────────────────────────────

  Widget _radioCard({
    required _Source value,
    required String title,
    required String subtitle,
    Widget? child,
    bool enabled = true,
  }) {
    final c = NxColors.of(context);
    final selected = _src == value;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          mouseCursor: kNxClickable,
          key: Key('wiz-source-${value.name}'),
          borderRadius: kRadiusMd,
          onTap: enabled ? () => setState(() => _src = value) : null,
          child: AnimatedContainer(
            duration: kDurationFast,
            margin: const EdgeInsets.only(bottom: kSpaceMd),
            padding: const EdgeInsets.all(kSpaceLg),
            decoration: BoxDecoration(
              color: selected
                  ? kColorPrimaryMuted.withValues(alpha: 0.35)
                  : c.bg2,
              borderRadius: kRadiusMd,
              border: Border.all(color: selected ? kColorPrimary : c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 18,
                      color: selected ? kColorPrimary : c.textLow,
                    ),
                    const SizedBox(width: kSpaceSm),
                    Text(title, style: nxH3().copyWith(color: c.textHigh)),
                  ],
                ),
                const SizedBox(height: kSpaceXs),
                Padding(
                  padding: const EdgeInsets.only(left: 26),
                  child: Text(
                    subtitle,
                    style: nxSecondary().copyWith(color: c.textMedium),
                  ),
                ),
                if (selected && child != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 26, top: kSpaceMd),
                    child: child,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sourceStep(BuildContext context) {
    final c = NxColors.of(context);
    final recent = _data.budgets.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _radioCard(
          value: _Source.template,
          title: 'Use Template',
          subtitle: _data.templates.isEmpty
              ? 'No templates yet. Save one on the Review step.'
              : 'Start from a saved set of items.',
          enabled: _data.templates.isNotEmpty,
          child: _data.templates.isEmpty
              ? null
              : FinanceDropdown<String?>(
                  value: _templateId,
                  items: [for (final t in _data.templates) (t.id, t.name)],
                  onChanged: (v) => setState(() => _templateId = v),
                ),
        ),
        _radioCard(
          value: _Source.duplicate,
          title: 'Duplicate Budget',
          subtitle: recent.isEmpty
              ? 'No previous budgets.'
              : 'Copy the items of a recent budget.',
          enabled: recent.isNotEmpty,
          child: recent.isEmpty
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FinanceDropdown<String?>(
                      value: _duplicateId,
                      items: [for (final b in recent) (b.id, b.name)],
                      onChanged: (v) => setState(() => _duplicateId = v),
                    ),
                    const SizedBox(height: kSpaceSm),
                    Row(
                      children: [
                        Checkbox(
                          value: _adjust,
                          onChanged: (v) => setState(() => _adjust = v!),
                        ),
                        Text(
                          'Adjust amounts by +',
                          style: nxSecondary().copyWith(color: c.textHigh),
                        ),
                        SizedBox(
                          width: 56,
                          child: FinanceField(
                            controller: _pct,
                            numeric: true,
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        Text(
                          ' %',
                          style: nxSecondary().copyWith(color: c.textHigh),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
        _radioCard(
          value: _Source.empty,
          title: 'Start Empty',
          subtitle: 'Add items one by one.',
        ),
      ],
    );
  }

  // ── 3 · Items ─────────────────────────────────────────────────────────

  Widget _itemsStep(BuildContext context) {
    final c = NxColors.of(context);
    final draft = _draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: kSpaceLg),
            child: Text(
              'No items yet.',
              style: nxSecondary().copyWith(color: c.textMedium),
            ),
          ),
        for (final (i, item) in _items.indexed)
          _itemRow(context, i, item, draft),
        if (_removed != null)
          Padding(
            padding: const EdgeInsets.only(bottom: kSpaceSm),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '"${_removed!.$2.spec.name}" removed.',
                    style: nxSecondary().copyWith(color: c.textMedium),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    final (i, item) = _removed!;
                    _items.insert(i.clamp(0, _items.length), item);
                    _removed = null;
                  }),
                  child: const Text('Undo'),
                ),
              ],
            ),
          ),
        const SizedBox(height: kSpaceSm),
        Align(
          alignment: Alignment.centerLeft,
          child: NxButton(
            key: const Key('wiz-add-item'),
            label: 'Add Custom Item',
            icon: Icons.add,
            variant: NxButtonVariant.ghost,
            size: NxButtonSize.sm,
            onPressed: () async {
              final spec = await showItemForm(context, currency: _currency);
              if (spec == null) return;
              setState(
                () => _items.add(_WizItem(spec, itemBadges(_data, spec))),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _itemRow(
    BuildContext context,
    int index,
    _WizItem item,
    Budget draft,
  ) {
    final c = NxColors.of(context);
    final s = item.spec;
    final on = s.isActive;
    final cat = _data.category(s.categoryId);
    return Opacity(
      opacity: on ? 1 : 0.4,
      child: Container(
        margin: const EdgeInsets.only(bottom: kSpaceSm),
        padding: const EdgeInsets.symmetric(
          horizontal: kSpaceMd,
          vertical: kSpaceSm,
        ),
        decoration: BoxDecoration(
          color: c.bg2,
          borderRadius: kRadiusDefault,
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: [
            NxToggle(
              value: on,
              onChanged: (v) =>
                  setState(() => item.spec = s.copyWith(isActive: v)),
            ),
            const SizedBox(width: kSpaceMd),
            Icon(
              categoryIcon(cat?.icon ?? 'other'),
              size: 16,
              color: c.textMedium,
            ),
            const SizedBox(width: kSpaceSm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: kSpaceXs,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        s.name,
                        style: nxBody().copyWith(
                          color: c.textHigh,
                          decoration: on ? null : TextDecoration.lineThrough,
                        ),
                      ),
                      for (final b in item.badges)
                        NxBadge(
                          label: b.label,
                          variant: switch (b) {
                            ItemBadge.suggested => NxBadgeVariant.selected,
                            ItemBadge.recurring => NxBadgeVariant.saved,
                            ItemBadge.linked => NxBadgeVariant.info,
                          },
                        ),
                    ],
                  ),
                  Text(
                    itemRule(s, _currency, cat?.name),
                    style: nxCaption().copyWith(color: c.textLow),
                  ),
                ],
              ),
            ),
            Text(
              formatMinor(periodPlanned(s, draft), _currency),
              style: nxMonoSm().copyWith(
                color: c.textHigh,
                decoration: on ? null : TextDecoration.lineThrough,
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Item actions',
              icon: Icon(Icons.more_horiz, size: 16, color: c.textMedium),
              onSelected: (v) async {
                if (v == 'remove') {
                  setState(() {
                    _removed = (index, item);
                    _items.removeAt(index);
                  });
                  return;
                }
                final spec = await showItemForm(
                  context,
                  currency: _currency,
                  initial: s,
                  amountOnly: true,
                );
                if (spec != null) setState(() => item.spec = spec);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'remove', child: Text('Remove')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── 4 · Debts ─────────────────────────────────────────────────────────

  Widget _debtsStep(BuildContext context) {
    final c = NxColors.of(context);
    if (_debts.isEmpty) {
      return Column(
        children: [
          const SizedBox(height: kSpaceLg),
          Text(
            'No active debts.',
            style: nxBody().copyWith(color: c.textMedium),
          ),
          const SizedBox(height: kSpaceMd),
          NxButton(
            label: '+ Link a Debt',
            variant: NxButtonVariant.secondary,
            size: NxButtonSize.sm,
            onPressed: () async {
              final debt = await showDebtForm(context);
              if (debt == null) return;
              await ref.read(financeStateProvider.notifier).saveDebt(debt);
              setState(() {
                _data = ref.read(financeStateProvider.notifier).data;
                _loadDebts();
              });
            },
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final d in _debts)
          Container(
            margin: const EdgeInsets.only(bottom: kSpaceSm),
            padding: const EdgeInsets.all(kSpaceMd),
            decoration: BoxDecoration(
              color: c.bg2,
              borderRadius: kRadiusDefault,
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    NxToggle(
                      value: d.on,
                      onChanged: (v) => setState(() => d.on = v),
                    ),
                    const SizedBox(width: kSpaceMd),
                    Icon(
                      debtIcon(d.inst.debt.kind),
                      size: 16,
                      color: c.textMedium,
                    ),
                    const SizedBox(width: kSpaceSm),
                    Expanded(
                      child: Text(
                        d.inst.debt.name,
                        style: nxBody().copyWith(color: c.textHigh),
                      ),
                    ),
                    Text(
                      formatMinor(d.inst.amount, _currency),
                      style: nxMonoSm().copyWith(color: c.textHigh),
                    ),
                    IconButton(
                      icon: Icon(
                        d.open ? Icons.expand_less : Icons.expand_more,
                        size: 16,
                      ),
                      onPressed: () => setState(() => d.open = !d.open),
                    ),
                  ],
                ),
                if (!d.on)
                  Text(
                    'This debt payment is due in this period.',
                    style: nxSecondary().copyWith(color: kColorWarning),
                  ),
                if (d.open) ...[
                  if (d.inst.capital != null)
                    FinanceKv(
                      'Capital / interest',
                      '${formatMinor(d.inst.capital!, _currency)} / '
                          '${formatMinor(d.inst.interest ?? 0, _currency)}',
                    ),
                  FinanceKv(
                    'Remaining balance',
                    formatMinor(d.inst.balance, d.inst.debt.currency),
                  ),
                  if ((d.inst.debt.aprBp ?? d.inst.debt.interestBp) != null)
                    FinanceKv(
                      d.inst.debt.kind == DebtKind.creditCard ? 'APR' : 'Rate',
                      formatBp(d.inst.debt.aprBp ?? d.inst.debt.interestBp!),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  // ── 5 · Review ────────────────────────────────────────────────────────

  Widget _reviewStep(BuildContext context) {
    final c = NxColors.of(context);
    final draft = _draft;
    final specs = _finalSpecs;
    final allocations = specs
        .where((s) => s.isActive)
        .fold<int>(0, (s, i) => s + periodPlanned(i, draft));
    final buffer = _incomeMinor - allocations;
    final health = budgetHealth(allocations, _incomeMinor);
    final color = healthColor(health);
    final byCat = allocationByCategory(specs, draft).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    Widget card(String label, Widget value, {String? sub}) => Container(
      padding: const EdgeInsets.all(kSpaceLg),
      decoration: BoxDecoration(
        color: c.bg2,
        borderRadius: kRadiusMd,
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FieldLabel(label),
          value,
          if (sub != null)
            Text(sub, style: nxCaption().copyWith(color: c.textMedium)),
        ],
      ),
    );
    final cards = [
      card(
        'Expected income',
        NxMoneyDisplay(
          minor: _incomeMinor,
          currency: _currency,
          state: NxMoneyState.positive,
          fontSize: 18,
        ),
      ),
      card(
        'Total allocations',
        NxMoneyDisplay(minor: allocations, currency: _currency, fontSize: 18),
      ),
      card(
        'Available buffer',
        NxMoneyDisplay(
          minor: buffer,
          currency: _currency,
          color: color,
          fontSize: 18,
        ),
        sub: '${percentOf(buffer, _incomeMinor)}% of income',
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (_, box) => box.maxWidth < 480
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final w in cards) ...[
                      w,
                      const SizedBox(height: kSpaceSm),
                    ],
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, w) in cards.indexed) ...[
                      if (i > 0) const SizedBox(width: kSpaceSm),
                      Expanded(child: w),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: kSpaceLg),
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.all(kSpaceMd),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: kRadiusDefault,
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: kSpaceSm),
              Expanded(
                child: Text(
                  '${health.label} · ${health.message}',
                  key: const Key('wiz-health'),
                  style: nxSecondary().copyWith(color: c.textHigh),
                ),
              ),
            ],
          ),
        ),
        for (final b in budgetsClosedBy(_data, draft))
          Padding(
            padding: const EdgeInsets.only(top: kSpaceSm),
            child: Text(
              'Creating this budget closes "${b.name}" (overlapping period).',
              key: const Key('wiz-closes'),
              style: nxSecondary().copyWith(color: kColorWarning),
            ),
          ),
        const SizedBox(height: kSpaceLg),
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            mouseCursor: kNxClickable,
            onTap: () => setState(() => _allocOpen = !_allocOpen),
            child: Row(
              children: [
                Icon(
                  _allocOpen ? Icons.expand_more : Icons.chevron_right,
                  size: 16,
                  color: c.textMedium,
                ),
                Text(
                  'Allocation by category',
                  style: nxSecondary().copyWith(color: c.textMedium),
                ),
              ],
            ),
          ),
        ),
        if (_allocOpen)
          for (final e in byCat)
            Padding(
              padding: const EdgeInsets.only(top: kSpaceSm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _data.category(e.key)?.name ?? 'Other',
                          style: nxSecondary().copyWith(color: c.textHigh),
                        ),
                      ),
                      Text(
                        '${formatMinor(e.value, _currency)} · '
                        '${percentOf(e.value, allocations)}%',
                        style: nxMonoSm().copyWith(color: c.textMedium),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  LevelBar(
                    value: e.value,
                    total: allocations,
                    color: kColorPrimary,
                  ),
                ],
              ),
            ),
        const SizedBox(height: kSpaceLg),
        Row(
          children: [
            Checkbox(
              value: _saveTemplate,
              onChanged: (v) => setState(() => _saveTemplate = v!),
            ),
            Text(
              'Save as template',
              style: nxSecondary().copyWith(color: c.textHigh),
            ),
          ],
        ),
      ],
    );
  }
}

const kMonthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
