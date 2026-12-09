// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/design_system/organisms/organisms.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

void main() {
  setUpAll(() => nxUseGoogleFonts = false);

  Future<NxConflictChoice?> open(
    WidgetTester tester, {
    required int remaining,
    required Future<void> Function() act,
    bool remoteDeleted = false,
  }) async {
    NxConflictChoice? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(NyrexThemeVariant.dark),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showNxConflictModal(
              context,
              module: 'Notes',
              title: 'Trip plan',
              local: NxConflictVersion(
                updatedAt: DateTime.now(),
                deleted: false,
              ),
              remote: NxConflictVersion(
                updatedAt: DateTime.now(),
                deleted: remoteDeleted,
              ),
              remaining: remaining,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await act();
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('one conflict: copy, sides and Keep local (D-042)', (
    tester,
  ) async {
    final choice = await open(
      tester,
      remaining: 0,
      remoteDeleted: true,
      act: () async {
        expect(
          find.text(
            "There's a change on another device. What do you want to keep?",
          ),
          findsOneWidget,
        );
        expect(find.text('NOTES'), findsOneWidget);
        expect(find.text('Trip plan'), findsOneWidget);
        expect(find.textContaining('This device · '), findsOneWidget);
        expect(find.text('Other device · Deleted'), findsOneWidget);
        expect(find.textContaining('Apply to the remaining'), findsNothing);
        await tester.tap(find.text('Keep local'));
      },
    );
    expect(choice, (keepLocal: true, applyToRest: false));
  });

  testWidgets('several: Use remote applied to the remaining ones', (
    tester,
  ) async {
    final choice = await open(
      tester,
      remaining: 2,
      act: () async {
        await tester.tap(find.text('Apply to the remaining 2'));
        await tester.pump();
        await tester.tap(find.text('Use remote'));
      },
    );
    expect(choice, (keepLocal: false, applyToRest: true));
  });
}
