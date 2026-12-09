// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Tasks state (`modules/tasks.md`). Everything here watches the Workspace
/// Lock: when it locks, decrypted tasks and tags are dropped and the detail
/// panel closes (§4).
library;

import 'dart:async';

import 'package:cryptography/cryptography.dart';
import 'package:nyrex/core/sync/workspace_revision.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/modules/tasks/data/repositories/tasks_repository_impl.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/entities/task_tag.dart';
import 'package:nyrex/modules/tasks/domain/recurrence.dart';
import 'package:nyrex/modules/tasks/domain/repositories/tasks_repository.dart';
import 'package:nyrex/modules/tasks/domain/task_views.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'tasks_providers.g.dart';

SecretKey _requireKey(Ref ref) {
  final key = ref.read(workspaceLockStateProvider);
  if (key == null) throw StateError('Workspace is locked');
  return key;
}

/// Current time; overridden in tests.
@Riverpod(keepAlive: true)
DateTime Function() taskClock(Ref ref) => DateTime.now;

/// What one delete removed, so one Undo restores it (§4).
typedef TaskDeleteBatch = ({List<String> ids, List<EntityLink> links});

/// A completion, so Undo / Snooze / Skip can act on it.
typedef TaskCompletion = ({Task before, Task done, Task? next});

/// One end of a link from a task: (type, id).
typedef LinkTarget = ({LinkType type, String id});

// ── Tasks ───────────────────────────────────────────────────────────────

@Riverpod(keepAlive: true)
class TasksState extends _$TasksState {
  @override
  Future<List<Task>> build() async {
    final key = ref.watch(workspaceLockStateProvider);
    ref.watch(workspaceRevisionProvider); // reload after sync
    if (key == null) return const [];
    return ref.read(tasksRepositoryProvider).listTasks(key);
  }

  TasksRepository get _repo => ref.read(tasksRepositoryProvider);
  DateTime _now() => ref.read(taskClockProvider)();

  List<Task> get _current => state.value ?? const [];

  void _put(Iterable<Task> changed) {
    final byId = {for (final t in _current) t.id: t};
    for (final t in changed) {
      byId[t.id] = t;
    }
    state = AsyncData(byId.values.toList());
  }

  void _drop(Iterable<String> ids) {
    final gone = ids.toSet();
    state = AsyncData([
      for (final t in _current)
        if (!gone.contains(t.id)) t,
    ]);
  }

  Task? byId(String id) {
    for (final t in _current) {
      if (t.id == id) return t;
    }
    return null;
  }

  int _nextOrder(BoardColumn column) {
    var max = -1;
    for (final t in _current) {
      if (t.boardColumn == column && t.sortOrder > max) max = t.sortOrder;
    }
    return max + 1;
  }

