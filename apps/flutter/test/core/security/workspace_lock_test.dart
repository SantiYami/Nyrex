// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/modules/notes/data/repositories/notes_repository_impl.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('lock destroys the Workspace Key and clears the state', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });

    final lock = container.read(workspaceLockStateProvider.notifier);
    await lock.setup('correct horse battery');
    final key = container.read(workspaceLockStateProvider);
    expect(key, isNotNull);

    lock.lock();

    expect(container.read(workspaceLockStateProvider), isNull);
    expect(key!.isDestroyed, isTrue);
    expect(await container.read(isWorkspaceInitializedProvider.future), isTrue);
  });

  test('data survives a restart and needs the right password', () async {
    final dir = await Directory.systemTemp.createTemp('nyrex_test_');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/nyrex.sqlite');

    // First run: create the workspace and a note, then "quit".
    var db = AppDatabase(NativeDatabase(file));
    final created = await WorkspaceKeyRepository(db).create('correct horse');
    final now = DateTime.now();
    await NotesRepositoryImpl(db).saveNote(
      Note(
        id: newNoteId(),
        title: 'Hello',
        content: 'World',
        createdAt: now,
        updatedAt: now,
      ),
      created.workspaceKey,
    );
    await db.close();

    // Restart.
    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final repo = WorkspaceKeyRepository(db);

    expect(
      () => repo.unlock('wrong horse'),
      throwsA(isA<InvalidMasterKeyException>()),
    );

    final opened = await repo.unlock('correct horse');
    final notes = await NotesRepositoryImpl(db).listNotes(opened.workspaceKey);
    expect(notes.single.title, 'Hello');
    expect(notes.single.content, 'World');

    // A different key never yields silently-missing notes: it throws.
    expect(
      () => NotesRepositoryImpl(db).listNotes(SecretKeyData.random(length: 32)),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
  });

  group('background lock on mobile (D-007, D-026)', () {
    final binding = TestWidgetsFlutterBinding.instance;

    void goTo(List<AppLifecycleState> states) {
      for (final state in states) {
        binding.handleAppLifecycleStateChanged(state);
      }
    }

    Future<(ProviderContainer, WorkspaceLockState)> unlocked() async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      goTo([AppLifecycleState.resumed]);
      final db = AppDatabase(NativeDatabase.memory());
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(() async {
        debugDefaultTargetPlatformOverride = null;
        goTo([AppLifecycleState.resumed]);
        container.dispose();
        await db.close();
      });
      final lock = container.read(workspaceLockStateProvider.notifier);
      await lock.setup('correct horse battery');
      return (container, lock);
    }

    test('default grace locks as soon as the app is hidden', () async {
      final (container, _) = await unlocked();

      goTo([AppLifecycleState.inactive, AppLifecycleState.hidden]);

      expect(container.read(workspaceLockStateProvider), isNull);
    });

    test('coming back within the grace period keeps it unlocked', () async {
      final (container, lock) = await unlocked();
      await lock.setBackgroundGrace(const Duration(seconds: 30));
      expect(
        await container.read(backgroundGraceSettingProvider.future),
        const Duration(seconds: 30),
      );

      goTo([AppLifecycleState.inactive, AppLifecycleState.hidden]);
      expect(container.read(workspaceLockStateProvider), isNotNull);
      goTo([AppLifecycleState.inactive, AppLifecycleState.resumed]);

      expect(container.read(workspaceLockStateProvider), isNotNull);
    });
  });
}
