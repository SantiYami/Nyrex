// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Vault state. Everything here watches the Workspace Lock: when it locks,
/// the decrypted entries and tags are dropped (`vault.md` §6.6).
library;

import 'package:cryptography/cryptography.dart';
import 'package:nyrex/core/sync/workspace_revision.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/modules/vault/data/repositories/vault_repository_impl.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_tag.dart';
import 'package:nyrex/modules/vault/domain/repositories/vault_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'vault_providers.g.dart';

@Riverpod(keepAlive: true)
class VaultEntries extends _$VaultEntries {
  @override
  Future<List<VaultEntryResult>> build() async {
    final key = ref.watch(workspaceLockStateProvider);
    ref.watch(workspaceRevisionProvider); // reload after sync
    if (key == null) return const [];
    final results = await ref.read(vaultRepositoryProvider).listEntries(key);
    results.sort(_byTitle);
    return results;
  }

  static int _byTitle(VaultEntryResult a, VaultEntryResult b) {
    final ta = a.entry?.title.toLowerCase() ?? '';
    final tb = b.entry?.title.toLowerCase() ?? '';
    return ta.compareTo(tb);
  }

  /// Insert or update. Throws [InvalidVaultEntryException].
  Future<VaultEntry> save(VaultEntry entry) async {
    final key = ref.read(workspaceLockStateProvider);
    if (key == null) throw StateError('Workspace is locked');
    final saved = await ref.read(vaultRepositoryProvider).saveEntry(entry, key);
    if (ref.mounted) ref.invalidateSelf();
    return saved;
  }

  Future<void> delete(String id) async {
    await ref.read(vaultRepositoryProvider).deleteEntry(id);
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> restore(String id) async {
    await ref.read(vaultRepositoryProvider).restoreEntry(id);
    if (ref.mounted) ref.invalidateSelf();
  }

  /// Copy secret / Login / Copy email set `last_used_at` (`vault.md` §2).
  Future<void> markUsed(VaultEntry entry) async {
    await save(entry.copyWith(lastUsedAt: DateTime.now()));
  }
}

@Riverpod(keepAlive: true)
class VaultTags extends _$VaultTags {
  @override
  Future<List<VaultTag>> build() async {
    final key = ref.watch(workspaceLockStateProvider);
    ref.watch(workspaceRevisionProvider); // reload after sync
    if (key == null) return const [];
    return ref.read(vaultRepositoryProvider).listTags(key);
  }

  Future<VaultTag> create(String name) async {
    final key = _key();
    final tag = await ref.read(vaultRepositoryProvider).createTag(name, key);
    if (ref.mounted) ref.invalidateSelf();
    return tag;
  }

  Future<void> rename(VaultTag tag, String name) async {
    await ref
        .read(vaultRepositoryProvider)
        .updateTag(tag.copyWith(name: name), _key());
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> recolor(VaultTag tag, int colorIndex) async {
    await ref
        .read(vaultRepositoryProvider)
        .updateTag(tag.copyWith(colorIndex: colorIndex), _key());
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> delete(String id) async {
    await ref.read(vaultRepositoryProvider).deleteTag(id, _key());
    if (ref.mounted) {
      ref.invalidateSelf();
      ref.invalidate(vaultEntriesProvider);
    }
  }

  SecretKey _key() {
    final key = ref.read(workspaceLockStateProvider);
    if (key == null) throw StateError('Workspace is locked');
    return key;
  }
}

/// Sidebar filters: type, tag and the in-memory search query (`vault.md`
/// §3.1). Type and tag are exclusive, like the sidebar groups.
class VaultFilterState {
  const VaultFilterState({this.type, this.tagId, this.query = ''});

  final VaultEntryType? type;
  final String? tagId;
  final String query;

  bool get isActive => type != null || tagId != null || query.isNotEmpty;
}

@riverpod
class VaultFilter extends _$VaultFilter {
  @override
  VaultFilterState build() => const VaultFilterState();

  void showAll() => state = VaultFilterState(query: state.query);
  void byType(VaultEntryType type) =>
      state = VaultFilterState(type: type, query: state.query);
  void byTag(String tagId) =>
      state = VaultFilterState(tagId: tagId, query: state.query);
  void search(String query) => state = VaultFilterState(
    type: state.type,
    tagId: state.tagId,
    query: query,
  );
  void clear() => state = const VaultFilterState();
}

/// Entries after applying [VaultFilter]. Undecryptable rows always show.
@riverpod
AsyncValue<List<VaultEntryResult>> filteredVaultEntries(Ref ref) {
  final filter = ref.watch(vaultFilterProvider);
  final tags = ref.watch(vaultTagsProvider).value ?? const <VaultTag>[];
  return ref.watch(vaultEntriesProvider).whenData((results) {
    if (!filter.isActive) return results;
    final query = filter.query.trim().toLowerCase();
    return results.where((r) {
      final e = r.entry;
      if (e == null) return true;
      if (filter.type != null && e.type != filter.type) return false;
      if (filter.tagId != null && !e.tagIds.contains(filter.tagId)) {
        return false;
      }
      if (query.isEmpty) return true;
      final tagNames = tags
          .where((t) => e.tagIds.contains(t.id))
          .map((t) => t.name);
      return [
        e.title,
        e.username,
        e.accountEmail,
        e.loginUrl,
        ...tagNames,
      ].any((field) => field?.toLowerCase().contains(query) ?? false);
    }).toList();
  });
}

/// Selected entry id in the list (null = first visible entry).
@riverpod
class SelectedVaultEntry extends _$SelectedVaultEntry {
  @override
  String? build() {
    // Selection does not survive a lock.
    ref.watch(workspaceLockStateProvider);
    return null;
  }

  void select(String? id) => state = id;
}
