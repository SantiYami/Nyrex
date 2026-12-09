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

class NxAppShell extends StatefulWidget {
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
    this.location,
  });

  final Widget child;

  /// Shown at the bottom of the rail (D-019).
  final String versionLabel;
  final List<NxRailItem> railItems;

  /// Bottom of the rail on desktop; the drawer header on mobile (D-021).
  final NxRailItem? bottomRailItem;

  /// Module-specific sidebar content widget. When null, no sidebar is shown.
  /// On mobile it lives in the slide-out drawer.
  final Widget? sidebarContent;
  final VoidCallback? onCommandPaletteRequested;
  final bool isFocusMode;

  /// Exit button in the collapsed sidebar strip.
  final VoidCallback? onExitFocusMode;

  /// Current route; a change closes the mobile drawer.
  final String? location;

  @override
  State<NxAppShell> createState() => _NxAppShellState();
}

class _NxAppShellState extends State<NxAppShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  static const double _mobileBreakpoint = 600;

  @override
  void didUpdateWidget(NxAppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.location != oldWidget.location &&
        (_scaffoldKey.currentState?.isDrawerOpen ?? false)) {
      _scaffoldKey.currentState?.closeDrawer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final isMobile = MediaQuery.sizeOf(context).width < _mobileBreakpoint;
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: c.bg0,
      drawer: isMobile ? _buildDrawer(c) : null,
      body: NxFocusModeScope(
        isFocusMode: widget.isFocusMode,
        child: isMobile ? _buildMobile(c) : _buildDesktop(),
      ),
    );
  }

  /// Mobile (`design/navigation.md`): hamburger + content + bottom tab bar,
  /// inside the safe area. The sidebar is a slide-out drawer.
  Widget _buildMobile(NxColors c) {
    return SafeArea(
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: kSpaceXs),
              child: IconButton(
                tooltip: 'Menu',
                icon: Icon(Icons.menu, color: c.textMedium),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                kSpaceLg,
                0,
                kSpaceLg,
                kSpaceLg,
              ),
              // Focus mode is desktop-only (no Esc, no sidebar).
              child: NxFocusModeScope(isFocusMode: false, child: widget.child),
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
              children: widget.railItems.take(5).map((e) {
                return IconButton(
                  tooltip: e.label,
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
      ),
    );
  }

  /// Full-height `bg-1` drawer; Settings sits in its header (D-021).
  Widget _buildDrawer(NxColors c) {
    final settings = widget.bottomRailItem;
    return Drawer(
      backgroundColor: c.bg1,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kSpaceLg,
                kSpaceSm,
                kSpaceXs,
                kSpaceSm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.versionLabel.isEmpty
                          ? 'Nyrex'
                          : 'Nyrex ${widget.versionLabel}',
                      style: TextStyle(color: c.textLow, fontSize: 12),
                    ),
                  ),
                  if (settings != null)
                    IconButton(
                      tooltip: settings.label,
                      icon: Icon(
                        settings.icon,
                        color: settings.isActive ? kColorPrimary : c.textMedium,
                      ),
                      onPressed: () {
                        _scaffoldKey.currentState?.closeDrawer();
                        settings.onTap();
                      },
                    ),
                ],
              ),
            ),
            Divider(height: 1, color: c.divider),
            Expanded(child: widget.sidebarContent ?? const SizedBox.shrink()),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktop() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NxIconRail(
          items: widget.railItems,
          bottomItem: widget.bottomRailItem,
          isFocusMode: widget.isFocusMode,
          versionLabel: widget.versionLabel,
        ),
        // Without a sidebar, focus mode still shows the strip so the
        // exit button is always reachable.
        if (widget.sidebarContent != null || widget.isFocusMode)
          NxSidebar(
            collapsed: widget.isFocusMode,
            collapsedChild: _FocusModeStrip(onExit: widget.onExitFocusMode),
            child: widget.sidebarContent ?? const SizedBox.shrink(),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(kSpace2xl),
            child: widget.child,
          ),
        ),
      ],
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
