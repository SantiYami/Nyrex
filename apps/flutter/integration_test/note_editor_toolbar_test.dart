// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami
// Floating format toolbar driven like a real mouse (hover, press, hold,
// release). A press on the toolbar must not count as a tap outside the body
// field, or the body unfocuses and the toolbar vanishes before the click.
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/l10n/generated/app_localizations_en.dart';
import 'package:nyrex/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _wait(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 16; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('format toolbar applies with a real mouse click', (t) async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase(NativeDatabase.memory());
    final l10n = AppLocalizationsEn();
    await t.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const NyrexApp(),
      ),
    );
    for (
      var i = 0;
      i < 200 && find.text(l10n.onboardingTitle).evaluate().isEmpty;
      i++
    ) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.text('Start Blank'));
    await _wait(t, 500);
    final f = find.byType(EditableText);
    t.widget<EditableText>(f.at(0)).controller.text = 'correct horse 42';
    t.widget<EditableText>(f.at(1)).controller.text = 'correct horse 42';
    await _wait(t, 200);
    await t.tap(find.text(l10n.wizardActionFinish));
    await _wait(t, 3000);
    await t.sendKeyEvent(LogicalKeyboardKey.digit2);
    await _wait(t, 800);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyN);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await _wait(t, 800);
    final body = find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          (w.decoration?.hintText ?? '').startsWith('Start writing'),
    );
    await t.tap(body);
    await _wait(t, 300);
    final tf = t.widget<TextField>(body);
    tf.controller!.value = const TextEditingValue(
      text: 'hello world foo',
      selection: TextSelection.collapsed(offset: 2),
    );
    tf.onChanged?.call('hello world foo');
    await _wait(t, 300);

    var pos = t.getRect(body).topLeft + const Offset(4, 10);
    var pointer = 60;
    const dev = 7;
    Future<void> send(PointerEvent e) => t.sendEventToBinding(e);
    await send(
      PointerAddedEvent(
        device: dev,
        position: pos,
        kind: PointerDeviceKind.mouse,
      ),
    );
    Future<void> moveTo(Offset to, {int buttons = 0}) async {
      final from = pos;
      for (var i = 1; i <= 8; i++) {
        final next = Offset.lerp(from, to, i / 8)!;
        await send(
          buttons == 0
              ? PointerHoverEvent(
                  device: dev,
                  position: next,
                  delta: next - pos,
                  kind: PointerDeviceKind.mouse,
                )
              : PointerMoveEvent(
                  device: dev,
                  pointer: pointer,
                  position: next,
                  delta: next - pos,
                  buttons: buttons,
                  kind: PointerDeviceKind.mouse,
                ),
        );
        pos = next;
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> down() async {
      pointer++;
      await send(
        PointerDownEvent(
          device: dev,
          pointer: pointer,
          position: pos,
          buttons: kPrimaryMouseButton,
          kind: PointerDeviceKind.mouse,
        ),
      );
    }

    Future<void> up() async {
      await send(
        PointerUpEvent(
          device: dev,
          pointer: pointer,
          position: pos,
          kind: PointerDeviceKind.mouse,
        ),
      );
      await _wait(t, 250);
    }

    // Drag-select "hello world" like a user.
    final r = t.getRect(body);
    await moveTo(Offset(r.left + 1, r.top + 10));
    await down();
    await _wait(t, 50);
    await moveTo(Offset(r.left + 75, r.top + 10), buttons: kPrimaryMouseButton);
    await up();
    expect(
      tf.controller!.selection.textInside(tf.controller!.text),
      'hello world',
    );
    final expected = {
      'Bold': '**hello world** foo',
      'Italic': '***hello world*** foo',
      'Heading 1': '# ***hello world*** foo',
    };
    for (final MapEntry(key: tip, value: text) in expected.entries) {
      final b = find.byTooltip(tip);
      expect(b, findsOneWidget, reason: 'toolbar still open before $tip');
      await moveTo(t.getCenter(b));
      await _wait(t, 150);
      await down();
      await _wait(t, 90);
      await up();
      expect(tf.controller!.text, text);
    }
    await db.close();
  });
}
