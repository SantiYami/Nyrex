// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Grouping, filtering and sorting of the four views (`modules/tasks.md`
/// §3.2). Pure Dart.
library;

import 'package:flutter/foundation.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/task_dates.dart';

enum TasksView {
  today('Today'),
  upcoming('Upcoming'),
  board('Board'),
  completed('Completed');

  const TasksView(this.label);
  final String label;
}

enum TaskSort {
  manual('Manual'),
  dueDate('Due date'),
  priority('Priority'),
  created('Created');

  const TaskSort(this.label);
  final String label;
}

/// "Linked module" filter values.
enum LinkedFilter {
  note('Notes'),
  vault('Vault'),
  finance('Finance'),
  url('URL');

  const LinkedFilter(this.label);
  final String label;
}

@immutable
class TaskFilter {
  const TaskFilter({
    this.tagIds = const {},
    this.priorities = const {},
    this.linked = const {},
  });

  final Set<String> tagIds;
  final Set<TaskPriority> priorities;
  final Set<LinkedFilter> linked;

  bool get isEmpty => tagIds.isEmpty && priorities.isEmpty && linked.isEmpty;

  TaskFilter copyWith({
    Set<String>? tagIds,
    Set<TaskPriority>? priorities,
    Set<LinkedFilter>? linked,
  }) => TaskFilter(
    tagIds: tagIds ?? this.tagIds,
    priorities: priorities ?? this.priorities,
    linked: linked ?? this.linked,
  );

  /// A task matches when it matches every active group (any value inside a
  /// group).
  bool matches(Task t, Set<LinkType> linkedTypes) {
    if (tagIds.isNotEmpty && !t.tagIds.any(tagIds.contains)) return false;
    if (priorities.isNotEmpty && !priorities.contains(t.priority)) {
      return false;
    }
    if (linked.isNotEmpty) {
      final has = linked.any(
        (l) => switch (l) {
          LinkedFilter.note => linkedTypes.contains(LinkType.note),
          LinkedFilter.vault => linkedTypes.contains(LinkType.vaultEntry),
          LinkedFilter.finance => linkedTypes.contains(LinkType.financeItem),
          LinkedFilter.url => t.urls.isNotEmpty,
        },
      );
      if (!has) return false;
    }
    return true;
  }
}

/// A titled group of a list view.
typedef TaskGroup = ({String title, List<Task> tasks, bool isAlert});

int _priorityRank(TaskPriority p) => switch (p) {
  TaskPriority.high => 0,
  TaskPriority.medium => 1,
  TaskPriority.low => 2,
  TaskPriority.none => 3,
};

int _compareDue(Task a, Task b) {
  final da = a.dueAt;
  final db = b.dueAt;
  if (da == null && db == null) return 0;
  if (da == null) return 1;
  if (db == null) return -1;
  return da.compareTo(db);
}

/// [TaskSort.manual] in list views: due moment, then the stored order.
List<Task> sortTasks(Iterable<Task> tasks, TaskSort sort) {
  int byOrder(Task a, Task b) {
    final o = a.sortOrder.compareTo(b.sortOrder);
    return o != 0 ? o : a.createdAt.compareTo(b.createdAt);
  }

  final list = tasks.toList();
  list.sort(
    (a, b) => switch (sort) {
      TaskSort.manual =>
        _compareDue(a, b) != 0 ? _compareDue(a, b) : byOrder(a, b),
      TaskSort.dueDate =>
        _compareDue(a, b) != 0
            ? _compareDue(a, b)
            : _priorityRank(a.priority).compareTo(_priorityRank(b.priority)),
      TaskSort.priority =>
        _priorityRank(a.priority) != _priorityRank(b.priority)
            ? _priorityRank(a.priority).compareTo(_priorityRank(b.priority))
            : _compareDue(a, b),
      TaskSort.created => b.createdAt.compareTo(a.createdAt),
    },
  );
  return list;
}

/// Today: `Overdue` → `Morning` (<12h) → `Afternoon` (12–18h) → `Evening`
/// (≥18h) → `No time`. Open tasks due today or overdue. Empty groups are
/// left out.
List<TaskGroup> todayGroups(Iterable<Task> tasks, DateTime now, TaskSort sort) {
  final today = dateOnly(now);
  final overdue = <Task>[];
  final morning = <Task>[];
  final afternoon = <Task>[];
  final evening = <Task>[];
  final noTime = <Task>[];
  for (final t in tasks) {
    if (!t.isOpen || t.dueDate == null) continue;
    final day = dateOnly(t.dueDate!);
    if (t.isOverdueAt(now) || day.isBefore(today)) {
      overdue.add(t);
    } else if (day == today) {
      final m = t.dueMinutes;
      if (m == null) {
        noTime.add(t);
      } else if (m < 12 * 60) {
        morning.add(t);
      } else if (m < 18 * 60) {
        afternoon.add(t);
      } else {
        evening.add(t);
      }
    }
  }
  return [
    for (final (title, list, alert) in [
      ('Overdue', overdue, true),
      ('Morning', morning, false),
      ('Afternoon', afternoon, false),
      ('Evening', evening, false),
      ('No time', noTime, false),
    ])
      if (list.isNotEmpty)
        (title: title, tasks: sortTasks(list, sort), isAlert: alert),
  ];
}

