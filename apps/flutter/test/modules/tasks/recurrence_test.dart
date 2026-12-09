// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';
import 'package:nyrex/modules/tasks/domain/recurrence.dart';

void main() {
  DateTime d(int y, int m, int day) => DateTime(y, m, day);
  DateTime? next(RecurrenceRule r, DateTime from) =>
      nextOccurrence(r, from)?.date;

  group('presets', () {
    test('daily', () {
      expect(next(RecurrenceRule.daily, d(2026, 12, 31)), d(2027, 1, 1));
    });
    test('weekdays skips the weekend', () {
      expect(next(RecurrenceRule.weekdays, d(2026, 12, 11)), d(2026, 12, 14));
      expect(next(RecurrenceRule.weekdays, d(2026, 12, 8)), d(2026, 12, 9));
    });
    test('weekly keeps the weekday', () {
      expect(next(RecurrenceRule.weekly, d(2026, 12, 8)), d(2026, 12, 15));
    });
    test('every 2 weeks', () {
      expect(next(RecurrenceRule.biweekly, d(2026, 12, 8)), d(2026, 12, 22));
    });
    test('monthly clamps short months without drifting', () {
      final first = nextOccurrence(RecurrenceRule.monthly, d(2027, 1, 31))!;
      expect(first.date, d(2027, 2, 28));
      expect(next(first.rule, first.date), d(2027, 3, 31));
    });
    test('yearly on Feb 29', () {
      final first = nextOccurrence(RecurrenceRule.yearly, d(2028, 2, 29))!;
      expect(first.date, d(2029, 2, 28));
      expect(next(first.rule, d(2031, 2, 28)), d(2032, 2, 29));
    });
  });

  group('interval and weekdays', () {
    test('every 3 days', () {
      const r = RecurrenceRule(freq: RecurrenceFreq.daily, interval: 3);
      expect(next(r, d(2026, 12, 30)), d(2027, 1, 2));
    });
    test('every 2 weeks on Mon and Thu', () {
      const r = RecurrenceRule(
        freq: RecurrenceFreq.weekly,
        interval: 2,
        byWeekday: {1, 4},
      );
      // Mon → Thu same week → Mon two weeks later.
      expect(next(r, d(2026, 12, 7)), d(2026, 12, 10));
      expect(next(r, d(2026, 12, 10)), d(2026, 12, 21));
    });
    test('every 3 months', () {
      const r = RecurrenceRule(freq: RecurrenceFreq.monthly, interval: 3);
      expect(next(r, d(2026, 11, 15)), d(2027, 2, 15));
    });
  });

  group('ends', () {
    test('after(count) decrements and stops', () {
      const r = RecurrenceRule(
        freq: RecurrenceFreq.daily,
        endKind: RecurrenceEndKind.after,
        endCount: 3,
      );
      final a = nextOccurrence(r, d(2026, 12, 1))!;
      expect(a.rule.endCount, 2);
      final b = nextOccurrence(a.rule, a.date)!;
      expect(b.rule.endCount, 1);
      expect(nextOccurrence(b.rule, b.date), isNull);
    });
    test('on(date) is inclusive', () {
      final r = RecurrenceRule(
        freq: RecurrenceFreq.daily,
        endKind: RecurrenceEndKind.on,
        endDate: d(2026, 12, 10),
      );
      expect(next(r, d(2026, 12, 9)), d(2026, 12, 10));
      expect(next(r, d(2026, 12, 10)), isNull);
    });
    test('never', () {
      expect(previewOccurrences(RecurrenceRule.daily, d(2026, 1, 1)), [
        d(2026, 1, 2),
        d(2026, 1, 3),
        d(2026, 1, 4),
      ]);
    });
  });

  group('adjust weekends', () {
    test('daily landing on Saturday moves to Monday', () {
      const r = RecurrenceRule(
        freq: RecurrenceFreq.daily,
        adjustWeekends: true,
      );
      expect(next(r, d(2026, 12, 11)), d(2026, 12, 14));
    });
    test('monthly shift does not drift the series', () {
      // Jan 31 2027 is a Sunday.
      const r = RecurrenceRule(
        freq: RecurrenceFreq.monthly,
        adjustWeekends: true,
      );
      final dec = nextOccurrence(r, d(2026, 12, 31))!;
      expect(dec.date, d(2027, 2, 1));
      // Next is computed from Jan 31, not Feb 1.
      expect(next(dec.rule, dec.date), d(2027, 3, 1)); // Feb 28 is a Sunday
    });
    test('biweekly Saturday keeps its parity after the shift', () {
      const r = RecurrenceRule(
        freq: RecurrenceFreq.weekly,
        interval: 2,
        byWeekday: {6},
        adjustWeekends: true,
      );
      final a = nextOccurrence(r, d(2026, 12, 12))!; // Sat
      expect(a.date, d(2026, 12, 28)); // Sat 26 → Mon 28
      expect(next(a.rule, a.date), d(2027, 1, 11)); // Sat Jan 9 → Mon 11
    });
  });

  test('first occurrence', () {
    expect(
      firstOccurrence(RecurrenceRule.weekdays, d(2026, 12, 12)),
      d(2026, 12, 14),
    );
    expect(
      firstOccurrence(RecurrenceRule.daily, d(2026, 12, 12)),
      d(2026, 12, 12),
    );
  });

  test('json round trip', () {
    final r = RecurrenceRule(
      freq: RecurrenceFreq.weekly,
      interval: 2,
      byWeekday: const {1, 3},
      endKind: RecurrenceEndKind.on,
      endDate: d(2027, 5, 1),
      adjustWeekends: true,
    );
    expect(RecurrenceRule.fromJson(r.toJson()), r);
    expect(r.summary, 'Repeats every 2 weeks on Mon, Wed');
    expect(RecurrenceRule.weekdays.summary, 'Repeats weekly on weekdays');
  });
}
