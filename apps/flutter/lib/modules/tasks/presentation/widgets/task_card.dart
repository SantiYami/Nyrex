// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// TaskCard — the one card of every Tasks view (§3.2): checkbox, title, due
/// badge, priority dot, tag chips, link icons. Only the layout around it
/// changes.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/entities/task_tag.dart';
import 'package:nyrex/modules/tasks/domain/task_dates.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/task_links.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/tasks_actions.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

Color priorityColor(TaskPriority p, NxColors c) => switch (p) {
  TaskPriority.high => kColorError,
  TaskPriority.medium => kColorWarning,
  TaskPriority.low => kColorInfo,
  TaskPriority.none => c.textLow,
};

class TaskCard extends ConsumerWidget {
  const TaskCard({
    super.key,
    required this.task,
    this.trailing,
    this.showCompletedAt = false,
  });

  final Task task;

  /// E.g. the `Undo` button of the Completed view.
  final Widget? trailing;

  /// Completed view: the completed timestamp replaces the due badge.
  final bool showCompletedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final now = ref.watch(taskClockProvider)();
    final selected = ref.watch(selectedTaskProvider) == task.id;
    final tags = ref.watch(taskTagsProvider).value ?? const <TaskTag>[];
    final links = resolveLinks(ref, ref.watch(linksOfTaskProvider(task.id)));
    final overdue = task.isOverdueAt(now);

    final meta = <Widget>[
      if (showCompletedAt && task.completedAt != null)
        _Meta(
          text:
              'Done ${formatDueLabel(task.completedAt!, task.completedAt!.hour * 60 + task.completedAt!.minute, now)}',
          color: c.textLow,
        )
      else if (task.dueDate != null)
        Tooltip(
          message: formatAbsolute(task.dueDate!, task.dueMinutes),
          child: _Meta(
            icon: Icons.event_outlined,
            text: formatDueLabel(task.dueDate!, task.dueMinutes, now),
            color: overdue ? kColorError : kColorConfirmation,
          ),
        ),
      if (task.recurrence != null)
        Tooltip(
          message: task.recurrence!.summary,
          child: Icon(Icons.repeat, size: 12, color: c.textLow),
        ),
      if (task.subtasks.isNotEmpty)
        _Meta(
          icon: Icons.checklist,
          text: '${task.doneSubtasks}/${task.subtasks.length}',
          color: c.textLow,
        ),
      for (final id in task.tagIds)
        if (tags.where((t) => t.id == id).firstOrNull case final tag?)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              NxTagDot(colorIndex: tag.colorIndex),
              const SizedBox(width: 3),
              Text(
                '#${tag.name}',
                style: nxCaption().copyWith(color: c.textMedium),
              ),
            ],
          ),
      for (final l in links)
        Tooltip(
          message: l.label,
          child: Icon(l.icon, size: 12, color: kColorConfirmation),
        ),
      if (task.urls.isNotEmpty)
        Tooltip(
          message: task.urls.join('\n'),
          child: const Icon(Icons.link, size: 12, color: kColorConfirmation),
        ),
    ];

    return Material(
      color: selected ? kColorPrimarySoft : c.bg1,
      borderRadius: kRadiusDefault,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          mouseCursor: kNxClickable,
          borderRadius: kRadiusDefault,
          onTap: () {
            ref.read(taskDraftStateProvider.notifier).close();
            ref.read(selectedTaskProvider.notifier).open(task.id);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: kSpaceMd,
              vertical: kSpaceSm,
            ),
            decoration: BoxDecoration(
              borderRadius: kRadiusDefault,
              border: Border.all(
                color: selected ? kColorPrimary : c.border,
                width: 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TaskCheckbox(
                  done: task.isDone,
                  onChanged: () => toggleTaskDone(context, ref, task),
                ),
                const SizedBox(width: kSpaceSm),
                Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Tooltip(
                    message: 'Priority: ${task.priority.label}',
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: priorityColor(task.priority, c),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: kSpaceSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        style: nxBody().copyWith(
                          color: task.isDone ? c.textLow : c.textHigh,
                          decoration: task.isDone
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                        child: Text(
                          task.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (meta.isNotEmpty) ...[
                        const SizedBox(height: kSpaceXs),
                        Wrap(
                          spacing: kSpaceSm,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: meta,
                        ),
                      ],
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({this.icon, required this.text, required this.color});

  final IconData? icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (icon != null) ...[
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 3),
      ],
      Text(text, style: nxMonoSm().copyWith(color: color)),
    ],
  );
}

/// Checkbox with the completion animation (§4): teal fill + check, 200 ms,
/// then [onChanged].
class TaskCheckbox extends StatefulWidget {
  const TaskCheckbox({
    super.key,
    required this.done,
    required this.onChanged,
    this.size = 18,
  });

  final bool done;
  final VoidCallback onChanged;
  final double size;

  @override
  State<TaskCheckbox> createState() => _TaskCheckboxState();
}

class _TaskCheckboxState extends State<TaskCheckbox> {
  bool? _pending;

  bool get _checked => _pending ?? widget.done;

  @override
  void didUpdateWidget(TaskCheckbox old) {
    super.didUpdateWidget(old);
    if (old.done != widget.done) _pending = null;
  }

  Future<void> _tap() async {
    if (_pending != null) return;
    setState(() => _pending = !widget.done);
    final reduce = MediaQuery.of(context).disableAnimations;
    if (!reduce) await Future<void>.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final checked = _checked;
    return Semantics(
      checked: checked,
      button: true,
      label: checked ? 'Mark as not done' : 'Complete',
      child: Material(
        type: MaterialType.transparency,
        child: InkResponse(
          mouseCursor: kNxClickable,
          onTap: _tap,
          radius: widget.size,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                color: checked ? kColorConfirmation : Colors.transparent,
                borderRadius: kRadiusSm,
                border: Border.all(
                  color: checked ? kColorConfirmation : c.textLow,
                  width: 1.5,
                ),
              ),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: checked ? 1 : 0,
                child: Icon(
                  Icons.check,
                  size: widget.size - 4,
                  color: kColorDarkBg0,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
