// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// VaultPage — list of entries + detail (`docs/modules/vault.md` §3.1–3.2).
/// Wide screens show both panes; narrow screens show the list and open the
/// detail as a full page.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/vault/data/repositories/vault_repository_impl.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/repositories/vault_repository.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';
import 'package:nyrex/modules/vault/presentation/widgets/vault_entry_card.dart';
import 'package:nyrex/modules/vault/presentation/widgets/vault_entry_detail.dart';
import 'package:nyrex/modules/vault/presentation/widgets/vault_entry_form.dart';

/// Opens the create form (sidebar button and contextual `⌘N`, D-016).
Future<void> createVaultEntry(BuildContext context, WidgetRef ref) async {
  final saved = await showVaultEntryForm(context);
  if (saved != null) {
    ref.read(selectedVaultEntryProvider.notifier).select(saved.id);
  }
}

class VaultPage extends ConsumerWidget {
  const VaultPage({super.key});

  static const double _listWidth = 340;
  static const double _twoPaneMinWidth = 760;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(vaultEntriesProvider);
    final filtered = ref.watch(filteredVaultEntriesProvider);
    final selectedId = ref.watch(selectedVaultEntryProvider);

    return all.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Text(
          'Could not load the Vault.',
          style: nxBody().copyWith(color: kColorError),
        ),
      ),
      data: (entries) {
        if (entries.isEmpty) {
          return NxEmptyState(
            icon: Icons.lock_outline,
            title: 'Credentials store is empty.',
            description: '',
            actionLabel: '+ New Entry',
            onAction: () => createVaultEntry(context, ref),
          );
        }
        final visible = filtered.value ?? const <VaultEntryResult>[];
        if (visible.isEmpty) {
          return NxEmptyState(
            icon: Icons.search_off_outlined,
            title: 'No entries match.',
            description: '',
            actionLabel: 'Clear filters',
            onAction: () => ref.read(vaultFilterProvider.notifier).clear(),
          );
        }

        final selected = _resolveSelection(visible, selectedId);
        return LayoutBuilder(
          builder: (context, constraints) {
            final twoPane = constraints.maxWidth >= _twoPaneMinWidth;
            final list = _EntryList(
              results: visible,
              selectedId: twoPane ? selected?.id : null,
              onOpen: (entry) {
                ref.read(selectedVaultEntryProvider.notifier).select(entry.id);
                if (!twoPane) _openDetailPage(context, entry.id);
              },
            );
            if (!twoPane) return list;
            final c = NxColors.of(context);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: _listWidth, child: list),
                Container(width: 1, color: c.divider),
                Expanded(
                  child: selected == null
                      ? const SizedBox.shrink()
                      : _DetailFor(entry: selected),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// The selected entry if it is visible, else the first decryptable one.
  static VaultEntry? _resolveSelection(
    List<VaultEntryResult> visible,
    String? selectedId,
  ) {
    VaultEntry? first;
    for (final r in visible) {
      final e = r.entry;
      if (e == null) continue;
      if (e.id == selectedId) return e;
      first ??= e;
    }
    return first;
  }

  static void _openDetailPage(BuildContext context, String id) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Consumer(
          builder: (context, ref, _) {
            final entry = ref
                .watch(vaultEntriesProvider)
                .value
                ?.map((r) => r.entry)
                .whereType<VaultEntry>()
                .where((e) => e.id == id)
                .firstOrNull;
            // Deleted, or the Workspace locked: nothing stays on screen.
            if (entry == null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) Navigator.of(context).maybePop();
              });
              return const Scaffold();
            }
            return Scaffold(
              appBar: AppBar(),
              body: _DetailFor(entry: entry),
            );
          },
        ),
      ),
    );
  }
}

class _EntryList extends StatelessWidget {
  const _EntryList({
    required this.results,
    required this.selectedId,
    required this.onOpen,
  });

  final List<VaultEntryResult> results;
  final String? selectedId;
  final ValueChanged<VaultEntry> onOpen;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(kSpaceLg),
      itemCount: results.length,
      separatorBuilder: (_, _) => const SizedBox(height: kSpaceSm),
      itemBuilder: (context, i) {
        final entry = results[i].entry;
        if (entry == null) return const UndecryptableVaultCard();
        return VaultEntryCard(
          entry: entry,
          isSelected: entry.id == selectedId,
          onTap: () => onOpen(entry),
        );
      },
    );
  }
}

/// Detail with its edit / duplicate / delete wiring.
class _DetailFor extends ConsumerWidget {
  const _DetailFor({required this.entry});

  final VaultEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return VaultEntryDetail(
      key: ValueKey(entry.id),
      entry: entry,
      onEdit: () => showVaultEntryForm(context, entry: entry),
      onDuplicate: () => _duplicate(ref),
      onDelete: () => _delete(context, ref),
    );
  }

  Future<void> _duplicate(WidgetRef ref) async {
    final now = DateTime.now();
    final copy = await ref
        .read(vaultEntriesProvider.notifier)
        .save(
          entry.copyWith(
            id: newVaultEntryId(),
            title: '${entry.title} (copy)',
            createdAt: now,
            updatedAt: now,
          ),
        );
    ref.read(selectedVaultEntryProvider.notifier).select(copy.id);
  }

  /// Soft delete + undo toast for 30 s (`vault.md` §3.2).
  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(vaultEntriesProvider.notifier);
    await notifier.delete(entry.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('"${entry.title}" deleted.'),
          duration: const Duration(seconds: 30),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => notifier.restore(entry.id),
          ),
        ),
      );
  }
}