  /// A new, unsaved task with the module defaults (D-034).
  Task draft({String title = '', DateTime? dueDate, int? dueMinutes}) {
    final now = _now();
    return Task(
      id: newTaskId(),
      title: title,
      dueDate: dueDate,
      dueMinutes: dueDate == null ? null : dueMinutes,
      boardColumn: initialColumnFor(dueDate, now),
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Saves a new task (from quick capture or the panel in create mode)
  /// with its entity links.
  Future<Task> create(
    Task draft, {
    Iterable<LinkTarget> links = const [],
  }) async {
    final saved = await _repo.saveTask(
      draft.copyWith(sortOrder: _nextOrder(draft.boardColumn)),
      _requireKey(ref),
    );
    _put([saved]);
    if (links.isNotEmpty) {
      await ref.read(taskLinksProvider.notifier).add(saved.id, links.toList());
    }
    return saved;
  }

  Future<Task> save(Task edited) async {
    final saved = await _repo.saveTask(edited, _requireKey(ref));
    _put([saved]);
    return saved;
  }

  /// Completes a task anywhere (§4, D-034): moves it to `Done` and, for a
  /// recurring task, creates the next instance in the same transaction.
  Future<TaskCompletion> complete(String id) async {
    final before = byId(id)!;
    final now = _now();
    final done = before.copyWith(
      status: TaskStatus.done,
      completedAt: () => now,
      previousColumn: () => before.boardColumn == BoardColumn.done
          ? before.previousColumn
          : before.boardColumn,
      boardColumn: BoardColumn.done,
    );
    Task? next;
    final rule = before.recurrence;
    if (rule != null) {
      final occurrence = nextOccurrence(rule, before.dueDate ?? dateOnly(now));
      if (occurrence != null) {
        next = _nextInstance(before, occurrence, now);
      }
    }
    final saved = await _repo.saveTasks([done, ?next], _requireKey(ref));
    _put(saved);
    if (next != null) {
      await ref.read(taskLinksProvider.notifier).copy(before.id, next.id);
    }
    return (
      before: before,
      done: saved.first,
      next: next == null ? null : saved[1],
    );
  }

  Task _nextInstance(Task source, Occurrence occurrence, DateTime now) => source
      .withId(newTaskId(), now: now)
      .copyWith(
        dueDate: () => occurrence.date,
        recurrence: () => occurrence.rule,
        status: TaskStatus.open,
        completedAt: () => null,
        previousColumn: () => null,
        boardColumn: initialColumnFor(occurrence.date, now),
        sortOrder: _nextOrder(initialColumnFor(occurrence.date, now)),
        subtasks: [for (final s in source.subtasks) s.copyWith(isDone: false)],
      );

  /// Undo of a completion: the task returns as it was; the next instance
  /// of a recurring task goes away.
  Future<void> undoComplete(TaskCompletion c) async {
    final key = _requireKey(ref);
    final next = c.next;
    if (next != null) {
      await _repo.deleteTasks([next.id]);
      _drop([next.id]);
      ref.read(taskLinksProvider.notifier).forget(next.id);
    }
    final current = byId(c.before.id) ?? c.before;
    _put([
      await _repo.saveTask(
        current.copyWith(
          status: TaskStatus.open,
          completedAt: () => null,
          boardColumn: c.before.boardColumn,
          previousColumn: () => c.before.previousColumn,
        ),
        key,
      ),
    ]);
  }

  /// Unchecking a done task returns it to its previous column (D-034).
  Future<Task> reopen(String id) {
    final t = byId(id)!;
    return save(
      t.copyWith(
        status: TaskStatus.open,
        completedAt: () => null,
        boardColumn: t.previousColumn ?? initialColumnFor(t.dueDate, _now()),
        previousColumn: () => null,
      ),
    );
  }

  /// `Snooze 1h · 1d` on the next instance of a recurring task.
  Future<Task> snooze(String id, Duration by) {
    final t = byId(id)!;
    final at = (t.dueAt ?? _now()).add(by);
    return save(
      t.copyWith(
        dueDate: () => dateOnly(at),
        dueMinutes: () =>
            t.dueMinutes == null ? null : at.hour * 60 + at.minute,
      ),
    );
  }

  /// `Skip`: the next instance jumps to the occurrence after it; when the
  /// series ends there, the instance is removed.
  Future<void> skip(String id) async {
    final t = byId(id)!;
    final rule = t.recurrence;
    final occurrence = rule == null || t.dueDate == null
        ? null
        : nextOccurrence(rule, t.dueDate!);
    if (occurrence == null) {
      await _repo.deleteTasks([id]);
      _drop([id]);
      return;
    }
    await save(
      t.copyWith(
        dueDate: () => occurrence.date,
        recurrence: () => occurrence.rule,
        boardColumn: initialColumnFor(occurrence.date, _now()),
      ),
    );
  }

  /// Board drag-and-drop (§3.2): persists column and order; dropping in
  /// `Done` completes the task, dragging out of `Done` reopens it.
  Future<TaskCompletion?> moveTo(
    String id,
    BoardColumn column,
    int index,
  ) async {
    final moved = byId(id)!;
    if (column == BoardColumn.done && !moved.isDone) {
      return complete(id);
    }
    var task = moved;
    if (moved.isDone && column != BoardColumn.done) {
      task = moved.copyWith(
        status: TaskStatus.open,
        completedAt: () => null,
        previousColumn: () => null,
      );
    }
    task = task.copyWith(boardColumn: column);
    final columnTasks = boardColumns(_current, TaskSort.manual)[column]!;
    final changed = reorderColumn(columnTasks, task, index);
    _put(await _repo.saveTasks(changed, _requireKey(ref)));
    return null;
  }

  Future<Task> duplicate(String id) async {
    final source = byId(id)!;
    final now = _now();
    final copy = source
        .withId(newTaskId(), now: now)
        .copyWith(
          title: '${source.title} (copy)',
          status: TaskStatus.open,
          completedAt: () => null,
          boardColumn: source.isDone
              ? (source.previousColumn ?? BoardColumn.backlog)
              : source.boardColumn,
          previousColumn: () => null,
        );
    final saved = await create(copy);
    await ref.read(taskLinksProvider.notifier).copy(source.id, saved.id);
    return saved;
  }

  Future<Task> archive(String id) =>
      save(byId(id)!.copyWith(status: TaskStatus.archived));

  /// `Clear all completed` (§3.2): archives every done task.
  Future<int> archiveCompleted() async {
    final done = [
      for (final t in _current)
        if (t.isDone) t.copyWith(status: TaskStatus.archived),
    ];
    if (done.isEmpty) return 0;
    _put(await _repo.saveTasks(done, _requireKey(ref)));
    return done.length;
  }

  /// Soft delete (§4): links go away with the task; the batch restores
  /// both.
  Future<TaskDeleteBatch> delete(String id) async {
    final links = await _repo.deleteTasks([id]);
    _drop([id]);
    ref.read(taskLinksProvider.notifier).forget(id);
    if (ref.read(selectedTaskProvider) == id) {
      ref.read(selectedTaskProvider.notifier).close();
    }
    return (ids: [id], links: links);
  }

  Future<void> restore(TaskDeleteBatch batch) async {
    await _repo.restoreTasks(batch.ids, links: batch.links);
    ref.invalidate(taskLinksProvider);
    ref.invalidateSelf();
    await future;
    await ref.read(taskLinksProvider.future);
  }

  /// Removes a deleted tag from every task.
  Future<void> removeTag(String tagId) async {
    final changed = [
      for (final t in _current)
        if (t.tagIds.contains(tagId))
          t.copyWith(tagIds: [...t.tagIds]..remove(tagId)),
    ];
    if (changed.isEmpty) return;
    _put(await _repo.saveTasks(changed, _requireKey(ref)));
  }
}

// ── Tags ────────────────────────────────────────────────────────────────

@Riverpod(keepAlive: true)
class TaskTags extends _$TaskTags {
  @override
  Future<List<TaskTag>> build() async {
    final key = ref.watch(workspaceLockStateProvider);
    ref.watch(workspaceRevisionProvider); // reload after sync
    if (key == null) return const [];
    return ref.read(tasksRepositoryProvider).listTags(key);
  }

  TaskTag? byName(String name) {
    final n = name.trim().toLowerCase();
    for (final t in state.value ?? const <TaskTag>[]) {
      if (t.name.toLowerCase() == n) return t;
    }
    return null;
  }

  Future<TaskTag> create(String name) async {
    final tag = await ref
        .read(tasksRepositoryProvider)
        .createTag(name, _requireKey(ref));
    state = AsyncData([...state.value ?? const <TaskTag>[], tag]);
    return tag;
  }

  /// Ids for [names], creating the missing tags (quick capture `#tag`).
  Future<List<String>> resolve(Iterable<String> names) async {
    final ids = <String>[];
    for (final name in names) {
      ids.add((byName(name) ?? await create(name)).id);
    }
    return ids;
  }

  Future<void> rename(TaskTag tag, String name) async {
    await ref
        .read(tasksRepositoryProvider)
        .saveTag(tag.copyWith(name: name.trim()), _requireKey(ref));
    ref.invalidateSelf();
  }

  Future<void> recolor(TaskTag tag, int colorIndex) async {
    await ref
        .read(tasksRepositoryProvider)
        .saveTag(tag.copyWith(colorIndex: colorIndex), _requireKey(ref));
    ref.invalidateSelf();
  }

  Future<void> delete(String id) async {
    await ref.read(tasksRepositoryProvider).deleteTag(id);
    await ref.read(tasksStateProvider.notifier).removeTag(id);
    ref.read(tasksFilterProvider.notifier).removeTag(id);
    ref.invalidateSelf();
  }
}

// ── Links (D-010) ───────────────────────────────────────────────────────

/// Every entity link. Ids only, so it is cheap to keep in memory; still
/// dropped on lock with the rest.
@Riverpod(keepAlive: true)
class TaskLinks extends _$TaskLinks {
  @override
  Future<List<EntityLink>> build() async {
    final key = ref.watch(workspaceLockStateProvider);
    ref.watch(workspaceRevisionProvider); // reload after sync
    if (key == null) return const [];
    return ref.read(tasksRepositoryProvider).listLinks();
  }

  List<EntityLink> get _current => state.value ?? const [];

  /// Targets linked to [taskId].
  List<LinkTarget> of(String taskId) => [
    for (final l in _current)
      if ((l.sourceType == LinkType.task && l.sourceId == taskId) ||
          (l.targetType == LinkType.task && l.targetId == taskId))
        l.otherEnd(LinkType.task, taskId),
  ];

  Future<void> add(String taskId, List<LinkTarget> targets) async {
    final rows = [
      for (final t in targets)
        EntityLink(
          sourceType: LinkType.task,
          sourceId: taskId,
          targetType: t.type,
          targetId: t.id,
        ),
    ];
    await ref.read(tasksRepositoryProvider).addLinks(rows);
    state = AsyncData({..._current, ...rows}.toList());
  }

  Future<void> remove(String taskId, LinkTarget target) async {
    final matches = [
      for (final l in _current)
        if (l.otherEnd(LinkType.task, taskId) == target &&
            ((l.sourceType == LinkType.task && l.sourceId == taskId) ||
                (l.targetType == LinkType.task && l.targetId == taskId)))
          l,
    ];
    for (final l in matches) {
      await ref.read(tasksRepositoryProvider).removeLink(l);
    }
    state = AsyncData([
      for (final l in _current)
        if (!matches.contains(l)) l,
    ]);
  }

  /// The next instance / a duplicate keeps the links of its source.
  Future<void> copy(String fromTaskId, String toTaskId) async {
    final targets = of(fromTaskId);
    if (targets.isNotEmpty) await add(toTaskId, targets);
  }

  /// Drops links of a deleted task from memory (the repository already
  /// removed the rows).
  void forget(String taskId) => forgetEntity(LinkType.task, taskId);

  /// Drops every link of a deleted entity of any module from memory.
  void forgetEntity(LinkType type, String id) => state = AsyncData([
    for (final l in _current)
      if (!((l.sourceType == type && l.sourceId == id) ||
          (l.targetType == type && l.targetId == id)))
        l,
  ]);

  /// Adds links between any two entities (Finance → note / Vault entry).
  Future<void> addRows(List<EntityLink> rows) async {
    await ref.read(tasksRepositoryProvider).addLinks(rows);
    state = AsyncData({..._current, ...rows}.toList());
  }

  /// Removes the link between ([type], [id]) and [other], either direction.
  Future<void> removeBetween(LinkType type, String id, LinkTarget other) async {
    final matches = [
      for (final l in _current)
        if (((l.sourceType == type && l.sourceId == id) ||
                (l.targetType == type && l.targetId == id)) &&
            l.otherEnd(type, id) == other)
          l,
    ];
    for (final l in matches) {
      await ref.read(tasksRepositoryProvider).removeLink(l);
    }
    state = AsyncData([
      for (final l in _current)
        if (!matches.contains(l)) l,
    ]);
  }
}

/// The other ends of every link of ([type], [id]), any module.
@riverpod
List<LinkTarget> linksOfEntity(Ref ref, LinkType type, String id) {
  final links = ref.watch(taskLinksProvider).value ?? const <EntityLink>[];
  return [
    for (final l in links)
      if ((l.sourceType == type && l.sourceId == id) ||
          (l.targetType == type && l.targetId == id))
        l.otherEnd(type, id),
  ];
}

/// Targets linked to [taskId].
@riverpod
List<LinkTarget> linksOfTask(Ref ref, String taskId) {
  final links = ref.watch(taskLinksProvider).value ?? const <EntityLink>[];
  return [
    for (final l in links)
      if ((l.sourceType == LinkType.task && l.sourceId == taskId) ||
          (l.targetType == LinkType.task && l.targetId == taskId))
        l.otherEnd(LinkType.task, taskId),
  ];
}

/// Tasks linked to an entity (e.g. a note).
@riverpod
List<Task> tasksLinkedTo(Ref ref, LinkType type, String id) {
  final links = ref.watch(taskLinksProvider).value ?? const <EntityLink>[];
  final tasks = ref.watch(tasksStateProvider).value ?? const <Task>[];
  final ids = {
    for (final l in links)
      if (l.targetType == type &&
          l.targetId == id &&
          l.sourceType == LinkType.task)
        l.sourceId,
  };
  return [
    for (final t in tasks)
      if (ids.contains(t.id) && t.status != TaskStatus.archived) t,
  ];
}

// ── UI state ────────────────────────────────────────────────────────────

@Riverpod(keepAlive: true)
class TasksViewState extends _$TasksViewState {
  @override
  TasksView build() => TasksView.today;

  void set(TasksView view) => state = view;
}

@Riverpod(keepAlive: true)
class TasksFilter extends _$TasksFilter {
  @override
  TaskFilter build() {
    ref.watch(workspaceLockStateProvider);
    return const TaskFilter();
  }

  void toggleTag(String id) => state = state.copyWith(
    tagIds: state.tagIds.contains(id)
        ? ({...state.tagIds}..remove(id))
        : {...state.tagIds, id},
  );

  void removeTag(String id) =>
      state = state.copyWith(tagIds: {...state.tagIds}..remove(id));

  void togglePriority(TaskPriority p) => state = state.copyWith(
    priorities: state.priorities.contains(p)
        ? ({...state.priorities}..remove(p))
        : {...state.priorities, p},
  );

  void toggleLinked(LinkedFilter l) => state = state.copyWith(
    linked: state.linked.contains(l)
        ? ({...state.linked}..remove(l))
        : {...state.linked, l},
  );

  void clear() => state = const TaskFilter();
}

@Riverpod(keepAlive: true)
class TasksSort extends _$TasksSort {
  @override
  TaskSort build() => TaskSort.manual;

  void set(TaskSort sort) => state = sort;
}

/// Tasks after the active filter (every view uses this).
@riverpod
List<Task> filteredTasks(Ref ref) {
  final tasks = ref.watch(tasksStateProvider).value ?? const <Task>[];
  final filter = ref.watch(tasksFilterProvider);
  if (filter.isEmpty) return tasks;
  final links = ref.watch(taskLinksProvider).value ?? const <EntityLink>[];
  final types = <String, Set<LinkType>>{};
  for (final l in links) {
    if (l.sourceType == LinkType.task) {
      types.putIfAbsent(l.sourceId, () => {}).add(l.targetType);
    }
    if (l.targetType == LinkType.task) {
      types.putIfAbsent(l.targetId, () => {}).add(l.sourceType);
    }
  }
  return [
    for (final t in tasks)
      if (filter.matches(t, types[t.id] ?? const {})) t,
  ];
}

/// The task open in the detail panel (closes on lock, §4).
@Riverpod(keepAlive: true)
class SelectedTask extends _$SelectedTask {
  @override
  String? build() {
    ref.watch(workspaceLockStateProvider);
    return null;
  }

  void open(String id) => state = id;
  void close() => state = null;
}

/// The panel in create mode ("More options", §3.4): an unsaved draft and
/// the links it will get.
typedef TaskDraft = ({Task task, List<LinkTarget> links});

@Riverpod(keepAlive: true)
class TaskDraftState extends _$TaskDraftState {
  @override
  TaskDraft? build() {
    ref.watch(workspaceLockStateProvider);
    return null;
  }

  void start(Task task, {List<LinkTarget> links = const []}) {
    ref.read(selectedTaskProvider.notifier).close();
    state = (task: task, links: links);
  }

  void update(Task task) {
    final s = state;
    if (s != null) state = (task: task, links: s.links);
  }

  void setLinks(List<LinkTarget> links) {
    final s = state;
    if (s != null) state = (task: s.task, links: links);
  }

  void close() => state = null;
}

// ── Reminders (D-033) ───────────────────────────────────────────────────

/// A reminder that fired: shown as an in-app toast by the shell.
typedef FiredReminder = ({String taskId, String title, int minutesLeft});

/// Checks every 20 s while unlocked; each (task, due moment) fires once
/// per session, between `due − offset` and the due moment.
@Riverpod(keepAlive: true)
class TaskReminders extends _$TaskReminders {
  final _fired = <String>{};

  @override
  FiredReminder? build() {
    final key = ref.watch(workspaceLockStateProvider);
    if (key == null) return null;
    final timer = Timer.periodic(const Duration(seconds: 20), (_) => check());
    ref.onDispose(timer.cancel);
    return null;
  }

  /// The toast was shown.
  void dismiss() => state = null;

  /// Public for tests.
  void check() {
    final now = ref.read(taskClockProvider)();
    final tasks = ref.read(tasksStateProvider).value ?? const <Task>[];
    for (final t in tasks) {
      final at = t.reminderAt;
      final due = t.dueAt;
      if (!t.isOpen || at == null || due == null) continue;
      final id = '${t.id}@${due.toIso8601String()}';
      if (_fired.contains(id)) continue;
      if (!now.isBefore(at) && now.isBefore(due)) {
        _fired.add(id);
        state = (
          taskId: t.id,
          title: t.title,
          minutesLeft: (due.difference(now).inSeconds + 59) ~/ 60,
        );
      }
    }
  }
}
