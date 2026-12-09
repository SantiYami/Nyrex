// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Home cards with real data: `PENDING OPERATIONS` and `CASH FLOW` (D-039),
/// `CREDENTIALS STORE` and `SYSTEM HEALTH` (Phase G)
/// (`screens/dashboard_home.md` §1–4).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/core/sync/sync_controller.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/finance/domain/finance_calc.dart';
import 'package:nyrex/modules/finance/domain/finance_data.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_actions.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_views.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart'
    show dateOnly;
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/task_views.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/task_card.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/tasks_actions.dart';
import 'package:nyrex/modules/home/presentation/providers/storage_usage_provider.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

/// One row of Pending Operations: a task or an unpaid item occurrence.
typedef _Op = ({DateTime due, int rank, Widget row});

class PendingOperationsCard extends ConsumerWidget {
  const PendingOperationsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final enabled = ref.watch(enabledModulesProvider);
    final now = ref.watch(taskClockProvider)();
    final today = dateOnly(now);
    final ops = <_Op>[];

    if (enabled.contains(AppModule.tasks)) {
      final tasks = ref.watch(tasksStateProvider).value ?? const <Task>[];
      for (final t in tasks) {
        final due = t.dueDate;
        if (!t.isOpen || due == null || dateOnly(due).isAfter(today)) continue;
        ops.add((
          due: dateOnly(due),
          rank: t.isOverdueAt(now) ? 0 : 1,
          row: _TaskOp(task: t),
        ));
      }
    }
    if (enabled.contains(AppModule.finance)) {
      final data = ref.watch(financeStateProvider).value ?? const FinanceData();
      final budget = ref.watch(currentBudgetOfProvider);
      if (budget != null && budget.isActive) {
        for (final p in pendingItems(data, budget, now)) {
          final days = p.due.difference(today).inDays;
          ops.add((
            due: p.due,
            rank: days < 0 ? 0 : (days == 0 ? 1 : 2),
            row: _ItemOp(itemId: p.item.id, name: p.item.name, days: days),
          ));
        }
      }
    }
    // Overdue → due today → due soon.
    ops.sort((a, b) {
      final r = a.rank.compareTo(b.rank);
      return r != 0 ? r : a.due.compareTo(b.due);
    });

    return NxDashCard(
      title: 'PENDING OPERATIONS',
      trailing: enabled.contains(AppModule.tasks)
          ? TextButton(
              onPressed: () {
                ref.read(tasksViewStateProvider.notifier).set(TasksView.today);
                GoRouter.of(context).go('/tasks');
              },
              child: Text(
                'VIEW ALL →',
                style: nxMonoCap().copyWith(color: c.textMedium),
              ),
            )
          : null,
      child: ops.isEmpty
          ? Text(
              'Queue empty.',
              style: nxSecondary().copyWith(color: c.textMedium),
            )
          : Column(children: [for (final o in ops) o.row]),
    );
  }
}

class _TaskOp extends ConsumerWidget {
  const _TaskOp({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final dot = switch (task.priority) {
      TaskPriority.high => kColorError,
      TaskPriority.medium => kColorWarning,
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: kSpaceMd),
      child: Row(
        children: [
          TaskCheckbox(
            done: task.isDone,
            onChanged: () => toggleTaskDone(context, ref, task),
          ),
          const SizedBox(width: kSpaceMd),
          Expanded(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                mouseCursor: kNxClickable,
                onTap: () => openTask(context, ref, task.id),
                child: Text(
                  task.title,
                  overflow: TextOverflow.ellipsis,
                  style: nxSecondary().copyWith(color: c.textHigh),
                ),
              ),
            ),
          ),
          if (dot != null)
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
        ],
      ),
    );
  }
}

class _ItemOp extends ConsumerWidget {
  const _ItemOp({required this.itemId, required this.name, required this.days});

