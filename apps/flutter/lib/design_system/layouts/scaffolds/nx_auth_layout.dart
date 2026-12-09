// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxAuthLayout — Centered layout scaffold for authentication pages.
///
/// Provides a consistent frame for login/register pages with
/// centered content, constrained width, and branding header.
library;

import 'package:flutter/material.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';

/// A scaffold layout for authentication pages.
class NxAuthLayout extends StatelessWidget {
  const NxAuthLayout({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.maxWidth = 400,
  });

  /// The form content to display.
  final Widget child;

  /// The branding title. Falls back to localized app name if null.
  final String? title;

  /// Optional subtitle below the title.
  final String? subtitle;

  /// Maximum width of the content area.
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = NxColors.of(context);

    return Scaffold(
      backgroundColor: c.bg0, // Equivalent to #0F0F14
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(kSpace2xl),
          child: Container(
            constraints: BoxConstraints(maxWidth: maxWidth),
            padding: const EdgeInsets.all(kSpace3xl),
            decoration: BoxDecoration(
              color: c.bg1, // Equivalent to #1A1A24
              borderRadius: kRadiusXl,
              border: Border.all(color: c.divider),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Shield Icon
                Icon(
                  Icons.shield_outlined,
                  size: 48,
                  color: kColorPrimary, // #7C6AF7
                ),
                const SizedBox(height: kSpaceLg),
                // Branding
                Text(
                  title ?? l10n.appName,
                  style: nxDisplay().copyWith(
                    color: c.textHigh,
                    letterSpacing: 4,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: kSpaceSm),
                  Text(
                    subtitle!,
                    style: nxSecondary().copyWith(color: c.textMedium),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: kSpace3xl),
                // Content
                child,
                const SizedBox(height: kSpace3xl),
                // Footer
                Text(
                  'v1.0 · Offline Ready · Zero Telemetry',
                  style: nxMonoSm().copyWith(color: c.textLow),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
