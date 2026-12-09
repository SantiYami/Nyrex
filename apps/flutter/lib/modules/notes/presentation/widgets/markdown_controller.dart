// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Live Markdown styling for the note editor (D-027).
///
/// The text is never changed: every character is painted exactly once, only
/// with a different style. Syntax stays visible but dimmed.
library;

import 'package:flutter/material.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/notes/domain/wikilinks.dart';

/// Whether `[[title]]` points to an existing note (D-030: unresolved links
/// render dimmed).
typedef WikiLinkResolver = bool Function(String title);

class MarkdownEditingController extends TextEditingController {
  MarkdownEditingController({super.text});

  late NxColors colors;
  WikiLinkResolver isResolved = (_) => true;

  static final _heading = RegExp(r'^(#{1,6})(\s+)');
  static final _listMarker = RegExp(
    r'^(\s*)([-*+]|\d+[.)])(\s+)(\[[ xX]\]\s+)?',
  );
  static final _quote = RegExp(r'^(\s*>+\s?)');
  static final _callout = RegExp(r'^(\s*>\s*)(\[![A-Za-z]+\][+-]?)(.*)$');
  static final _divider = RegExp(r'^\s*([-*_])(\s*\1){2,}\s*$');
  static final _fence = RegExp(r'^\s*(```|~~~)');
  static final _tableRow = RegExp(r'^\s*\|.*\|\s*$');
  static final _tableRule = RegExp(r'^\s*\|?[\s:|-]+\|?\s*$');

