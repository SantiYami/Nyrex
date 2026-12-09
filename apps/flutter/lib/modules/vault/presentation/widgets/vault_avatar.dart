// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Square r8 avatar with the domain initial (D-013: no network favicons).
library;

import 'package:flutter/material.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

class VaultAvatar extends StatelessWidget {
  const VaultAvatar({super.key, required this.letter, this.size = 32});

  final String letter;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: kColorPrimarySoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.border),
      ),
      alignment: Alignment.center,
      child: Text(letter, style: nxH3().copyWith(color: kColorAccentText)),
    );
  }
}
