// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Reading view of a note (D-027): Markdown rendered with
/// `flutter_markdown_plus`, plus Obsidian-style callouts
/// (`> [!note] Title`) and toggles (`> [!note]- Title`, foldable).
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

/// `[[title]]` was activated.
typedef WikiLinkTap = void Function(String title);

/// Splits Markdown into plain parts and callout blocks.
sealed class _Block {}

class _MarkdownBlock extends _Block {
  _MarkdownBlock(this.text);
  final String text;
}

class _CalloutBlock extends _Block {
  _CalloutBlock({
    required this.type,
    required this.title,
    required this.body,
    required this.foldable,
    required this.initiallyOpen,
  });
  final String type;
  final String title;
  final String body;
  final bool foldable;
  final bool initiallyOpen;
}

final _calloutStart = RegExp(r'^\s*>\s*\[!([A-Za-z]+)\]([+-]?)\s*(.*)$');
final _quoteLine = RegExp(r'^\s*>\s?(.*)$');

List<_Block> _split(String md) {
  final blocks = <_Block>[];
  final buffer = <String>[];
  final lines = md.split('\n');
  void flush() {
    if (buffer.isNotEmpty) {
      blocks.add(_MarkdownBlock(buffer.join('\n')));
      buffer.clear();
    }
  }

  var inFence = false;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (line.trimLeft().startsWith('```')) inFence = !inFence;
    final start = inFence ? null : _calloutStart.firstMatch(line);
    if (start == null) {
      buffer.add(line);
      continue;
    }
    flush();
    final body = <String>[];
    while (i + 1 < lines.length) {
      final m = _quoteLine.firstMatch(lines[i + 1]);
      if (m == null) break;
      body.add(m.group(1)!);
      i++;
    }
    final fold = start.group(2)!;
    final type = start.group(1)!.toLowerCase();
    final title = start.group(3)!.trim();
    blocks.add(
      _CalloutBlock(
        type: type,
        title: title.isEmpty
            ? '${type[0].toUpperCase()}${type.substring(1)}'
            : title,
        body: body.join('\n'),
        foldable: fold.isNotEmpty,
        initiallyOpen: fold != '-',
      ),
    );
  }
  flush();
  return blocks;
}

/// `[[Title]]` / `[[Title|alias]]` → a `wikilink` element (D-030).
class _WikiLinkSyntax extends md.InlineSyntax {
  _WikiLinkSyntax() : super(r'\[\[([^\[\]\|\n]+?)(?:\|([^\[\]\n]*))?\]\]');

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final title = match[1]!.trim();
    final alias = match[2]?.trim() ?? '';
    parser.addNode(
      md.Element.text('wikilink', alias.isEmpty ? title : alias)
        ..attributes['title'] = title,
    );
    return true;
  }
}

/// Teal underline when the link resolves, dimmed when it does not (D-030).
class _WikiLinkBuilder extends MarkdownElementBuilder {
  _WikiLinkBuilder({
    required this.isResolved,
    required this.onTap,
    required this.dim,
    required this.recognizers,
  });

  final bool Function(String title) isResolved;
  final WikiLinkTap onTap;
  final Color dim;
  final List<GestureRecognizer> recognizers;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final title = element.attributes['title'] ?? element.textContent;
    final color = isResolved(title) ? kColorConfirmation : dim;
    final recognizer = TapGestureRecognizer()..onTap = () => onTap(title);
    recognizers.add(recognizer);
    return Text.rich(
      TextSpan(
        text: element.textContent,
        recognizer: recognizer,
        mouseCursor: SystemMouseCursors.click,
        style: (parentStyle ?? const TextStyle()).copyWith(
          color: color,
          decoration: TextDecoration.underline,
          decorationColor: color,
        ),
      ),
    );
  }
}

class NoteReadingView extends StatelessWidget {
  const NoteReadingView({
    super.key,
    required this.content,
    required this.onWikiLink,
    required this.isResolved,
  });

  final String content;
  final WikiLinkTap onWikiLink;

  /// Whether `[[title]]` points to an existing note.
  final bool Function(String title) isResolved;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    if (content.trim().isEmpty) {
      return Text(
        'Nothing to read yet.',
        style: nxBody().copyWith(color: c.textLow),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final block in _split(content))
          switch (block) {
            _MarkdownBlock(:final text) => _Markdown(
              text: text,
              onWikiLink: onWikiLink,
              isResolved: isResolved,
            ),
            final _CalloutBlock b => _Callout(
              block: b,
              onWikiLink: onWikiLink,
              isResolved: isResolved,
            ),
          },
      ],
    );
  }
}

class _Markdown extends StatefulWidget {
  const _Markdown({
    required this.text,
    required this.onWikiLink,
    required this.isResolved,
  });

  final String text;
  final WikiLinkTap onWikiLink;
  final bool Function(String title) isResolved;

  @override
  State<_Markdown> createState() => _MarkdownState();
}

