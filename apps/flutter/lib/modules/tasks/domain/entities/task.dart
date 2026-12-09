// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Task and Subtask (`modules/tasks.md` §2). Every user field lives in the
/// encrypted payload (`security.md` §3).
library;

import 'package:flutter/foundation.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';

enum TaskPriority {
  none('None'),
  low('Low'),
  medium('Medium'),
  high('High');

  const TaskPriority(this.label);
  final String label;
}

enum TaskStatus { open, done, archived }

/// Board view position, independent of the due date (D-034).
enum BoardColumn {
  backlog('Backlog'),
  thisWeek('This Week'),
  today('Today'),
  done('Done');

  const BoardColumn(this.label);
  final String label;

  String get storageName => switch (this) {
    backlog => 'backlog',
    thisWeek => 'this_week',
    today => 'today',
    done => 'done',
  };

  static BoardColumn fromStorage(String? s) => switch (s) {
    'this_week' => thisWeek,
    'today' => today,
    'done' => done,
    _ => backlog,
  };
}

@immutable
class Subtask {
  const Subtask({required this.id, required this.title, this.isDone = false});

  final String id;
  final String title;
  final bool isDone;

  Subtask copyWith({String? title, bool? isDone}) => Subtask(
    id: id,
    title: title ?? this.title,
    isDone: isDone ?? this.isDone,
  );

  /// `sort_order` is the list position.
  Map<String, Object?> toJson(int sortOrder) => {
    'id': id,
    'title': title,
    'is_done': isDone,
    'sort_order': sortOrder,
  };

  factory Subtask.fromJson(Map<String, Object?> json) => Subtask(
    id: json['id']! as String,
    title: json['title']! as String,
    isDone: (json['is_done'] as bool?) ?? false,
  );

  @override
  bool operator ==(Object other) =>
      other is Subtask &&
      other.id == id &&
      other.title == title &&
      other.isDone == isDone;

  @override
  int get hashCode => Object.hash(id, title, isDone);
}

