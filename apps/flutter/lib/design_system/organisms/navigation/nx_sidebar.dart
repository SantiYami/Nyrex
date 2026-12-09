// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxSidebar — 200px module navigation panel.
///
/// Accepts a [child] widget for modular sidebar content that varies
/// per active route (Home, Notes, Vault, Tasks, etc.).
///
/// The sidebar itself provides the container styling (bg-1, right border,
/// 200px width). Module-specific sidebars compose their own content.
///
/// In focus mode (`design/navigation.md`) it collapses to
/// [kSidebarCollapsedWidth] and shows [collapsedChild] instead.
library;

import 'package:flutter/material.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

class NxSidebar extends StatelessWidget {
  const NxSidebar({
    super.key,
    required this.child,
    this.width = kSidebarWidth,
    this.collapsed = false,
    this.collapsedChild,
  });

  /// Module-specific sidebar content widget.
  final Widget child;

  /// Width of the sidebar. Defaults to [kSidebarWidth] (200px).
  final double width;

  /// Collapses the sidebar to [kSidebarCollapsedWidth] (focus mode).
  final bool collapsed;

  /// Content of the collapsed strip (e.g. the exit-focus button).
  final Widget? collapsedChild;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedContainer(
      duration: reduceMotion ? Duration.zero : kDurationDefault,
      curve: Curves.easeInOut,
      width: collapsed ? kSidebarCollapsedWidth : width,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: c.bg1,
        border: Border(right: BorderSide(color: c.divider, width: 1)),
      ),
      child: collapsed
          ? (collapsedChild ?? const SizedBox.shrink())
          // Keep the full layout while the width animates; the container clips.
          : OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: width,
              maxWidth: width,
              child: child,
            ),
    );
  }
}
