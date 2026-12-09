// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// HomeSidebar (`screens/dashboard_home.md` "Sidebar", D-049): Search,
/// `+ New Note`, `RECENT CONTEXT`, `SYSTEM`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/core/recent/recent_context.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';
import 'package:nyrex/modules/home/presentation/providers/storage_usage_provider.dart';

class HomeSidebar extends ConsumerWidget {
  const HomeSidebar({super.key, this.onSearchTap, this.onNewNoteTap});

  final VoidCallback? onSearchTap;

  /// `⌘N` on Home creates a Note (D-016).
  final VoidCallback? onNewNoteTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final l10n = AppLocalizations.of(context);
    final recent = ref.watch(recentContextProvider);
    final notesEnabled = ref
        .watch(enabledModulesProvider)
        .contains(AppModule.notes);
    final storage = ref.watch(storageUsageProvider).value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.navHome,
                style: nxSecondary().copyWith(
                  color: c.textHigh,
                  fontWeight: kWeightSemiBold,
                ),
              ),
              const SizedBox(height: kSpaceLg),
              NxSearchBar(onTap: onSearchTap),
              if (notesEnabled) ...[
                const SizedBox(height: kSpaceMd),
                NxButton(
                  label: '+ New Note',
                  variant: NxButtonVariant.secondary,
                  onPressed: onNewNoteTap,
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: kSpaceSm),
            children: [
              if (recent.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kSpaceMd,
                    vertical: kSpaceSm,
                  ),
                  child: Text(
                    'RECENT CONTEXT\nNothing yet.',
                    style: nxCaption().copyWith(color: c.textLow, height: 1.8),
                  ),
                )
              else
                NxNavGroup(
                  title: 'RECENT CONTEXT',
                  items: [
                    for (final item in recent)
                      NxNavItem(
                        label: item.title,
                        leading: Icon(
                          item.module.icon,
                          size: 14,
                          color: c.textMedium,
                        ),
                        trailing: Text(
                          relativeTime(item.at),
                          style: nxMonoCap().copyWith(color: c.textLow),
                        ),
                        onTap: () => openRecent(context, ref, item),
                      ),
                  ],
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(kSpaceMd),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.divider)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('SYSTEM', style: nxMonoCap().copyWith(color: c.textLow)),
              const SizedBox(height: kSpaceSm),
              const NxSyncRow(),
              const SizedBox(height: kSpaceXs),
              NxMetaRow(
                label: 'Storage',
                value: storage == null ? '—' : formatBytes(storage),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
