// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxSampleData — development marker for UI that still shows hardcoded data.
///
/// Debug builds only: overlays a small `SAMPLE DATA` tag in a corner of
/// [child] (top-right by default). Release builds return [child] untouched. Remove the
/// wrapper when the area is wired to real data.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

class NxSampleData extends StatelessWidget {
  const NxSampleData({
    super.key,
    required this.child,
    this.enabled = true,
    this.alignment = Alignment.topRight,
  });

  /// Corner for the tag; pick one that doesn't cover controls.
  final Alignment alignment;

  final Widget child;

  /// Lets callers decide per route without changing the widget tree shape.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode || !enabled) return child;
    // The Stack takes the size of [child]; the tag floats over it.
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.all(kSpaceSm),
            child: Align(
              alignment: alignment,
              child: IgnorePointer(
                child: Semantics(
                  label: 'Sample data',
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: kSpaceSm,
                      vertical: kSpaceXs,
                    ),
                    decoration: BoxDecoration(
                      color: kColorWarning.withValues(alpha: 0.15),
                      borderRadius: kRadiusSm,
                      border: Border.all(color: kColorWarning),
                    ),
                    child: Text(
                      'SAMPLE DATA',
                      style: nxMonoCap().copyWith(color: kColorWarning),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
