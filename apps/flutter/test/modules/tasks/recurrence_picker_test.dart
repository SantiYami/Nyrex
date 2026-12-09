// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/recurrence_picker.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('presets, weekdays and live preview (§3.5)', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    RecurrenceChoice? result;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await showRecurrencePicker(
                context,
                // Tuesday.
                start: DateTime(2026, 12, 8),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Default: weekly on the start weekday.
    expect(
      tester.widget<Text>(find.byKey(const Key('recurrence-preview'))).data,
      'Next 3: Dec 15 · Dec 22 · Dec 29',
    );

    await tester.tap(find.text('Weekdays'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('recurrence-preview'))).data,
      'Next 3: Dec 9 · Dec 10 · Dec 11',
    );

    await tester.tap(find.text('Monthly'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('recurrence-interval')), '3');
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('recurrence-preview'))).data,
      'Next 3: Mar 8, 2027 · Jun 8, 2027 · Sep 8, 2027',
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(result?.rule?.freq, RecurrenceFreq.monthly);
    expect(result?.rule?.interval, 3);
  });
}
