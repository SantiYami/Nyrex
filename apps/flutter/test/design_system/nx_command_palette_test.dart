// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/design_system/organisms/organisms.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';
import 'package:nyrex/design_system/tokens/typography.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';

void main() {
  setUpAll(() => nxUseGoogleFonts = false);

  late List<String> selected;

  List<NxCommandResult> search(String query) {
    final all = [
      for (final (title, group) in [
        ('Notes', 'MODULES'),
        ('Vault', 'MODULES'),
        ('Lock Workspace', 'QUICK ACTIONS'),
        ('GitHub', 'RESULTS · VAULT'),
      ])
        NxCommandResult(
          title: title,
          icon: Icons.circle,
          group: group,
          onSelected: () => selected.add(title),
        ),
    ];
    final q = query.toLowerCase();
    return all.where((r) => r.title.toLowerCase().contains(q)).toList();
  }

  Future<void> open(WidgetTester tester) async {
    selected = [];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(NyrexThemeVariant.dark),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => NxCommandPalette.show(
                context,
                builder: (_) => NxCommandPalette(search: search),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows groups and filters while typing', (tester) async {
    await open(tester);
    expect(find.text('MODULES'), findsOneWidget);
    expect(find.text('QUICK ACTIONS'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'git');
    await tester.pump();

    expect(find.text('MODULES'), findsNothing);
    expect(find.text('RESULTS · VAULT'), findsOneWidget);
  });

  testWidgets('arrow keys move the selection and Enter runs it', (
    tester,
  ) async {
    await open(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(selected, ['Lock Workspace']);
    expect(find.byType(NxCommandPalette), findsNothing);
  });

  testWidgets('selection wraps around and resets when the query changes', (
    tester,
  ) async {
    await open(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp); // wraps to last
    await tester.enterText(find.byType(TextField), 'o'); // resets to first
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(selected, ['Notes']);
  });

  testWidgets('no match shows the empty state', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();

    expect(find.byIcon(Icons.search_off), findsOneWidget);
  });
}
