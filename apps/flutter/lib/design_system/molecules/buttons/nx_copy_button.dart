// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxCopyButton — small secondary button that confirms a copy
/// (`design/components.md`): on press the border and text turn teal and the
/// label reads `Copied` for 2 s.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

class NxCopyButton extends StatefulWidget {
  const NxCopyButton({
    super.key,
    required this.onCopy,
    this.label = 'Copy',
    this.icon = Icons.copy_rounded,
    this.tooltip,
  });

  /// Performs the copy. The feedback starts once it completes.
  final Future<void> Function() onCopy;
  final String label;
  final IconData icon;
  final String? tooltip;

  @override
  State<NxCopyButton> createState() => _NxCopyButtonState();
}

class _NxCopyButtonState extends State<NxCopyButton> {
  static const _feedback = Duration(seconds: 2);
  Timer? _timer;
  bool _copied = false;

  Future<void> _press() async {
    await widget.onCopy();
    if (!mounted) return;
    setState(() => _copied = true);
    _timer?.cancel();
    _timer = Timer(_feedback, () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final color = _copied ? kColorConfirmation : c.textMedium;
    final button = Semantics(
      button: true,
      label: _copied ? 'Copied' : widget.label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          mouseCursor: kNxClickable,
          onTap: _press,
          borderRadius: kRadiusDefault,
          child: AnimatedContainer(
            duration: kDurationFast,
            height: 28,
            padding: const EdgeInsets.symmetric(horizontal: kSpaceSm),
            decoration: BoxDecoration(
              color: c.bg2,
              borderRadius: kRadiusDefault,
              border: Border.all(
                color: _copied ? kColorConfirmation : c.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _copied ? Icons.check_rounded : widget.icon,
                  size: 14,
                  color: color,
                ),
                const SizedBox(width: kSpaceXs),
                Text(
                  _copied ? 'Copied' : widget.label,
                  style: nxCaption().copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final tooltip = widget.tooltip;
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}
