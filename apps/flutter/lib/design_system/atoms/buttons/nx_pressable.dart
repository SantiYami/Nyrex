// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxPressable — the shared tap target for custom clickable widgets (D-052).
///
/// - Pointer cursor: `click` while [onTap] is set; otherwise the parent decides.
/// - Press feedback: on pointer down the child scales to [kPressScale] and dims
///   to [kPressOpacity] at once, and stays pressed at least [kDurationFast], so
///   even a quick click is visible. Reduced motion keeps only the dimming.
///
/// Material rows that already use `InkWell` keep their ripple instead.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:nyrex/design_system/tokens/tokens.dart';

/// Scale of a pressed control.
const double kPressScale = 0.97;

/// Opacity of a pressed control.
const double kPressOpacity = 0.8;

class NxPressable extends StatefulWidget {
  const NxPressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = kPressScale,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;

  /// Null disables the target (no cursor, no feedback).
  final VoidCallback? onTap;

  /// Pressed scale; use 1 for large surfaces (cards) to only dim them.
  final double scale;
  final HitTestBehavior behavior;

  @override
  State<NxPressable> createState() => _NxPressableState();
}

class _NxPressableState extends State<NxPressable> {
  bool _pressed = false;
  DateTime? _downAt;
  Timer? _release;

  bool get _enabled => widget.onTap != null;

  void _down() {
    if (!_enabled) return;
    _release?.cancel();
    _downAt = DateTime.now();
    setState(() => _pressed = true);
  }

  void _up() {
    if (!_pressed) return;
    final held = DateTime.now().difference(_downAt ?? DateTime.now());
    final remaining = kDurationFast - held;
    _release?.cancel();
    if (remaining <= Duration.zero) {
      setState(() => _pressed = false);
    } else {
      _release = Timer(remaining, () {
        if (mounted) setState(() => _pressed = false);
      });
    }
  }

  @override
  void didUpdateWidget(NxPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_enabled && _pressed) {
      _release?.cancel();
      _pressed = false;
    }
  }

  @override
  void dispose() {
    _release?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = reduceMotion ? Duration.zero : kDurationFast;

    Widget child = AnimatedOpacity(
      opacity: _pressed ? kPressOpacity : 1,
      duration: duration,
      curve: kCurveEmphasized,
      child: widget.child,
    );
    if (!reduceMotion && widget.scale != 1) {
      child = AnimatedScale(
        scale: _pressed ? widget.scale : 1,
        duration: duration,
        curve: kCurveEmphasized,
        child: child,
      );
    }

    return MouseRegion(
      cursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
      child: Listener(
        // Raw pointer events: the press shows on pointer down, before the
        // tap recognizer decides.
        onPointerDown: (_) => _down(),
        onPointerUp: (_) => _up(),
        onPointerCancel: (_) => _up(),
        child: GestureDetector(
          behavior: widget.behavior,
          onTap: widget.onTap,
          onTapCancel: _up,
          child: child,
        ),
      ),
    );
  }
}
