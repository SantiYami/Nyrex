// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// VaultEntryCard (`design/components.md`, `modules/vault.md` §3.1).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/presentation/vault_actions.dart';
import 'package:nyrex/modules/vault/presentation/widgets/vault_avatar.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

class VaultEntryCard extends ConsumerWidget {
  const VaultEntryCard({
    super.key,
    required this.entry,
    required this.isSelected,
    required this.onTap,
  });

  final VaultEntry entry;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final secondary = entry.secondaryLine;
    return Material(
      color: Colors.transparent,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          mouseCursor: kNxClickable,
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: kDurationFast,
            padding: const EdgeInsets.all(kSpaceMd),
            decoration: BoxDecoration(
              color: isSelected ? kColorPrimarySoft : c.bg2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isSelected ? kColorPrimary.withAlpha(80) : c.border,
              ),
            ),
            child: Row(
              children: [
                VaultAvatar(letter: entry.avatarLetter),
                const SizedBox(width: kSpaceMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        style: nxH3().copyWith(color: c.textHigh),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (secondary != null)
                        Text(
                          secondary,
                          style: nxCaption().copyWith(color: c.textMedium),
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (entry.type == VaultEntryType.standard)
                        Text(
                          '••••••••',
                          style: nxMonoSm().copyWith(color: c.textLow),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: kSpaceSm),
                _PrimaryAction(entry: entry),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Copy password (standard) · Login (sso) · Copy email (email).
class _PrimaryAction extends ConsumerWidget {
  const _PrimaryAction({required this.entry});

  final VaultEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    switch (entry.type) {
      case VaultEntryType.standard:
        final password = entry.password;
        if (password == null) return const SizedBox.shrink();
        return NxCopyButton(
          tooltip: 'Copy password',
          onCopy: () => copyVaultValue(ref, entry, password),
        );
      case VaultEntryType.sso:
        return NxCopyButton(
          label: 'Login',
          icon: Icons.open_in_new_rounded,
          tooltip: 'Opens the site. The account email is copied.',
          onCopy: () => loginWithVaultEntry(ref, entry),
        );
      case VaultEntryType.email:
        final email = entry.accountEmail;
        if (email == null) return const SizedBox.shrink();
        return NxCopyButton(
          tooltip: 'Copy email',
          onCopy: () => copyVaultValue(ref, entry, email),
        );
    }
  }
}

/// `vault.md` §4: a row that failed to decrypt is shown, never hidden.
class UndecryptableVaultCard extends StatelessWidget {
  const UndecryptableVaultCard({super.key});

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Container(
      padding: const EdgeInsets.all(kSpaceMd),
      decoration: BoxDecoration(
        color: c.bg2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kColorError.withAlpha(120)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: kColorError, size: 20),
          const SizedBox(width: kSpaceMd),
          Expanded(
            child: Text(
              'Entry cannot be decrypted',
              style: nxBody().copyWith(color: kColorError),
            ),
          ),
        ],
      ),
    );
  }
}
