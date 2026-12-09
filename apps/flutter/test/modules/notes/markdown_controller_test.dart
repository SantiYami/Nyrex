// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/notes/presentation/widgets/markdown_controller.dart';

void main() {
  Future<List<TextSpan>> spansFor(WidgetTester t, String text) async {
    late TextSpan root;
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(NyrexThemeVariant.dark),
        home: Builder(
          builder: (context) {
            root = MarkdownEditingController(
              text: text,
            ).buildTextSpan(context: context, withComposing: false);
            return const SizedBox();
          },
        ),
      ),
    );
    final out = <TextSpan>[];
    root.visitChildren((s) {
      if (s is TextSpan && s.text != null) out.add(s);
      return true;
    });
    return out;
  }

  testWidgets('text is never changed', (t) async {
    const text = 'a `b` c\n```\nx\n```\n| h | i |\n|---|---|\n| 1 | 2 |';
    final spans = await spansFor(t, text);
    expect(spans.map((s) => s.text).join(), text);
  });

  testWidgets('code has no background so the caret stays visible', (t) async {
    final spans = await spansFor(t, 'a `code` b\n```\nfinal x = 1;\n```');
    final code = spans.where((s) => s.style?.fontFamily == kFontFamilyMono);
    expect(code, isNotEmpty);
    for (final s in code) {
      expect(s.style?.backgroundColor, isNull, reason: '"${s.text}"');
    }
  });

  testWidgets('table rows render in mono with dimmed pipes', (t) async {
    final spans = await spansFor(t, '| Name | Qty |\n|---|---|\n| A | 3 |');
    final pipes = spans.where((s) => s.text == '|');
    expect(pipes, isNotEmpty);
    final cell = spans.firstWhere((s) => s.text!.contains('Name'));
    expect(cell.style?.fontFamily, kFontFamilyMono);
    expect(pipes.first.style?.color, isNot(cell.style?.color));
  });
}
