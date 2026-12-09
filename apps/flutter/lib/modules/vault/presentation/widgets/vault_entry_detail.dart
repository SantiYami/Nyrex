// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Entry detail (`docs/modules/vault.md` §3.2).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:nyrex/core/security/secret_clipboard.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_tag.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';
import 'package:nyrex/modules/vault/presentation/vault_actions.dart';
import 'package:nyrex/modules/vault/presentation/widgets/vault_avatar.dart';
import 'package:nyrex/modules/vault/presentation/widgets/vault_tag_selector.dart';

class VaultEntryDetail extends ConsumerWidget {
  const VaultEntryDetail({
    super.key,
    required this.entry,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final VaultEntry entry;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final tags = ref.watch(vaultTagsProvider).value ?? const <VaultTag>[];
    final entryTags = tags.where((t) => entry.tagIds.contains(t.id)).toList();
    final canLogin =
        entry.type != VaultEntryType.email && loginUri(entry.loginUrl) != null;

    return ListView(
      padding: const EdgeInsets.all(kSpaceLg),
      children: [
        // Header
        Row(
          children: [
            VaultAvatar(letter: entry.avatarLetter, size: 40),
            const SizedBox(width: kSpaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    style: nxH1().copyWith(color: c.textHigh),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    [
                      entry.type.label.toUpperCase(),
                      if (entry.domain != null) entry.domain!,
                    ].join(' · '),
                    style: nxMonoCap().copyWith(color: c.textLow),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: kSpaceLg),
        Wrap(
          spacing: kSpaceSm,
          runSpacing: kSpaceSm,
          children: [
            if (canLogin)
              Tooltip(
                message: entry.type == VaultEntryType.standard
                    ? 'Opens the site. Username is copied, password is next.'
                    : 'Opens the site. The account email is copied.',
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: kColorConfirmation,
                    foregroundColor: kColorDarkBg0,
                  ),
                  onPressed: () => _login(context, ref),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Login'),
                ),
              ),
            if (entry.loginUrl != null)
              NxCopyButton(
                label: 'Copy URL',
                icon: Icons.link_rounded,
                onCopy: () => copyVaultValue(
                  ref,
                  entry,
                  entry.loginUrl!,
                  usesEntry: false,
                ),
              ),
          ],
        ),
        const SizedBox(height: kSpaceXl),

        // Fields
        ..._fields(ref),

        // Tags
        const SizedBox(height: kSpaceLg),
        Text('TAGS', style: nxMonoCap().copyWith(color: c.textLow)),
        const SizedBox(height: kSpaceSm),
        Wrap(
          spacing: kSpaceSm,
          runSpacing: kSpaceSm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final tag in entryTags) VaultTagPill(tag: tag),
            ActionChip(
              avatar: const Icon(Icons.add, size: 14),
              label: const Text('Add'),
              onPressed: () => _editTags(context, ref),
            ),
          ],
        ),

        // Meta
        const SizedBox(height: kSpaceLg),
        Text(
          [
            if (entry.lastUsedAt != null)
              'Last used ${_relative(entry.lastUsedAt!)}',
            'Updated ${DateFormat('MMM dd, yyyy').format(entry.updatedAt)}',
          ].join(' · '),
          style: nxCaption().copyWith(color: c.textLow),
        ),

        // Actions
        const SizedBox(height: kSpaceXl),
        Row(
          children: [
            NxButton(
              label: 'Edit',
              variant: NxButtonVariant.secondary,
              onPressed: onEdit,
            ),
            const SizedBox(width: kSpaceSm),
            PopupMenuButton<_MoreAction>(
              tooltip: 'More',
              icon: Icon(Icons.more_horiz, color: c.textMedium),
              onSelected: (action) => switch (action) {
                _MoreAction.duplicate => onDuplicate(),
                _MoreAction.delete => onDelete(),
              },
              itemBuilder: (_) => const [
                NxMenuItem(
                  value: _MoreAction.duplicate,
                  child: Text('Duplicate'),
                ),
                NxMenuItem(
                  value: _MoreAction.delete,
                  destructive: true,
                  child: Text('Delete'),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _fields(WidgetRef ref) {
    Future<void> Function() copy(String v) =>
        () => copyVaultValue(ref, entry, v);
    return [
      if (entry.username != null)
        _Field(
          label: 'USERNAME',
          value: entry.username!,
          onCopy: copy(entry.username!),
        ),
      if (entry.password != null)
        _Field(
          label: 'PASSWORD',
          value: entry.password!,
          secret: true,
          onCopy: copy(entry.password!),
        ),
      if (entry.ssoProvider != null)
        _Field(label: 'PROVIDER', value: entry.ssoProvider!.label),
      if (entry.accountEmail != null)
        _Field(
          label: entry.type == VaultEntryType.sso
              ? 'ASSOCIATED EMAIL'
              : 'EMAIL ADDRESS',
          value: entry.accountEmail!,
          onCopy: copy(entry.accountEmail!),
        ),
      if (entry.loginUrl != null)
        _Field(label: 'LOGIN URL', value: entry.loginUrl!),
      if (entry.totpSecret != null)
        _Field(
          label: '2FA SECRET',
          value: entry.totpSecret!,
          secret: true,
          onCopy: copy(entry.totpSecret!),
        ),
      if (entry.notes != null) _Field(label: 'NOTES', value: entry.notes!),
    ];
  }

  Future<void> _login(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final opened = await loginWithVaultEntry(ref, entry);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          opened
              ? (entry.loginIdentity != null
                    ? 'Site opened. ${entry.type == VaultEntryType.standard ? 'Username' : 'Email'} copied.'
                    : 'Site opened.')
              : 'Could not open the login URL.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _editTags(BuildContext context, WidgetRef ref) async {
    final selected = await showVaultTagSelector(
      context,
      selectedIds: entry.tagIds,
    );
    if (selected == null) return;
    await ref
        .read(vaultEntriesProvider.notifier)
        .save(entry.copyWith(tagIds: selected));
  }

  static String _relative(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    if (diff.inDays < 30) return '${diff.inDays}d ago';
    return DateFormat('MMM dd, yyyy').format(time);
  }
}

enum _MoreAction { duplicate, delete }

/// A field row. Secrets are masked and re-mask 30 s after being revealed.
class _Field extends ConsumerStatefulWidget {
  const _Field({
    required this.label,
    required this.value,
    this.secret = false,
    this.onCopy,
  });

  final String label;
  final String value;
  final bool secret;
  final Future<void> Function()? onCopy;

  @override
  ConsumerState<_Field> createState() => _FieldState();
}

class _FieldState extends ConsumerState<_Field> {
  static const _revealFor = SecretClipboard.clearAfter;
  bool _revealed = false;
  Timer? _timer;

  void _toggle() {
    _timer?.cancel();
    setState(() => _revealed = !_revealed);
    if (_revealed) {
      _timer = Timer(_revealFor, () {
        if (mounted) setState(() => _revealed = false);
      });
    }
  }

  @override
  void didUpdateWidget(_Field old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _timer?.cancel();
      _revealed = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final masked = widget.secret && !_revealed;
    return Padding(
      padding: const EdgeInsets.only(bottom: kSpaceMd),
      child: Container(
        padding: const EdgeInsets.all(kSpaceMd),
        decoration: BoxDecoration(
          color: c.bg1,
          borderRadius: kRadiusDefault,
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.label,
                    style: nxMonoCap().copyWith(color: c.textLow),
                  ),
                  const SizedBox(height: kSpaceXs),
                  SelectableText(
                    masked ? '••••••••••••' : widget.value,
                    style: (widget.secret ? nxMono() : nxBody()).copyWith(
                      color: c.textHigh,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.secret)
              NxIconButton(
                icon: _revealed
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                tooltip: _revealed ? 'Hide' : 'Reveal',
                onPressed: _toggle,
              ),
            if (widget.onCopy != null) ...[
              const SizedBox(width: kSpaceSm),
              NxCopyButton(onCopy: widget.onCopy!),
            ],
          ],
        ),
      ),
    );
  }
}