/// Upcoming: the next 14 days (from today) grouped by day, then `Later`
/// and `No date`. Open tasks only; overdue ones live in Today.
List<TaskGroup> upcomingGroups(
  Iterable<Task> tasks,
  DateTime now,
  TaskSort sort,
) {
  final today = dateOnly(now);
  final days = <int, List<Task>>{};
  final later = <Task>[];
  final noDate = <Task>[];
  for (final t in tasks) {
    if (!t.isOpen) continue;
    final due = t.dueDate;
    if (due == null) {
      noDate.add(t);
      continue;
    }
    final offset = dateOnly(due).difference(today).inDays;
    if (offset < 0) continue;
    if (offset < 14) {
      days.putIfAbsent(offset, () => []).add(t);
    } else {
      later.add(t);
    }
  }
  final offsets = days.keys.toList()..sort();
  return [
    for (final o in offsets)
      (
        title: _dayTitle(today.add(Duration(days: o)), o, now),
        tasks: sortTasks(days[o]!, sort),
        isAlert: false,
      ),
    if (later.isNotEmpty)
      (title: 'Later', tasks: sortTasks(later, sort), isAlert: false),
    if (noDate.isNotEmpty)
      (title: 'No date', tasks: sortTasks(noDate, sort), isAlert: false),
  ];
}

String _dayTitle(DateTime day, int offset, DateTime now) {
  final d = DateTime(day.year, day.month, day.day);
  final date = '${weekdayShort(d.weekday)} ${formatShortDate(d, now)}';
  return switch (offset) {
    0 => 'Today · $date',
    1 => 'Tomorrow · $date',
    _ => date,
  };
}

/// Board: fixed columns in order. Open tasks by column (a done task is
/// always in `Done`); manual sort = stored order.
Map<BoardColumn, List<Task>> boardColumns(Iterable<Task> tasks, TaskSort sort) {
  final out = {for (final c in BoardColumn.values) c: <Task>[]};
  for (final t in tasks) {
    if (t.status == TaskStatus.archived) continue;
    final col = t.isDone ? BoardColumn.done : t.boardColumn;
    out[col]!.add(t);
  }
  return {
    for (final e in out.entries)
      e.key: sort == TaskSort.manual
          ? (e.value..sort((a, b) {
              final o = a.sortOrder.compareTo(b.sortOrder);
              return o != 0 ? o : a.createdAt.compareTo(b.createdAt);
            }))
          : sortTasks(e.value, sort),
  };
}

/// Completed: newest first (manual sort), or the chosen sort.
List<Task> completedTasks(Iterable<Task> tasks, TaskSort sort) {
  final done = tasks.where((t) => t.isDone);
  if (sort != TaskSort.manual) return sortTasks(done, sort);
  return done.toList()..sort(
    (a, b) =>
        (b.completedAt ?? b.updatedAt).compareTo(a.completedAt ?? a.updatedAt),
  );
}

/// Sidebar counts.
typedef TaskCounts = ({int today, int upcoming, int board, int completed});

TaskCounts countTasks(Iterable<Task> tasks, DateTime now) {
  final today = dateOnly(now);
  var t = 0;
  var u = 0;
  var b = 0;
  var c = 0;
  for (final task in tasks) {
    if (task.isDone) c++;
    if (!task.isOpen) continue;
    b++;
    final due = task.dueDate;
    if (due == null) {
      u++;
    } else if (!dateOnly(due).isAfter(today)) {
      t++;
      if (dateOnly(due) == today) u++;
    } else {
      u++;
    }
  }
  return (today: t, upcoming: u, board: b, completed: c);
}

/// Stored order that puts a card at [index] of [column] (D-034): rewrites
/// the order of the column's cards. Returns the changed tasks.
List<Task> reorderColumn(List<Task> columnTasks, Task moved, int index) {
  final list = [
    for (final t in columnTasks)
      if (t.id != moved.id) t,
  ];
  list.insert(index.clamp(0, list.length), moved);
  return [
    for (final (i, t) in list.indexed)
      if (t.sortOrder != i || t.id == moved.id) t.copyWith(sortOrder: i),
  ];
}
