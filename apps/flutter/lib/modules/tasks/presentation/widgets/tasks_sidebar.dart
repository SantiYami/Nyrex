// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// TasksSidebar (§3.1): search (palette), `+ New Task`, views with counts,
/// tags (filter), sync indicator.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_actions.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/entities/task_tag.dart';
import 'package:nyrex/modules/tasks/domain/task_views.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';

class TasksSidebar extends ConsumerWidget {
  const TasksSidebar({super.key, this.onSearchTap, this.onNewTaskTap});

  final VoidCallback? onSearchTap;
  final VoidCallback? onNewTaskTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final l10n = AppLocalizations.of(context);
    final tasks = ref.watch(tasksStateProvider).value ?? const <Task>[];
    final tags = ref.watch(taskTagsProvider).value ?? const <TaskTag>[];
    final view = ref.watch(tasksViewStateProvider);
    final filter = ref.watch(tasksFilterProvider);
    final counts = countTasks(tasks, ref.watch(taskClockProvider)());

    Widget count(int n) =>
        Text('$n', style: nxMonoCap().copyWith(color: c.textLow));

    NxNavItem item(TasksView v, int n) => NxNavItem(
      label: v.label,
      isActive: view == v,
      onTap: () => ref.read(tasksViewStateProvider.notifier).set(v),
      trailing: count(n),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'TASKS',
                    style: nxSecondary().copyWith(
                      color: c.textHigh,
                      fontWeight: kWeightSemiBold,
                    ),
                  ),
                  const SizedBox(width: kSpaceSm),
                  Text(
                    counts.board.toString().padLeft(2, '0'),
                    style: nxMonoCap().copyWith(color: c.textLow),
                  ),
                ],
              ),
              const SizedBox(height: kSpaceLg),
              NxSearchBar(onTap: onSearchTap),
              const SizedBox(height: kSpaceMd),
              NxButton(
                key: const Key('tasks-new'),
                label: '+ New Task',
                variant: NxButtonVariant.secondary,
                onPressed: onNewTaskTap,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: kSpaceSm),
            children: [
              NxNavGroup(
                title: l10n.navViews,
                items: [
                  item(TasksView.today, counts.today),
                  item(TasksView.upcoming, counts.upcoming),
                  item(TasksView.board, counts.board),
                  item(TasksView.completed, counts.completed),
                ],
              ),
              const SizedBox(height: kSpaceMd),
              NxNavGroup(
                title: l10n.navTags,
                items: [
                  for (final tag in tags)
                    NxNavItem(
                      label: tag.name,
                      leading: NxTagDot(colorIndex: tag.colorIndex),
                      isActive: filter.tagIds.contains(tag.id),
                      onTap: () => ref
                          .read(tasksFilterProvider.notifier)
                          .toggleTag(tag.id),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          count(
                            tasks
                                .where(
                                  (t) => t.isOpen && t.tagIds.contains(tag.id),
                                )
                                .length,
                          ),
                          _TagMenu(tag: tag),
                        ],
                      ),
                    ),
                ],
              ),
              if (tags.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kSpaceSm,
                    vertical: kSpaceXs,
                  ),
                  child: Text(
                    'Type #tag in quick capture.',
                    style: nxSecondary().copyWith(color: c.textLow),
                  ),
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

enum _TagAction { rename, recolor, delete }

class _TagMenu extends ConsumerWidget {
  const _TagMenu({required this.tag});

  final TaskTag tag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    return PopupMenuButton<_TagAction>(
      tooltip: 'Tag options',
      iconSize: 14,
      icon: Icon(Icons.more_vert, size: 14, color: c.textLow),
      onSelected: (action) async {
        final tags = ref.read(taskTagsProvider.notifier);
        switch (action) {
          case _TagAction.rename:
            final name = await promptForName(
              context,
              title: 'Rename tag',
              initial: tag.name,
            );
            if (name != null) await tags.rename(tag, name);
          case _TagAction.recolor:
            await tags.recolor(tag, (tag.colorIndex + 1) % kTagPalette.length);
          case _TagAction.delete:
            final n = (ref.read(tasksStateProvider).value ?? const <Task>[])
                .where((t) => t.tagIds.contains(tag.id))
                .length;
            final ok = await confirmAction(
              context,
              title: 'Delete tag "${tag.name}"?',
              message: n == 0
                  ? 'No task uses this tag.'
                  : 'It will be removed from $n ${n == 1 ? 'task' : 'tasks'}.',
              confirmLabel: 'Delete',
            );
            if (ok) await tags.delete(tag.id);
        }
      },
      itemBuilder: (_) => const [
        NxMenuItem(value: _TagAction.rename, child: Text('Rename')),
        NxMenuItem(value: _TagAction.recolor, child: Text('Next color')),
        NxMenuItem(
          value: _TagAction.delete,
          destructive: true,
          child: Text('Delete'),
        ),
      ],
    );
  }
}
