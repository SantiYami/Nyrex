// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Strength bar + label under a new master password field.
library;

import 'package:flutter/material.dart';
import 'package:nyrex/core/security/domain/password_strength.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final text = controller.text;
        final strength = estimatePasswordStrength(text);
        final (label, color) = switch (strength) {
          PasswordStrength.weak => ('Weak', kColorError),
          PasswordStrength.fair => ('Fair', kColorWarning),
          PasswordStrength.good => ('Good', kColorPrimary),
          PasswordStrength.strong => ('Strong', kColorSuccess),
        };
        final value = text.isEmpty ? 0.0 : (strength.index + 1) / 4;
        return Row(
          children: [
            Expanded(
              child: NxProgressBar(value: value, color: color),
            ),
            const SizedBox(width: kSpaceMd),
            SizedBox(
              width: 48,
              child: Text(
                text.isEmpty ? '' : label,
                textAlign: TextAlign.end,
                style: nxCaption().copyWith(
                  color: text.isEmpty ? c.textLow : color,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
