// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/quick_capture_parser.dart';

void main() {
  // Tuesday 2026-12-08, 10:00.
  final now = DateTime(2026, 12, 8, 10);
  ParsedCapture p(String s, {Set<String> keep = const {}}) =>
      parseQuickCapture(s, now, keepAsText: keep);

  test('fixture day is a Tuesday', () {
    expect(now.weekday, DateTime.tuesday);
  });

  test('acceptance 1: date, time, tag and priority', () {
    final sw = Stopwatch()..start();
    final r = p('Buy groceries tomorrow at 5pm #personal !high');
    sw.stop();
    expect(r.title, 'Buy groceries');
    expect(r.dueDate, DateTime(2026, 12, 9));
    expect(r.dueMinutes, 17 * 60);
    expect(r.tags, ['personal']);
    expect(r.priority, TaskPriority.high);
    expect(r.tokens.map((t) => t.kind), [
      CaptureTokenKind.date,
      CaptureTokenKind.time,
      CaptureTokenKind.tag,
      CaptureTokenKind.priority,
    ]);
    expect(r.tokens.map((t) => t.label), [
      'Tomorrow',
      '17:00',
      '#personal',
      'High',
    ]);
    expect(sw.elapsedMilliseconds, lessThan(100));
  });

  group('dates', () {
    test('today / tomorrow', () {
      expect(p('x today').dueDate, DateTime(2026, 12, 8));
      expect(p('x tmrw').dueDate, DateTime(2026, 12, 9));
    });
    test('next monday and bare weekday are strictly after today', () {
      expect(p('x next monday').dueDate, DateTime(2026, 12, 14));
      expect(p('x friday').dueDate, DateTime(2026, 12, 11));
      expect(p('x next tue').dueDate, DateTime(2026, 12, 15));
    });
    test('month day rolls to next year when past', () {
      expect(p('x jan 15').dueDate, DateTime(2027, 1, 15));
      expect(p('x dec 20').dueDate, DateTime(2026, 12, 20));
      expect(p('x 3rd march').dueDate, DateTime(2027, 3, 3));
      expect(p('x jan 15, 2028').dueDate, DateTime(2028, 1, 15));
    });
    test('in N days / weeks', () {
      expect(p('x in 3 days').dueDate, DateTime(2026, 12, 11));
      expect(p('x in 2 weeks').dueDate, DateTime(2026, 12, 22));
      expect(p('x next week').dueDate, DateTime(2026, 12, 14));
    });
    test('ISO date', () {
      expect(p('x 2027-02-01').dueDate, DateTime(2027, 2, 1));
    });
    test('invalid dates are ignored', () {
      final r = p('x feb 31');
      expect(r.dueDate, isNull);
      expect(r.title, 'x feb 31');
    });
    test('words inside other words are not dates', () {
      final r = p('Call Monica about Mayday');
      expect(r.dueDate, isNull);
      expect(r.title, 'Call Monica about Mayday');
    });
  });

  group('times', () {
    test('formats', () {
      expect(p('x at 5:30pm').dueMinutes, 17 * 60 + 30);
      expect(p('x 17:00').dueMinutes, 17 * 60);
      expect(p('x at 9am').dueMinutes, 9 * 60);
      expect(p('x at 12am').dueMinutes, 0);
      expect(p('x at 5').dueMinutes, 17 * 60);
      expect(p('x at 20').dueMinutes, 20 * 60);
      expect(p('x at noon').dueMinutes, 12 * 60);
    });
    test('a time alone means today', () {
      final r = p('Standup at 9:30am');
      expect(r.title, 'Standup');
      expect(r.dueDate, DateTime(2026, 12, 8));
    });
  });

  group('recurrence', () {
    test('every day / weekdays / weekly', () {
      expect(p('x every day').recurrence, RecurrenceRule.daily);
      expect(p('x weekdays').recurrence, RecurrenceRule.weekdays);
      expect(p('x every weekday').recurrence, RecurrenceRule.weekdays);
      expect(p('x monthly').recurrence, RecurrenceRule.monthly);
    });
    test('every other tuesday', () {
      final r = p('Water plants every other tuesday');
      expect(r.title, 'Water plants');
      expect(r.recurrence!.freq, RecurrenceFreq.weekly);
      expect(r.recurrence!.interval, 2);
      expect(r.recurrence!.byWeekday, {DateTime.tuesday});
      // First occurrence: today is a Tuesday.
      expect(r.dueDate, DateTime(2026, 12, 8));
    });
    test('every 3 days and every mon and thu', () {
      expect(p('x every 3 days').recurrence!.interval, 3);
      final r = p('Gym every mon and thu');
      expect(r.recurrence!.byWeekday, {1, 4});
      expect(r.dueDate, DateTime(2026, 12, 10));
    });
    test('a series without date starts today', () {
      expect(p('x every day').dueDate, DateTime(2026, 12, 8));
    });
  });

  test('links', () {
    final r = p(
      'Pay [Finance:Groceries] see [Note: Project Brief] [Vault:AWS]',
    );
    expect(r.title, 'Pay see');
    expect(r.links, [
      (type: LinkType.financeItem, name: 'Groceries'),
      (type: LinkType.note, name: 'Project Brief'),
      (type: LinkType.vaultEntry, name: 'AWS'),
    ]);
  });

  test('tags are deduplicated case-insensitively', () {
    expect(p('x #Work #work #home').tags, ['Work', 'home']);
  });

  test('keep as text leaves a token in the title', () {
    final r = p('Read Friday notes friday', keep: {'friday'});
    expect(r.dueDate, isNull);
    expect(r.title, 'Read Friday notes friday');
  });

  test('plain title has no tokens', () {
    final r = p('  Write   report  ');
    expect(r.title, 'Write report');
    expect(r.tokens, isEmpty);
    expect(r.priority, TaskPriority.none);
  });
}
