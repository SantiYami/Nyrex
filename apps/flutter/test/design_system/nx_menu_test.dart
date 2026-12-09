// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

void main() {
  Future<void> openMenu(WidgetTester t, ValueChanged<String> onSelected) async {
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(NyrexThemeVariant.dark),
        home: Scaffold(
          body: PopupMenuButton<String>(
            onSelected: onSelected,
            itemBuilder: (_) => const [
              NxMenuHeader('GROUP'),
              NxMenuItem(value: 'a', checked: true, child: Text('Alpha')),
              NxMenuItem(value: 'b', checked: false, child: Text('Beta')),
              NxMenuItem(value: 'c', enabled: false, child: Text('Gamma')),
            ],
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
  }

  testWidgets('selecting an item pops its value', (t) async {
    String? picked;
    await openMenu(t, (v) => picked = v);
    expect(find.text('GROUP'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
    await t.tap(find.text('Beta'));
    await t.pumpAndSettle();
    expect(picked, 'b');
  });

  testWidgets('disabled item and header do not select', (t) async {
    String? picked;
    await openMenu(t, (v) => picked = v);
    await t.tap(find.text('Gamma'));
    await t.tap(find.text('GROUP'));
    await t.pumpAndSettle();
    expect(picked, isNull);
  });

  testWidgets('enabled item shows the click cursor', (t) async {
    await openMenu(t, (_) {});
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: t.getCenter(find.text('Alpha')));
    await t.pump();
    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.click,
    );
    await mouse.removePointer();
  });
}
