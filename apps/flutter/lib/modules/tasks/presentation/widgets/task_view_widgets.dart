// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// The four views of §3.2. All of them render [TaskCard]; only the layout
/// changes.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_actions.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/task_views.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/task_card.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/tasks_actions.dart';

// ── Grouped lists (Today, Upcoming) ─────────────────────────────────────

class TaskGroupsList extends StatelessWidget {
  const TaskGroupsList({super.key, required this.groups, required this.empty});

  final List<TaskGroup> groups;
  final Widget empty;

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) return empty;
    final c = NxColors.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: kSpace3xl),
      children: [
        for (final g in groups) ...[
          Padding(
            padding: const EdgeInsets.only(top: kSpaceLg, bottom: kSpaceSm),
            child: Row(
              children: [
                Text(
                  g.title.toUpperCase(),
                  style: nxMonoCap().copyWith(
                    color: g.isAlert ? kColorError : c.textLow,
                  ),
                ),
                const SizedBox(width: kSpaceSm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: c.bg2,
                    borderRadius: kRadiusFull,
                  ),
                  child: Text(
                    '${g.tasks.length}',
                    style: nxMonoSm().copyWith(color: c.textMedium),
                  ),
                ),
              ],
            ),
          ),
          for (final t in g.tasks)
            Padding(
              padding: const EdgeInsets.only(bottom: kSpaceXs),
              child: TaskCard(key: ValueKey(t.id), task: t),
            ),
        ],
      ],
    );
  }
}

class TodayView extends ConsumerWidget {
  const TodayView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(filteredTasksProvider);
    final now = ref.watch(taskClockProvider)();
    final sort = ref.watch(tasksSortProvider);
    return TaskGroupsList(
      groups: todayGroups(tasks, now, sort),
      empty: NxEmptyState(
        icon: Icons.check_circle_outline,
        title: 'Queue empty.',
        description: 'Nothing due today.',
        actionLabel: 'Add a task for tomorrow',
        onAction: () => newTask(context, ref, initialText: 'tomorrow '),
      ),
    );
  }
}

class UpcomingView extends ConsumerWidget {
  const UpcomingView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(filteredTasksProvider);
    final now = ref.watch(taskClockProvider)();
    final sort = ref.watch(tasksSortProvider);
    return TaskGroupsList(
      groups: upcomingGroups(tasks, now, sort),
      empty: NxEmptyState(
        icon: Icons.event_outlined,
        title: 'Nothing coming up.',
        description: 'Tasks with a date in the next two weeks show here.',
        actionLabel: '+ New Task',
        onAction: () => newTask(context, ref),
      ),
    );
  }
}

// ── Completed ───────────────────────────────────────────────────────────

class CompletedView extends ConsumerWidget {
  const CompletedView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final tasks = completedTasks(
      ref.watch(filteredTasksProvider),
      ref.watch(tasksSortProvider),
    );
    if (tasks.isEmpty) {
      return const NxEmptyState(
        icon: Icons.done_all,
        title: 'Nothing completed yet.',
        description: 'Completed tasks show here, newest first.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: NxButton(
            key: const Key('tasks-clear-completed'),
            label: 'Clear all completed',
            variant: NxButtonVariant.ghost,
            size: NxButtonSize.sm,
            onPressed: () async {
              final n = tasks.length;
              final ok = await confirmAction(
                context,
                title: 'Clear all completed?',
                message:
                    '$n completed ${n == 1 ? 'task' : 'tasks'} will be '
                    'archived and leave this list.',
                confirmLabel: 'Clear',
              );
              if (ok) {
                await ref.read(tasksStateProvider.notifier).archiveCompleted();
              }
            },
          ),
        ),
        const SizedBox(height: kSpaceSm),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: kSpace3xl),
            children: [
              for (final t in tasks)
                Padding(
                  padding: const EdgeInsets.only(bottom: kSpaceXs),
                  child: TaskCard(
                    key: ValueKey(t.id),
                    task: t,
                    showCompletedAt: true,
                    trailing: NxButton(
                      label: 'Undo',
                      variant: NxButtonVariant.ghost,
                      size: NxButtonSize.sm,
                      onPressed: () =>
                          ref.read(tasksStateProvider.notifier).reopen(t.id),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Text(
          '${tasks.length} completed',
          style: nxMonoSm().copyWith(color: c.textLow),
        ),
      ],
    );
  }
}

// ── Board ───────────────────────────────────────────────────────────────

const _kColumnWidth = 272.0;

