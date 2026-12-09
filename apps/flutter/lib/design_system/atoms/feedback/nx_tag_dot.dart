// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxTagDot — colored dot of a tag (D-025 palette index).
library;

import 'package:flutter/material.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

class NxTagDot extends StatelessWidget {
  const NxTagDot({super.key, required this.colorIndex, this.size = 8});

  final int colorIndex;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: nxTagColor(colorIndex),
      shape: BoxShape.circle,
    ),
  );
}
