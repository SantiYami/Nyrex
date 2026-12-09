// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/modules/vault/data/repositories/vault_repository_impl.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/repositories/vault_repository.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late VaultRepositoryImpl repo;
  late SecretKeyData key;

  VaultEntry standard({String title = 'GitHub', List<String> tags = const []}) {
    final now = DateTime.now();
    return VaultEntry(
      id: newVaultEntryId(),
      type: VaultEntryType.standard,
      title: title,
      loginUrl: 'https://github.com',
      username: 'octocat',
      password: 'hunter2-very-secret',
      tagIds: tags,
      createdAt: now,
      updatedAt: now,
    );
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = VaultRepositoryImpl(db);
    key = SecretKeyData.random(length: 32);
  });
  tearDown(() => db.close());

  test('save then list decrypts the entry', () async {
    final saved = await repo.saveEntry(standard(), key);
    final list = await repo.listEntries(key);
    expect(list.single.entry!.id, saved.id);
    expect(list.single.entry!.password, 'hunter2-very-secret');
  });

  test('§6.2 nothing but clear metadata is readable in the database', () async {
    await repo.saveEntry(standard(), key);
    final row = (await db.getActiveVaultEntries()).single;
    final raw = latin1.decode(row.payload);
    for (final secret in [
      'hunter2',
      'octocat',
      'GitHub',
      'github.com',
      'standard',
    ]) {
      expect(raw.contains(secret), isFalse, reason: secret);
    }
  });

  test('§6.1 invalid entries are refused by the repository', () async {
    final now = DateTime.now();
    final sso = VaultEntry(
      id: newVaultEntryId(),
      type: VaultEntryType.sso,
      title: 'Figma',
      createdAt: now,
      updatedAt: now,
    );
    expect(
      () => repo.saveEntry(sso, key),
      throwsA(isA<InvalidVaultEntryException>()),
    );
  });

  test('a ciphertext copied onto another row does not decrypt (AAD)', () async {
    final a = await repo.saveEntry(standard(title: 'A'), key);
    final b = await repo.saveEntry(standard(title: 'B'), key);
    final rowA = (await db.getVaultEntry(a.id))!;
    await db.upsertVaultEntry(
      VaultEntriesCompanion.insert(id: b.id, payload: rowA.payload),
    );

    final results = await repo.listEntries(key);
    final bResult = results.firstWhere((r) => r.entryId == b.id);
    expect(bResult.entry, isNull, reason: '§4: shown as an error row');
  });

  test('§6.5 soft delete and undo', () async {
    final e = await repo.saveEntry(standard(tags: ['t1']), key);
    await repo.deleteEntry(e.id);
    expect(await repo.listEntries(key), isEmpty);

    await repo.restoreEntry(e.id);
    final back = (await repo.listEntries(key)).single.entry!;
    expect(back.tagIds, ['t1']);
  });

  test('tags: seeded once, unique names, palette colors', () async {
    await repo.seedDefaultTags(key);
    var tags = await repo.listTags(key);
    expect(tags.map((t) => t.name), ['Finance', 'Personal', 'Work']);

    // Deleting a seed must not bring it back.
    await repo.deleteTag(tags.first.id, key);
    await repo.seedDefaultTags(key);
    tags = await repo.listTags(key);
    expect(tags.map((t) => t.name), ['Personal', 'Work']);

    final again = await repo.createTag('  personal ', key);
    expect(again.id, tags.firstWhere((t) => t.name == 'Personal').id);

    final fresh = await repo.createTag('Dev', key);
    expect(fresh.colorIndex, inInclusiveRange(0, 5));
  });

  test('deleting a tag removes it from entries', () async {
    final tag = await repo.createTag('Work', key);
    final e = await repo.saveEntry(standard(tags: [tag.id]), key);
    await repo.deleteTag(tag.id, key);

    final back = (await repo.listEntries(key)).single.entry!;
    expect(back.id, e.id);
    expect(back.tagIds, isEmpty);
  });

  test('a different key yields error rows, never hidden ones', () async {
    await repo.saveEntry(standard(), key);
    final other = SecretKeyData.random(length: 32);
    final results = await repo.listEntries(other);
    expect(results, hasLength(1));
    expect(results.single.entry, isNull);
  });
}
