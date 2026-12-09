// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxMoneyDisplay — financial amount renderer for Nyrex.
///
/// Uses JetBrains Mono with tabular figures. Amounts are integer minor units
/// + ISO currency code (`modules/finance.md` §1); formatting is
/// locale-aware via `intl`. Color changes based on semantic state:
///   normal (text-1), positive (success), caution (warning), deficit (error).
///
/// ```dart
/// NxMoneyDisplay(minor: 123456, currency: 'USD', state: NxMoneyState.positive)
/// ```
library;

import 'package:flutter/material.dart';

import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/core/money/money.dart';

/// Semantic state for money display coloring.
enum NxMoneyState {
  /// Default — text-1.
  normal,

  /// Healthy / profit — success green.
  positive,

  /// Approaching limit — warning yellow.
  caution,

  /// Exceeded / loss — error red.
  deficit,
}

/// Renders a monetary amount in JetBrains Mono with tabular figures.
class NxMoneyDisplay extends StatelessWidget {
  const NxMoneyDisplay({
    super.key,
    required this.minor,
    this.currency = 'USD',
    this.state = NxMoneyState.normal,
    this.fontSize = 12,
    this.signed = false,
    this.compact = false,
    this.color,
  });

  /// Amount in minor units (cents).
  final int minor;

  /// ISO 4217 code.
  final String currency;

  /// Semantic state for coloring.
  final NxMoneyState state;

  /// Font size override (default: 12px mono).
  final double fontSize;

  /// Prefix positive amounts with `+`.
  final bool signed;

  /// Drop zero decimals (`$50`).
  final bool compact;

  /// Explicit color (overrides [state]).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final fg =
        color ??
        switch (state) {
          NxMoneyState.normal => c.textHigh,
          NxMoneyState.positive => kColorSuccess,
          NxMoneyState.caution => kColorWarning,
          NxMoneyState.deficit => kColorError,
        };
    return Text(
      formatMinor(
        minor,
        currency,
        signed: signed,
        compact: compact,
        locale: Localizations.maybeLocaleOf(context)?.toLanguageTag(),
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: nxMono().copyWith(
        fontSize: fontSize,
        color: fg,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
