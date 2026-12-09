// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Natural-language quick capture (`modules/tasks.md` §3.3). Pure Dart and
/// synchronous: runs on every keystroke.
///
/// Tokens (date, time, `!priority`, `#tag`, `[Module:Name]`, recurrence) are
/// removed from the title and reported with their position, so the UI can
/// show them as editable badges. A token whose text is in `keepAsText` stays
/// in the title.
library;

import 'package:flutter/foundation.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/recurrence.dart';
import 'package:nyrex/modules/tasks/domain/task_dates.dart';

enum CaptureTokenKind { date, time, priority, tag, link, recurrence }

@immutable
class CaptureToken {
  const CaptureToken({
    required this.kind,
    required this.start,
    required this.end,
    required this.text,
    required this.label,
  });

  final CaptureTokenKind kind;
  final int start;
  final int end;

  /// The matched input text (used for "keep as text").
  final String text;

  /// Badge text.
  final String label;
}

/// `[Note:Project Brief]` → (note, `Project Brief`), resolved by the caller.
typedef LinkRef = ({LinkType type, String name});

@immutable
class ParsedCapture {
  const ParsedCapture({
    required this.title,
    this.dueDate,
    this.dueMinutes,
    this.priority = TaskPriority.none,
    this.tags = const [],
    this.links = const [],
    this.recurrence,
    this.tokens = const [],
  });

  final String title;
  final DateTime? dueDate;
  final int? dueMinutes;
  final TaskPriority priority;

  /// Tag names as typed (matched case-insensitively, created if new).
  final List<String> tags;
  final List<LinkRef> links;
  final RecurrenceRule? recurrence;

  /// In input order.
  final List<CaptureToken> tokens;
}

const _weekdays = {
  'monday': 1,
  'mon': 1,
  'tuesday': 2,
  'tue': 2,
  'tues': 2,
  'wednesday': 3,
  'wed': 3,
  'thursday': 4,
  'thu': 4,
  'thur': 4,
  'thurs': 4,
  'friday': 5,
  'fri': 5,
  'saturday': 6,
  'sat': 6,
  'sunday': 7,
  'sun': 7,
};

const _months = {
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'apr': 4,
  'may': 5,
  'jun': 6,
  'jul': 7,
  'aug': 8,
  'sep': 9,
  'oct': 10,
  'nov': 11,
  'dec': 12,
};

const _fullDay = 'monday|tuesday|wednesday|thursday|friday|saturday|sunday';
const _anyDay = '$_fullDay|mon|tues|tue|wed|thurs|thur|thu|fri|sat|sun';
const _month =
    r'(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|'
    r'aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)';

/// Start of a word: beginning of input or after whitespace / `(`.
const _b = r'(?<=^|[\s(])';

/// End of a word.
const _e = r'(?=$|[\s,.;:!?)])';

RegExp _re(String pattern) =>
    RegExp(pattern, caseSensitive: false, unicode: true);

DateTime _addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Strictly after [today].
DateTime _nextWeekday(DateTime today, int weekday) {
  var delta = (weekday - today.weekday) % 7;
  if (delta == 0) delta = 7;
  return _addDays(today, delta);
}

int _weekday(String name) => _weekdays[name.toLowerCase()]!;

class _Match {
  _Match(this.kind, this.start, this.end, this.text, this.apply);
  final CaptureTokenKind kind;
  final int start;
  final int end;
  final String text;

  /// Writes the token's effect; returns the badge label.
  final String Function(_Builder b) apply;
}

class _Builder {
  _Builder(this.today);
  final DateTime today;
  DateTime? date;
  int? minutes;
  TaskPriority priority = TaskPriority.none;
  final tags = <String>[];
  final links = <LinkRef>[];
  RecurrenceRule? rule;
}

typedef _Rule = (
  CaptureTokenKind,
  RegExp,
  String Function(_Builder, RegExpMatch),
);

String _recurrenceLabel(_Builder b, RecurrenceRule rule) {
  b.rule = rule;
  return rule.presetLabel ?? rule.summary.replaceFirst('Repeats ', '');
}

