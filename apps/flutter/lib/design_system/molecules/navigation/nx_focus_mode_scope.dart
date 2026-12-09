// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxFocusModeScope — tells descendants whether focus mode is on.
///
/// Provided by `NxAppShell`. Toolbars (e.g. `NxSectionHeader` actions) hide
/// while it is on (`design/navigation.md` — Focus Mode).
library;

import 'package:flutter/widgets.dart';

class NxFocusModeScope extends InheritedWidget {
  const NxFocusModeScope({
    super.key,
    required this.isFocusMode,
    required super.child,
  });

  final bool isFocusMode;

  /// Whether focus mode is on; `false` outside the shell.
  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NxFocusModeScope>()
          ?.isFocusMode ??
      false;

  @override
  bool updateShouldNotify(NxFocusModeScope oldWidget) =>
      isFocusMode != oldWidget.isFocusMode;
}
