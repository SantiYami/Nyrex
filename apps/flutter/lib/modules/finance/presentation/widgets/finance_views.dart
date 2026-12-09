// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Finance views (`modules/finance.md` §3.2, §3.6): dashboard, items,
/// transaction logs and savings.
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
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/domain/task_dates.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

bool _match(String q, Iterable<String?> fields) {
  if (q.isEmpty) return true;
  return fields.any((f) => f != null && f.toLowerCase().contains(q));
}

// ── Item card ───────────────────────────────────────────────────────────

/// One budget item (§3.2): icon, name, category · frequency, spent/planned,
/// progress, active toggle, `Record`.
class FinanceItemCard extends ConsumerWidget {
  const FinanceItemCard({
    super.key,
    required this.item,
    required this.budget,
    required this.data,
  });

  final BudgetItem item;
  final Budget budget;
  final FinanceData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final cat = data.category(item.categoryId);
    final planned = periodPlanned(item.spec, budget);
    final spent = itemSpent(data, item, budget);
    final color = levelColor(itemProgress(spent, planned));
    final enabled = ref.watch(enabledModulesProvider);
    final editable = budget.isActive;
    return Opacity(
      opacity: item.isActive ? 1 : 0.4,
      child: Container(
        key: Key('item-card-${item.name}'),
        margin: const EdgeInsets.only(bottom: kSpaceSm),
        padding: const EdgeInsets.all(kSpaceMd),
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
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: c.bg1,
                    borderRadius: kRadiusDefault,
                  ),
                  child: Icon(
                    categoryIcon(cat?.icon ?? 'other'),
                    size: 16,
                    color: c.textMedium,
                  ),
                ),
                const SizedBox(width: kSpaceMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: nxBody().copyWith(
                          color: c.textHigh,
                          fontWeight: kWeightMedium,
                          decoration: item.isActive
                              ? null
                              : TextDecoration.lineThrough,
                        ),
                      ),
                      Text(
                        itemRule(item.spec, budget.currency, cat?.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: nxCaption().copyWith(color: c.textLow),
                      ),
                    ],
                  ),
                ),
                if (editable)
                  NxToggle(
                    value: item.isActive,
                    onChanged: (v) => ref
                        .read(financeStateProvider.notifier)
                        .setItemActive(item.id, v),
                  ),
              ],
            ),
            const SizedBox(height: kSpaceSm),
            FinanceFlashBox(
              ids: {item.id},
              child: Row(
                children: [
                  NxMoneyDisplay(
                    minor: spent,
                    currency: budget.currency,
                    color: color,
                  ),
                  Text(
                    ' / ${formatMinor(planned, budget.currency)}',
                    style: nxMonoSm().copyWith(color: c.textMedium),
                  ),
                  const Spacer(),
                  Text(
                    '${percentOf(spent, planned)}%',
                    style: nxMonoSm().copyWith(color: color),
                  ),
                ],
              ),
            ),
            const SizedBox(height: kSpaceXs),
            LevelBar(value: spent, total: planned, color: color),
            const SizedBox(height: kSpaceSm),
            Row(
              children: [
                if (item.spec.debtId != null || item.spec.savingsId != null)
                  const NxBadge(label: 'Linked', variant: NxBadgeVariant.info),
                const Spacer(),
                NxButton(
                  key: Key('record-${item.name}'),
                  label: 'Record',
                  size: NxButtonSize.sm,
                  variant: NxButtonVariant.secondary,
                  onPressed: item.isActive
                      ? () => recordFromItem(context, ref, item.id)
                      : null,
                ),
                PopupMenuButton<String>(
                  key: Key('item-menu-${item.name}'),
                  tooltip: 'Item actions',
                  icon: Icon(Icons.more_horiz, size: 16, color: c.textMedium),
                  onSelected: (v) async {
                    switch (v) {
                      case 'edit':
                        final spec = await showItemForm(
                          context,
                          currency: budget.currency,
                          initial: item.spec,
                        );
                        if (spec != null) {
                          await ref
                              .read(financeStateProvider.notifier)
                              .saveItem(item.withSpec(spec));
                        }
                      case 'task':
                        await createTaskForItem(context, ref, item);
                      case 'note':
                        await addNoteFor(
                          context,
                          ref,
                          LinkType.financeItem,
                          item.id,
                          item.name,
                        );
                      case 'delete':
                        await deleteFinanceWithUndo(context, ref, [
                          item.id,
                        ], '"${item.name}"');
                    }
                  },
                  itemBuilder: (_) => [
                    if (editable)
                      const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    if (enabled.contains(AppModule.tasks))
                      const PopupMenuItem(
                        value: 'task',
                        child: Text('Create task'),
                      ),
                    if (enabled.contains(AppModule.notes))
                      const PopupMenuItem(
                        value: 'note',
                        child: Text('Add note'),
                      ),
                    if (editable)
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete'),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Dashboard (§3.2) ────────────────────────────────────────────────────

class FinanceDashboard extends ConsumerWidget {
  const FinanceDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(financeStateProvider).value ?? const FinanceData();
    final budget = ref.watch(currentBudgetOfProvider);
    if (budget == null) {
      return NxEmptyState(
        icon: Icons.account_balance_wallet_outlined,
        title: 'No budget configured.',
        description: 'Set up your finances.',
        actionLabel: 'Create Budget',
        onAction: () => openBudgetWizard(context, ref),
      );
    }
    final hero = BudgetHero(budget: budget, data: data);
    final items = _ItemsColumn(budget: budget, data: data);
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DebtsSummary(data: data),
        const SizedBox(height: kSpaceLg),
        SavingsSummary(data: data),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth >= 1000) {
          return SingleChildScrollView(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: hero),
                const SizedBox(width: kSpaceLg),
                Expanded(flex: 4, child: items),
                const SizedBox(width: kSpaceLg),
                Expanded(flex: 3, child: side),
              ],
            ),
          );
        }
        return ListView(
          children: [
            hero,
            const SizedBox(height: kSpaceLg),
            items,
            const SizedBox(height: kSpaceLg),
            side,
          ],
        );
      },
    );
  }
}

