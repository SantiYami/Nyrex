// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/providers/focus_mode_provider.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/design_system/organisms/organisms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/l10n/generated/app_localizations_en.dart';
import 'package:nyrex/main.dart';
import 'package:nyrex/modules/home/presentation/pages/home_dashboard_page.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // No network in tests: don't fetch Google Fonts.
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'nyrex',
      packageName: 'nyrex',
      version: '0.1.0',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  /// Real async work (DB, Argon2 isolate) runs outside the fake clock. Pump a
  /// bounded number of frames: pages have looping animations, so
  /// pumpAndSettle would never return.
  Future<void> settle(WidgetTester tester, {int frames = 10}) async {
    for (var i = 0; i < frames; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('first run lands on onboarding', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const NyrexApp(),
      ),
    );
    await settle(tester);

    expect(find.text(AppLocalizationsEn().onboardingTitle), findsOneWidget);
    expect(find.textContaining('v0.1.0'), findsOneWidget);
  });

  testWidgets('Start Blank runs only the master password step', (tester) async {
    // Desktop window: Home is laid out for >= 1024 px.
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final l10n = AppLocalizationsEn();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const NyrexApp(),
      ),
    );
    await settle(tester);

    await tester.tap(find.text(l10n.onboardingStartBlank));
    await settle(tester, frames: 3);
    expect(find.text(l10n.wizardPasswordTitle), findsOneWidget);
    expect(find.text(l10n.wizardPasswordWarning), findsOneWidget);

    final fields = find.byType(EditableText);
    await tester.enterText(fields.at(0), 'correct horse 42');
    await tester.enterText(fields.at(1), 'correct horse 42');
    await tester.tap(find.text(l10n.wizardActionFinish));
    // Argon2id runs in an isolate.
    await settle(tester, frames: 40);

    expect(find.byType(HomeDashboardPage), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeDashboardPage)),
    );
    expect(container.read(workspaceLockStateProvider), isNotNull);
    expect(await tester.runAsync(db.getActiveVaultTags), hasLength(3));

    // Focus mode (design/navigation.md): Ctrl+Shift+F collapses the sidebar
    // to 48 px and dims the rail; Esc restores it.
    double sidebarWidth() => tester.getSize(find.byType(NxSidebar)).width;
    double railOpacity() => tester
        .widget<AnimatedOpacity>(
          find
              .descendant(
                of: find.byType(NxIconRail),
                matching: find.byType(AnimatedOpacity),
              )
              .first, // the rail's own dimming wraps the items' press feedback
        )
        .opacity;
    expect(sidebarWidth(), kSidebarWidth);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester, frames: 3);
    expect(container.read(focusModeProvider), isTrue);
    expect(sidebarWidth(), kSidebarCollapsedWidth);
    expect(railOpacity(), 0.2);
    expect(find.byTooltip('Exit focus mode (Esc)'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester, frames: 3);
    expect(container.read(focusModeProvider), isFalse);
    expect(sidebarWidth(), kSidebarWidth);
    expect(railOpacity(), 1.0);

    // The strip button also exits.
    container.read(focusModeProvider.notifier).enable();
    await settle(tester, frames: 3);
    await tester.tap(find.byTooltip('Exit focus mode (Esc)'));
    await settle(tester, frames: 3);
    expect(container.read(focusModeProvider), isFalse);
  });
}
