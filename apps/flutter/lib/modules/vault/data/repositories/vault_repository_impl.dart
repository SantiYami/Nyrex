// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/crypto/workspace_crypto.dart';
import 'package:nyrex/design_system/tokens/colors.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_tag.dart';
import 'package:nyrex/modules/vault/domain/repositories/vault_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'vault_repository_impl.g.dart';

/// Payload schema version, part of the AAD (`security.md` §3).
const int _schemaVersion = 1;

List<int> _aad(String entityType, String id) =>
    utf8.encode('$entityType:$id:$_schemaVersion');

class VaultRepositoryImpl implements VaultRepository {
  VaultRepositoryImpl(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  // ── Entries ───────────────────────────────────────────────────────────

  @override
  Future<List<VaultEntryResult>> listEntries(SecretKey workspaceKey) async {
    final rows = await _db.getActiveVaultEntries();
    final results = <VaultEntryResult>[];
    for (final row in rows) {
      try {
        results.add(
          VaultEntryResult.ok(await _decryptEntry(row, workspaceKey)),
        );
      } on Object {
        // Wrong key, tampered row or an unreadable payload.
        results.add(VaultEntryResult.undecryptable(row.id));
      }
    }
    return results;
  }

  Future<VaultEntry> _decryptEntry(VaultEntryRow row, SecretKey key) async {
    final json = await WorkspaceCrypto.decrypt(
      row.payload,
      key,
      aad: _aad('vault_entry', row.id),
    );
    return VaultEntry.fromPayload(
      jsonDecode(json) as Map<String, Object?>,
      id: row.id,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  @override
  Future<VaultEntry> saveEntry(VaultEntry entry, SecretKey workspaceKey) async {
    final normalized = entry.normalized();
    final errors = normalized.validate();
    if (errors.isNotEmpty) throw InvalidVaultEntryException(errors);

    final existing = await _db.getVaultEntry(normalized.id);
    final now = DateTime.now();
    final saved = normalized.copyWith(
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    final payload = await WorkspaceCrypto.encrypt(
      jsonEncode(saved.toPayload()),
      workspaceKey,
      aad: _aad('vault_entry', saved.id),
    );
    await _db.upsertVaultEntry(
      VaultEntriesCompanion(
        id: Value(saved.id),
        payload: Value(payload),
        version: Value((existing?.version ?? 0) + 1),
        syncStatus: const Value('pending'),
        createdAt: Value(saved.createdAt),
        updatedAt: Value(saved.updatedAt),
        deletedAt: const Value(null),
      ),
    );
    return saved;
  }

  @override
  Future<void> deleteEntry(String id) =>
      _db.setVaultEntryDeleted(id, DateTime.now());

  @override
  Future<void> restoreEntry(String id) => _db.setVaultEntryDeleted(id, null);

  // ── Tags ──────────────────────────────────────────────────────────────

  @override
  Future<List<VaultTag>> listTags(SecretKey workspaceKey) async {
    final rows = await _db.getActiveVaultTags();
    final tags = <VaultTag>[];
    for (final row in rows) {
      final json = await WorkspaceCrypto.decrypt(
        row.payload,
        workspaceKey,
        aad: _aad('vault_tag', row.id),
      );
      tags.add(
        VaultTag.fromPayload(
          jsonDecode(json) as Map<String, Object?>,
          id: row.id,
          createdAt: row.createdAt,
        ),
      );
    }
    tags.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return tags;
  }

  @override
  Future<VaultTag> createTag(String name, SecretKey workspaceKey) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'must not be empty');
    }
    final existing = await listTags(workspaceKey);
    for (final tag in existing) {
      if (tag.name.toLowerCase() == trimmed.toLowerCase()) return tag;
    }
    final colorIndex = await _db.countAllVaultTags() % kTagPalette.length;
    final tag = VaultTag(
      id: _uuid.v4(),
      name: trimmed,
      colorIndex: colorIndex,
      createdAt: DateTime.now(),
    );
    await _writeTag(tag, workspaceKey);
    return tag;
  }

  @override
  Future<VaultTag> updateTag(VaultTag tag, SecretKey workspaceKey) async {
    final trimmed = tag.name.trim();
    final others = await listTags(workspaceKey);
    if (trimmed.isEmpty ||
        others.any(
          (t) =>
              t.id != tag.id && t.name.toLowerCase() == trimmed.toLowerCase(),
        )) {
      throw ArgumentError.value(tag.name, 'name', 'empty or already used');
    }
    final updated = tag.copyWith(name: trimmed);
    await _writeTag(updated, workspaceKey);
    return updated;
  }

  Future<void> _writeTag(VaultTag tag, SecretKey workspaceKey) async {
    final payload = await WorkspaceCrypto.encrypt(
      jsonEncode(tag.toPayload()),
      workspaceKey,
      aad: _aad('vault_tag', tag.id),
    );
    await _db.upsertVaultTag(
      VaultTagsCompanion(
        id: Value(tag.id),
        payload: Value(payload),
        syncStatus: const Value('pending'),
        createdAt: Value(tag.createdAt),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> deleteTag(String id, SecretKey workspaceKey) async {
    await _db.transaction(() async {
      for (final result in await listEntries(workspaceKey)) {
        final entry = result.entry;
        if (entry != null && entry.tagIds.contains(id)) {
          await saveEntry(
            entry.copyWith(tagIds: entry.tagIds.where((t) => t != id).toList()),
            workspaceKey,
          );
        }
      }
      await _db.setVaultTagDeleted(id);
    });
  }

  @override
  Future<void> seedDefaultTags(SecretKey workspaceKey) async {
    if (await _db.countAllVaultTags() > 0) return;
    final now = DateTime.now();
    for (final (name, colorIndex) in VaultTag.seeds) {
      await _writeTag(
        VaultTag(
          id: _uuid.v4(),
          name: name,
          colorIndex: colorIndex,
          createdAt: now,
        ),
        workspaceKey,
      );
    }
  }
}

/// New entry id (UUID v4).
String newVaultEntryId() => const Uuid().v4();

@Riverpod(keepAlive: true)
VaultRepository vaultRepository(Ref ref) {
  final db = ref.watch(appDatabaseProvider);
  return VaultRepositoryImpl(db);
}
