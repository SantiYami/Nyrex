// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Date labels shared by the parser badges, cards and the detail panel.
library;

import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';

const kMonthShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// `May 15` (this year) / `May 15, 2027`.
String formatShortDate(DateTime d, DateTime now) {
  final base = '${kMonthShort[d.month - 1]} ${d.day}';
  return d.year == now.year ? base : '$base, ${d.year}';
}

/// `17:00`.
String formatMinutes(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// Relative label: `Today`, `Tomorrow`, `Yesterday`, `Mon` (within a week),
/// otherwise `May 15`; time appended (`Today 17:00`).
String formatDueLabel(DateTime date, int? minutes, DateTime now) {
  final today = dateOnly(now);
  final days = dateOnly(date).difference(today).inDays;
  final day = switch (days) {
    0 => 'Today',
    1 => 'Tomorrow',
    -1 => 'Yesterday',
    > 1 && < 7 => weekdayShort(date.weekday),
    _ => formatShortDate(date, now),
  };
  return minutes == null ? day : '$day ${formatMinutes(minutes)}';
}

/// Absolute label for hover: `Mon, May 15 2026 · 17:00`.
String formatAbsolute(DateTime date, int? minutes) {
  final base =
      '${weekdayShort(date.weekday)}, ${kMonthShort[date.month - 1]} '
      '${date.day} ${date.year}';
  return minutes == null ? base : '$base · ${formatMinutes(minutes)}';
}
