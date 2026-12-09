// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/notes/presentation/widgets/note_reading_view.dart';

void main() {
  setUpAll(() => nxUseGoogleFonts = false);

  Future<List<String>> pump(WidgetTester tester, String md) async {
    final tapped = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(NyrexThemeVariant.dark),
        home: Scaffold(
          body: SingleChildScrollView(
            child: NoteReadingView(
              content: md,
              onWikiLink: tapped.add,
              isResolved: (t) => t == 'Known',
            ),
          ),
        ),
      ),
    );
    return tapped;
  }

  /// The span whose text is exactly [text], with its inherited style
  /// merged (reading view text is selectable: `SelectableText.rich`).
  TextStyle? styleOf(WidgetTester tester, String text) {
    TextStyle? found;
    void visit(InlineSpan s, TextStyle? inherited) {
      if (found != null || s is! TextSpan) return;
      final style = inherited?.merge(s.style) ?? s.style;
      if (s.text == text) {
        found = style;
        return;
      }
      for (final c in s.children ?? const <InlineSpan>[]) {
        visit(c, style);
      }
    }

    for (final w in tester.widgetList<SelectableText>(
      find.byType(SelectableText),
    )) {
      if (w.textSpan case final span?) visit(span, w.style);
    }
    return found;
  }

  testWidgets('headings use the editor sizes', (tester) async {
    await pump(tester, '# Big\n\n## **Bold** heading\n\nbody');
    expect(styleOf(tester, 'Big')?.fontSize, 24);
    // Bold inside a heading keeps the heading size.
    expect(styleOf(tester, 'Bold')?.fontSize, 20);
  });

  testWidgets('wikilinks: resolved teal, unresolved dimmed (D-030)', (
    tester,
  ) async {
    await pump(tester, 'See [[Known]] and [[Missing|alias]].');
    expect(styleOf(tester, 'Known')?.color, kColorConfirmation);
    final missing = styleOf(tester, 'alias');
    expect(missing, isNotNull);
    expect(missing!.color, isNot(kColorConfirmation));
  });

  testWidgets('callout shows its title; a folded toggle hides the body', (
    tester,
  ) async {
    await pump(
      tester,
      '> [!tip] Remember\n> backups\n\n> [!note]- Folded\n> hidden',
    );
    expect(find.text('Remember'), findsOneWidget);
    expect(find.textContaining('backups', findRichText: true), findsWidgets);
    expect(find.text('Folded'), findsOneWidget);
    expect(find.textContaining('hidden', findRichText: true), findsNothing);
    await tester.tap(find.text('Folded'));
    await tester.pump();
    expect(find.textContaining('hidden', findRichText: true), findsWidgets);
  });
}
