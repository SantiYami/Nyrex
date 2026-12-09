// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Debts list and debt detail (`modules/finance.md` §3.5): one header, three
/// variants (credit card, bank loan, personal loan).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/finance/domain/finance_calc.dart';
import 'package:nyrex/modules/finance/domain/finance_data.dart';
import 'package:nyrex/modules/finance/domain/money.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_actions.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_forms.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_ui.dart';
import 'package:nyrex/modules/finance/presentation/widgets/quick_entry.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_actions.dart'
    show confirmAction;
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/repositories/vault_repository.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';
import 'package:nyrex/modules/vault/presentation/vault_actions.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

class FinanceDebtsView extends ConsumerWidget {
  const FinanceDebtsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final data = ref.watch(financeStateProvider).value ?? const FinanceData();
    final selected = ref.watch(selectedDebtProvider);
    final debt = selected == null ? null : data.debt(selected);
    if (debt != null) return DebtDetail(debt: debt, data: data);
    final q = ref.watch(financeSearchProvider).trim().toLowerCase();
    bool match(Debt d) =>
        q.isEmpty ||
        d.name.toLowerCase().contains(q) ||
        (d.lender ?? '').toLowerCase().contains(q);
    final active = [
      for (final d in data.debts)
        if (d.isActive && match(d)) d,
    ];
    final done = [
      for (final d in data.debts)
        if (!d.isActive && match(d)) d,
    ];
    final add = NxButton(
      key: const Key('debt-new'),
      label: 'New Debt',
      icon: Icons.add,
      size: NxButtonSize.sm,
      variant: NxButtonVariant.ghost,
      onPressed: () async {
        final d = await showDebtForm(context);
        if (d != null) {
          await ref.read(financeStateProvider.notifier).saveDebt(d);
        }
      },
    );
    if (data.debts.isEmpty) {
      return Column(
        children: [
          Align(alignment: Alignment.centerRight, child: add),
          const Expanded(
            child: NxEmptyState(
              icon: Icons.credit_card_outlined,
              title: 'No debts.',
              description: 'Track credit cards, bank loans and personal loans.',
            ),
          ),
        ],
      );
    }
    return ListView(
      children: [
        Align(alignment: Alignment.centerRight, child: add),
        const SizedBox(height: kSpaceSm),
        for (final d in active) _DebtCard(debt: d, data: data),
        if (done.isNotEmpty) ...[
          const SizedBox(height: kSpaceLg),
          Text(
            'PAID / ARCHIVED',
            style: nxMonoCap().copyWith(color: c.textLow),
          ),
          const SizedBox(height: kSpaceSm),
          for (final d in done)
            Opacity(
              opacity: 0.6,
              child: _DebtCard(debt: d, data: data),
            ),
        ],
      ],
    );
  }
}

class _DebtCard extends ConsumerWidget {
  const _DebtCard({required this.debt, required this.data});