final List<_Rule> _rules = [
  // ── Links: [Finance:Groceries] [Note:Project Brief] [Vault:AWS] ──────
  (
    CaptureTokenKind.link,
    _re(r'\[(finance|note|vault)\s*:\s*([^\]]+?)\s*\]'),
    (b, m) {
      final type = switch (m[1]!.toLowerCase()) {
        'note' => LinkType.note,
        'vault' => LinkType.vaultEntry,
        _ => LinkType.financeItem,
      };
      b.links.add((type: type, name: m[2]!));
      final module =
          '${m[1]![0].toUpperCase()}${m[1]!.substring(1).toLowerCase()}';
      return '$module: ${m[2]}';
    },
  ),
  // ── Tags: #personal ─────────────────────────────────────────────────
  (
    CaptureTokenKind.tag,
    _re('$_b#([\\p{L}\\p{N}_-]+)$_e'),
    (b, m) {
      if (!b.tags.any((t) => t.toLowerCase() == m[1]!.toLowerCase())) {
        b.tags.add(m[1]!);
      }
      return '#${m[1]}';
    },
  ),
  // ── Priority: !high !medium !low ────────────────────────────────────
  (
    CaptureTokenKind.priority,
    _re('$_b!(high|medium|med|low)$_e'),
    (b, m) {
      b.priority = switch (m[1]!.toLowerCase()) {
        'high' => TaskPriority.high,
        'low' => TaskPriority.low,
        _ => TaskPriority.medium,
      };
      return b.priority.label;
    },
  ),
  // ── Recurrence ──────────────────────────────────────────────────────
  (
    CaptureTokenKind.recurrence,
    _re('${_b}every\\s+other\\s+($_anyDay)$_e'),
    (b, m) => _recurrenceLabel(
      b,
      RecurrenceRule(
        freq: RecurrenceFreq.weekly,
        interval: 2,
        byWeekday: {_weekday(m[1]!)},
      ),
    ),
  ),
  (
    CaptureTokenKind.recurrence,
    _re('${_b}every\\s+(\\d{1,3}|other)\\s+(day|week|month|year)s?$_e'),
    (b, m) {
      final n = m[1]!.toLowerCase() == 'other' ? 2 : int.parse(m[1]!);
      if (n < 1) return '';
      return _recurrenceLabel(
        b,
        RecurrenceRule(
          freq: RecurrenceFreq.values.byName(switch (m[2]!.toLowerCase()) {
            'day' => 'daily',
            'week' => 'weekly',
            'month' => 'monthly',
            _ => 'yearly',
          }),
          interval: n,
        ),
      );
    },
  ),
  (
    CaptureTokenKind.recurrence,
    _re('$_b(?:every\\s+weekday|weekdays)$_e'),
    (b, m) => _recurrenceLabel(b, RecurrenceRule.weekdays),
  ),
  (
    CaptureTokenKind.recurrence,
    _re('${_b}every\\s+($_anyDay)((?:\\s*(?:,|and|&)\\s*(?:$_anyDay))*)$_e'),
    (b, m) {
      final names = [
        m[1]!,
        ...RegExp(
          _anyDay,
          caseSensitive: false,
        ).allMatches(m[2] ?? '').map((x) => x[0]!),
      ];
      return _recurrenceLabel(
        b,
        RecurrenceRule(
          freq: RecurrenceFreq.weekly,
          byWeekday: {for (final n in names) _weekday(n)},
        ),
      );
    },
  ),
  (
    CaptureTokenKind.recurrence,
    _re(
      '$_b(?:every\\s+(day|week|month|year)|(daily|weekly|monthly|yearly))$_e',
    ),
    (b, m) {
      final unit = (m[1] ?? m[2])!.toLowerCase();
      return _recurrenceLabel(b, switch (unit) {
        'day' || 'daily' => RecurrenceRule.daily,
        'week' || 'weekly' => RecurrenceRule.weekly,
        'month' || 'monthly' => RecurrenceRule.monthly,
        _ => RecurrenceRule.yearly,
      });
    },
  ),
  // ── Time: at 5pm · 5:30pm · 17:00 · at 17 · at noon ─────────────────
  (
    CaptureTokenKind.time,
    _re('${_b}at\\s+noon$_e'),
    (b, m) {
      b.minutes = 12 * 60;
      return formatMinutes(b.minutes!);
    },
  ),
  (
    CaptureTokenKind.time,
    _re('$_b(?:at\\s+)?(\\d{1,2})(?::([0-5]\\d))?\\s*(am|pm)$_e'),
    (b, m) {
      final h = int.parse(m[1]!);
      if (h < 1 || h > 12) return '';
      final pm = m[3]!.toLowerCase() == 'pm';
      final hour = (h % 12) + (pm ? 12 : 0);
      b.minutes = hour * 60 + int.parse(m[2] ?? '0');
      return formatMinutes(b.minutes!);
    },
  ),
  (
    CaptureTokenKind.time,
    _re('$_b(?:at\\s+)?([01]?\\d|2[0-3]):([0-5]\\d)$_e'),
    (b, m) {
      b.minutes = int.parse(m[1]!) * 60 + int.parse(m[2]!);
      return formatMinutes(b.minutes!);
    },
  ),
  (
    CaptureTokenKind.time,
    _re('${_b}at\\s+([01]?\\d|2[0-3])$_e'),
    (b, m) {
      var h = int.parse(m[1]!);
      // "at 5" means 5 pm; 8–23 are taken as written.
      if (h >= 1 && h <= 7) h += 12;
      b.minutes = h * 60;
      return formatMinutes(b.minutes!);
    },
  ),
  // ── Dates ───────────────────────────────────────────────────────────
  (
    CaptureTokenKind.date,
    _re(r'(?<=^|[\s(])(\d{4})-(\d{2})-(\d{2})(?=$|[\s,.;:!?)])'),
    (b, m) {
      final d = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
      if (d.month != int.parse(m[2]!)) return '';
      b.date = d;
      return formatShortDate(d, b.today);
    },
  ),
  (
    CaptureTokenKind.date,
    _re('$_b(?:due\\s+)?(today|tonight|tomorrow|tmrw|tmr)$_e'),
    (b, m) {
      final word = m[1]!.toLowerCase();
      b.date = word.startsWith('to') && word != 'tomorrow'
          ? b.today
          : _addDays(b.today, 1);
      if (word == 'tonight') b.minutes ??= 20 * 60;
      return formatDueLabel(b.date!, null, b.today);
    },
  ),
  (
    CaptureTokenKind.date,
    _re('$_b(?:due\\s+)?in\\s+(\\d{1,3}|a|an|one)\\s+(day|week|month)s?$_e'),
    (b, m) {
      final raw = m[1]!.toLowerCase();
      final n = int.tryParse(raw) ?? 1;
      b.date = switch (m[2]!.toLowerCase()) {
        'day' => _addDays(b.today, n),
        'week' => _addDays(b.today, 7 * n),
        _ => DateTime(b.today.year, b.today.month + n, b.today.day),
      };
      return formatDueLabel(b.date!, null, b.today);
    },
  ),
  (
    CaptureTokenKind.date,
    _re('${_b}next\\s+week$_e'),
    (b, m) {
      b.date = _nextWeekday(b.today, DateTime.monday);
      return formatDueLabel(b.date!, null, b.today);
    },
  ),
  (
    CaptureTokenKind.date,
    _re('$_b(?:(?:next|on|due)\\s+($_anyDay)|($_fullDay))$_e'),
    (b, m) {
      b.date = _nextWeekday(b.today, _weekday((m[1] ?? m[2])!));
      return formatDueLabel(b.date!, null, b.today);
    },
  ),
  (
    CaptureTokenKind.date,
    _re(
      '$_b(?:(?:on|due)\\s+)?(?:$_month\\.?\\s+(\\d{1,2})(?:st|nd|rd|th)?'
      '|(\\d{1,2})(?:st|nd|rd|th)?\\s+$_month\\.?)(?:,?\\s+(\\d{4}))?$_e',
    ),
    (b, m) {
      final monthName = (m[1] ?? m[4])!.toLowerCase().substring(0, 3);
      final month = _months[monthName]!;
      final day = int.parse((m[2] ?? m[3])!);
      final explicitYear = m[5] == null ? null : int.parse(m[5]!);
      var d = DateTime(explicitYear ?? b.today.year, month, day);
      if (d.month != month) return '';
      if (explicitYear == null && d.isBefore(b.today)) {
        d = DateTime(b.today.year + 1, month, day);
      }
      b.date = d;
      return formatShortDate(d, b.today);
    },
  ),
];

