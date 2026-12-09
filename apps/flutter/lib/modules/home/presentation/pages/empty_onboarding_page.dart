// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// EmptyOnboardingPage — First launch or cleared workspace screen.
/// Full-screen bg0. Centered content with violet ambient grid mask.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/core/app/app_version_provider.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';

class EmptyOnboardingPage extends ConsumerWidget {
  const EmptyOnboardingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = NxColors.of(context);
    final version = ref.watch(appVersionProvider).value ?? '';

    return Scaffold(
      backgroundColor: c.bg0,
      body: Stack(
        children: [
          // ── Ambient grid background with radial mask ──
          Positioned.fill(
            child: ShaderMask(
              shaderCallback: (rect) {
                return RadialGradient(
                  center: Alignment.center,
                  radius: 0.8,
                  colors: [
                    Colors.white.withValues(alpha: 0.15),
                    Colors.transparent,
                  ],
                ).createShader(rect);
              },
              blendMode: BlendMode.srcIn,
              child: CustomPaint(
                painter: _GridBackgroundPainter(gridColor: kColorPrimary),
              ),
            ),
          ),

          // ── Main UI Content ──
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: kSpace3xl,
                  vertical: kSpace2xl,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Emblem: Glowing Shield Circle + Blinking Terminal Cursor
                    Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        // Ambient glow background
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: kColorPrimary.withValues(alpha: 0.08),
                          ),
                        ),
                        // Inner bordered ring
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: kColorPrimary.withValues(alpha: 0.25),
                              width: 1.5,
                            ),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.shield_outlined,
                              size: 32,
                              color: kColorPrimary,
                            ),
                          ),
                        ),
                        // Blinking terminal cursor overlay
                        const Positioned(
                          right: -10,
                          bottom: -6,
                          child: _BlinkingCursor(),
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpace3xl),

                    // Pre-title: uppercase mono status
                    Text(
                      '>_ SYSTEM READY',
                      style: nxMono().copyWith(
                        color: kColorPrimary,
                        fontWeight: kWeightSemiBold,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: kSpaceSm),

                    // Title
                    Text(
                      l10n.onboardingTitle,
                      style: nxDisplay().copyWith(color: c.textHigh),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: kSpaceMd),

                    // Subtitle
                    Text(
                      l10n.onboardingSubtitle,
                      style: nxBody().copyWith(color: c.textMedium),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 40),

                    // Actions block
                    Container(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          NxButton(
                            label: l10n.onboardingRunWizard,
                            onPressed: () {
                              context.go('/wizard');
                            },
                            variant: NxButtonVariant.primary,
                          ),
                          const SizedBox(height: kSpaceMd),
                          NxButton(
                            label: l10n.onboardingRestore,
                            onPressed: () => context.go('/restore'),
                            variant: NxButtonVariant.secondary,
                          ),
                          const SizedBox(height: kSpaceMd),
                          // [POST-V1] Import (empty_onboarding.md).
                          Tooltip(
                            message: l10n.onboardingComingLater,
                            child: NxButton(
                              label: l10n.onboardingImportData,
                              onPressed: null,
                              variant: NxButtonVariant.secondary,
                            ),
                          ),
                          const SizedBox(height: kSpaceMd),
                          NxButton(
                            label: l10n.onboardingStartBlank,
                            // Only the master password step, then Home.
                            onPressed: () => context.go('/wizard?mode=blank'),
                            variant: NxButtonVariant.ghost,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 64),

                    // Monospaced uppercase trust footer
                    Text(
                      version.isEmpty ? '' : l10n.onboardingFooter(version),
                      style: nxMonoSm().copyWith(
                        color: c.textLow,
                        letterSpacing: 1.2,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BlinkingCursor extends StatefulWidget {
  const _BlinkingCursor();

  @override
  State<_BlinkingCursor> createState() => _BlinkingCursorState();
}

class _BlinkingCursorState extends State<_BlinkingCursor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: kColorPrimary,
          borderRadius: BorderRadius.circular(3),
        ),
        child: Text(
          '>_',
          style: nxMono().copyWith(
            color: Colors.white,
            fontSize: 12,
            fontWeight: kWeightBold,
          ),
        ),
      ),
    );
  }
}

class _GridBackgroundPainter extends CustomPainter {
  const _GridBackgroundPainter({required this.gridColor});
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.5;

    const step = 32.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