  final String itemId;
  final String name;
  final int days;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final (label, variant) = days < 0
        ? (days == -1 ? 'Overdue 1d' : 'Overdue ${-days}d', NxBadgeVariant.over)
        : days == 0
        ? ('Due today', NxBadgeVariant.warning)
        : ('Due in ${days}d', NxBadgeVariant.normal);
    return Padding(
      padding: const EdgeInsets.only(bottom: kSpaceMd),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          mouseCursor: kNxClickable,
          key: Key('pending-$name'),
          onTap: () => recordFromItem(context, ref, itemId),
          child: Row(
            children: [
              Icon(Icons.schedule, size: 18, color: c.textLow),
              const SizedBox(width: kSpaceMd),
              Expanded(
                child: Text(
                  'Pay $name',
                  overflow: TextOverflow.ellipsis,
                  style: nxSecondary().copyWith(color: c.textHigh),
                ),
              ),
              NxBadge(label: label, variant: variant),
            ],
          ),
        ),
      ),
    );
  }
}

/// `CASH FLOW`: hero of the shown budget, or `Create Budget`.
class CashFlowCard extends ConsumerWidget {
  const CashFlowCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final data = ref.watch(financeStateProvider).value ?? const FinanceData();
    final budget = ref.watch(currentBudgetOfProvider);
    if (budget == null) {
      return NxDashCard(
        title: 'CASH FLOW',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'No budget configured.',
              style: nxSecondary().copyWith(color: c.textMedium),
            ),
            const SizedBox(height: kSpaceLg),
            NxButton(
              label: 'Create Budget',
              onPressed: () => openBudgetWizard(context, ref),
            ),
          ],
        ),
      );
    }
    return BudgetHero(budget: budget, data: data, compact: true);
  }
}

// ---------------------------------------------------------------------------
// CREDENTIALS STORE and SYSTEM HEALTH (`screens/dashboard_home.md` §3–4)
// ---------------------------------------------------------------------------

/// Vault entry count + lock state (D-009: one vault). Shown only while the
/// Vault module is enabled (D-015).
class CredentialsStoreCard extends ConsumerWidget {
  const CredentialsStoreCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final entries = ref.watch(vaultEntriesProvider);
    final count = entries.value?.length;
    return NxDashCard(
      title: 'CREDENTIALS STORE',
      trailing: NxIconButton(
        icon: Icons.lock_outline,
        tooltip: 'Lock Workspace (Ctrl/⌘ + L)',
        onPressed: () => ref.read(workspaceLockStateProvider.notifier).lock(),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          mouseCursor: kNxClickable,
          borderRadius: kRadiusDefault,
          onTap: () => context.go(AppModule.vault.route),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                count == null ? '—' : '$count',
                style: nxMonoLg().copyWith(color: c.textHigh, fontSize: 32),
              ),
              const SizedBox(height: kSpaceXs),
              Text(
                'CREDENTIALS_STORE · UNLOCKED',
                style: nxMonoCap().copyWith(color: kColorSuccess),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sync state, last sync and local storage (`architecture/sync.md` §7).
class SystemHealthCard extends ConsumerWidget {
  const SystemHealthCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncControllerProvider);
    final last = sync.account?.lastSyncAt;
    final storage = ref.watch(storageUsageProvider).value;
    return NxDashCard(
      title: 'SYSTEM HEALTH',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: kSpaceMd),
            child: NxSyncRow(),
          ),
          if (sync.signedIn)
            NxMetaRow(
              label: 'Last sync',
              value: last == null ? 'Never' : _ago(last),
              bottomSpacing: kSpaceMd,
            ),
          NxMetaRow(
            label: 'Storage',
            value: storage == null ? '—' : formatBytes(storage),
            bottomSpacing: kSpaceXl,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: NxButton(
              label: 'Lock Workspace',
              variant: NxButtonVariant.ghost,
              onPressed: () =>
                  ref.read(workspaceLockStateProvider.notifier).lock(),
            ),
          ),
        ],
      ),
    );
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }
}
