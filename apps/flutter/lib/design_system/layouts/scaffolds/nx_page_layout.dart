// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxPageLayout — scrolling, horizontally centered content column.
///
/// For single-column pages (Settings and similar forms) that would
/// otherwise hug the left edge and leave empty space on wide windows.
library;

import 'package:flutter/material.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

/// Default readable width of a single-column page.
const double kPageMaxWidth = 760;

/// Centers [children] in a column no wider than [maxWidth] and scrolls
/// vertically. Padding shrinks to [kSpaceLg] on compact widths.
class NxPageLayout extends StatelessWidget {
  const NxPageLayout({
    super.key,
    required this.children,
    this.maxWidth = kPageMaxWidth,
  });

  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final pad = constraints.maxWidth < 600 ? kSpaceLg : kSpace2xl;
        return SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        );
      },
    );
  }
}