@immutable
class Task {
  const Task({
    required this.id,
    required this.title,
    this.description = '',
    this.dueDate,
    this.dueMinutes,
    this.priority = TaskPriority.none,
    this.status = TaskStatus.open,
    this.boardColumn = BoardColumn.backlog,
    this.previousColumn,
    this.tagIds = const [],
    this.recurrence,
    this.reminderOffsetMin,
    this.completedAt,
    this.sortOrder = 0,
    this.urls = const [],
    this.subtasks = const [],
    this.version = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;

  /// Markdown (D-027).
  final String description;

  /// Local date (time dropped).
  final DateTime? dueDate;

  /// Due time as minutes after midnight; only with [dueDate].
  final int? dueMinutes;
  final TaskPriority priority;
  final TaskStatus status;
  final BoardColumn boardColumn;

  /// Column before completion, restored on Undo / uncheck (D-034).
  final BoardColumn? previousColumn;
  final List<String> tagIds;
  final RecurrenceRule? recurrence;

  /// Minutes before the due moment (D-033).
  final int? reminderOffsetMin;
  final DateTime? completedAt;
  final int sortOrder;

  /// URL links (D-032).
  final List<String> urls;
  final List<Subtask> subtasks;
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isDone => status == TaskStatus.done;
  bool get isOpen => status == TaskStatus.open;

  /// Due moment; a date without time counts as the end of that day.
  DateTime? get dueAt {
    final d = dueDate;
    if (d == null) return null;
    final m = dueMinutes;
    if (m == null) return DateTime(d.year, d.month, d.day, 23, 59);
    return DateTime(d.year, d.month, d.day, m ~/ 60, m % 60);
  }

  /// When the in-app reminder fires (D-033): needs a date, a time and an
  /// offset.
  DateTime? get reminderAt {
    final offset = reminderOffsetMin;
    if (offset == null || dueDate == null || dueMinutes == null) return null;
    return dueAt!.subtract(Duration(minutes: offset));
  }

  bool isOverdueAt(DateTime now) {
    if (!isOpen || dueDate == null) return false;
    if (dueMinutes == null) return dateOnly(dueDate!).isBefore(dateOnly(now));
    return dueAt!.isBefore(now);
  }

  int get doneSubtasks => subtasks.where((s) => s.isDone).length;

  Task copyWith({
    String? title,
    String? description,
    DateTime? Function()? dueDate,
    int? Function()? dueMinutes,
    TaskPriority? priority,
    TaskStatus? status,
    BoardColumn? boardColumn,
    BoardColumn? Function()? previousColumn,
    List<String>? tagIds,
    RecurrenceRule? Function()? recurrence,
    int? Function()? reminderOffsetMin,
    DateTime? Function()? completedAt,
    int? sortOrder,
    List<String>? urls,
    List<Subtask>? subtasks,
    int? version,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => Task(
    id: id,
    title: title ?? this.title,
    description: description ?? this.description,
    dueDate: dueDate != null ? dueDate() : this.dueDate,
    dueMinutes: dueMinutes != null ? dueMinutes() : this.dueMinutes,
    priority: priority ?? this.priority,
    status: status ?? this.status,
    boardColumn: boardColumn ?? this.boardColumn,
    previousColumn: previousColumn != null
        ? previousColumn()
        : this.previousColumn,
    tagIds: tagIds ?? this.tagIds,
    recurrence: recurrence != null ? recurrence() : this.recurrence,
    reminderOffsetMin: reminderOffsetMin != null
        ? reminderOffsetMin()
        : this.reminderOffsetMin,
    completedAt: completedAt != null ? completedAt() : this.completedAt,
    sortOrder: sortOrder ?? this.sortOrder,
    urls: urls ?? this.urls,
    subtasks: subtasks ?? this.subtasks,
    version: version ?? this.version,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  /// A copy with a new id (Duplicate, next recurring instance).
  Task withId(String newId, {required DateTime now}) => Task(
    id: newId,
    title: title,
    description: description,
    dueDate: dueDate,
    dueMinutes: dueMinutes,
    priority: priority,
    status: status,
    boardColumn: boardColumn,
    previousColumn: previousColumn,
    tagIds: tagIds,
    recurrence: recurrence,
    reminderOffsetMin: reminderOffsetMin,
    completedAt: completedAt,
    sortOrder: sortOrder,
    urls: urls,
    subtasks: subtasks,
    createdAt: now,
    updatedAt: now,
  );

  Map<String, Object?> toPayload() => {
    'title': title,
    'description': description,
    'due_date': dueDate == null ? null : formatDate(dueDate!),
    'due_time': dueMinutes == null
        ? null
        : '${(dueMinutes! ~/ 60).toString().padLeft(2, '0')}:'
              '${(dueMinutes! % 60).toString().padLeft(2, '0')}',
    'priority': priority.name,
    'status': status.name,
    'board_column': boardColumn.storageName,
    'previous_column': previousColumn?.storageName,
    'tag_ids': tagIds,
    'recurrence': recurrence?.toJson(),
    'reminder_offset_min': reminderOffsetMin,
    'completed_at': completedAt?.toUtc().toIso8601String(),
    'sort_order': sortOrder,
    'urls': urls,
    'subtasks': [for (final (i, s) in subtasks.indexed) s.toJson(i)],
  };

  factory Task.fromPayload(
    Map<String, Object?> json, {
    required String id,
    required int version,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) {
    final due = json['due_date'] as String?;
    final time = json['due_time'] as String?;
    final rule = json['recurrence'] as Map?;
    final completed = json['completed_at'] as String?;
    final prev = json['previous_column'] as String?;
    final subtasks =
        [
          for (final s in (json['subtasks'] as List?) ?? const [])
            (s as Map).cast<String, Object?>(),
        ]..sort(
          (a, b) => (a['sort_order'] as int).compareTo(b['sort_order'] as int),
        );
    return Task(
      id: id,
      title: json['title']! as String,
      description: (json['description'] as String?) ?? '',
      dueDate: due == null ? null : parseDate(due),
      dueMinutes: time == null
          ? null
          : int.parse(time.split(':')[0]) * 60 + int.parse(time.split(':')[1]),
      priority: TaskPriority.values.byName(
        (json['priority'] as String?) ?? 'none',
      ),
      status: TaskStatus.values.byName((json['status'] as String?) ?? 'open'),
      boardColumn: BoardColumn.fromStorage(json['board_column'] as String?),
      previousColumn: prev == null ? null : BoardColumn.fromStorage(prev),
      tagIds: [
        for (final t in (json['tag_ids'] as List?) ?? const []) t as String,
      ],
      recurrence: rule == null
          ? null
          : RecurrenceRule.fromJson(rule.cast<String, Object?>()),
      reminderOffsetMin: json['reminder_offset_min'] as int?,
      completedAt: completed == null
          ? null
          : DateTime.parse(completed).toLocal(),
      sortOrder: (json['sort_order'] as int?) ?? 0,
      urls: [for (final u in (json['urls'] as List?) ?? const []) u as String],
      subtasks: [for (final s in subtasks) Subtask.fromJson(s)],
      version: version,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

/// D-034: new tasks start in `Today` when due today, otherwise `Backlog`.
BoardColumn initialColumnFor(DateTime? dueDate, DateTime now) =>
    dueDate != null && dateOnly(dueDate) == dateOnly(now)
    ? BoardColumn.today
    : BoardColumn.backlog;
