// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Forms for budget items, debts (kind first, then its §2 fields) and
/// savings accounts (D-040). They return the edited value; the caller saves.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/finance/data/finance_repository.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/finance/domain/finance_calc.dart';
import 'package:nyrex/modules/finance/domain/money.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_ui.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart'
    show dateOnly;

String _in(int? minor, String currency) =>
    minor == null ? '' : minorToInput(minor, currency);

int? _day(String s) {
  final v = int.tryParse(s.trim());
  return v == null || v < 1 || v > 31 ? null : v;
}

Widget _actions(
  BuildContext context, {
  required String label,
  required VoidCallback? onSave,
  Key? saveKey,
}) => Row(
  children: [
    const Spacer(),
    NxButton(
      label: 'Cancel',
      variant: NxButtonVariant.ghost,
      onPressed: () => Navigator.of(context).maybePop(),
    ),
    const SizedBox(width: kSpaceSm),
    NxButton(key: saveKey, label: label, onPressed: onSave),
  ],
);

// ── Item ────────────────────────────────────────────────────────────────

/// `+ Add Custom Item` / `Edit` (§3.3 step 3, Items view).
Future<ItemSpec?> showItemForm(
  BuildContext context, {
  required String currency,
  ItemSpec? initial,
  bool amountOnly = false,
}) => showFinanceOverlay<ItemSpec>(
  context,
  maxWidth: 440,
  builder: (_) =>
      _ItemForm(currency: currency, initial: initial, amountOnly: amountOnly),
);

class _ItemForm extends ConsumerStatefulWidget {
  const _ItemForm({
    required this.currency,
    required this.initial,
    required this.amountOnly,
  });

  final String currency;
  final ItemSpec? initial;

  /// Wizard `Edit` popover: amount, frequency and due day only.
  final bool amountOnly;

  @override
  ConsumerState<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends ConsumerState<_ItemForm> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _amount = TextEditingController(
    text: _in(widget.initial?.plannedAmount, widget.currency),
  );
  late final _dueDay = TextEditingController(
    text: widget.initial?.dueDay?.toString() ?? '',
  );
  late ItemFrequency _freq = widget.initial?.frequency ?? ItemFrequency.monthly;
  String? _categoryId;

  @override
  void initState() {
    super.initState();
    final data = ref.read(financeStateProvider.notifier).data;
    _categoryId =
        widget.initial?.categoryId ??
        data.categoryNamed('Other')?.id ??
        data.categories.firstOrNull?.id;
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _dueDay.dispose();
    super.dispose();
  }

  int? get _amountMinor => parseMinor(_amount.text, widget.currency);

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      (_amountMinor ?? 0) > 0 &&
      _categoryId != null;

