// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxAppShell — The immutable three-layer navigation shell.
///
/// Composition: NxIconRail + NxSidebar + Content.
/// Responsive layout built-in (mobile vs desktop).
///
/// The sidebar accepts a [Widget] for modular content that varies
/// per active route.
///
/// Focus mode (`design/navigation.md`): the rail dims to 20%, the sidebar
/// collapses to 48px with an exit button, and screen toolbars hide via
/// [NxFocusModeScope]. Keyboard exit (`Esc`) is handled by the caller.
library;

import 'package:flutter/material.dart';
import 'package:nyrex/design_system/molecules/navigation/nx_focus_mode_scope.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

import 'nx_icon_rail.dart';
import 'nx_sidebar.dart';

class NxAppShell extends StatelessWidget {
  const NxAppShell({
    super.key,
    required this.child,
    required this.railItems,
    this.bottomRailItem,
    this.sidebarContent,
    this.onCommandPaletteRequested,
    this.isFocusMode = false,
    this.onExitFocusMode,
    this.versionLabel = '',
  });

  final Widget child;

  /// Shown at the bottom of the rail (D-019).
  final String versionLabel;
  final List<NxRailItem> railItems;
  final NxRailItem? bottomRailItem;

  /// Module-specific sidebar content widget. When null, no sidebar is shown.
  final Widget? sidebarContent;
  final VoidCallback? onCommandPaletteRequested;
  final bool isFocusMode;

  /// Exit button in the collapsed sidebar strip.
  final VoidCallback? onExitFocusMode;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Scaffold(
      backgroundColor: c.bg0,
      body: NxFocusModeScope(isFocusMode: isFocusMode, child: _buildLayout(c)),
    );
  }

  Widget _buildLayout(NxColors c) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 600;

        if (isMobile) {
          return Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(kSpaceLg),
                  // Focus mode is desktop-only (no Esc, no sidebar).
                  child: NxFocusModeScope(isFocusMode: false, child: child),
                ),
              ),
              Container(
                height: 56,
                decoration: BoxDecoration(
                  color: c.bg1,
                  border: Border(top: BorderSide(color: c.border)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: railItems.take(5).map((e) {
                    return IconButton(
                      icon: Icon(
                        e.icon,
                        color: e.isActive ? kColorPrimary : c.textLow,
                      ),
                      onPressed: e.onTap,
                    );
                  }).toList(),
                ),
              ),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NxIconRail(
              items: railItems,
              bottomItem: bottomRailItem,
              isFocusMode: isFocusMode,
              versionLabel: versionLabel,
            ),
            // Without a sidebar, focus mode still shows the strip so the
            // exit button is always reachable.
            if (sidebarContent != null || isFocusMode)
              NxSidebar(
                collapsed: isFocusMode,
                collapsedChild: _FocusModeStrip(onExit: onExitFocusMode),
                child: sidebarContent ?? const SizedBox.shrink(),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(kSpace2xl),
                child: child,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FocusModeStrip extends StatelessWidget {
  const _FocusModeStrip({this.onExit});

  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Column(
      children: [
        const SizedBox(height: kSpaceLg),
        IconButton(
          tooltip: 'Exit focus mode (Esc)',
          icon: Icon(Icons.close_fullscreen, size: 18, color: c.textMedium),
          onPressed: onExit,
        ),
      ],
    );
  }
}