class _MarkdownState extends State<_Markdown> {
  final _recognizers = <GestureRecognizer>[];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.text.trim().isEmpty) return const SizedBox.shrink();
    _disposeRecognizers();
    final c = NxColors.of(context);
    final body = nxBody().copyWith(color: c.textMedium, height: 1.7);
    return MarkdownBody(
      data: widget.text,
      selectable: true,
      inlineSyntaxes: [_WikiLinkSyntax()],
      builders: {
        'wikilink': _WikiLinkBuilder(
          isResolved: widget.isResolved,
          onTap: widget.onWikiLink,
          dim: c.textLow,
          recognizers: _recognizers,
        ),
      },
      styleSheet: MarkdownStyleSheet(
        p: body,
        // Same sizes as the live-styled editor (24 / 20 / 17).
        h1: nxH1().copyWith(color: c.textHigh, fontSize: 24, height: 1.4),
        h2: nxH2().copyWith(color: c.textHigh, fontSize: 20, height: 1.4),
        h3: nxH3().copyWith(color: c.textHigh, fontSize: 17, height: 1.4),
        // Inline styles only change weight / slant / color, so they keep the
        // size of the block they are in (e.g. bold text inside a heading).
        strong: TextStyle(fontWeight: kWeightBold, color: c.textHigh),
        em: const TextStyle(fontStyle: FontStyle.italic),
        a: const TextStyle(
          color: kColorConfirmation,
          decoration: TextDecoration.underline,
          decorationColor: kColorConfirmation,
        ),
        code: nxMono().copyWith(color: c.textHigh, backgroundColor: c.bg2),
        codeblockDecoration: BoxDecoration(
          color: c.bg2,
          borderRadius: kRadiusDefault,
          border: Border.all(color: c.border),
        ),
        codeblockPadding: const EdgeInsets.all(kSpaceMd),
        // GitHub-flavored tables.
        tableHead: body.copyWith(
          color: c.textHigh,
          fontWeight: kWeightSemiBold,
        ),
        tableBody: body,
        tableHeadAlign: TextAlign.left,
        tableBorder: TableBorder.all(color: c.border),
        tableColumnWidth: const IntrinsicColumnWidth(),
        tableCellsPadding: const EdgeInsets.symmetric(
          horizontal: kSpaceMd,
          vertical: kSpaceXs,
        ),
        tableHeadCellsDecoration: BoxDecoration(color: c.bg2),
        tableVerticalAlignment: TableCellVerticalAlignment.middle,
        blockquote: body.copyWith(fontStyle: FontStyle.italic),
        blockquoteDecoration: const BoxDecoration(
          border: Border(left: BorderSide(color: kColorPrimary, width: 2)),
        ),
        blockquotePadding: const EdgeInsets.only(left: kSpaceMd),
        listBullet: body.copyWith(color: kColorPrimary),
        horizontalRuleDecoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.divider)),
        ),
      ),
    );
  }
}

class _Callout extends StatefulWidget {
  const _Callout({
    required this.block,
    required this.onWikiLink,
    required this.isResolved,
  });

  final _CalloutBlock block;
  final WikiLinkTap onWikiLink;
  final bool Function(String title) isResolved;

  @override
  State<_Callout> createState() => _CalloutState();
}

class _CalloutState extends State<_Callout> {
  late bool _open = widget.block.initiallyOpen;

  Color get _accent => switch (widget.block.type) {
    'warning' || 'caution' || 'attention' => kColorWarning,
    'danger' || 'error' || 'bug' || 'failure' => kColorError,
    'success' || 'check' || 'done' => kColorSuccess,
    'tip' || 'hint' || 'important' => kColorConfirmation,
    'question' || 'faq' || 'help' => kColorPrimary,
    _ => kColorInfo,
  };

  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    final header = Row(
      children: [
        if (b.foldable)
          Icon(
            _open ? Icons.expand_more : Icons.chevron_right,
            size: 16,
            color: _accent,
          )
        else
          Icon(Icons.info_outline, size: 16, color: _accent),
        const SizedBox(width: kSpaceSm),
        Expanded(
          child: Text(
            b.title,
            style: nxBody().copyWith(
              color: _accent,
              fontWeight: kWeightSemiBold,
            ),
          ),
        ),
      ],
    );
    return Container(
      margin: const EdgeInsets.symmetric(vertical: kSpaceSm),
      padding: const EdgeInsets.all(kSpaceMd),
      decoration: BoxDecoration(
        color: _accent.withValues(alpha: 0.08),
        borderRadius: kRadiusDefault,
        border: Border(left: BorderSide(color: _accent, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (b.foldable)
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                mouseCursor: kNxClickable,
                onTap: () => setState(() => _open = !_open),
                child: header,
              ),
            )
          else
            header,
          if (_open && b.body.trim().isNotEmpty) ...[
            const SizedBox(height: kSpaceSm),
            _Markdown(
              text: b.body,
              onWikiLink: widget.onWikiLink,
              isResolved: widget.isResolved,
            ),
          ],
        ],
      ),
    );
  }
}
