// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

Widget _host(VoidCallback? onTap) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(
    child: NxPressable(
      onTap: onTap,
      child: const SizedBox(width: 80, height: 40, child: Text('Go')),
    ),
  ),
);

double _scale(WidgetTester t) =>
    t.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

double _opacity(WidgetTester t) =>
    t.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;

void main() {
  testWidgets('tap runs the action and a quick click is visible', (t) async {
    var taps = 0;
    await t.pumpWidget(_host(() => taps++));

    final gesture = await t.startGesture(t.getCenter(find.text('Go')));
    await t.pump();
    expect(_scale(t), kPressScale);
    expect(_opacity(t), kPressOpacity);

    await gesture.up();
    await t.pump();
    expect(taps, 1);
    // Held for the minimum press time even after an instant release.
    expect(_scale(t), kPressScale);

    await t.pump(kDurationFast);
    expect(_scale(t), 1);
    expect(_opacity(t), 1);
  });

  testWidgets('enabled shows the click cursor', (t) async {
    await t.pumpWidget(_host(() {}));
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: t.getCenter(find.text('Go')));
    await t.pump();
    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.click,
    );
    await mouse.removePointer();
  });

  testWidgets('disabled gives no feedback and no click cursor', (t) async {
    await t.pumpWidget(_host(null));
    final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: t.getCenter(find.text('Go')));
    await t.pump();
    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      isNot(SystemMouseCursors.click),
    );
    await mouse.removePointer();

    final gesture = await t.startGesture(t.getCenter(find.text('Go')));
    await t.pump();
    expect(_scale(t), 1);
    await gesture.up();
  });
}
