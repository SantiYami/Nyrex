// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Pure Markdown edits used by the format toolbar, the slash menu and the
/// `[[` autocomplete (S3.1, S3.3, D-027).
library;

import 'package:flutter/services.dart';

/// Wraps the selection in [marker] (`**`, `*`, `` ` ``). With no selection,
/// inserts the markers and puts the caret between them. Unwraps when the
/// selection is already wrapped.
TextEditingValue wrapSelection(TextEditingValue v, String marker) {
  final sel = v.selection;
  if (!sel.isValid) return v;
  final text = v.text;
  final start = sel.start;
  final end = sel.end;
  final m = marker.length;
  final wrapped = _isWrapped(text, start, end, marker);
  if (wrapped) {
    return TextEditingValue(
      text: text
          .replaceRange(end, end + m, '')
          .replaceRange(start - m, start, ''),
      selection: TextSelection(baseOffset: start - m, extentOffset: end - m),
    );
  }
  final inner = text.substring(start, end);
  return TextEditingValue(
    text: text.replaceRange(start, end, '$marker$inner$marker'),
    selection: TextSelection(baseOffset: start + m, extentOffset: end + m),
  );
}

/// Whether [start]..[end] is already inside [marker]. For markers made of
/// one repeated character (`*`, `**`, `` ` ``) the whole run on each side is
/// counted, so `***x***` is both bold and italic and `**x**` is not italic.
bool _isWrapped(String text, int start, int end, String marker) {
  final m = marker.length;
  final ch = marker[0];
  if (marker.split('').every((c) => c == ch)) {
    var left = 0;
    while (start - left - 1 >= 0 && text[start - left - 1] == ch) {
      left++;
    }
    var right = 0;
    while (end + right < text.length && text[end + right] == ch) {
      right++;
    }
    final run = left < right ? left : right;
    if (m == 1) return run.isOdd;
    return run >= m;
  }
  return start >= m &&
      end + m <= text.length &&
      text.substring(start - m, start) == marker &&
      text.substring(end, end + m) == marker;
}

/// `[selection](url)` with `url` selected for typing.
TextEditingValue insertLink(TextEditingValue v) {
  final sel = v.selection;
  if (!sel.isValid) return v;
  final label = sel.textInside(v.text);
  final inserted = '[${label.isEmpty ? 'link' : label}](url)';
  final urlStart = sel.start + inserted.length - 4;
  return TextEditingValue(
    text: v.text.replaceRange(sel.start, sel.end, inserted),
    selection: TextSelection(baseOffset: urlStart, extentOffset: urlStart + 3),
  );
}

final _headingPrefix = RegExp(r'^#{1,6}\s+');

/// Sets the lines touched by the selection to heading [level] (1–3); the same
/// level again removes it.
TextEditingValue setHeading(TextEditingValue v, int level) {
  final sel = v.selection;
  if (!sel.isValid) return v;
  final text = v.text;
  final lineStart =
      text.lastIndexOf('\n', sel.start == 0 ? 0 : sel.start - 1) + 1;
  final nextBreak = text.indexOf('\n', sel.end);
  final lineEnd = nextBreak < 0 ? text.length : nextBreak;
  final lines = text.substring(lineStart, lineEnd).split('\n');
  final prefix = '${'#' * level} ';
  final allSame = lines.every((l) => l.startsWith(prefix));
  final changed = [
    for (final l in lines)
      allSame
          ? l.substring(prefix.length)
          : '$prefix${l.replaceFirst(_headingPrefix, '')}',
  ].join('\n');
  final caret = lineStart + changed.length;
  return TextEditingValue(
    text: text.replaceRange(lineStart, lineEnd, changed),
    selection: TextSelection.collapsed(offset: caret),
  );
}

/// Slash command typed before the caret: `/` at line start or after a space.
final RegExp slashQueryPattern = RegExp(r'(^|\s)/([A-Za-z0-9]*)$');

/// `[[` typed before the caret, not closed yet.
final RegExp wikiQueryPattern = RegExp(r'\[\[([^\[\]\n|]*)$');

/// Text between the last line break and the caret.
String textBeforeCaretOnLine(TextEditingValue v) {
  final sel = v.selection;
  if (!sel.isValid || !sel.isCollapsed) return '';
  final caret = sel.baseOffset;
  final lineStart = v.text.lastIndexOf('\n', caret == 0 ? 0 : caret - 1) + 1;
  if (lineStart > caret) return '';
  return v.text.substring(lineStart, caret);
}

/// A slash-menu item (S3.1): what it inserts and where the caret lands.
typedef SlashItem = ({String label, String snippet, int caret});

/// Slash menu (S3.1): heading, bullet list, numbered list, toggle, callout,
/// code block, divider, quote. `caret` is the caret offset inside `snippet`.
const List<SlashItem> kSlashItems = [
  (label: 'Heading 1', snippet: '# ', caret: 2),
  (label: 'Heading 2', snippet: '## ', caret: 3),
  (label: 'Heading 3', snippet: '### ', caret: 4),
  (label: 'Bullet list', snippet: '- ', caret: 2),
  (label: 'Numbered list', snippet: '1. ', caret: 3),
  (label: 'Toggle', snippet: '> [!note]- Title\n> ', caret: 19),
  (label: 'Callout', snippet: '> [!note] Title\n> ', caret: 18),
  (label: 'Code block', snippet: '```\n\n```', caret: 4),
  (label: 'Divider', snippet: '---\n', caret: 4),
  (label: 'Quote', snippet: '> ', caret: 2),
];

List<SlashItem> slashMatches(String query) {
  final q = query.toLowerCase();
  return [
    for (final i in kSlashItems)
      if (i.label.toLowerCase().contains(q)) i,
  ];
}

/// Replaces the `/query` before the caret with [item]. Block snippets start
/// on their own line.
TextEditingValue applySlashItem(TextEditingValue v, SlashItem item) {
  final before = textBeforeCaretOnLine(v);
  final m = slashQueryPattern.firstMatch(before);
  if (m == null) return v;
  final caret = v.selection.baseOffset;
  final slashAt = caret - before.length + m.start + m.group(1)!.length;
  final atLineStart = before
      .substring(0, slashAt - (caret - before.length))
      .trim()
      .isEmpty;
  final lead = atLineStart ? '' : '\n';
  final text = v.text.replaceRange(slashAt, caret, '$lead${item.snippet}');
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(
      offset: slashAt + lead.length + item.caret,
    ),
  );
}

/// Completes `[[query` to `[[title]]` (reusing a `]]` right after the caret).
TextEditingValue applyWikiCompletion(TextEditingValue v, String title) {
  final before = textBeforeCaretOnLine(v);
  final m = wikiQueryPattern.firstMatch(before);
  if (m == null) return v;
  final caret = v.selection.baseOffset;
  final queryStart = caret - m.group(1)!.length;
  final closesAfter = v.text.startsWith(']]', caret);
  final end = closesAfter ? caret + 2 : caret;
  final text = v.text.replaceRange(queryStart, end, '$title]]');
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: queryStart + title.length + 2),
  );
}