/// Parses [input] at [now]. Tokens whose lowercase text is in [keepAsText]
/// are left in the title.
ParsedCapture parseQuickCapture(
  String input,
  DateTime now, {
  Set<String> keepAsText = const {},
}) {
  final b = _Builder(dateOnly(now));
  final taken = <(int, int)>[];
  final matches = <_Match>[];

  bool free(int s, int e) => taken.every((t) => e <= t.$1 || s >= t.$2);

  for (final (kind, re, apply) in _rules) {
    for (final m in re.allMatches(input)) {
      final text = m[0]!;
      if (keepAsText.contains(text.toLowerCase().trim())) continue;
      if (!free(m.start, m.end)) continue;
      // Last token of a kind wins (`tomorrow … friday` → friday).
      String run(_Builder builder) => apply(builder, m);
      matches.add(_Match(kind, m.start, m.end, text, run));
      taken.add((m.start, m.end));
    }
  }

  matches.sort((a, b) => a.start.compareTo(b.start));
  final tokens = <CaptureToken>[];
  for (final m in matches) {
    final label = m.apply(b);
    if (label.isEmpty) {
      taken.remove((m.start, m.end));
      continue;
    }
    tokens.add(
      CaptureToken(
        kind: m.kind,
        start: m.start,
        end: m.end,
        text: m.text,
        label: label,
      ),
    );
  }

  // Title = input minus the tokens.
  final buf = StringBuffer();
  var pos = 0;
  for (final t in tokens) {
    buf
      ..write(input.substring(pos, t.start))
      ..write(' ');
    pos = t.end;
  }
  buf.write(input.substring(pos));
  final title = buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();

  // A time alone means today; a series without a date starts at its first
  // occurrence.
  var date = b.date;
  final rule = b.rule;
  if (date == null && rule != null) date = firstOccurrence(rule, b.today);
  if (date == null && b.minutes != null) date = b.today;

  return ParsedCapture(
    title: title,
    dueDate: date,
    dueMinutes: date == null ? null : b.minutes,
    priority: b.priority,
    tags: List.unmodifiable(b.tags),
    links: List.unmodifiable(b.links),
    recurrence: rule,
    tokens: List.unmodifiable(tokens),
  );
}