class BoardView extends ConsumerWidget {
  const BoardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final columns = boardColumns(
      ref.watch(filteredTasksProvider),
      ref.watch(tasksSortProvider),
    );
    return ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: kSpaceLg),
      children: [
        for (final col in BoardColumn.values)
          Padding(
            padding: const EdgeInsets.only(right: kSpaceMd),
            child: SizedBox(
              width: _kColumnWidth,
              child: _BoardColumn(column: col, tasks: columns[col]!),
            ),
          ),
      ],
    );
  }
}

class _BoardColumn extends ConsumerStatefulWidget {
  const _BoardColumn({required this.column, required this.tasks});

  final BoardColumn column;
  final List<Task> tasks;

  @override
  ConsumerState<_BoardColumn> createState() => _BoardColumnState();
}

class _BoardColumnState extends ConsumerState<_BoardColumn> {
  final _keys = <String, GlobalKey>{};

  GlobalKey _keyOf(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  /// Insert position for a drop at [globalY]: before the first card whose
  /// center is below it.
  int _indexAt(double globalY, String draggedId) {
    var i = 0;
    for (final t in widget.tasks) {
      if (t.id == draggedId) continue;
      final box = _keyOf(t.id).currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final center = box.localToGlobal(box.size.center(Offset.zero)).dy;
      if (globalY < center) return i;
      i++;
    }
    return i;
  }

  /// [top] is the global top of the dragged card.
  Future<void> _drop(Task task, double top) async {
    final messenger = ScaffoldMessenger.of(context);
    // Compare with the middle of the lifted card (about one row high).
    final index = _indexAt(top + 24, task.id);
    final c = await ref
        .read(tasksStateProvider.notifier)
        .moveTo(task.id, widget.column, index);
    if (c != null) showCompletionToast(messenger, ref, c);
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final isTouch = MediaQuery.sizeOf(context).width < kBreakpointCompact;
    return DragTarget<Task>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (d) => _drop(d.data, d.offset.dy),
      builder: (context, candidate, _) {
        final hovering = candidate.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            color: c.bg0,
            borderRadius: kRadiusMd,
            // Drop zone: violet border (§3.2).
            border: Border.all(
              color: hovering ? kColorPrimary : c.border,
              width: hovering ? 1.5 : 1,
            ),
          ),
          padding: const EdgeInsets.all(kSpaceSm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  kSpaceXs,
                  kSpaceXs,
                  kSpaceXs,
                  kSpaceSm,
                ),
                child: Row(
                  children: [
                    Text(
                      widget.column.label.toUpperCase(),
                      style: nxMonoCap().copyWith(color: c.textMedium),
                    ),
                    const SizedBox(width: kSpaceSm),
                    Text(
                      '${widget.tasks.length}',
                      style: nxMonoCap().copyWith(color: c.textLow),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final t in widget.tasks)
                      Padding(
                        key: _keyOf(t.id),
                        padding: const EdgeInsets.only(bottom: kSpaceXs),
                        child: _DraggableCard(task: t, longPress: isTouch),
                      ),
                  ],
                ),
              ),
              if (widget.column != BoardColumn.done)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: c.textMedium,
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: () => newTask(context, ref, column: widget.column),
                  icon: const Icon(Icons.add, size: 16),
                  label: Text('Add card', style: nxSecondary()),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Lifted card while dragging: shadow `0 8px 24px rgba(0,0,0,0.4)`, scale
/// 1.02 (§3.2). Long-press on touch screens so lists still scroll.
class _DraggableCard extends StatelessWidget {
  const _DraggableCard({required this.task, required this.longPress});

  final Task task;
  final bool longPress;

  @override
  Widget build(BuildContext context) {
    final card = TaskCard(task: task);
    final feedback = Material(
      color: Colors.transparent,
      child: SizedBox(
        width: _kColumnWidth - 2 * kSpaceSm,
        child: Transform.scale(
          scale: 1.02,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: kRadiusDefault,
              boxShadow: [
                BoxShadow(
                  color: Color(0x66000000),
                  offset: Offset(0, 8),
                  blurRadius: 24,
                ),
              ],
            ),
            child: card,
          ),
        ),
      ),
    );
    final placeholder = Opacity(opacity: 0.35, child: card);
    return longPress
        ? LongPressDraggable<Task>(
            data: task,
            feedback: feedback,
            childWhenDragging: placeholder,
            child: card,
          )
        : Draggable<Task>(
            data: task,
            feedback: feedback,
            childWhenDragging: placeholder,
            child: card,
          );
  }
}
