// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// HomeDashboardPage — Three-column grid layout dashboard
/// (`screens/dashboard_home.md`).
///
/// Columns:
///   1: Pending Operations (real data, D-039)
///   2: Cash Flow (real data, D-039)
///   3: System status (sample data until assigned to a phase)
library;

import 'package:flutter/material.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/layouts/layouts.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';
import 'package:nyrex/design_system/theme/theme_provider.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/modules/home/presentation/widgets/home_cards.dart';

class HomeDashboardPage extends ConsumerWidget {
  const HomeDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Greeting
          _buildGreeting(context, ref),
          const SizedBox(height: kSpace2xl),
          // Desktop 3-column grid via NxDashboardLayout
          NxDashboardLayout(
            columns: [
              const PendingOperationsCard(),
              if (ref.watch(enabledModulesProvider).contains(AppModule.finance))
                const CashFlowCard(),
              _column3(context),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGreeting(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final c = NxColors.of(context);
    final now = DateTime.now();
    final hour = now.hour;
    String greeting;
    if (hour < 12) {
      greeting = l10n.greetingMorning;
    } else if (hour < 17) {
      greeting = l10n.greetingAfternoon;
    } else {
      greeting = l10n.greetingEvening;
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${l10n.dashSystemLabel} / ${_formatDate(now)}',
              style: nxMonoSm().copyWith(
                color: c.textLow,
                fontWeight: kWeightMedium,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: kSpaceSm),
            Text(
              '$greeting, devon.',
              style: nxDisplay().copyWith(color: c.textHigh),
            ),
          ],
        ),
        IconButton(
          icon: Icon(
            ref.watch(themeProvider).isDark
                ? Icons.light_mode
                : Icons.dark_mode,
            color: c.textMedium,
          ),
          onPressed: () {
            final isDark = ref.read(themeProvider).isDark;
            ref
                .read(themeProvider.notifier)
                .setVariant(
                  isDark ? NyrexThemeVariant.light : NyrexThemeVariant.dark,
                );
          },
        ),
      ],
    );
  }

  static String _formatDate(DateTime d) {
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '${months[d.month - 1]} ${d.day} · $h:$m';
  }

  // -------------------------------------------------------------------------
  // Column 3: SYSTEM STATUS
  // -------------------------------------------------------------------------

  Widget _column3(BuildContext context) {
    final c = NxColors.of(context);
    return Column(
      children: [
        NxDashCard(
          title: 'SYSTEM STATUS',
          child: Column(
            children: [
              const NxMetaRow(
                label: 'Vault',
                value: '3/3 Secure',
                valueColor: kColorSuccess,
                bottomSpacing: kSpaceMd,
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: kSpaceMd),
                child: NxSyncRow(),
              ),
              const NxMetaRow(
                label: 'Last Backup',
                value: '2h ago',
                bottomSpacing: kSpaceMd,
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Storage',
                        style: nxSecondary().copyWith(color: c.textMedium),
                      ),
                      Text(
                        '1.2GB/5GB',
                        style: nxMonoCap().copyWith(color: c.textLow),
                      ),
                    ],
                  ),
                  const SizedBox(height: kSpaceXs),
                  const NxProgressBar(value: 0.24, color: kColorPrimary),
                ],
              ),
              const SizedBox(height: kSpaceXl),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  NxButton(
                    label: 'Lock Workspace',
                    onPressed: () {},
                    variant: NxButtonVariant.ghost,
                  ),
                  NxButton(
                    label: 'Run Backup',
                    onPressed: () {},
                    variant: NxButtonVariant.secondary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
