// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/domain/line_diff.dart';
import 'package:nyrex/modules/notes/domain/wikilinks.dart';
import 'package:nyrex/modules/notes/presentation/widgets/markdown_edits.dart';

Note _note(String id, String title, {int minutesAgo = 0}) {
  final t = DateTime(2026, 12, 8, 12).subtract(Duration(minutes: minutesAgo));
  return Note(id: id, title: title, content: '', createdAt: t, updatedAt: t);
}

TextEditingValue _at(String text, [int? caret]) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: caret ?? text.length),
);

void main() {
  group('wikilinks (D-030)', () {
    test('extracts distinct targets, aliases ignored', () {
      expect(
        extractLinkTitles('See [[Plan]], [[plan|the plan]] and [[ Ideas ]].'),
        ['Plan', 'Ideas'],
      );
    });

    test('resolves case-insensitively; newest wins on duplicates', () {
      final notes = [
        _note('old', 'Plan', minutesAgo: 10),
        _note('new', 'plan'),
        _note('x', 'Other'),
      ];
      expect(resolveWikiLink('PLAN', notes)?.id, 'new');
      expect(resolveWikiLink('Missing', notes), isNull);
    });

    test('rename rewrites links and keeps aliases', () {
      expect(
        renameWikiLinks(
          '[[plan]] · [[Plan|p]] · [[Planet]]',
          'Plan',
          'Roadmap',
        ),
        '[[Roadmap]] · [[Roadmap|p]] · [[Planet]]',
      );
    });
  });

  test('line diff marks added and removed lines (D-031)', () {
    final d = diffLines('a\nb\nc', 'a\nc\nd');
    expect(d.map((l) => '${l.kind.name}:${l.text}'), [
      'same:a',
      'removed:b',
      'same:c',
      'added:d',
    ]);
  });

  group('markdown edits (S3.1)', () {
    test('wrap and unwrap selection', () {
      const v = TextEditingValue(
        text: 'hello world',
        selection: TextSelection(baseOffset: 6, extentOffset: 11),
      );
      final bold = wrapSelection(v, '**');
      expect(bold.text, 'hello **world**');
      expect(bold.selection.textInside(bold.text), 'world');
      expect(wrapSelection(bold, '**').text, 'hello world');
    });

    test('bold and italic combine and toggle independently', () {
      const v = TextEditingValue(
        text: 'hello world',
        selection: TextSelection(baseOffset: 6, extentOffset: 11),
      );
      final both = wrapSelection(wrapSelection(v, '**'), '*');
      expect(both.text, 'hello ***world***');
      expect(both.selection.textInside(both.text), 'world');
      expect(wrapSelection(both, '*').text, 'hello **world**');
      expect(wrapSelection(both, '**').text, 'hello *world*');
      final italic = wrapSelection(v, '*');
      expect(wrapSelection(italic, '**').text, 'hello ***world***');
    });

    test('heading toggles on the selected line', () {
      final v = _at('one\ntwo', 5);
      final h2 = setHeading(v, 2);
      expect(h2.text, 'one\n## two');
      expect(setHeading(h2, 1).text, 'one\n# two');
      expect(setHeading(setHeading(h2, 1), 1).text, 'one\ntwo');
    });

    test('slash item replaces the command; blocks start on a new line', () {
      final callout = kSlashItems.firstWhere((i) => i.label == 'Callout');
      final atStart = applySlashItem(_at('/call'), callout);
      expect(atStart.text, '> [!note] Title\n> ');
      expect(atStart.selection.baseOffset, atStart.text.length);
      final inline = applySlashItem(_at('text /h1'), kSlashItems.first);
      expect(inline.text, 'text \n# ');
    });

    test('slash query only after a space or at line start', () {
      expect(
        slashQueryPattern.hasMatch(textBeforeCaretOnLine(_at('a /co'))),
        isTrue,
      );
      expect(
        slashQueryPattern.hasMatch(textBeforeCaretOnLine(_at('a/b'))),
        isFalse,
      );
    });

    test('[[ completion closes the link and reuses an existing ]]', () {
      expect(applyWikiCompletion(_at('see [[pl'), 'Plan').text, 'see [[Plan]]');
      final v = _at('see [[pl]] after', 8);
      final done = applyWikiCompletion(v, 'Plan');
      expect(done.text, 'see [[Plan]] after');
      expect(done.selection.baseOffset, 12);
    });
  });
}
