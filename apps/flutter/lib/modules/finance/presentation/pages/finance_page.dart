// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// FinancePage (`modules/finance.md` §3): dashboard, items, debts, savings
/// and transaction logs of the decrypted Finance snapshot.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/finance/presentation/widgets/debt_views.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_actions.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_ui.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_views.dart';

class FinancePage extends ConsumerWidget {
  const FinancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finance = ref.watch(financeStateProvider);
    final section = ref.watch(financeSectionStateProvider);
    final mobile = MediaQuery.sizeOf(context).width < kBreakpointCompact;
    final label = section == FinanceSection.transactions
        ? 'Transaction Logs'
        : section.label;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NxSectionHeader(
          breadcrumb: 'FINANCE  /  $label',
          actions: [
            NxButton(
              key: const Key('finance-new-budget'),
              label: 'New Budget',
              variant: NxButtonVariant.ghost,
              size: NxButtonSize.sm,
              icon: Icons.add,
              onPressed: () => openBudgetWizard(context, ref),
            ),
          ],
        ),
        if (mobile) ...[
          const SizedBox(height: kSpaceSm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final s in FinanceSection.values) ...[
                  FinanceChip(
                    label: s.label,
                    selected: s == section,
                    onTap: () =>
                        ref.read(financeSectionStateProvider.notifier).show(s),
                  ),
                  const SizedBox(width: kSpaceSm),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: kSpaceLg),
        Expanded(
          child: finance.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: Text(
                'Could not decrypt your finance data.',
                style: nxBody().copyWith(color: kColorError),
              ),
            ),
            data: (_) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: KeyedSubtree(
                key: ValueKey(section),
                child: switch (section) {
                  FinanceSection.dashboard => const FinanceDashboard(),
                  FinanceSection.items => const FinanceItemsView(),
                  FinanceSection.debts => const FinanceDebtsView(),
                  FinanceSection.savings => const FinanceSavingsView(),
                  FinanceSection.transactions =>
                    const FinanceTransactionsView(),
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}
