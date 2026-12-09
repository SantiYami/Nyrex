// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// RecurrenceRule (`modules/tasks.md` §2). Pure Dart, stored inside the
/// encrypted task payload.
library;

import 'package:flutter/foundation.dart';

enum RecurrenceFreq { daily, weekly, monthly, yearly }

/// `ends`: never · after(count) · on(date).
enum RecurrenceEndKind { never, after, on }

const _weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// `DateTime.monday` (1) … `DateTime.sunday` (7) → `Mon` … `Sun`.
String weekdayShort(int weekday) => _weekdayShort[weekday - 1];

@immutable
class RecurrenceRule {
  const RecurrenceRule({
    required this.freq,
    this.interval = 1,
    this.byWeekday = const {},
    this.endKind = RecurrenceEndKind.never,
    this.endCount,
    this.endDate,
    this.adjustWeekends = false,
    this.anchorDay,
  }) : assert(interval >= 1);

  final RecurrenceFreq freq;

  /// Every [interval] units ("every 2 weeks" = weekly, 2).
  final int interval;

  /// `DateTime.monday`…`DateTime.sunday`; weekly only. Empty = the weekday
  /// of the due date.
  final Set<int> byWeekday;

  final RecurrenceEndKind endKind;

  /// Occurrences left including the current one (`after(count)`). Each
  /// completed instance passes `count - 1` to the next one.
  final int? endCount;

  /// Last allowed date (`on(date)`), inclusive.
  final DateTime? endDate;

  /// Moves an occurrence that falls on a weekend to the next Monday.
  final bool adjustWeekends;

  /// Day of month the series started on (monthly/yearly), so a weekend
  /// shift or a short month (Jan 31 → Feb 28) does not drift the series.
  final int? anchorDay;

  // ── Presets (§2) ──────────────────────────────────────────────────────
  static const daily = RecurrenceRule(freq: RecurrenceFreq.daily);
  static const weekdays = RecurrenceRule(
    freq: RecurrenceFreq.weekly,
    byWeekday: {1, 2, 3, 4, 5},
  );
  static const weekly = RecurrenceRule(freq: RecurrenceFreq.weekly);
  static const biweekly = RecurrenceRule(
    freq: RecurrenceFreq.weekly,
    interval: 2,
  );
  static const monthly = RecurrenceRule(freq: RecurrenceFreq.monthly);
  static const yearly = RecurrenceRule(freq: RecurrenceFreq.yearly);

  static const presets = <String, RecurrenceRule>{
    'Daily': daily,
    'Weekdays': weekdays,
    'Weekly': weekly,
    'Every 2 weeks': biweekly,
    'Monthly': monthly,
    'Yearly': yearly,
  };

  /// The preset label this rule equals, ignoring ends/adjust/anchor.
  String? get presetLabel {
    for (final e in presets.entries) {
      final p = e.value;
      if (p.freq == freq &&
          p.interval == interval &&
          setEquals(p.byWeekday, byWeekday)) {
        return e.key;
      }
    }
    return null;
  }

  RecurrenceRule copyWith({
    RecurrenceFreq? freq,
    int? interval,
    Set<int>? byWeekday,
    RecurrenceEndKind? endKind,
    int? Function()? endCount,
    DateTime? Function()? endDate,
    bool? adjustWeekends,
    int? Function()? anchorDay,
  }) => RecurrenceRule(
    freq: freq ?? this.freq,
    interval: interval ?? this.interval,
    byWeekday: byWeekday ?? this.byWeekday,
    endKind: endKind ?? this.endKind,
    endCount: endCount != null ? endCount() : this.endCount,
    endDate: endDate != null ? endDate() : this.endDate,
    adjustWeekends: adjustWeekends ?? this.adjustWeekends,
    anchorDay: anchorDay != null ? anchorDay() : this.anchorDay,
  );

  /// `Repeats weekly on Mon` / `Repeats every 2 days`.
  String get summary {
    final unit = switch (freq) {
      RecurrenceFreq.daily => 'day',
      RecurrenceFreq.weekly => 'week',
      RecurrenceFreq.monthly => 'month',
      RecurrenceFreq.yearly => 'year',
    };
    final base = interval == 1
        ? switch (freq) {
            RecurrenceFreq.daily => 'Repeats daily',
            RecurrenceFreq.weekly => 'Repeats weekly',
            RecurrenceFreq.monthly => 'Repeats monthly',
            RecurrenceFreq.yearly => 'Repeats yearly',
          }
        : 'Repeats every $interval ${unit}s';
    final days = freq == RecurrenceFreq.weekly && byWeekday.isNotEmpty
        ? setEquals(byWeekday, const {1, 2, 3, 4, 5})
              ? ' on weekdays'
              : ' on ${(byWeekday.toList()..sort()).map(weekdayShort).join(', ')}'
        : '';
    return '$base$days';
  }

  Map<String, Object?> toJson() => {
    'freq': freq.name,
    'interval': interval,
    if (byWeekday.isNotEmpty) 'by_weekday': (byWeekday.toList()..sort()),
    'ends': switch (endKind) {
      RecurrenceEndKind.never => {'kind': 'never'},
      RecurrenceEndKind.after => {'kind': 'after', 'count': endCount},
      RecurrenceEndKind.on => {
        'kind': 'on',
        'date': endDate == null ? null : formatDate(endDate!),
      },
    },
    'adjust_weekends': adjustWeekends,
    if (anchorDay != null) 'anchor_day': anchorDay,
  };

  factory RecurrenceRule.fromJson(Map<String, Object?> json) {
    final ends = (json['ends'] as Map?)?.cast<String, Object?>() ?? const {};
    final kind = RecurrenceEndKind.values.byName(
      (ends['kind'] as String?) ?? 'never',
    );
    final date = ends['date'] as String?;
    return RecurrenceRule(
      freq: RecurrenceFreq.values.byName(json['freq']! as String),
      interval: (json['interval'] as int?) ?? 1,
      byWeekday: {
        for (final d in (json['by_weekday'] as List?) ?? const []) d as int,
      },
      endKind: kind,
      endCount: ends['count'] as int?,
      endDate: date == null ? null : parseDate(date),
      adjustWeekends: (json['adjust_weekends'] as bool?) ?? false,
      anchorDay: json['anchor_day'] as int?,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RecurrenceRule &&
      other.freq == freq &&
      other.interval == interval &&
      setEquals(other.byWeekday, byWeekday) &&
      other.endKind == endKind &&
      other.endCount == endCount &&
      other.endDate == endDate &&
      other.adjustWeekends == adjustWeekends &&
      other.anchorDay == anchorDay;

  @override
  int get hashCode => Object.hash(
    freq,
    interval,
    Object.hashAllUnordered(byWeekday),
    endKind,
    endCount,
    endDate,
    adjustWeekends,
    anchorDay,
  );

  @override
  String toString() => 'RecurrenceRule(${toJson()})';
}

/// Local date only (time dropped).
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// `yyyy-MM-dd`.
String formatDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime parseDate(String s) {
  final p = s.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}