  final Debt debt;
  final FinanceData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final balance = debtBalance(data, debt);
    final (sub, value, total, color) = switch (debt.kind) {
      DebtKind.creditCard => (
        '${percentOf(balance, debt.creditLimit ?? 0)}% of limit used',
        balance,
        debt.creditLimit ?? 0,
        levelColor(utilizationLevel(balance, debt.creditLimit ?? 0)),
      ),
      _ => (
        '${percentOf((debt.originalAmount ?? 0) - balance, debt.originalAmount ?? 0)}% paid off',
        (debt.originalAmount ?? 0) - balance,
        debt.originalAmount ?? 0,
        kColorConfirmation,
      ),
    };
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        mouseCursor: kNxClickable,
        key: Key('debt-card-${debt.name}'),
        borderRadius: kRadiusMd,
        onTap: () => ref.read(selectedDebtProvider.notifier).open(debt.id),
        child: Container(
          margin: const EdgeInsets.only(bottom: kSpaceSm),
          padding: const EdgeInsets.all(kSpaceLg),
          decoration: BoxDecoration(
            color: c.bg2,
            borderRadius: kRadiusMd,
            border: Border.all(color: c.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(debtIcon(debt.kind), size: 18, color: c.textMedium),
                  const SizedBox(width: kSpaceMd),
                  Expanded(
                    child: Text(
                      debt.name,
                      overflow: TextOverflow.ellipsis,
                      style: nxBody().copyWith(
                        color: c.textHigh,
                        fontWeight: kWeightMedium,
                      ),
                    ),
                  ),
                  NxBadge(label: debt.kind.label),
                  const SizedBox(width: kSpaceMd),
                  FinanceFlashBox(
                    ids: {debt.id},
                    child: NxMoneyDisplay(
                      minor: balance,
                      currency: debt.currency,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: kSpaceSm),
              LevelBar(value: value, total: total, color: color),
              const SizedBox(height: kSpaceXs),
              Text(
                debt.status == DebtStatus.active ? sub : debt.status.name,
                style: nxCaption().copyWith(color: c.textLow),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `DebtKindBadge` + hero + the variant of the kind (§3.5).
class DebtDetail extends ConsumerWidget {
  const DebtDetail({super.key, required this.debt, required this.data});

  final Debt debt;
  final FinanceData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final now = ref.watch(financeClockProvider)();
    final balance = debtBalance(data, debt);
    final heroColor = switch (debt.kind) {
      DebtKind.creditCard => levelColor(
        utilizationLevel(balance, debt.creditLimit ?? 0),
      ),
      _ => balance == 0 ? kColorConfirmation : c.textHigh,
    };
    final cards = switch (debt.kind) {
      DebtKind.creditCard => _cardVariant(context, ref, balance, now),
      DebtKind.bankLoan => _loanVariant(context, ref, balance, now),
      DebtKind.personalLoan => _personalVariant(context, ref, balance, now),
    };
    return ListView(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('debt-back'),
            onPressed: () => ref.read(selectedDebtProvider.notifier).open(null),
            icon: const Icon(Icons.arrow_back, size: 14),
            label: const Text('All Debts'),
          ),
        ),
        Row(
          children: [
            Icon(debtIcon(debt.kind), size: 20, color: c.textMedium),
            const SizedBox(width: kSpaceSm),
            Flexible(
              child: Text(
                debt.name,
                overflow: TextOverflow.ellipsis,
                style: nxH2().copyWith(color: c.textHigh),
              ),
            ),
            const SizedBox(width: kSpaceSm),
            NxBadge(label: debt.kind.label, variant: NxBadgeVariant.info),
            if (!debt.isActive) ...[
              const SizedBox(width: kSpaceSm),
              NxBadge(label: debt.status.name),
            ],
          ],
        ),
        const SizedBox(height: kSpaceLg),
        const FieldLabel('Total outstanding'),
        FinanceFlashBox(
          ids: {debt.id},
          child: NxMoneyDisplay(
            key: const Key('debt-outstanding'),
            minor: balance,
            currency: debt.currency,
            color: heroColor,
            fontSize: 36,
          ),
        ),
        const SizedBox(height: kSpaceLg),
        _actions(context, ref),
        const SizedBox(height: kSpaceLg),
        LayoutBuilder(
          builder: (_, box) {
            final columns = box.maxWidth >= 760 ? 2 : 1;
            final width = (box.maxWidth - (columns - 1) * kSpaceLg) / columns;
            return Wrap(
              spacing: kSpaceLg,
              runSpacing: kSpaceLg,
              children: [
                for (final card in [...cards, _credentials(context, ref)])
                  SizedBox(width: width, child: card),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _actions(BuildContext context, WidgetRef ref) {
    final finance = ref.read(financeStateProvider.notifier);
    Future<void> pay({DebtEffect effect = DebtEffect.payment}) =>
        openQuickEntry(
          context,
          ref,
          request: QuickEntryRequest(debtId: debt.id, effect: effect),
        );
    return Wrap(
      spacing: kSpaceSm,
      runSpacing: kSpaceSm,
      children: [
        if (debt.isActive)
          ...switch (debt.kind) {
            DebtKind.creditCard => [
              NxButton(
                key: const Key('debt-pay'),
                label: 'Make Payment',
                onPressed: pay,
              ),
              NxButton(
                label: 'Record Charge',
                variant: NxButtonVariant.secondary,
                onPressed: () => pay(effect: DebtEffect.charge),
              ),
            ],
            DebtKind.bankLoan => [
              NxButton(
                key: const Key('debt-pay'),
                label: 'Record Payment',
                onPressed: pay,
              ),
            ],
            DebtKind.personalLoan => [
              NxButton(
                key: const Key('debt-pay'),
                label: 'Record Payment',
                onPressed: pay,
              ),
              NxButton(
                label: 'Mark as Paid in Full',
                variant: NxButtonVariant.secondary,
                onPressed: () async {
                  final ok = await confirmAction(
                    context,
                    title: 'Mark as paid in full?',
                    message: '"${debt.name}" moves to Paid.',
                    confirmLabel: 'Mark as Paid',
                  );
                  if (ok) await finance.setDebtStatus(debt.id, DebtStatus.paid);
                },
              ),
            ],
          },
        NxButton(
          key: const Key('debt-edit'),
          label: debt.kind == DebtKind.bankLoan ? 'Edit Loan Terms' : 'Edit',
          variant: NxButtonVariant.ghost,
          onPressed: () async {
            final d = await showDebtForm(context, initial: debt);
            if (d != null) await finance.saveDebt(d);
          },
        ),
        if (debt.isActive)
          NxButton(
            label: debt.kind == DebtKind.personalLoan
                ? 'Archive Loan'
                : 'Archive',
            variant: NxButtonVariant.danger,
            onPressed: () async {
              final ok = await confirmAction(
                context,
                title: 'Archive "${debt.name}"?',
                message:
                    'It leaves the dashboard and the budget wizard. '
                    'Its payments stay in the transaction logs.',
                confirmLabel: 'Archive',
              );
              if (ok) await finance.setDebtStatus(debt.id, DebtStatus.archived);
            },
          )
        else
          NxButton(
            label: 'Reactivate',
            variant: NxButtonVariant.ghost,
            onPressed: () => finance.setDebtStatus(debt.id, DebtStatus.active),
          ),
      ],
    );
  }

  Widget _card(BuildContext context, String title, List<Widget> children) =>
      NxDashCard(
        title: title,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );

  String _m(int? v) => v == null ? '—' : formatMinor(v, debt.currency);

  Widget _payments(
    BuildContext context,
    List<FinanceTransaction> txs,
    DateTime now,
  ) {
    final c = NxColors.of(context);
    if (txs.isEmpty) {
      return Text(
        'No payments recorded.',
        style: nxSecondary().copyWith(color: c.textMedium),
      );
    }
    return Column(
      children: [
        for (final t in txs)
          FinanceKv(
            shortDate(t.date, now),
            formatMinor(t.amount.abs(), t.currency),
          ),
      ],
    );
  }

  // ── credit_card ───────────────────────────────────────────────────────

  List<Widget> _cardVariant(
    BuildContext context,
    WidgetRef ref,
    int balance,
    DateTime now,
  ) {
    final c = NxColors.of(context);
    final limit = debt.creditLimit ?? 0;
    final level = utilizationLevel(balance, limit);
    final dates = cardDates(debt, now);
    String countdown(DateTime d) {
      final days = d.difference(DateTime(now.year, now.month, now.day)).inDays;
      return switch (days) {
        0 => 'today',
        1 => 'in 1 day',
        _ => 'in $days days',
      };
    }

    final dueSoon =
        dates != null &&
        dates.due.difference(DateTime(now.year, now.month, now.day)).inDays < 3;
    return [
      _card(context, 'UTILIZATION', [
        LevelBar(
          value: balance,
          total: limit,
          color: levelColor(level),
          height: 8,
        ),
        const SizedBox(height: kSpaceSm),
        Text(
          '${_m(balance)} of ${_m(limit)} used · ${percentOf(balance, limit)}%',
          key: const Key('debt-utilization'),
          style: nxMonoSm().copyWith(color: levelColor(level)),
        ),
      ]),
      _card(context, 'PAYMENT SCHEDULE', [
        if (dates == null)
          Text(
            'Set the cut-off and due days.',
            style: nxSecondary().copyWith(color: c.textMedium),
          )
        else ...[
          FinanceKv(
            'Next cut-off',
            '${shortDate(dates.cutoff, now)} · ${countdown(dates.cutoff)}',
          ),
          FinanceKv(
            'Payment due',
            '${shortDate(dates.due, now)} · ${countdown(dates.due)}',
            color: dueSoon ? kColorWarning : null,
          ),
        ],
        FinanceKv('Minimum payment', _m(debt.minPayment)),
        FinanceKv('Suggested', _m(balance), color: kColorConfirmation),
      ]),
      _card(context, 'TERMS', [
        FinanceKv('APR', debt.aprBp == null ? '—' : formatBp(debt.aprBp!)),
        FinanceKv(
          'Grace period',
          debt.graceDays == null ? '—' : '${debt.graceDays} days',
        ),
        FinanceKv(
          'Cash advance',
          debt.cashAdvanceBp == null ? '—' : formatBp(debt.cashAdvanceBp!),
        ),
      ]),
      _card(context, 'RECENT PAYMENTS', [
        _payments(context, debtPayments(data, debt).take(5).toList(), now),
      ]),
    ];
  }

  // ── bank_loan ─────────────────────────────────────────────────────────

  List<Widget> _loanVariant(
    BuildContext context,
    WidgetRef ref,
    int balance,
    DateTime now,
  ) {
    final original = debt.originalAmount ?? 0;
    final progress = loanProgress(data, debt);
    final paidOff = original - balance;
    final payments = debtPayments(data, debt);
    int sumWhere(
      bool Function(FinanceTransaction) test,
      int? Function(FinanceTransaction) part,
    ) => payments.where(test).fold<int>(0, (s, t) => s + (part(t) ?? 0));
    bool thisMonth(FinanceTransaction t) =>
        t.date.year == now.year && t.date.month == now.month;
    bool thisYear(FinanceTransaction t) => t.date.year == now.year;
    return [
      _card(context, 'SUMMARY', [
        FinanceKv('Type', debt.loanType?.label ?? '—'),
        FinanceKv('Original amount', _m(original)),
        FinanceKv('Current balance', _m(balance)),
        const SizedBox(height: kSpaceSm),
        LevelBar(
          value: paidOff,
          total: original,
          color: kColorConfirmation,
          height: 6,
        ),
        const SizedBox(height: kSpaceXs),
        Text(
          '${percentOf(paidOff, original)}% paid off',
          style: nxMonoSm().copyWith(color: kColorConfirmation),
        ),
      ]),
      _card(context, 'PAYMENT DETAILS', [
        FinanceKv(
          'Installment',
          _m(debt.installmentAmount ?? progress.next?.payment),
        ),
        FinanceKv(
          'Next payment',
          progress.next?.date == null
              ? '—'
              : shortDate(progress.next!.date!, now),
        ),
        FinanceKv(
          'Remaining',
          '${progress.total - progress.paid} of ${progress.total}',
        ),
        FinanceKv(
          'Estimated payoff',
          progress.payoff == null ? '—' : shortDate(progress.payoff!, now),
        ),
      ]),
      _card(context, 'CAPITAL / INTEREST', [
        FinanceKv(
          'This month',
          '${_m(sumWhere(thisMonth, (t) => t.capitalPart ?? t.amount.abs()))} / '
              '${_m(sumWhere(thisMonth, (t) => t.interestPart))}',
        ),
        FinanceKv(
          'Year to date',
          '${_m(sumWhere(thisYear, (t) => t.capitalPart ?? t.amount.abs()))} / '
              '${_m(sumWhere(thisYear, (t) => t.interestPart))}',
        ),
      ]),
      _AmortizationCard(debt: debt, paid: progress.paid, now: now),
      _card(context, 'TERMS', [
        FinanceKv(
          'Rate (fixed)',
          debt.interestBp == null ? '—' : formatBp(debt.interestBp!),
        ),
        FinanceKv(
          'Origination',
          debt.originationDate == null
              ? '—'
              : shortDate(debt.originationDate!, now),
        ),
        FinanceKv('Lender', debt.lender ?? '—'),
        FinanceKv(
          'Account',
          debt.accountLast4 == null ? '—' : '****${debt.accountLast4}',
        ),
      ]),
    ];
  }

  // ── personal_loan ─────────────────────────────────────────────────────

  List<Widget> _personalVariant(
    BuildContext context,
    WidgetRef ref,
    int balance,
    DateTime now,
  ) {
    final c = NxColors.of(context);
    final payments = debtPayments(data, debt);
    final rate = debt.interestBp ?? 0;
    return [
      _card(context, 'AGREEMENT', [
        FinanceKv('Lender', debt.lender ?? '—'),
        FinanceKv('Original', _m(debt.originalAmount)),
        FinanceKv('Remaining', _m(balance)),
        const SizedBox(height: kSpaceSm),
        Align(
          alignment: Alignment.centerLeft,
          child: rate == 0
              ? const NxBadge(
                  label: 'No interest',
                  variant: NxBadgeVariant.saved,
                )
              : NxBadge(label: '${formatBp(rate)} interest'),
        ),
        if (debt.agreementNote != null) ...[
          const SizedBox(height: kSpaceSm),
          Text(
            debt.agreementNote!,
            style: nxSecondary().copyWith(color: c.textMedium),
          ),
        ],
      ]),
      _card(context, 'PAYMENT PLAN', [
        const FinanceKv('Plan', 'Informal / As agreed'),
        FinanceKv(
          'Last payment',
          payments.isEmpty ? '—' : shortDate(payments.first.date, now),
        ),
        const SizedBox(height: kSpaceSm),
        _payments(context, payments, now),
      ]),
      _card(context, 'LOG', [
        for (final e in debt.log)
          Padding(
            padding: const EdgeInsets.only(bottom: kSpaceSm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 64,
                  child: Text(
                    shortDate(e.date, now),
                    style: nxMonoSm().copyWith(color: c.textLow),
                  ),
                ),
                Expanded(
                  child: Text(
                    e.text,
                    style: nxSecondary().copyWith(color: c.textHigh),
                  ),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: NxButton(
            label: 'Add Note',
            icon: Icons.add,
            size: NxButtonSize.sm,
            variant: NxButtonVariant.ghost,
            onPressed: () async {
              final text = await promptLogNote(context);
              if (text != null) {
                await ref
                    .read(financeStateProvider.notifier)
                    .addDebtNote(debt.id, text);
              }
            },
          ),
        ),
      ]),
    ];
  }

  /// Linked Vault entries (§5, D-010): card numbers and contracts live in
  /// the Vault, never in Finance (§7.6).
  Widget _credentials(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final enabled = ref.watch(enabledModulesProvider).contains(AppModule.vault);
    final targets = ref.watch(
      linksOfEntityProvider(LinkType.financeDebt, debt.id),
    );
    final entries = [
      for (final r
          in ref.watch(vaultEntriesProvider).value ??
              const <VaultEntryResult>[])
        if (r.entry != null) r.entry!,
    ];
    final linked = <VaultEntry>[
      for (final t in targets)
        if (t.type == LinkType.vaultEntry)
          ?entries.where((e) => e.id == t.id).firstOrNull,
    ];
    return _card(context, 'CREDENTIALS', [
      if (linked.isEmpty)
        Text(
          'Card numbers and contracts belong in the Vault.',
          style: nxSecondary().copyWith(color: c.textMedium),
        ),
      for (final e in linked)
        Row(
          children: [
            Icon(Icons.key_outlined, size: 14, color: c.textLow),
            const SizedBox(width: kSpaceSm),
            Expanded(
              child: Text(
                e.title,
                overflow: TextOverflow.ellipsis,
                style: nxSecondary().copyWith(color: c.textHigh),
              ),
            ),
            if (e.password != null)
              TextButton(
                onPressed: () => copyVaultValue(ref, e, e.password!),
                child: const Text('Copy'),
              ),
            IconButton(
              tooltip: 'Unlink',
              icon: Icon(Icons.link_off, size: 14, color: c.textLow),
              onPressed: () =>
                  ref.read(taskLinksProvider.notifier).removeBetween(
                    LinkType.financeDebt,
                    debt.id,
                    (type: LinkType.vaultEntry, id: e.id),
                  ),
            ),
          ],
        ),
      if (enabled) ...[
        const SizedBox(height: kSpaceSm),
        Align(
          alignment: Alignment.centerLeft,
          child: NxButton(
            label: 'Link credentials',
            icon: Icons.link,
            size: NxButtonSize.sm,
            variant: NxButtonVariant.ghost,
            onPressed: () => linkCredentials(context, ref, debt),
          ),
        ),
      ],
    ]);
  }
}

Future<String?> promptLogNote(BuildContext context) async {
  final controller = TextEditingController();
  final text = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Add Note'),
      content: SizedBox(
        width: 360,
        child: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'No rush, pay me back when you can',
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, controller.text),
          child: const Text('Add'),
        ),
      ],
    ),
  );
  controller.dispose();
  final t = text?.trim();
  return t == null || t.isEmpty ? null : t;
}

/// Last 3 + next 3 rows, expandable to the full schedule (§3.5).
class _AmortizationCard extends StatefulWidget {
  const _AmortizationCard({
    required this.debt,
    required this.paid,
    required this.now,
  });

  final Debt debt;
  final int paid;
  final DateTime now;

  @override
  State<_AmortizationCard> createState() => _AmortizationCardState();
}

class _AmortizationCardState extends State<_AmortizationCard> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final rows = loanSchedule(widget.debt);
    final from = (widget.paid - 3).clamp(0, rows.length);
    final to = (widget.paid + 3).clamp(0, rows.length);
    final shown = _all ? rows : rows.sublist(from, to);
    final cur = widget.debt.currency;
    TextStyle head = nxMonoCap().copyWith(color: c.textLow);
    TextStyle cell(bool paid) =>
        nxMonoSm().copyWith(color: paid ? c.textLow : c.textHigh);
    return NxDashCard(
      title: 'AMORTIZATION',
      trailing: rows.length > 6
          ? TextButton(
              onPressed: () => setState(() => _all = !_all),
              child: Text(_all ? 'Show less' : 'Show all ${rows.length}'),
            )
          : null,
      child: rows.isEmpty
          ? Text(
              'Set the original amount and installments.',
              style: nxSecondary().copyWith(color: c.textMedium),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 28,
                dataRowMinHeight: 26,
                dataRowMaxHeight: 26,
                horizontalMargin: 0,
                columnSpacing: kSpaceLg,
                columns: [
                  DataColumn(label: Text('#', style: head)),
                  DataColumn(label: Text('DATE', style: head)),
                  DataColumn(
                    label: Text('PAYMENT', style: head),
                    numeric: true,
                  ),
                  DataColumn(
                    label: Text('CAPITAL', style: head),
                    numeric: true,
                  ),
                  DataColumn(
                    label: Text('INTEREST', style: head),
                    numeric: true,
                  ),
                  DataColumn(
                    label: Text('BALANCE', style: head),
                    numeric: true,
                  ),
                ],
                rows: [
                  for (final r in shown)
                    DataRow(
                      cells: [
                        DataCell(
                          Text(
                            '${r.index}',
                            style: cell(r.index <= widget.paid),
                          ),
                        ),
                        DataCell(
                          Text(
                            r.date == null
                                ? '—'
                                : shortDate(r.date!, widget.now),
                            style: cell(r.index <= widget.paid),
                          ),
                        ),
                        for (final v in [
                          r.payment,
                          r.capital,
                          r.interest,
                          r.balance,
                        ])
                          DataCell(
                            Text(
                              formatMinor(v, cur),
                              style: cell(r.index <= widget.paid),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
    );
  }
}
