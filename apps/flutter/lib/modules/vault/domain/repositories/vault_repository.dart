// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami
library;

import 'package:cryptography/cryptography.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_tag.dart';

/// One row of the list: a decrypted entry, or a row that failed to decrypt
/// (`vault.md` §4: shown as an error row, never hidden).
class VaultEntryResult {
  const VaultEntryResult.ok(VaultEntry this.entry) : id = null;
  const VaultEntryResult.undecryptable(String this.id) : entry = null;

  final VaultEntry? entry;
  final String? id;

  String get entryId => entry?.id ?? id!;
}

/// Thrown when an entry breaks the field matrix of `vault.md` §2.
class InvalidVaultEntryException implements Exception {
  const InvalidVaultEntryException(this.errors);
  final List<VaultEntryError> errors;

  @override
  String toString() => 'InvalidVaultEntryException($errors)';
}

/// Vault Entries and tags, encrypted with the Workspace Key.
abstract class VaultRepository {
  Future<List<VaultEntryResult>> listEntries(SecretKey workspaceKey);

  /// Validates, normalizes, encrypts and stores (insert or update).
  /// Throws [InvalidVaultEntryException].
  Future<VaultEntry> saveEntry(VaultEntry entry, SecretKey workspaceKey);

  /// Soft delete (`vault.md` §3.2); [restoreEntry] undoes it.
  Future<void> deleteEntry(String id);
  Future<void> restoreEntry(String id);

  Future<List<VaultTag>> listTags(SecretKey workspaceKey);

  /// Creates a tag with the next palette color. Names are unique
  /// case-insensitively: an existing tag with that name is returned instead.
  Future<VaultTag> createTag(String name, SecretKey workspaceKey);
  Future<VaultTag> updateTag(VaultTag tag, SecretKey workspaceKey);

  /// Deletes the tag and removes it from every entry.
  Future<void> deleteTag(String id, SecretKey workspaceKey);

  /// First run: `Personal`, `Work`, `Finance` (D-011). No-op if any tag row
  /// ever existed, so deleted seeds are not recreated.
  Future<void> seedDefaultTags(SecretKey workspaceKey);
}
