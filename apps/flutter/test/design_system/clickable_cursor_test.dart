// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

// D-052: every clickable shows the click cursor on desktop. Flutter's
// Material default keeps the arrow on native platforms, so the theme and
// the InkWell sites set it explicitly.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/design_system/molecules/menus/nx_menu.dart';
import 'package:nyrex/design_system/molecules/navigation/nx_nav_group.dart';
import 'package:nyrex/design_system/organisms/navigation/nx_sidebar.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

Future<MouseCursor?> _cursorOver(
  WidgetTester t,
  Widget body,
  Finder target,
) async {
  await t.pumpWidget(
    MaterialApp(
      theme: AppTheme.of(NyrexThemeVariant.dark),
      home: Scaffold(body: body),
    ),
  );
  final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: t.getCenter(target));
  await t.pump();
  // Test mice are device 1.
  final cursor = RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(
    1,
  );
  await mouse.removePointer();
  await t.pumpWidget(const SizedBox());
  return cursor;
}

void main() {
  final cases = <String, (Widget, Finder)>{
    'sidebar item': (
      Row(
        children: [
          NxSidebar(
            child: NxNavGroup(
              title: 'Types',
              items: [NxNavItem(label: 'All', onTap: () {})],
            ),
          ),
        ],
      ),
      find.text('All'),
    ),
    'icon button': (
      IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
      find.byIcon(Icons.add),
    ),
    'popup menu': (
      PopupMenuButton<int>(
        icon: const Icon(Icons.more_horiz),
        itemBuilder: (_) => const [NxMenuItem(value: 1, child: Text('A'))],
      ),
      find.byIcon(Icons.more_horiz),
    ),
    'text button': (
      TextButton(onPressed: () {}, child: const Text('Import')),
      find.text('Import'),
    ),
    'list tile': (
      ListTile(title: const Text('Row'), onTap: () {}),
      find.text('Row'),
    ),
    'checkbox': (
      Center(child: Checkbox(value: false, onChanged: (_) {})),
      find.byType(Checkbox),
    ),
  };

  for (final MapEntry(key: name, value: (body, target)) in cases.entries) {
    testWidgets('$name shows the click cursor', (t) async {
      expect(await _cursorOver(t, body, target), SystemMouseCursors.click);
    });
  }

  testWidgets('a disabled button keeps the arrow', (t) async {
    final cursor = await _cursorOver(
      t,
      const TextButton(onPressed: null, child: Text('Off')),
      find.text('Off'),
    );
    expect(cursor, SystemMouseCursors.basic);
  });
}