class _ItemsColumn extends StatelessWidget {
  const _ItemsColumn({required this.budget, required this.data});

  final Budget budget;
  final FinanceData data;

  @override
  Widget build(BuildContext context) {
    final items = data.itemsOf(budget.id);
    return NxDashCard(
      title: 'BUDGET ITEMS',
      trailing: Text(
        '${items.where((i) => i.isActive).length} active',
        style: nxMonoSm().copyWith(color: NxColors.of(context).textLow),
      ),
      child: items.isEmpty
          ? Text(
              'No items in this budget.',
              style: nxSecondary().copyWith(
                color: NxColors.of(context).textMedium,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final i in items)
                  FinanceItemCard(item: i, budget: budget, data: data),
              ],
            ),
    );
  }
}

/// Available amount of the budget (§3.2 hero, Home `CASH FLOW`).
class BudgetHero extends ConsumerWidget {
  const BudgetHero({
    super.key,
    required this.budget,
    required this.data,
    this.compact = false,
  });

  final Budget budget;
  final FinanceData data;

  /// Home card: no health message, no period line.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final now = ref.watch(financeClockProvider)();
    final spent = budgetSpent(data, budget);
    final income = budget.expectedIncome;
    final available = income - spent;
    final health = heroHealth(data, budget);
    final color = healthColor(health);
    final utilized = percentOf(spent, income);
    final next = budget.isActive ? nextDue(data, budget, now) : null;
    return NxDashCard(
      title: compact ? 'CASH FLOW' : 'AVAILABLE',
      trailing: compact
          ? null
          : NxBadge(
              label: budget.isActive ? 'Active' : 'Closed',
              variant: budget.isActive
                  ? NxBadgeVariant.saved
                  : NxBadgeVariant.normal,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FinanceFlashBox(
            ids: const {'budget'},
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: color),
              duration: const Duration(milliseconds: 300),
              builder: (_, col, _) => NxMoneyDisplay(
                key: const Key('finance-available'),
                minor: available,
                currency: budget.currency,
                color: col,
                fontSize: compact ? 30 : 36,
              ),
            ),
          ),
          const SizedBox(height: kSpaceSm),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: kSpaceMd,
            children: [
              Text(
                compact
                    ? '${budget.name} · $utilized% utilized'
                    : '$utilized% utilized',
                style: nxSecondary().copyWith(color: c.textMedium),
              ),
              Text(
                '${formatMinor(spent, budget.currency)} / '
                '${formatMinor(income, budget.currency)}',
                style: nxMonoSm().copyWith(color: c.textLow),
              ),
            ],
          ),
          const SizedBox(height: kSpaceXs),
          LevelBar(value: spent, total: income, color: color, height: 6),
          if (!compact) ...[
            const SizedBox(height: kSpaceMd),
            Text(
              '${budget.name} · ${periodLabel(budget, now)}'
              '${budget.incomeSource == null ? '' : ' · ${budget.incomeSource}'}',
              style: nxCaption().copyWith(color: c.textLow),
            ),
            const SizedBox(height: kSpaceSm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: kSpaceSm),
                Expanded(
                  child: Text(
                    spent > income
                        ? 'Spending exceeds expected income.'
                        : health.message,
                    style: nxSecondary().copyWith(color: c.textMedium),
                  ),
                ),
              ],
            ),
          ],
          if (next != null) ...[
            const SizedBox(height: kSpaceSm),
            Text(
              'Next: ${next.item.name} · ${shortDate(next.due, now)}',
              style: nxSecondary().copyWith(color: c.textLow),
            ),
          ],
          const SizedBox(height: kSpaceLg),
          if (budget.isActive)
            NxButton(
              key: Key(compact ? 'home-log' : 'finance-log'),
              label: 'Log Transaction',
              icon: Icons.add,
              onPressed: () => logExpense(context, ref),
            )
          else
            NxButton(
              label: 'Reopen Budget',
              variant: NxButtonVariant.secondary,
              onPressed: () => ref
                  .read(financeStateProvider.notifier)
                  .reopenBudget(budget.id),
            ),
        ],
      ),
    );
  }
}

