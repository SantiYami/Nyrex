// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// TasksPage (§3.2): view switcher, Filter / Sort with removable chips,
/// quick capture bar, the active view, and the detail panel (slide-over on
/// wide screens, full-screen on mobile).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/entities/task_tag.dart';
import 'package:nyrex/modules/tasks/domain/task_views.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/task_detail_panel.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/task_view_widgets.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/tasks_actions.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

class TasksPage extends ConsumerWidget {
  const TasksPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksStateProvider);
    final view = ref.watch(tasksViewStateProvider);
    final panelOpen =
        ref.watch(taskDraftStateProvider) != null ||
        (ref.watch(selectedTaskProvider) != null &&
            (tasks.value ?? const <Task>[]).any(
              (t) => t.id == ref.watch(selectedTaskProvider),
            ));
    final mobile = MediaQuery.sizeOf(context).width < kBreakpointCompact;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NxSectionHeader(
          breadcrumb: 'TASKS  /  ${view.label}',
          actions: [
            if (!mobile) ...[
              const _ViewSwitcher(),
              const SizedBox(width: kSpaceMd),
            ],
            const _FilterButton(),
            const _SortButton(),
          ],
        ),
        if (mobile) ...[
          const SizedBox(height: kSpaceSm),
          const SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _ViewSwitcher(),
          ),
        ],
        const _FilterChips(),
        const SizedBox(height: kSpaceMd),
        NxQuickCapture(
          hint: 'Capture a task…  tomorrow at 5pm #tag !high',
          onTap: () => newTask(context, ref),
        ),
        const SizedBox(height: kSpaceSm),
        Expanded(
          child: tasks.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: Text(
                'Could not decrypt your tasks.',
                style: nxBody().copyWith(color: kColorError),
              ),
            ),
            data: (_) => switch (view) {
              TasksView.today => const TodayView(),
              TasksView.upcoming => const UpcomingView(),
              TasksView.board => const BoardView(),
              TasksView.completed => const CompletedView(),
            },
          ),
        ),
      ],
    );

    return Stack(
      children: [
        Positioned.fill(child: content),
        if (mobile && panelOpen)
          const Positioned.fill(child: TaskDetailPanel())
        else if (!mobile)
          // Below the header so the view switcher, Filter and Sort stay
          // reachable while the panel is open.
          Positioned(
            top: 40,
            bottom: 0,
            right: 0,
            width: kTaskPanelWidth,
            child: IgnorePointer(
              ignoring: !panelOpen,
              child: AnimatedSlide(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                offset: panelOpen ? Offset.zero : const Offset(1.05, 0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: kRadiusMd,
                    border: Border.all(color: NxColors.of(context).border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 24,
                        offset: Offset(-4, 0),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: kRadiusMd,
                    child: const TaskDetailPanel(),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ViewSwitcher extends ConsumerWidget {
  const _ViewSwitcher();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(tasksViewStateProvider);
    return NxViewToggle(
      options: [for (final v in TasksView.values) v.label],
      activeIndex: view.index,
      onChanged: (i) =>
          ref.read(tasksViewStateProvider.notifier).set(TasksView.values[i]),
    );
  }
}

class _FilterButton extends ConsumerWidget {
  const _FilterButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(tasksFilterProvider);
    final tags = ref.watch(taskTagsProvider).value ?? const <TaskTag>[];
    final notifier = ref.read(tasksFilterProvider.notifier);
    return PopupMenuButton<VoidCallback>(
      key: const Key('tasks-filter'),
      tooltip: 'Filter',
      onSelected: (apply) => apply(),
      itemBuilder: (_) => [
        const PopupMenuItem(enabled: false, child: Text('PRIORITY')),
        for (final p in TaskPriority.values)
          CheckedPopupMenuItem(
            checked: filter.priorities.contains(p),
            value: () => notifier.togglePriority(p),
            child: Text(p.label),
          ),
        if (tags.isNotEmpty) ...[
          const PopupMenuDivider(),
          const PopupMenuItem(enabled: false, child: Text('TAGS')),
          for (final t in tags)
            CheckedPopupMenuItem(
              checked: filter.tagIds.contains(t.id),
              value: () => notifier.toggleTag(t.id),
              child: Text('#${t.name}'),
            ),
        ],
        const PopupMenuDivider(),
        const PopupMenuItem(enabled: false, child: Text('LINKED')),
        for (final l in LinkedFilter.values)
          CheckedPopupMenuItem(
            checked: filter.linked.contains(l),
            value: () => notifier.toggleLinked(l),
            child: Text(l.label),
          ),
        if (!filter.isEmpty) ...[
          const PopupMenuDivider(),
          PopupMenuItem(
            value: notifier.clear,
            child: const Text('Clear filters'),
          ),
        ],
      ],
      child: _HeaderButton(
        icon: Icons.filter_list,
        label: 'Filter',
        active: !filter.isEmpty,
      ),
    );
  }
}

class _SortButton extends ConsumerWidget {
  const _SortButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sort = ref.watch(tasksSortProvider);
    return PopupMenuButton<TaskSort>(
      key: const Key('tasks-sort'),
      tooltip: 'Sort',
      onSelected: (s) => ref.read(tasksSortProvider.notifier).set(s),
      itemBuilder: (_) => [
        for (final s in TaskSort.values)
          CheckedPopupMenuItem(
            value: s,
            checked: s == sort,
            child: Text(s.label),
          ),
      ],
      child: _HeaderButton(
        icon: Icons.sort,
        label: sort == TaskSort.manual ? 'Sort' : sort.label,
        active: sort != TaskSort.manual,
      ),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.icon,
    required this.label,
    required this.active,
  });

  final IconData icon;
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final color = active ? kColorAccentText : c.textMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpaceSm, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: kSpaceXs),
          Text(label, style: nxCaption().copyWith(color: color)),
        ],
      ),
    );
  }
}

/// Active filters as removable chips (§3.2).
class _FilterChips extends ConsumerWidget {
  const _FilterChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(tasksFilterProvider);
    if (filter.isEmpty) return const SizedBox.shrink();
    final tags = ref.watch(taskTagsProvider).value ?? const <TaskTag>[];
    final n = ref.read(tasksFilterProvider.notifier);
    return Padding(
      padding: const EdgeInsets.only(top: kSpaceMd),
      child: Wrap(
        spacing: kSpaceXs,
        runSpacing: kSpaceXs,
        children: [
          for (final id in filter.tagIds)
            if (tags.where((t) => t.id == id).firstOrNull case final tag?)
              _RemovableChip(
                leading: NxTagDot(colorIndex: tag.colorIndex),
                label: '#${tag.name}',
                onRemove: () => n.toggleTag(id),
              ),
          for (final p in filter.priorities)
            _RemovableChip(label: p.label, onRemove: () => n.togglePriority(p)),
          for (final l in filter.linked)
            _RemovableChip(
              label: 'Linked: ${l.label}',
              onRemove: () => n.toggleLinked(l),
            ),
        ],
      ),
    );
  }
}

class _RemovableChip extends StatelessWidget {
  const _RemovableChip({
    this.leading,
    required this.label,
    required this.onRemove,
  });

  final Widget? leading;
  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(kSpaceSm, 3, 4, 3),
      decoration: const BoxDecoration(
        color: kColorPrimaryMuted,
        borderRadius: kRadiusSm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 6)],
          Text(label, style: nxCaption().copyWith(color: kColorAccentText)),
          const SizedBox(width: 2),
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              mouseCursor: kNxClickable,
              onTap: onRemove,
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(Icons.close, size: 12, color: kColorAccentText),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