  void _save() {
    if (!_valid) return;
    final base =
        widget.initial ??
        ItemSpec(name: '', categoryId: _categoryId!, plannedAmount: 0);
    Navigator.of(context).pop(
      base.copyWith(
        name: _name.text.trim(),
        categoryId: _categoryId,
        plannedAmount: _amountMinor,
        frequency: _freq,
        dueDay: () => _day(_dueDay.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(financeStateProvider).value;
    final categories = data?.categories ?? const <FinanceCategory>[];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinanceOverlayHeader(
          title: widget.initial == null ? 'Add Item' : 'Edit Item',
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpaceXl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!widget.amountOnly) ...[
                  FinanceField(
                    fieldKey: const Key('item-name'),
                    label: 'Name',
                    controller: _name,
                    hint: 'Groceries',
                    autofocus: widget.initial == null,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: kSpaceMd),
                  FinanceDropdown<String?>(
                    label: 'Category',
                    value: categories.any((c) => c.id == _categoryId)
                        ? _categoryId
                        : null,
                    items: [for (final c in categories) (c.id, c.name)],
                    onChanged: (v) => setState(() => _categoryId = v),
                  ),
                  const SizedBox(height: kSpaceMd),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: FinanceField(
                        fieldKey: const Key('item-amount'),
                        label: 'Amount',
                        controller: _amount,
                        numeric: true,
                        prefix: currencySymbol(widget.currency),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _save(),
                      ),
                    ),
                    const SizedBox(width: kSpaceMd),
                    SizedBox(
                      width: 96,
                      child: FinanceField(
                        fieldKey: const Key('item-due'),
                        label: 'Due day',
                        controller: _dueDay,
                        hint: '1–31',
                        numeric: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: kSpaceMd),
                const FieldLabel('Frequency'),
                Wrap(
                  spacing: kSpaceSm,
                  children: [
                    for (final f in ItemFrequency.values)
                      FinanceChip(
                        label: f.label,
                        selected: _freq == f,
                        onTap: () => setState(() => _freq = f),
                      ),
                  ],
                ),
                const SizedBox(height: kSpaceXl),
                _actions(
                  context,
                  label: 'Save',
                  saveKey: const Key('item-save'),
                  onSave: _valid ? _save : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Debt ────────────────────────────────────────────────────────────────

/// `+ New Debt` / `Edit Loan Terms` (D-040).
Future<Debt?> showDebtForm(BuildContext context, {Debt? initial}) =>
    showFinanceOverlay<Debt>(
      context,
      maxWidth: 520,
      builder: (_) => _DebtForm(initial: initial),
    );

class _DebtForm extends ConsumerStatefulWidget {
  const _DebtForm({required this.initial});

  final Debt? initial;

  @override
  ConsumerState<_DebtForm> createState() => _DebtFormState();
}

class _DebtFormState extends ConsumerState<_DebtForm> {
  DebtKind? _kind;
  late String _currency;
  LoanType _loanType = LoanType.personal;
  late DateTime _origination;
  final _c = <String, TextEditingController>{};

  TextEditingController _f(String key) =>
      _c.putIfAbsent(key, TextEditingController.new);

  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    final data = ref.read(financeStateProvider.notifier).data;
    _currency =
        d?.currency ??
        (data.budgets.isNotEmpty ? data.budgets.first.currency : 'USD');
    final now = ref.read(financeClockProvider)();
    _origination = d?.originationDate ?? dateOnly(now);
    if (d == null) return;
    _kind = d.kind;
    _loanType = d.loanType ?? LoanType.personal;
    String m(int? v) => _in(v, _currency);
    String bp(int? v) => v == null ? '' : formatBp(v).replaceAll('%', '');
    _f('name').text = d.name;
    _f('limit').text = m(d.creditLimit);
    _f('apr').text = bp(d.aprBp);
    _f('cash').text = bp(d.cashAdvanceBp);
    _f('grace').text = d.graceDays?.toString() ?? '';
    _f('cutoff').text = d.cutoffDay?.toString() ?? '';
    _f('due').text = d.dueDay?.toString() ?? '';
    _f('min').text = m(d.minPayment);
    _f('opening').text = m(d.openingBalance);
    _f('original').text = m(d.originalAmount);
    _f('rate').text = bp(d.interestBp);
    _f('installment').text = m(d.installmentAmount);
    _f('total').text = d.totalInstallments?.toString() ?? '';
    _f('lender').text = d.lender ?? '';
    _f('last4').text = d.accountLast4 ?? '';
    _f('agreement').text = d.agreementNote ?? '';
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  int? _m(String key) => parseMinor(_f(key).text, _currency);
  int? _bp(String key) => parseBp(_f(key).text);
  String? _s(String key) =>
      _f(key).text.trim().isEmpty ? null : _f(key).text.trim();

  /// Computed French installment for the entered loan terms.
  int? get _computedInstallment {
    final p = _m('original');
    final n = int.tryParse(_f('total').text.trim());
    if (p == null || n == null || n <= 0) return null;
    return frenchInstallment(p, _bp('rate') ?? 0, n);
  }

  bool get _valid {
    if (_kind == null || _f('name').text.trim().isEmpty) return false;
    return switch (_kind!) {
      DebtKind.creditCard => (_m('limit') ?? 0) > 0,
      DebtKind.bankLoan =>
        (_m('original') ?? 0) > 0 &&
            (int.tryParse(_f('total').text.trim()) ?? 0) > 0,
      DebtKind.personalLoan => (_m('original') ?? 0) > 0,
    };
  }

  void _save() {
    if (!_valid) return;
    final init = widget.initial;
    final last4 = _s('last4')?.replaceAll(RegExp(r'\D'), '');
    Navigator.of(context).pop(
      Debt(
        id: init?.id ?? newFinanceId(),
        name: _f('name').text.trim(),
        kind: _kind!,
        currency: _currency,
        status: init?.status ?? DebtStatus.active,
        createdAt: init?.createdAt ?? ref.read(financeClockProvider)(),
        creditLimit: _m('limit'),
        aprBp: _bp('apr'),
        cashAdvanceBp: _bp('cash'),
        graceDays: int.tryParse(_f('grace').text.trim()),
        cutoffDay: _day(_f('cutoff').text),
        dueDay: _day(_f('due').text),
        minPayment: _m('min'),
        openingBalance: _m('opening'),
        loanType: _kind == DebtKind.bankLoan ? _loanType : null,
        originalAmount: _m('original'),
        interestBp: _bp('rate'),
        installmentAmount: _m('installment') ?? _computedInstallment,
        totalInstallments: int.tryParse(_f('total').text.trim()),
        originationDate: _kind == DebtKind.bankLoan ? _origination : null,
        lender: _s('lender'),
        // Last 4 digits only (§7.6).
        accountLast4: last4 == null || last4.isEmpty
            ? null
            : last4.substring(last4.length > 4 ? last4.length - 4 : 0),
        agreementNote: _s('agreement'),
        log: init?.log ?? const [],
      ),
    );
  }

  Widget _row(List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: kSpaceMd),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, w) in children.indexed) ...[
          if (i > 0) const SizedBox(width: kSpaceMd),
          Expanded(child: w),
        ],
      ],
    ),
  );

  Widget _money(String key, String label) => FinanceField(
    fieldKey: Key('debt-$key'),
    label: label,
    controller: _f(key),
    numeric: true,
    prefix: currencySymbol(_currency),
    onChanged: (_) => setState(() {}),
  );

  Widget _num(String key, String label, {String? hint, String? suffix}) =>
      FinanceField(
        fieldKey: Key('debt-$key'),
        label: label,
        controller: _f(key),
        numeric: true,
        hint: hint,
        suffix: suffix,
        onChanged: (_) => setState(() {}),
      );

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final kind = _kind;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinanceOverlayHeader(
          title: widget.initial == null
              ? 'New Debt'
              : 'Edit ${widget.initial!.kind.label}',
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpaceXl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.initial == null) ...[
                  const FieldLabel('Kind'),
                  Wrap(
                    spacing: kSpaceSm,
                    runSpacing: kSpaceSm,
                    children: [
                      for (final k in DebtKind.values)
                        FinanceChip(
                          key: Key('debt-kind-${k.name}'),
                          label: k.label,
                          icon: debtIcon(k),
                          selected: kind == k,
                          onTap: () => setState(() => _kind = k),
                        ),
                    ],
                  ),
                  const SizedBox(height: kSpaceLg),
                ],
                if (kind == null)
                  Text(
                    'Choose the kind of debt.',
                    style: nxSecondary().copyWith(color: c.textMedium),
                  )
                else ...[
                  _row([
                    FinanceField(
                      fieldKey: const Key('debt-name'),
                      label: 'Name',
                      controller: _f('name'),
                      hint: switch (kind) {
                        DebtKind.creditCard => 'Visa Platinum',
                        DebtKind.bankLoan => 'Car loan',
                        DebtKind.personalLoan => 'Loan from Ana',
                      },
                      onChanged: (_) => setState(() {}),
                    ),
                    FinanceDropdown<String>(
                      label: 'Currency',
                      value: _currency,
                      items: [
                        for (final cur in {...kCurrencies, _currency})
                          (cur, cur),
                      ],
                      onChanged: (v) => setState(() => _currency = v),
                    ),
                  ]),
                  ...switch (kind) {
                    DebtKind.creditCard => _cardFields(),
                    DebtKind.bankLoan => _loanFields(c),
                    DebtKind.personalLoan => _personalFields(),
                  },
                ],
                const SizedBox(height: kSpaceMd),
                _actions(
                  context,
                  label: widget.initial == null ? 'Add Debt' : 'Save',
                  saveKey: const Key('debt-save'),
                  onSave: _valid ? _save : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _cardFields() => [
    _row([
      _money('limit', 'Credit limit'),
      _money('opening', 'Current balance'),
    ]),
    _row([
      _num('apr', 'APR', suffix: '%'),
      _num('cash', 'Cash advance rate', suffix: '%'),
    ]),
    _row([
      _num('cutoff', 'Cut-off day', hint: '1–31'),
      _num('due', 'Due day', hint: '1–31'),
      _num('grace', 'Grace days'),
    ]),
    _row([_money('min', 'Minimum payment'), const SizedBox()]),
  ];

  List<Widget> _loanFields(NxColors c) {
    final computed = _computedInstallment;
    return [
      const FieldLabel('Loan type'),
      Padding(
        padding: const EdgeInsets.only(bottom: kSpaceMd),
        child: Wrap(
          spacing: kSpaceSm,
          children: [
            for (final t in LoanType.values)
              FinanceChip(
                label: t.label,
                selected: _loanType == t,
                onTap: () => setState(() => _loanType = t),
              ),
          ],
        ),
      ),
      _row([
        _money('original', 'Original amount'),
        _num('rate', 'Interest rate (fixed)', suffix: '%'),
      ]),
      _row([
        FinanceField(
          fieldKey: const Key('debt-total'),
          label: 'Installments',
          controller: _f('total'),
          numeric: true,
          hint: '60',
          onChanged: (_) => setState(() {}),
        ),
        FinanceDateField(
          label: 'Origination',
          value: _origination,
          onChanged: (d) => setState(() => _origination = dateOnly(d)),
        ),
      ]),
      _row([
        FinanceField(
          label: 'Installment',
          controller: _f('installment'),
          numeric: true,
          prefix: currencySymbol(_currency),
          hint: computed == null ? null : minorToInput(computed, _currency),
          onChanged: (_) => setState(() {}),
        ),
        FinanceField(label: 'Lender', controller: _f('lender')),
      ]),
      _row([
        FinanceField(
          label: 'Account (last 4)',
          controller: _f('last4'),
          numeric: true,
          hint: '4521',
        ),
        const SizedBox(),
      ]),
    ];
  }

  List<Widget> _personalFields() => [
    _row([
      FinanceField(label: 'Lender', controller: _f('lender')),
      _money('original', 'Original amount'),
    ]),
    _row([
      _num('rate', 'Interest rate', suffix: '%', hint: '0'),
      const SizedBox(),
    ]),
    FinanceField(
      label: 'Agreement',
      controller: _f('agreement'),
      hint: 'No rush, pay me back when you can',
      maxLines: 3,
    ),
    const SizedBox(height: kSpaceMd),
  ];
}

// ── Savings ─────────────────────────────────────────────────────────────

Future<SavingsAccount?> showSavingsForm(
  BuildContext context, {
  SavingsAccount? initial,
}) => showFinanceOverlay<SavingsAccount>(
  context,
  maxWidth: 440,
  builder: (_) => _SavingsForm(initial: initial),
);

class _SavingsForm extends ConsumerStatefulWidget {
  const _SavingsForm({required this.initial});

  final SavingsAccount? initial;

  @override
  ConsumerState<_SavingsForm> createState() => _SavingsFormState();
}

class _SavingsFormState extends ConsumerState<_SavingsForm> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _goal = TextEditingController();
  late final _monthly = TextEditingController();
  late String _currency;
  DateTime? _goalDate;

  @override
  void initState() {
    super.initState();
    final s = widget.initial;
    final data = ref.read(financeStateProvider.notifier).data;
    _currency =
        s?.currency ??
        (data.budgets.isNotEmpty ? data.budgets.first.currency : 'USD');
    _goal.text = _in(s?.goalAmount, _currency);
    _monthly.text = _in(s?.monthlyContribution, _currency);
    _goalDate = s?.goalDate;
  }

  @override
  void dispose() {
    _name.dispose();
    _goal.dispose();
    _monthly.dispose();
    super.dispose();
  }

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      (parseMinor(_goal.text, _currency) ?? 0) > 0;

  void _save() {
    if (!_valid) return;
    final init = widget.initial;
    final monthly = parseMinor(_monthly.text, _currency);
    Navigator.of(context).pop(
      SavingsAccount(
        id: init?.id ?? newFinanceId(),
        name: _name.text.trim(),
        currency: _currency,
        goalAmount: parseMinor(_goal.text, _currency)!,
        goalDate: _goalDate,
        monthlyContribution: monthly == null || monthly <= 0 ? null : monthly,
        createdAt: init?.createdAt ?? ref.read(financeClockProvider)(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinanceOverlayHeader(
          title: widget.initial == null
              ? 'New Savings Account'
              : 'Edit Savings Account',
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(kSpaceXl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FinanceField(
                  fieldKey: const Key('savings-name'),
                  label: 'Name',
                  controller: _name,
                  hint: 'Emergency fund',
                  autofocus: widget.initial == null,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: kSpaceMd),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: FinanceField(
                        fieldKey: const Key('savings-goal'),
                        label: 'Goal',
                        controller: _goal,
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
                          for (final cur in {...kCurrencies, _currency})
                            (cur, cur),
                        ],
                        onChanged: (v) => setState(() => _currency = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: kSpaceMd),
                FinanceField(
                  fieldKey: const Key('savings-monthly'),
                  label: 'Monthly contribution',
                  controller: _monthly,
                  numeric: true,
                  prefix: currencySymbol(_currency),
                  hint: 'Optional',
                ),
                const SizedBox(height: kSpaceMd),
                const FieldLabel('Goal date'),
                Row(
                  children: [
                    Expanded(
                      child: _goalDate == null
                          ? Text(
                              'No date',
                              style: nxSecondary().copyWith(
                                color: c.textMedium,
                              ),
                            )
                          : FinanceDateField(
                              value: _goalDate!,
                              onChanged: (d) =>
                                  setState(() => _goalDate = dateOnly(d)),
                            ),
                    ),
                    TextButton(
                      onPressed: () async {
                        if (_goalDate != null) {
                          setState(() => _goalDate = null);
                          return;
                        }
                        final now = ref.read(financeClockProvider)();
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: DateTime(now.year + 1, now.month),
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setState(() => _goalDate = dateOnly(picked));
                        }
                      },
                      child: Text(_goalDate == null ? 'Set date' : 'Clear'),
                    ),
                  ],
                ),
                const SizedBox(height: kSpaceXl),
                _actions(
                  context,
                  label: widget.initial == null ? 'Add Account' : 'Save',
                  saveKey: const Key('savings-save'),
                  onSave: _valid ? _save : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