/// Debts card of the dashboard: total per kind + next due dates.
class DebtsSummary extends ConsumerWidget {
  const DebtsSummary({super.key, required this.data});

  final FinanceData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final now = ref.watch(financeClockProvider)();
    final active = [
      for (final d in data.debts)
        if (d.isActive) d,
    ];
    return FinanceCollapsible(
      title: 'DEBTS',
      trailing: Text(
        '${active.length}',
        style: nxMonoSm().copyWith(color: c.textLow),
      ),
      child: active.isEmpty
          ? Text(
              'No active debts.',
              style: nxSecondary().copyWith(color: c.textMedium),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final kind in DebtKind.values)
                  if (active.any((d) => d.kind == kind))
                    Padding(
                      padding: const EdgeInsets.only(bottom: kSpaceSm),
                      child: FinanceKv(
                        kind.label,
                        [
                          for (final cur in {
                            for (final d in active)
                              if (d.kind == kind) d.currency,
                          })
                            formatMinor(
                              active
                                  .where(
                                    (d) => d.kind == kind && d.currency == cur,
                                  )
                                  .fold<int>(
                                    0,
                                    (s, d) => s + debtBalance(data, d),
                                  ),
                              cur,
                            ),
                        ].join(' · '),
                      ),
                    ),
                const Divider(height: kSpaceLg),
                for (final d in active)
                  Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      mouseCursor: kNxClickable,
                      onTap: () => openFinance(
                        context,
                        ref,
                        section: FinanceSection.debts,
                        debtId: d.id,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Icon(debtIcon(d.kind), size: 14, color: c.textLow),
                            const SizedBox(width: kSpaceSm),
                            Expanded(
                              child: Text(
                                d.name,
                                overflow: TextOverflow.ellipsis,
                                style: nxSecondary().copyWith(
                                  color: c.textHigh,
                                ),
                              ),
                            ),
                            Text(
                              _nextDueLabel(data, d, now) ?? '',
                              style: nxCaption().copyWith(color: c.textLow),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

String? _nextDueLabel(FinanceData data, Debt d, DateTime now) {
  switch (d.kind) {
    case DebtKind.creditCard:
      final dates = cardDates(d, now);
      return dates == null ? null : 'Due ${shortDate(dates.due, now)}';
    case DebtKind.bankLoan:
      final next = loanProgress(data, d).next?.date;
      return next == null ? null : 'Due ${shortDate(next, now)}';
    case DebtKind.personalLoan:
      return 'As agreed';
  }
}

/// Savings card of the dashboard / Savings view rows.
class SavingsSummary extends ConsumerWidget {
  const SavingsSummary({super.key, required this.data});

  final FinanceData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    return FinanceCollapsible(
      title: 'SAVINGS',
      trailing: Text(
        '${data.savings.length}',
        style: nxMonoSm().copyWith(color: c.textLow),
      ),
      child: data.savings.isEmpty
          ? Text(
              'No savings accounts.',
              style: nxSecondary().copyWith(color: c.textMedium),
            )
          : Column(
              children: [
                for (final s in data.savings)
                  SavingsRow(account: s, data: data, dense: true),
              ],
            ),
    );
  }
}

class SavingsRow extends ConsumerWidget {
  const SavingsRow({
    super.key,
    required this.account,
    required this.data,
    this.dense = false,
  });

  final SavingsAccount account;
  final FinanceData data;
  final bool dense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final balance = savingsBalance(data, account);
    final months = monthsToGoal(account, balance);
    final now = ref.watch(financeClockProvider)();
    final estimate = switch (months) {
      0 => 'Goal reached',
      null => 'Set a monthly contribution to estimate',
      1 => 'Goal reached in ~1 month',
      final m => 'Goal reached in ~$m months',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: kSpaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.savings_outlined, size: 14, color: c.textLow),
              const SizedBox(width: kSpaceSm),
              Expanded(
                child: Text(
                  account.name,
                  overflow: TextOverflow.ellipsis,
                  style: nxBody().copyWith(color: c.textHigh),
                ),
              ),
              FinanceFlashBox(
                ids: {account.id},
                child: Text(
                  '${formatMinor(balance, account.currency)} / '
                  '${formatMinor(account.goalAmount, account.currency)}',
                  style: nxMonoSm().copyWith(color: c.textMedium),
                ),
              ),
            ],
          ),
          const SizedBox(height: kSpaceXs),
          LevelBar(
            value: balance,
            total: account.goalAmount,
            color: kColorConfirmation,
          ),
          const SizedBox(height: kSpaceXs),
          Row(
            children: [
              Expanded(
                child: Text(
                  [
                    '${percentOf(balance, account.goalAmount)}%',
                    estimate,
                    if (account.goalDate != null)
                      'Target ${shortDate(account.goalDate!, now)}',
                  ].join(' · '),
                  style: nxCaption().copyWith(color: c.textLow),
                ),
              ),
              if (!dense) ...[
                NxButton(
                  key: Key('contribute-${account.name}'),
                  label: 'Add contribution',
                  size: NxButtonSize.sm,
                  variant: NxButtonVariant.secondary,
                  onPressed: () => openQuickEntry(
                    context,
                    ref,
                    request: QuickEntryRequest(savingsId: account.id),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Savings actions',
                  icon: Icon(Icons.more_horiz, size: 16, color: c.textMedium),
                  onSelected: (v) async {
                    if (v == 'edit') {
                      final s = await showSavingsForm(
                        context,
                        initial: account,
                      );
                      if (s != null) {
                        await ref
                            .read(financeStateProvider.notifier)
                            .saveSavings(s);
                      }
                    } else {
                      await deleteFinanceWithUndo(context, ref, [
                        account.id,
                      ], '"${account.name}"');
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ── Items view ──────────────────────────────────────────────────────────

class FinanceItemsView extends ConsumerWidget {
  const FinanceItemsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final data = ref.watch(financeStateProvider).value ?? const FinanceData();
    final budget = ref.watch(currentBudgetOfProvider);
    final q = ref.watch(financeSearchProvider).trim().toLowerCase();
    if (budget == null) {
      return NxEmptyState(
        icon: Icons.list_alt_outlined,
        title: 'No budget configured.',
        description: 'Items belong to a budget.',
        actionLabel: 'Create Budget',
        onAction: () => openBudgetWizard(context, ref),
      );
    }
    final items = [
      for (final i in data.itemsOf(budget.id))
        if (_match(q, [i.name, data.category(i.categoryId)?.name])) i,
    ];
    final planned = budgetPlanned(data, budget);
    final health = budgetHealth(planned, budget.expectedIncome);
    return ListView(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Total planned ${formatMinor(planned, budget.currency)} · '
                '${percentOf(planned, budget.expectedIncome)}% of income · '
                '${health.label}',
                style: nxMonoSm().copyWith(color: healthColor(health)),
              ),
            ),
            if (budget.isActive)
              NxButton(
                key: const Key('finance-add-item'),
                label: 'Add Item',
                icon: Icons.add,
                size: NxButtonSize.sm,
                variant: NxButtonVariant.ghost,
                onPressed: () async {
                  final spec = await showItemForm(
                    context,
                    currency: budget.currency,
                  );
                  if (spec != null) {
                    await ref
                        .read(financeStateProvider.notifier)
                        .addItem(budget.id, spec);
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: kSpaceMd),
        if (items.isEmpty)
          Text(
            q.isEmpty ? 'No items in this budget.' : 'No matches.',
            style: nxSecondary().copyWith(color: c.textMedium),
          ),
        for (final i in items)
          FinanceItemCard(item: i, budget: budget, data: data),
      ],
    );
  }
}

// ── Transaction logs ────────────────────────────────────────────────────

class FinanceTransactionsView extends ConsumerWidget {
  const FinanceTransactionsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final data = ref.watch(financeStateProvider).value ?? const FinanceData();
    final now = ref.watch(financeClockProvider)();
    final q = ref.watch(financeSearchProvider).trim().toLowerCase();
    final txs = [
      for (final t in data.transactions)
        if (_match(q, [
          data.category(t.categoryId)?.name,
          t.note,
          if (t.budgetItemId != null) data.item(t.budgetItemId!)?.name,
          if (t.debtId != null) data.debt(t.debtId!)?.name,
          if (t.savingsId != null) data.savingsAccount(t.savingsId!)?.name,
        ]))
          t,
    ];
    if (txs.isEmpty) {
      return NxEmptyState(
        icon: Icons.receipt_long_outlined,
        title: q.isEmpty ? 'No transactions yet.' : 'No matches.',
        description: 'Recorded transactions appear here.',
        actionLabel: 'Log Transaction',
        onAction: () => logExpense(context, ref),
      );
    }
    final rows = <Widget>[];
    DateTime? day;
    for (final t in txs) {
      if (day != t.date) {
        day = t.date;
        rows.add(
          Padding(
            padding: const EdgeInsets.only(top: kSpaceLg, bottom: kSpaceXs),
            child: Text(
              formatAbsolute(t.date, null).toUpperCase(),
              style: nxMonoCap().copyWith(color: c.textLow),
            ),
          ),
        );
      }
      rows.add(TransactionRow(tx: t, data: data, now: now));
    }
    return ListView(children: rows);
  }
}

class TransactionRow extends ConsumerWidget {
  const TransactionRow({
    super.key,
    required this.tx,
    required this.data,
    required this.now,
  });

  final FinanceTransaction tx;
  final FinanceData data;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final cat = data.category(tx.categoryId);
    final item = tx.budgetItemId == null ? null : data.item(tx.budgetItemId!);
    final debt = tx.debtId == null ? null : data.debt(tx.debtId!);
    final savings = tx.savingsId == null
        ? null
        : data.savingsAccount(tx.savingsId!);
    final method = tx.paymentMethodId == null
        ? null
        : data.method(tx.paymentMethodId!);
    final enabled = ref.watch(enabledModulesProvider);
    final meta = [
      if (item != null) item.name,
      if (debt != null)
        '${tx.debtEffect == DebtEffect.charge ? 'Charge' : 'Payment'} · ${debt.name}',
      if (savings != null) 'Contribution · ${savings.name}',
      ?method?.label,
      ?tx.note,
    ];
    return FinanceFlashBox(
      ids: {tx.id},
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          mouseCursor: kNxClickable,
          borderRadius: kRadiusSm,
          onTap: () => openQuickEntry(
            context,
            ref,
            request: QuickEntryRequest(editing: tx),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: kSpaceSm,
              horizontal: kSpaceXs,
            ),
            child: Row(
              children: [
                Icon(
                  categoryIcon(cat?.icon ?? 'other'),
                  size: 16,
                  color: c.textMedium,
                ),
                const SizedBox(width: kSpaceMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cat?.name ?? 'Uncategorized',
                        style: nxBody().copyWith(color: c.textHigh),
                      ),
                      if (meta.isNotEmpty)
                        Text(
                          meta.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: nxCaption().copyWith(color: c.textLow),
                        ),
                    ],
                  ),
                ),
                NxMoneyDisplay(
                  minor: tx.amount,
                  currency: tx.currency,
                  signed: true,
                  state: tx.amount > 0
                      ? NxMoneyState.positive
                      : NxMoneyState.normal,
                  fontSize: 13,
                ),
                PopupMenuButton<String>(
                  tooltip: 'Transaction actions',
                  icon: Icon(Icons.more_horiz, size: 16, color: c.textMedium),
                  onSelected: (v) async {
                    if (v == 'note') {
                      await addNoteFor(
                        context,
                        ref,
                        LinkType.financeTransaction,
                        tx.id,
                        '${cat?.name ?? 'Transaction'} · '
                        '${shortDate(tx.date, now)}',
                      );
                    } else {
                      await deleteFinanceWithUndo(context, ref, [
                        tx.id,
                      ], 'Transaction');
                    }
                  },
                  itemBuilder: (_) => [
                    if (enabled.contains(AppModule.notes))
                      const PopupMenuItem(
                        value: 'note',
                        child: Text('Add note'),
                      ),
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Savings view (§3.6) ─────────────────────────────────────────────────

class FinanceSavingsView extends ConsumerWidget {
  const FinanceSavingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(financeStateProvider).value ?? const FinanceData();
    final q = ref.watch(financeSearchProvider).trim().toLowerCase();
    final accounts = [
      for (final s in data.savings)
        if (_match(q, [s.name])) s,
    ];
    final add = NxButton(
      key: const Key('savings-new'),
      label: 'New Savings Account',
      icon: Icons.add,
      size: NxButtonSize.sm,
      variant: NxButtonVariant.ghost,
      onPressed: () async {
        final s = await showSavingsForm(context);
        if (s != null) {
          await ref.read(financeStateProvider.notifier).saveSavings(s);
        }
      },
    );
    if (data.savings.isEmpty) {
      return Column(
        children: [
          Align(alignment: Alignment.centerRight, child: add),
          const Expanded(
            child: NxEmptyState(
              icon: Icons.savings_outlined,
              title: 'No savings accounts.',
              description: 'Track progress toward a goal.',
            ),
          ),
        ],
      );
    }
    return ListView(
      children: [
        Align(alignment: Alignment.centerRight, child: add),
        const SizedBox(height: kSpaceMd),
        for (final s in accounts)
          Container(
            margin: const EdgeInsets.only(bottom: kSpaceSm),
            padding: const EdgeInsets.fromLTRB(
              kSpaceLg,
              kSpaceLg,
              kSpaceLg,
              kSpaceXs,
            ),
            decoration: BoxDecoration(
              color: NxColors.of(context).bg2,
              borderRadius: kRadiusMd,
              border: Border.all(color: NxColors.of(context).border),
            ),
            child: SavingsRow(account: s, data: data),
          ),
      ],
    );
  }
}
