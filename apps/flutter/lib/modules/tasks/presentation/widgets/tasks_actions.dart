// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Tasks actions shared by the views, the panel, the shell, the palette and
/// the note editor.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/task_dates.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/quick_capture_dialog.dart';
import 'package:url_launcher/url_launcher.dart';

/// Undo toasts last 5 s (§4).
const kTaskUndoDuration = Duration(seconds: 5);

/// Opens [taskId] in the detail panel of the Tasks module.
void openTask(BuildContext context, WidgetRef ref, String taskId) {
  ref.read(taskDraftStateProvider.notifier).close();
  ref.read(selectedTaskProvider.notifier).open(taskId);
  GoRouter.of(context).go('/tasks');
}

/// `+ New Task`, `⌘N` in Tasks, `/task` in the palette (§3.3).
Future<Task?> newTask(
  BuildContext context,
  WidgetRef ref, {
  String initialText = '',
  BoardColumn? column,
  List<LinkTarget> links = const [],
}) => showQuickCapture(
  context,
  initialText: initialText,
  column: column,
  links: links,
);

void showTasksMessage(
  ScaffoldMessengerState messenger,
  String text, {
  List<(String, VoidCallback)> actions = const [],
  Duration duration = kTaskUndoDuration,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: duration,
        content: Row(
          children: [
            Expanded(child: Text(text)),
            for (final (label, onTap) in actions)
              TextButton(
                onPressed: () {
                  messenger.hideCurrentSnackBar();
                  onTap();
                },
                child: Text(label),
              ),
          ],
        ),
      ),
    );
}

/// Shows the toast of a completion (§4): `Undo` for a plain task; for a
/// recurring one `Done. Next: May 15` + `Snooze 1h · 1d · Skip` + `Undo`.
void showCompletionToast(
  ScaffoldMessengerState messenger,
  WidgetRef ref,
  TaskCompletion c,
) {
  final tasks = ref.read(tasksStateProvider.notifier);
  final next = c.next;
  if (next == null) {
    showTasksMessage(
      messenger,
      'Task completed.',
      actions: [('Undo', () => tasks.undoComplete(c))],
    );
    return;
  }
  final now = ref.read(taskClockProvider)();
  showTasksMessage(
    messenger,
    'Done. Next: ${formatShortDate(next.dueDate!, now)}',
    actions: [
      // Snooze 1h only makes sense with a due time.
      if (next.dueMinutes != null) ...[
        ('Snooze 1h', () => tasks.snooze(next.id, const Duration(hours: 1))),
        ('1d', () => tasks.snooze(next.id, const Duration(days: 1))),
      ] else
        ('Snooze 1d', () => tasks.snooze(next.id, const Duration(days: 1))),
      ('Skip', () => tasks.skip(next.id)),
      ('Undo', () => tasks.undoComplete(c)),
    ],
  );
}

/// Checkbox: completes (or reopens a done task) with the toast.
Future<void> toggleTaskDone(
  BuildContext context,
  WidgetRef ref,
  Task task,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final tasks = ref.read(tasksStateProvider.notifier);
  if (task.isDone) {
    await tasks.reopen(task.id);
    return;
  }
  final c = await tasks.complete(task.id);
  showCompletionToast(messenger, ref, c);
}

/// Soft delete + `Undo` toast (§4).
Future<void> deleteTaskWithUndo(
  BuildContext context,
  WidgetRef ref,
  Task task,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final tasks = ref.read(tasksStateProvider.notifier);
  final batch = await tasks.delete(task.id);
  showTasksMessage(
    messenger,
    '"${task.title}" deleted.',
    actions: [('Undo', () => tasks.restore(batch))],
  );
}

/// Opens an http(s) URL of a task in the browser.
Future<bool> openTaskUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
    return false;
  }
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// `https://` is added when the scheme is missing; `null` when invalid.
String? normalizeUrl(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  if (!s.contains('://')) s = 'https://$s';
  final uri = Uri.tryParse(s);
  if (uri == null ||
      !(uri.scheme == 'http' || uri.scheme == 'https') ||
      uri.host.isEmpty) {
    return null;
  }
  return s;
}
