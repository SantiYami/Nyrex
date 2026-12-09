// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Finance actions shared by the module views, the shell (`⌘E`), the
/// palette, the note editor (`/expense`) and Home.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/finance/domain/finance_calc.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/finance/presentation/widgets/budget_wizard.dart';
import 'package:nyrex/modules/finance/presentation/widgets/quick_entry.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';
import 'package:nyrex/modules/tasks/domain/task_dates.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/tasks_actions.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/repositories/vault_repository.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';

/// Teal `Saved` chip (§3.4 feedback).
void showFinanceSaved(ScaffoldMessengerState messenger, {String? text}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        width: 220,
        backgroundColor: kColorConfirmation.withValues(alpha: 0.18),
        shape: const StadiumBorder(side: BorderSide(color: kColorConfirmation)),
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check, size: 16, color: kColorConfirmation),
            const SizedBox(width: kSpaceSm),
            Flexible(
              child: Text(
                text ?? 'Saved',
                style: nxSecondary().copyWith(color: kColorConfirmation),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
}

/// Opens the quick entry and shows `Saved`; links the new transaction to a
/// note when it came from one (`/expense` in the editor).
Future<FinanceTransaction?> openQuickEntry(
  BuildContext context,
  WidgetRef ref, {
  QuickEntryRequest request = const QuickEntryRequest(),
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final links = ref.read(taskLinksProvider.notifier);
  final tx = await showQuickEntry(context, request: request);
  if (tx == null) return null;
  final noteId = request.noteId;
  if (noteId != null && request.editing == null) {
    await links.addRows([
      EntityLink(
        sourceType: LinkType.financeTransaction,
        sourceId: tx.id,
        targetType: LinkType.note,
        targetId: noteId,
      ),
    ]);
  }
  showFinanceSaved(messenger);
  return tx;
}

/// `⌘E`, `Log Transaction`, `/expense [amount]` (free mode).
Future<FinanceTransaction?> logExpense(
  BuildContext context,
  WidgetRef ref, {
  int? amount,
  String? noteId,
}) => openQuickEntry(
  context,
  ref,
  request: QuickEntryRequest(amount: amount, noteId: noteId),
);

/// `Record` on an item card (from-item mode, one action).
Future<FinanceTransaction?> recordFromItem(
  BuildContext context,
  WidgetRef ref,
  String itemId,
) => openQuickEntry(context, ref, request: QuickEntryRequest(itemId: itemId));

/// `New Budget` / `Create Budget` / `Start Budget Wizard`.
Future<void> openBudgetWizard(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final b = await showBudgetWizard(context);
  if (b == null) return;
  ref.read(financeSectionStateProvider.notifier).show(FinanceSection.dashboard);
  showFinanceSaved(messenger, text: 'Budget created');
}

/// Opens Finance on [section] (and a debt when given).
void openFinance(
  BuildContext context,
  WidgetRef ref, {
  FinanceSection section = FinanceSection.dashboard,
  String? debtId,
}) {
  ref.read(financeSectionStateProvider.notifier).show(section);
  if (debtId != null) ref.read(selectedDebtProvider.notifier).open(debtId);
  GoRouter.of(context).go('/finance');
}

/// Soft delete + `Undo` toast.
Future<void> deleteFinanceWithUndo(
  BuildContext context,
  WidgetRef ref,
  Iterable<String> ids,
  String label,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final finance = ref.read(financeStateProvider.notifier);
  final batch = await finance.delete(ids);
  showTasksMessage(
    messenger,
    '$label deleted.',
    actions: [('Undo', () => finance.restore(batch))],
  );
}

/// Item `Create task` (§5): `Pay {item}` due on the item's next due day,
/// repeating with the item's frequency, linked to the item.
Future<void> createTaskForItem(
  BuildContext context,
  WidgetRef ref,
  BudgetItem item,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final tasks = ref.read(tasksStateProvider.notifier);
  final now = ref.read(financeClockProvider)();
  final dueDay = item.dueDay;
  final due = dueDay == null
      ? null
      : item.frequency == ItemFrequency.weekly
      ? dateOnly(now)
      : nextDayOfMonth(dueDay, now);
  final rule = switch (item.frequency) {
    ItemFrequency.monthly when due != null => RecurrenceRule.monthly.copyWith(
      anchorDay: () => dueDay,
    ),
    ItemFrequency.weekly when due != null => RecurrenceRule.weekly.copyWith(
      byWeekday: {due.weekday},
    ),
    _ => null,
  };
  final draft = tasks.draft(title: 'Pay ${item.name}', dueDate: due);
  final task = await tasks.create(
    draft.copyWith(recurrence: () => rule),
    links: [(type: LinkType.financeItem, id: item.id)],
  );
  if (!context.mounted) return;
  showTasksMessage(
    messenger,
    due == null
        ? 'Task created · ${task.title}'
        : 'Task created · ${task.title} · ${formatShortDate(due, now)}',
    actions: [('Open', () => openTask(context, ref, task.id))],
  );
}

/// Item / transaction `Add note` (§5): creates a note linked to the entity
/// and opens it.
Future<void> addNoteFor(
  BuildContext context,
  WidgetRef ref,
  LinkType type,
  String id,
  String title,
) async {
  final router = GoRouter.of(context);
  final note = await ref.read(notesStateProvider.notifier).create(title: title);
  await ref.read(taskLinksProvider.notifier).addRows([
    EntityLink(
      sourceType: type,
      sourceId: id,
      targetType: LinkType.note,
      targetId: note.id,
    ),
  ]);
  ref.read(selectedNoteProvider.notifier).select(note.id);
  router.go('/notes');
}

/// Debt `Link credentials` (§5, `vault.md` Finance → Vault): the Vault
/// picker; the link holds ids only.
Future<void> linkCredentials(
  BuildContext context,
  WidgetRef ref,
  Debt debt,
) async {
  final entries = [
    for (final r
        in ref.read(vaultEntriesProvider).value ?? const <VaultEntryResult>[])
      if (r.entry != null) r.entry!,
  ];
  final linked = {
    for (final t in ref.read(
      linksOfEntityProvider(LinkType.financeDebt, debt.id),
    ))
      if (t.type == LinkType.vaultEntry) t.id,
  };
  final picked = await showDialog<VaultEntry>(
    context: context,
    builder: (_) => _VaultPicker(
      entries: [
        for (final e in entries)
          if (!linked.contains(e.id)) e,
      ],
    ),
  );
  if (picked == null) return;
  await ref.read(taskLinksProvider.notifier).addRows([
    EntityLink(
      sourceType: LinkType.financeDebt,
      sourceId: debt.id,
      targetType: LinkType.vaultEntry,
      targetId: picked.id,
    ),
  ]);
}

class _VaultPicker extends StatefulWidget {
  const _VaultPicker({required this.entries});

  final List<VaultEntry> entries;

  @override
  State<_VaultPicker> createState() => _VaultPickerState();
}

class _VaultPickerState extends State<_VaultPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final q = _q.trim().toLowerCase();
    final shown = [
      for (final e in widget.entries)
        if (q.isEmpty ||
            e.title.toLowerCase().contains(q) ||
            (e.domain ?? '').toLowerCase().contains(q))
          e,
    ];
    return AlertDialog(
      backgroundColor: c.bg1,
      title: const Text('Link credentials'),
      content: SizedBox(
        width: 380,
        height: 320,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search the Vault',
                prefixIcon: Icon(Icons.search, size: 16),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: kSpaceSm),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Text(
                        'No entries.',
                        style: nxSecondary().copyWith(color: c.textMedium),
                      ),
                    )
                  : ListView(
                      children: [
                        for (final e in shown)
                          ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.key_outlined,
                              size: 16,
                              color: c.textMedium,
                            ),
                            title: Text(e.title),
                            subtitle: e.domain == null ? null : Text(e.domain!),
                            onTap: () => Navigator.of(context).pop(e),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
