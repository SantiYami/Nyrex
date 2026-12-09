// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// VaultSidebar (`docs/modules/vault.md` §3.1): search, `+ New Entry`, type
/// filters, tags (with management menu), security footer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/organisms/organisms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_tag.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';

class VaultSidebar extends ConsumerStatefulWidget {
  const VaultSidebar({super.key, this.onNewEntryTap});

  final VoidCallback? onNewEntryTap;

  @override
  ConsumerState<VaultSidebar> createState() => _VaultSidebarState();
}

class _VaultSidebarState extends ConsumerState<VaultSidebar> {
  late final _search = TextEditingController(
    text: ref.read(vaultFilterProvider).query,
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final l10n = AppLocalizations.of(context);
    final filter = ref.watch(vaultFilterProvider);
    final notifier = ref.read(vaultFilterProvider.notifier);
    final entries = [
      for (final r in ref.watch(vaultEntriesProvider).value ?? const [])
        if (r.entry != null) r.entry!,
    ];
    final tags = ref.watch(vaultTagsProvider).value ?? const <VaultTag>[];
    // Settings → Security → Auto-lock (D-007); updates when it changes.
    final autoLockSetting = ref.watch(lockTimeoutSettingProvider);
    final autoLock = autoLockSetting.hasValue
        ? (autoLockSetting.value == null
              ? 'OFF'
              : '${autoLockSetting.value!.inMinutes}m')
        : null;

    Widget count(int n) =>
        Text('$n', style: nxMonoCap().copyWith(color: c.textLow));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'VAULT',
                    style: nxSecondary().copyWith(
                      color: c.textHigh,
                      fontWeight: kWeightSemiBold,
                    ),
                  ),
                  const SizedBox(width: kSpaceSm),
                  Text(
                    entries.length.toString().padLeft(2, '0'),
                    style: nxMonoCap().copyWith(color: c.textLow),
                  ),
                ],
              ),
              const SizedBox(height: kSpaceLg),
              // In-memory search over decrypted entries (vault.md §3.1).
              TextField(
                controller: _search,
                onChanged: notifier.search,
                style: nxBody().copyWith(color: c.textHigh),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search entries',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: filter.query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () {
                            _search.clear();
                            notifier.search('');
                          },
                        ),
                  border: const OutlineInputBorder(
                    borderRadius: kRadiusDefault,
                  ),
                ),
              ),
              const SizedBox(height: kSpaceMd),
              NxButton(
                label: l10n.actionNewEntry,
                variant: NxButtonVariant.secondary,
                onPressed: widget.onNewEntryTap,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: kSpaceSm),
            children: [
              NxNavGroup(
                title: 'FILTERS',
                items: [
                  NxNavItem(
                    label: 'All',
                    isActive: filter.type == null && filter.tagId == null,
                    onTap: notifier.showAll,
                    trailing: count(entries.length),
                  ),
                  for (final type in VaultEntryType.values)
                    NxNavItem(
                      label: type.label,
                      isActive: filter.type == type,
                      onTap: () => notifier.byType(type),
                      trailing: count(
                        entries.where((e) => e.type == type).length,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: kSpaceMd),
              NxNavGroup(
                title: l10n.navTags,
                items: [
                  for (final tag in tags)
                    NxNavItem(
                      label: tag.name,
                      leading: NxTagDot(colorIndex: tag.colorIndex),
                      isActive: filter.tagId == tag.id,
                      onTap: () => notifier.byTag(tag.id),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          count(
                            entries
                                .where((e) => e.tagIds.contains(tag.id))
                                .length,
                          ),
                          _TagMenu(tag: tag),
                        ],
                      ),
                    ),
                  NxNavItem(label: '+ New tag', onTap: () => _newTag(context)),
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
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.lock_outlined,
                    size: 10,
                    color: kColorConfirmation,
                  ),
                  const SizedBox(width: kSpaceXs),
                  Text(
                    'AES-256 · LOCAL ONLY',
                    style: nxMonoSm().copyWith(
                      color: kColorConfirmation,
                      fontWeight: kWeightSemiBold,
                    ),
                  ),
                ],
              ),
              if (autoLock != null) ...[
                const SizedBox(height: kSpaceXs),
                Row(
                  children: [
                    Icon(Icons.timer_outlined, size: 10, color: c.textLow),
                    const SizedBox(width: kSpaceXs),
                    Text(
                      'AUTO-LOCK $autoLock',
                      style: nxMonoSm().copyWith(
                        color: c.textLow,
                        fontWeight: kWeightSemiBold,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _newTag(BuildContext context) async {
    final name = await _askName(context, title: 'New tag');
    if (name != null) await ref.read(vaultTagsProvider.notifier).create(name);
  }
}

enum _TagAction { rename, recolor, delete }

/// Sidebar context menu: rename, recolor, delete (`vault.md` §3.4).
class _TagMenu extends ConsumerWidget {
  const _TagMenu({required this.tag});

  final VaultTag tag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    return PopupMenuButton<_TagAction>(
      tooltip: 'Tag options',
      iconSize: 14,
      icon: Icon(Icons.more_vert, size: 14, color: c.textLow),
      onSelected: (action) async {
        final tags = ref.read(vaultTagsProvider.notifier);
        switch (action) {
          case _TagAction.rename:
            final name = await _askName(
              context,
              title: 'Rename tag',
              initial: tag.name,
            );
            if (name != null) await tags.rename(tag, name);
          case _TagAction.recolor:
            final next = (tag.colorIndex + 1) % kTagPalette.length;
            await tags.recolor(tag, next);
          case _TagAction.delete:
            await tags.delete(tag.id);
            if (ref.read(vaultFilterProvider).tagId == tag.id) {
              ref.read(vaultFilterProvider.notifier).showAll();
            }
        }
      },
      itemBuilder: (_) => const [
        NxMenuItem(value: _TagAction.rename, child: Text('Rename')),
        NxMenuItem(value: _TagAction.recolor, child: Text('Next color')),
        NxMenuItem(
          value: _TagAction.delete,
          destructive: true,
          child: Text('Delete'),
        ),
      ],
    );
  }
}

Future<String?> _askName(
  BuildContext context, {
  required String title,
  String initial = '',
}) => showNxNameDialog(context, title: title, initial: initial);
