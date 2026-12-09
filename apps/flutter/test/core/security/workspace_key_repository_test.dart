// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/data/workspace_key_repository.dart';

void main() {
  // Each test opens its own in-memory database on purpose.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late WorkspaceKeyRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = WorkspaceKeyRepository(db);
  });

  tearDown(() => db.close());

  test(
    'create then unlock with the same password returns the same key',
    () async {
      final created = await repo.create('correct horse battery');
      final createdBytes = List<int>.of(created.workspaceKey.bytes);

      final opened = await repo.unlock('correct horse battery');

      expect(opened.workspaceKey.bytes, createdBytes);
      expect(opened.lockTimeout, const Duration(minutes: 10));
    },
  );

  test('wrong password is rejected (D-005)', () async {
    await repo.create('correct horse battery');

    expect(
      () => repo.unlock('wrong horse battery'),
      throwsA(isA<InvalidMasterKeyException>()),
    );
  });

  test('cannot create twice', () async {
    await repo.create('correct horse battery');

    expect(() => repo.create('another password'), throwsA(isA<StateError>()));
  });

  test('short password is refused at setup', () async {
    expect(() => repo.create('short'), throwsA(isA<ArgumentError>()));
    expect(await repo.isInitialized(), isFalse);
  });

  test('stored metadata holds no plaintext key and a random salt', () async {
    final created = await repo.create('correct horse battery');
    final row = (await db.getWorkspaceKeyMetadata())!;

    expect(row.salt, hasLength(16));
    expect(row.wrappedWk, isNot(contains(created.workspaceKey.bytes)));
    expect(row.kdfMemoryKib, 19456);

    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    await WorkspaceKeyRepository(other).create('correct horse battery');
    expect((await other.getWorkspaceKeyMetadata())!.salt, isNot(row.salt));
  });

  test('reset clears key material', () async {
    await repo.create('correct horse battery');
    await db.clearAllData();

    expect(await repo.isInitialized(), isFalse);
  });

  group('change master password (D-006)', () {
    test('re-wraps the same key under a new salt', () async {
      final created = await repo.create('correct horse battery');
      final wkBytes = List<int>.of(created.workspaceKey.bytes);
      final before = (await db.getWorkspaceKeyMetadata())!;

      await repo.changePassword('correct horse battery', 'new staple 2026');

      final after = (await db.getWorkspaceKeyMetadata())!;
      expect(after.salt, isNot(before.salt));
      expect(after.verifier, before.verifier); // content untouched
      expect(
        (await repo.unlock('new staple 2026')).workspaceKey.bytes,
        wkBytes,
      );
      expect(
        () => repo.unlock('correct horse battery'),
        throwsA(isA<InvalidMasterKeyException>()),
      );
    });

    test('a wrong current password changes nothing', () async {
      await repo.create('correct horse battery');
      final before = (await db.getWorkspaceKeyMetadata())!;

      await expectLater(
        repo.changePassword('wrong horse battery', 'new staple 2026'),
        throwsA(isA<InvalidMasterKeyException>()),
      );
      final after = (await db.getWorkspaceKeyMetadata())!;
      expect(after.salt, before.salt);
      expect(after.wrappedWk, before.wrappedWk);
    });

    test('a short new password is refused', () async {
      await repo.create('correct horse battery');
      expect(
        () => repo.changePassword('correct horse battery', 'short'),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  test('auto-lock is configurable, including never (D-007)', () async {
    await repo.create('correct horse battery');
    expect(await repo.getLockTimeout(), const Duration(minutes: 10));

    await repo.setLockTimeout(const Duration(minutes: 1));
    expect(await repo.getLockTimeout(), const Duration(minutes: 1));

    await repo.setLockTimeout(null);
    expect(await repo.getLockTimeout(), isNull);
    expect((await repo.unlock('correct horse battery')).lockTimeout, isNull);
  });
}