  /// Inline tokens, in priority order (alternation picks the first match).
  static final _inline = RegExp(
    r'(`[^`\n]+`)' // 1 code
    r'|(\[\[[^\[\]\n]+\]\])' // 2 wikilink
    r'|(\*\*[^*\n]+\*\*|__[^_\n]+__)' // 3 bold
    r'|(\*[^*\s][^*\n]*\*|_[^_\s][^_\n]*_)' // 4 italic
    r'|(~~[^~\n]+~~)' // 5 strike
    r'|(\[[^\]\n]+\]\([^)\n]+\))', // 6 link
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    // IME composition: keep the framework's underline handling.
    if (withComposing && value.isComposingRangeValid) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    colors = NxColors.of(context);
    final base = style ?? const TextStyle();
    final lines = text.split('\n');
    final children = <InlineSpan>[];
    var inFence = false;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (_fence.hasMatch(line)) {
        children.add(
          TextSpan(
            text: line,
            style: _code(base).copyWith(color: colors.textLow),
          ),
        );
        inFence = !inFence;
      } else if (inFence) {
        children.add(TextSpan(text: line, style: _code(base)));
      } else if (_tableRow.hasMatch(line)) {
        children.addAll(_table(line, base));
      } else {
        children.addAll(_line(line, base));
      }
      if (i < lines.length - 1) children.add(TextSpan(text: '\n', style: base));
    }
    return TextSpan(style: base, children: children);
  }

  TextStyle _dim(TextStyle s) => s.copyWith(color: colors.textLow);

  /// Table rows: monospace so columns line up, pipes dimmed; the `|---|`
  /// rule is dimmed entirely.
  List<InlineSpan> _table(String line, TextStyle base) {
    final mono = nxMono().copyWith(
      fontSize: (base.fontSize ?? 15) - 1,
      height: base.height,
      color: colors.textHigh,
    );
    if (_tableRule.hasMatch(line)) {
      return [TextSpan(text: line, style: _dim(mono))];
    }
    final spans = <InlineSpan>[];
    final cells = line.split('|');
    for (var i = 0; i < cells.length; i++) {
      if (i > 0) spans.add(TextSpan(text: '|', style: _dim(mono)));
      spans.addAll(_inlineSpans(cells[i], mono));
    }
    return spans;
  }

  /// Code is monospace and tinted. No background color: on Windows/Linux/
  /// Android the caret is painted below the text, so a text background
  /// would hide it.
  TextStyle _code(TextStyle s) => nxMono().copyWith(
    fontSize: (s.fontSize ?? 15) - 1,
    height: s.height,
    color: kColorAccentText,
  );

  List<InlineSpan> _line(String line, TextStyle base) {
    if (_divider.hasMatch(line)) {
      return [TextSpan(text: line, style: _dim(base))];
    }
    final heading = _heading.firstMatch(line);
    if (heading != null) {
      final level = heading.group(1)!.length;
      final size = switch (level) {
        1 => 24.0,
        2 => 20.0,
        3 => 17.0,
        _ => base.fontSize,
      };
      final hStyle = base.copyWith(
        fontSize: size,
        fontWeight: kWeightSemiBold,
        color: colors.textHigh,
      );
      return [
        TextSpan(text: heading.group(0), style: _dim(hStyle)),
        ..._inlineSpans(line.substring(heading.end), hStyle),
      ];
    }
    final callout = _callout.firstMatch(line);
    if (callout != null) {
      final cStyle = base.copyWith(
        color: kColorInfo,
        fontWeight: kWeightSemiBold,
      );
      return [
        TextSpan(text: callout.group(1), style: _dim(base)),
        TextSpan(text: callout.group(2), style: cStyle),
        ..._inlineSpans(callout.group(3)!, cStyle),
      ];
    }
    final quote = _quote.firstMatch(line);
    if (quote != null) {
      final qStyle = base.copyWith(
        color: colors.textMedium,
        fontStyle: FontStyle.italic,
      );
      return [
        TextSpan(
          text: quote.group(0),
          style: base.copyWith(color: kColorPrimary),
        ),
        ..._inlineSpans(line.substring(quote.end), qStyle),
      ];
    }
    final list = _listMarker.firstMatch(line);
    if (list != null) {
      return [
        TextSpan(
          text: list.group(0),
          style: base.copyWith(color: kColorPrimary),
        ),
        ..._inlineSpans(line.substring(list.end), base),
      ];
    }
    return _inlineSpans(line, base);
  }

  List<InlineSpan> _inlineSpans(String text, TextStyle base) {
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _inline.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start), style: base));
      }
      final token = m.group(0)!;
      if (m.group(1) != null) {
        spans.add(TextSpan(text: token, style: _code(base)));
      } else if (m.group(2) != null) {
        spans.add(_wikiLink(token, base));
      } else if (m.group(3) != null) {
        spans.addAll(
          _wrapped(token, 2, base.copyWith(fontWeight: kWeightBold), base),
        );
      } else if (m.group(4) != null) {
        spans.addAll(
          _wrapped(token, 1, base.copyWith(fontStyle: FontStyle.italic), base),
        );
      } else if (m.group(5) != null) {
        spans.addAll(
          _wrapped(
            token,
            2,
            base.copyWith(decoration: TextDecoration.lineThrough),
            base,
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: token,
            style: base.copyWith(color: kColorInfo),
          ),
        );
      }
      last = m.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last), style: base));
    }
    return spans;
  }

  /// Markers dimmed, inner text in [inner].
  List<InlineSpan> _wrapped(
    String token,
    int marker,
    TextStyle inner,
    TextStyle base,
  ) => [
    TextSpan(text: token.substring(0, marker), style: _dim(base)),
    TextSpan(
      text: token.substring(marker, token.length - marker),
      style: inner,
    ),
    TextSpan(text: token.substring(token.length - marker), style: _dim(base)),
  ];

  /// `[[title]]` underlined teal; dimmed when unresolved (D-030).
  InlineSpan _wikiLink(String token, TextStyle base) {
    final title = wikiLinkPattern.firstMatch(token)?.group(1) ?? '';
    final resolved = isResolved(title);
    final color = resolved ? kColorConfirmation : colors.textLow;
    return TextSpan(
      text: token,
      style: base.copyWith(
        color: color,
        decoration: TextDecoration.underline,
        decorationColor: color,
      ),
    );
  }
}
