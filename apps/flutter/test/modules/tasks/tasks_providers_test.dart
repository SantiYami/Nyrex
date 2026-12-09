// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/task_views.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late ProviderContainer container;
  // Tuesday 2026-12-08 10:00.
  var now = DateTime(2026, 12, 8, 10);

  setUp(() async {
    now = DateTime(2026, 12, 8, 10);
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        taskClockProvider.overrideWithValue(() => now),
      ],
    );
    await container
        .read(workspaceLockStateProvider.notifier)
        .setup('correct horse battery');
    await container.read(tasksStateProvider.future);
    await container.read(taskTagsProvider.future);
    await container.read(taskLinksProvider.future);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  TasksState tasks() => container.read(tasksStateProvider.notifier);

  Future<Task> create(
    String title, {
    DateTime? due,
    int? minutes,
    RecurrenceRule? rule,
    List<Subtask> subtasks = const [],
    List<String> tagIds = const [],
    List<LinkTarget> links = const [],
  }) => tasks().create(
    tasks()
        .draft(title: title, dueDate: due, dueMinutes: minutes)
        .copyWith(recurrence: () => rule, subtasks: subtasks, tagIds: tagIds),
    links: links,
  );

  test('no task content is readable in SQLite (acceptance 6)', () async {
    final t = await create('Secret launch', due: DateTime(2026, 12, 9));
    await tasks().save(t.copyWith(urls: ['https://private.example']));
    await container.read(taskTagsProvider.notifier).create('confidential');
    final row = (await db.getTask(t.id))!;
    final text = utf8.decode(row.payload, allowMalformed: true);
    expect(text, isNot(contains('Secret')));
    expect(text, isNot(contains('private.example')));
    final tagRow = (await db.getActiveTaskTags()).single;
    expect(
      utf8.decode(tagRow.payload, allowMalformed: true),
      isNot(contains('confidential')),
    );
  });

  test('new tasks start in Today when due today, else Backlog (D-034)', () {
    expect(
      tasks().draft(dueDate: DateTime(2026, 12, 8)).boardColumn,
      BoardColumn.today,
    );
    expect(
      tasks().draft(dueDate: DateTime(2026, 12, 9)).boardColumn,
      BoardColumn.backlog,
    );
    expect(tasks().draft().boardColumn, BoardColumn.backlog);
  });

  test('completing a recurring task creates exactly one next instance '
      '(acceptance 2)', () async {
    final t = await create(
      'Water plants',
      due: DateTime(2026, 12, 8),
      rule: RecurrenceRule.weekly,
      subtasks: const [Subtask(id: 's1', title: 'Kitchen', isDone: true)],
      links: const [(type: LinkType.note, id: 'note-1')],
    );
    final c = await tasks().complete(t.id);
    expect(c.done.isDone, isTrue);
    expect(c.done.boardColumn, BoardColumn.done);
    expect(c.done.previousColumn, BoardColumn.today);
    final next = c.next!;
    expect(next.dueDate, DateTime(2026, 12, 15));
    expect(next.isOpen, isTrue);
    expect(next.subtasks.single.isDone, isFalse);
    expect(container.read(linksOfTaskProvider(next.id)), [
      (type: LinkType.note, id: 'note-1'),
    ]);

    final all = container.read(tasksStateProvider).value!;
    expect(all.where((x) => x.title == 'Water plants'), hasLength(2));
    // Persisted: a reload sees the same two rows.
    expect(await db.getActiveTasks(), hasLength(2));

    // Undo removes the next instance and reopens the original.
    await tasks().undoComplete(c);
    final after = container.read(tasksStateProvider).value!;
    expect(after, hasLength(1));
    expect(after.single.isOpen, isTrue);
    expect(after.single.boardColumn, BoardColumn.today);
  });

  test('snooze and skip act on the next instance', () async {
    final t = await create(
      'Standup',
      due: DateTime(2026, 12, 8),
      minutes: 9 * 60,
      rule: RecurrenceRule.weekdays,
    );
    final next = (await tasks().complete(t.id)).next!;
    expect(next.dueDate, DateTime(2026, 12, 9));
    final snoozed = await tasks().snooze(next.id, const Duration(hours: 1));
    expect(snoozed.dueMinutes, 10 * 60);
    await tasks().skip(next.id);
    expect(tasks().byId(next.id)!.dueDate, DateTime(2026, 12, 10));
  });

  test(
    'delete + Undo restores subtasks, tags and links (acceptance 5)',
    () async {
      final tag = await container
          .read(taskTagsProvider.notifier)
          .create('home');
      final t = await create(
        'Fix sink',
        subtasks: const [Subtask(id: 'a', title: 'Buy washer')],
        tagIds: [tag.id],
        links: const [(type: LinkType.vaultEntry, id: 'v1')],
      );
      final batch = await tasks().delete(t.id);
      expect(container.read(tasksStateProvider).value, isEmpty);
      expect(await db.getAllLinks(), isEmpty);

      await tasks().restore(batch);
      final back = tasks().byId(t.id)!;
      expect(back.subtasks.single.title, 'Buy washer');
      expect(back.tagIds, [tag.id]);
      expect(container.read(linksOfTaskProvider(t.id)), [
        (type: LinkType.vaultEntry, id: 'v1'),
      ]);
    },
  );

  test('board order persists and Done completes (acceptance 4)', () async {
    final a = await create('A');
    final b = await create('B');
    final c = await create('C');
    await tasks().moveTo(c.id, BoardColumn.backlog, 0);
    await tasks().moveTo(a.id, BoardColumn.thisWeek, 0);

    // Reload from the database.
    container.invalidate(tasksStateProvider);
    final reloaded = await container.read(tasksStateProvider.future);
    final cols = boardColumns(reloaded, TaskSort.manual);
    expect(cols[BoardColumn.backlog]!.map((t) => t.title), ['C', 'B']);
    expect(cols[BoardColumn.thisWeek]!.map((t) => t.title), ['A']);

    final done = await tasks().moveTo(b.id, BoardColumn.done, 0);
    expect(done, isNotNull);
    expect(tasks().byId(b.id)!.isDone, isTrue);
    // Unchecking returns it to the column it had (D-034).
    await tasks().reopen(b.id);
    expect(tasks().byId(b.id)!.boardColumn, BoardColumn.backlog);
  });

  test('clear all completed archives them', () async {
    final a = await create('A');
    await create('B');
    await tasks().complete(a.id);
    expect(await tasks().archiveCompleted(), 1);
    final all = container.read(tasksStateProvider).value!;
    expect(completedTasks(all, TaskSort.manual), isEmpty);
    expect(tasks().byId(a.id)!.status, TaskStatus.archived);
  });

  test('deleting a tag removes it from tasks and the filter', () async {
    final tags = container.read(taskTagsProvider.notifier);
    final ids = await tags.resolve(['Work', 'work', 'home']);
    expect(ids[0], ids[1]);
    final t = await create('x', tagIds: [ids[0], ids[2]]);
    container.read(tasksFilterProvider.notifier).toggleTag(ids[0]);
    expect(container.read(filteredTasksProvider).single.id, t.id);
    await tags.delete(ids[0]);
    expect(tasks().byId(t.id)!.tagIds, [ids[2]]);
    expect(container.read(tasksFilterProvider).isEmpty, isTrue);
  });

  test('linked-module filter', () async {
    await create('plain');
    final linked = await create(
      'with note',
      links: const [(type: LinkType.note, id: 'n')],
    );
    container
        .read(tasksFilterProvider.notifier)
        .toggleLinked(LinkedFilter.note);
    expect(container.read(filteredTasksProvider).single.id, linked.id);
  });

  test('reminder fires once between due − offset and due (D-033)', () async {
    final t = await create(
      'Call',
      due: DateTime(2026, 12, 8),
      minutes: 11 * 60,
    );
    await tasks().save(t.copyWith(reminderOffsetMin: () => 30));
    final reminders = container.read(taskRemindersProvider.notifier);
    container.listen(taskRemindersProvider, (_, _) {});

    now = DateTime(2026, 12, 8, 10, 20);
    reminders.check();
    expect(container.read(taskRemindersProvider), isNull);

    now = DateTime(2026, 12, 8, 10, 31);
    reminders.check();
    expect(container.read(taskRemindersProvider)?.taskId, t.id);
    expect(container.read(taskRemindersProvider)?.minutesLeft, 29);

    reminders.dismiss();
    reminders.check();
    expect(container.read(taskRemindersProvider), isNull);
  });

  test('locking drops tasks and closes the panel (§4)', () async {
    final t = await create('x');
    container.read(selectedTaskProvider.notifier).open(t.id);
    container.read(workspaceLockStateProvider.notifier).lock();
    expect(container.read(selectedTaskProvider), isNull);
    expect(await container.read(tasksStateProvider.future), isEmpty);
  });

  test('today and upcoming grouping', () async {
    await create('overdue', due: DateTime(2026, 12, 7));
    // 9:00 is already overdue at 10:00.
    await create('past', due: DateTime(2026, 12, 8), minutes: 9 * 60);
    await create('morning', due: DateTime(2026, 12, 8), minutes: 11 * 60);
    await create('evening', due: DateTime(2026, 12, 8), minutes: 19 * 60);
    await create('anytime', due: DateTime(2026, 12, 8));
    await create('later', due: DateTime(2027, 1, 30));
    await create('someday');
    final all = container.read(tasksStateProvider).value!;
    final today = todayGroups(all, now, TaskSort.manual);
    expect(today.map((g) => g.title), [
      'Overdue',
      'Morning',
      'Evening',
      'No time',
    ]);
    expect(today.first.isAlert, isTrue);
    final upcoming = upcomingGroups(all, now, TaskSort.manual);
    expect(upcoming.map((g) => g.title), [
      'Today · Tue Dec 8',
      'Later',
      'No date',
    ]);
    final counts = countTasks(all, now);
    expect(counts.today, 5);
    expect(today.first.tasks.map((t) => t.title), ['overdue', 'past']);
    expect(counts.board, 7);
  });
}
