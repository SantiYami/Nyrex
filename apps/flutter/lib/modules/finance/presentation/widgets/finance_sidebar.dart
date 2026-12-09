// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// FinanceSidebar (`modules/finance.md` §3.1): search · `+ New Transaction`
/// · active budget selector · Items · Debts · Savings · Transactions · sync.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/finance/domain/finance_data.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_actions.dart';

class FinanceSidebar extends ConsumerStatefulWidget {
  const FinanceSidebar({super.key});

  @override
  ConsumerState<FinanceSidebar> createState() => _FinanceSidebarState();
}

class _FinanceSidebarState extends ConsumerState<FinanceSidebar> {
  late final _search = TextEditingController(
    text: ref.read(financeSearchProvider),
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final data = ref.watch(financeStateProvider).value ?? const FinanceData();
    final section = ref.watch(financeSectionStateProvider);
    final budget = ref.watch(currentBudgetOfProvider);

    Widget count(int n) =>
        Text('$n', style: nxMonoCap().copyWith(color: c.textLow));

    NxNavItem item(FinanceSection s, {int? n, IconData? icon}) => NxNavItem(
      label: s.label,
      leading: icon == null ? null : Icon(icon, size: 16, color: c.textMedium),
      isActive: section == s,
      onTap: () => ref.read(financeSectionStateProvider.notifier).show(s),
      trailing: n == null ? null : count(n),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'FINANCE',
                style: nxSecondary().copyWith(
                  color: c.textHigh,
                  fontWeight: kWeightSemiBold,
                ),
              ),
              const SizedBox(height: kSpaceLg),
              TextField(
                key: const Key('finance-search'),
                controller: _search,
                onChanged: ref.read(financeSearchProvider.notifier).set,
                style: nxSecondary().copyWith(color: c.textHigh),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search finance',
                  prefixIcon: Icon(Icons.search, size: 16, color: c.textLow),
                  prefixIconConstraints: const BoxConstraints(minWidth: 32),
                  filled: true,
                  fillColor: c.bg2,
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: kSpaceSm,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: kRadiusDefault,
                    borderSide: BorderSide(color: c.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: kRadiusDefault,
                    borderSide: BorderSide(color: c.border),
                  ),
                ),
              ),
              const SizedBox(height: kSpaceMd),
              NxButton(
                key: const Key('finance-new-tx'),
                label: '+ New Transaction',
                variant: NxButtonVariant.secondary,
                onPressed: () => logExpense(context, ref),
              ),
              const SizedBox(height: kSpaceLg),
              _BudgetSelector(data: data, budget: budget),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: kSpaceSm),
            children: [
              NxNavGroup(
                title: 'VIEWS',
                items: [
                  item(
                    FinanceSection.dashboard,
                    icon: Icons.space_dashboard_outlined,
                  ),
                  item(
                    FinanceSection.items,
                    icon: Icons.list_alt_outlined,
                    n: budget == null ? 0 : data.itemsOf(budget.id).length,
                  ),
                  item(
                    FinanceSection.debts,
                    icon: Icons.credit_card_outlined,
                    n: data.debts.where((d) => d.isActive).length,
                  ),
                  item(
                    FinanceSection.savings,
                    icon: Icons.savings_outlined,
                    n: data.savings.length,
                  ),
                  item(
                    FinanceSection.transactions,
                    icon: Icons.receipt_long_outlined,
                    n: data.transactions.length,
                  ),
                ],
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(kSpaceMd),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.divider)),
          ),
          child: const NxSyncRow(),
        ),
      ],
    );
  }
}

/// Active budget selector (D-036): every budget, active first; `+ New
/// Budget` opens the wizard.
class _BudgetSelector extends ConsumerWidget {
  const _BudgetSelector({required this.data, required this.budget});

  final FinanceData data;
  final Budget? budget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final ordered = [
      for (final b in data.budgets)
        if (b.isActive) b,
      for (final b in data.budgets)
        if (!b.isActive) b,
    ];
    return PopupMenuButton<String>(
      key: const Key('finance-budget-selector'),
      tooltip: 'Switch budget',
      onSelected: (id) {
        if (id == '+new') {
          openBudgetWizard(context, ref);
          return;
        }
        ref.read(selectedBudgetProvider.notifier).select(id);
        ref
            .read(financeSectionStateProvider.notifier)
            .show(FinanceSection.dashboard);
      },
      itemBuilder: (_) => [
        for (final b in ordered)
          PopupMenuItem(
            value: b.id,
            child: Row(
              children: [
                Icon(
                  b.id == budget?.id ? Icons.check : null,
                  size: 14,
                  color: kColorPrimary,
                ),
                const SizedBox(width: kSpaceSm),
                Expanded(child: Text(b.name, overflow: TextOverflow.ellipsis)),
                Text(
                  b.isActive ? 'Active' : 'Closed',
                  style: nxCaption().copyWith(color: c.textLow),
                ),
              ],
            ),
          ),
        if (ordered.isNotEmpty) const PopupMenuDivider(),
        const PopupMenuItem(value: '+new', child: Text('+ New Budget')),
      ],
      child: Container(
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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('BUDGET', style: nxMonoCap().copyWith(color: c.textLow)),
                  Text(
                    budget?.name ?? 'No budget',
                    overflow: TextOverflow.ellipsis,
                    style: nxSecondary().copyWith(color: c.textHigh),
                  ),
                ],
              ),
            ),
            if (budget != null && !budget!.isActive)
              const NxBadge(label: 'Closed'),
            Icon(Icons.unfold_more, size: 16, color: c.textLow),
          ],
        ),
      ),
    );
  }
}
