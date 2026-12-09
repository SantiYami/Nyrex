// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxMenuItem / NxMenuHeader — popup menu entries (D-053).
///
/// Drop-in replacements for `PopupMenuItem` / `CheckedPopupMenuItem` and
/// disabled caption items. The hover/press highlight is inset from the menu
/// edge and rounded, with a small gap between items, instead of the stock
/// full-bleed rectangle that makes adjacent items look glued together.
library;

import 'package:flutter/material.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

/// Height of a menu row, including its inset.
const double kMenuItemHeight = 36;

/// A selectable popup menu row. Set [checked] to show a leading check
/// column (as in `CheckedPopupMenuItem`); leave it null for plain rows.
class NxMenuItem<T> extends PopupMenuEntry<T> {
  const NxMenuItem({
    super.key,
    required this.value,
    required this.child,
    this.checked,
    this.enabled = true,
    this.destructive = false,
  });

  final T value;
  final Widget child;
  final bool? checked;
  final bool enabled;

  /// Paints the label in the error color (delete, reset, ...).
  final bool destructive;

  @override
  double get height => kMenuItemHeight;

  @override
  bool represents(T? value) => value == this.value;

  @override
  State<NxMenuItem<T>> createState() => _NxMenuItemState<T>();
}

class _NxMenuItemState<T> extends State<NxMenuItem<T>> {
  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final checked = widget.checked;
    final color = !widget.enabled
        ? c.textLow
        : widget.destructive
        ? kColorError
        : checked == true
        ? kColorAccentText
        : c.textHigh;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpaceXs, vertical: 2),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          mouseCursor: widget.enabled ? kNxClickable : SystemMouseCursors.basic,
          borderRadius: kRadiusSm,
          onTap: widget.enabled
              ? () => Navigator.of(context).pop<T>(widget.value)
              : null,
          child: Container(
            height: kMenuItemHeight - 4,
            padding: const EdgeInsets.symmetric(horizontal: kSpaceSm),
            child: Row(
              children: [
                if (checked != null) ...[
                  SizedBox(
                    width: 16,
                    child: checked
                        ? const Icon(
                            Icons.check,
                            size: 14,
                            color: kColorAccentText,
                          )
                        : null,
                  ),
                  const SizedBox(width: kSpaceSm),
                ],
                Flexible(
                  child: DefaultTextStyle.merge(
                    style: nxBody().copyWith(color: color),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    child: widget.child,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Non-interactive caption that groups the rows below it ("PRIORITY").
class NxMenuHeader<T> extends PopupMenuEntry<T> {
  const NxMenuHeader(this.label, {super.key});

  final String label;

  @override
  double get height => 28;

  @override
  bool represents(T? value) => false;

  @override
  State<NxMenuHeader<T>> createState() => _NxMenuHeaderState<T>();
}

class _NxMenuHeaderState<T> extends State<NxMenuHeader<T>> {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.height,
      alignment: Alignment.bottomLeft,
      padding: const EdgeInsets.fromLTRB(
        kSpaceMd,
        kSpaceSm,
        kSpaceMd,
        kSpaceXs,
      ),
      child: Text(
        widget.label.toUpperCase(),
        style: nxMonoCap().copyWith(color: NxColors.of(context).textLow),
      ),
    );
  }
}
