// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// `RECENT CONTEXT` (D-049): the most recently changed or used items across
/// Notes, Vault and Tasks, shared by the command palette and the Home
/// sidebar. Built in memory from decrypted module state.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_actions.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/tasks_actions.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';

const int kRecentCount = 3;

typedef RecentItem = ({AppModule module, String id, String title, DateTime at});

/// Newest first, at most [count].
List<RecentItem> recentItems({
  Iterable<Note> notes = const [],
  Iterable<VaultEntry> entries = const [],
  Iterable<Task> tasks = const [],
  int count = kRecentCount,
}) {
  final items = <RecentItem>[
    for (final n in notes)
      (
        module: AppModule.notes,
        id: n.id,
        title: n.displayTitle,
        at: n.updatedAt,
      ),
    for (final e in entries)
      (
        module: AppModule.vault,
        id: e.id,
        title: e.title,
        at: e.lastUsedAt ?? e.updatedAt,
      ),
    for (final t in tasks)
      (module: AppModule.tasks, id: t.id, title: t.title, at: t.updatedAt),
  ]..sort((a, b) => b.at.compareTo(a.at));
  return items.take(count).toList();
}

/// Recent items of the enabled modules.
final recentContextProvider = Provider<List<RecentItem>>((ref) {
  final enabled = ref.watch(enabledModulesProvider);
  return recentItems(
    notes: enabled.contains(AppModule.notes)
        ? ref.watch(notesStateProvider).value ?? const <Note>[]
        : const <Note>[],
    entries: enabled.contains(AppModule.vault)
        ? [
            for (final r in ref.watch(vaultEntriesProvider).value ?? const [])
              if (r.entry != null) r.entry!,
          ]
        : const <VaultEntry>[],
    tasks: enabled.contains(AppModule.tasks)
        ? ref.watch(tasksStateProvider).value ?? const <Task>[]
        : const <Task>[],
  );
});

/// Opens [item] in its module.
void openRecent(BuildContext context, WidgetRef ref, RecentItem item) {
  switch (item.module) {
    case AppModule.notes:
      openNote(context, ref, item.id);
    case AppModule.tasks:
      openTask(context, ref, item.id);
    case AppModule.vault:
      ref.read(vaultFilterProvider.notifier).clear();
      ref.read(selectedVaultEntryProvider.notifier).select(item.id);
      context.go(AppModule.vault.route);
    case AppModule.finance:
      context.go(AppModule.finance.route);
  }
}

/// `just now` · `5m ago` · `3h ago` · `2d ago`.
String relativeTime(DateTime t, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes}m ago';
  if (d.inDays < 1) return '${d.inHours}h ago';
  return '${d.inDays}d ago';
}
