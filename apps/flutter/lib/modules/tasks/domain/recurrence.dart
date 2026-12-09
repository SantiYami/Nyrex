// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Next-occurrence logic for recurring tasks (`modules/tasks.md` §2, §4).
/// Pure Dart; dates are local, time of day is ignored.
library;

import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';

/// The next instance of a series: its due date and the rule it carries
/// (`after(count)` decremented, anchors filled in).
typedef Occurrence = ({DateTime date, RecurrenceRule rule});

int _daysIn(int year, int month) => DateTime(year, month + 1, 0).day;

DateTime _addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days);

DateTime _monday(DateTime d) => _addDays(d, 1 - d.weekday);

DateTime _shiftWeekend(DateTime d) => switch (d.weekday) {
  DateTime.saturday => _addDays(d, 2),
  DateTime.sunday => _addDays(d, 1),
  _ => d,
};

/// Clamped day of month: Jan 31 → Feb 28/29.
DateTime _onDay(int year, int month, int day) {
  final normalized = DateTime(year, month);
  final y = normalized.year;
  final m = normalized.month;
  final d = day.clamp(1, _daysIn(y, m));
  return DateTime(y, m, d);
}

bool _onPattern(RecurrenceRule rule, DateTime d) => switch (rule.freq) {
  RecurrenceFreq.daily => true,
  RecurrenceFreq.weekly => rule.byWeekday.contains(d.weekday),
  RecurrenceFreq.monthly || RecurrenceFreq.yearly =>
    rule.anchorDay != null &&
        d.day == rule.anchorDay!.clamp(1, _daysIn(d.year, d.month)),
};

/// The date the series meant before a weekend shift moved it to Monday, so
/// shifts never drift the series.
DateTime _nominal(RecurrenceRule rule, DateTime current) {
  if (!rule.adjustWeekends ||
      current.weekday != DateTime.monday ||
      _onPattern(rule, current)) {
    return current;
  }
  for (final back in const [1, 2]) {
    final d = _addDays(current, -back);
    if (_onPattern(rule, d)) return d;
  }
  return current;
}

/// First due date of a new series that has no date yet: today, or the first
/// matching weekday from today on.
DateTime firstOccurrence(RecurrenceRule rule, DateTime today) {
  var d = dateOnly(today);
  if (rule.freq == RecurrenceFreq.weekly && rule.byWeekday.isNotEmpty) {
    while (!rule.byWeekday.contains(d.weekday)) {
      d = _addDays(d, 1);
    }
  }
  return rule.adjustWeekends ? _shiftWeekend(d) : d;
}

/// The occurrence after [current] (the due date of the instance being
/// completed), or `null` when the series ends.
Occurrence? nextOccurrence(RecurrenceRule rule, DateTime current) {
  if (rule.endKind == RecurrenceEndKind.after && (rule.endCount ?? 1) <= 1) {
    return null;
  }
  // Fill anchors from the first instance (its date is the nominal one).
  var r = rule;
  final today = dateOnly(current);
  if (r.freq == RecurrenceFreq.weekly && r.byWeekday.isEmpty) {
    r = r.copyWith(byWeekday: {today.weekday});
  }
  if ((r.freq == RecurrenceFreq.monthly || r.freq == RecurrenceFreq.yearly) &&
      r.anchorDay == null) {
    r = r.copyWith(anchorDay: () => today.day);
  }
  final base = _nominal(r, today);

  final DateTime next;
  switch (r.freq) {
    case RecurrenceFreq.daily:
      next = _addDays(base, r.interval);
    case RecurrenceFreq.weekly:
      final week0 = _monday(base);
      DateTime? found;
      for (var i = 1; i <= 7 * r.interval + 7; i++) {
        final d = _addDays(base, i);
        final weeks = _monday(d).difference(week0).inDays ~/ 7;
        if (r.byWeekday.contains(d.weekday) && weeks % r.interval == 0) {
          found = d;
          break;
        }
      }
      next = found!;
    case RecurrenceFreq.monthly:
      next = _onDay(base.year, base.month + r.interval, r.anchorDay!);
    case RecurrenceFreq.yearly:
      next = _onDay(base.year + r.interval, base.month, r.anchorDay!);
  }

  final due = r.adjustWeekends ? _shiftWeekend(next) : next;
  if (r.endKind == RecurrenceEndKind.on &&
      r.endDate != null &&
      due.isAfter(dateOnly(r.endDate!))) {
    return null;
  }
  if (r.endKind == RecurrenceEndKind.after) {
    r = r.copyWith(endCount: () => (r.endCount ?? 1) - 1);
  }
  return (date: due, rule: r);
}

/// Live preview of the picker: the next [count] dates after [start].
List<DateTime> previewOccurrences(
  RecurrenceRule rule,
  DateTime start, {
  int count = 3,
}) {
  final out = <DateTime>[];
  var current = dateOnly(start);
  var r = rule;
  while (out.length < count) {
    final next = nextOccurrence(r, current);
    if (next == null) break;
    out.add(next.date);
    current = next.date;
    r = next.rule;
  }
  return out;
}
