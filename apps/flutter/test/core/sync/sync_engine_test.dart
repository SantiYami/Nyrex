// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/core/sync/sync_engine.dart';
import 'package:nyrex/core/sync/sync_local_store.dart';
import 'package:nyrex/modules/notes/data/repositories/notes_repository_impl.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';

import 'fake_sync_server.dart';

const _password = 'correct horse battery';

/// One device: its own database, providers and Workspace.
class Device {
  Device._(this.db, this.container);

  final AppDatabase db;
  final ProviderContainer container;
  DateTime now = DateTime.now();

  static Future<Device> create({KeyMaterial? join}) async {
    final db = AppDatabase(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    final lock = container.read(workspaceLockStateProvider.notifier);
    if (join == null) {
      await lock.setup(_password);
    } else {
      final repo = container.read(workspaceKeyRepositoryProvider);
      (await repo.adopt(join, _password)).workspaceKey.destroy();
      await lock.unlock(_password);
    }
    await SyncLocalStore(db).saveAccount(
      serverUrl: 'http://localhost:3000',
      email: 'me@example.com',
      userId: 'user',
      keyVersion: 1,
    );
    return Device._(db, container);
  }

  Future<KeyMaterial> keyMaterial() async =>
      KeyMaterial.fromRow((await db.getWorkspaceKeyMetadata())!);

  Future<SyncCycleResult> sync(FakeSyncServer server) async {
    final result = await SyncEngine(
      store: SyncLocalStore(db),
      transport: server.device(),
      workspaceKey: container.read(workspaceLockStateProvider)!,
      clock: () => now,
    ).run();
    // What the controller does after a pull (`sync.md` §4).
    container
      ..invalidate(notesStateProvider)
      ..invalidate(tasksStateProvider)
      ..invalidate(taskLinksProvider)
      ..invalidate(vaultEntriesProvider);
    return result;
  }

  Future<void> dispose() async {
    container.dispose();
    await db.close();
  }
}

Task _task(String title) => Task(
  id: 't-${title.hashCode}',
  title: title,
  createdAt: DateTime(2026, 12, 9),
  updatedAt: DateTime(2026, 12, 9),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late FakeSyncServer server;
  late Device a;
  late Device b;

  setUp(() async {
    server = FakeSyncServer();
    a = await Device.create();
    b = await Device.create(join: await a.keyMaterial());
  });

  tearDown(() async {
    await a.dispose();
    await b.dispose();
  });

  test('records reach the other device; nothing readable leaves', () async {
    final note = await a.container
        .read(notesStateProvider.notifier)
        .create(title: 'Secret plan', content: 'See [[Other]]');
    final task = await a.container
        .read(tasksStateProvider.notifier)
        .create(_task('Pay rent'), links: [(type: LinkType.note, id: note.id)]);
    final now = DateTime.now();
    await a.container
        .read(vaultEntriesProvider.notifier)
        .save(
          VaultEntry(
            id: 'v1',
            type: VaultEntryType.standard,
            title: 'Bank',
            username: 'me',
            password: 'hunter2-very-secret',
            createdAt: now,
            updatedAt: now,
          ),
        );

    final pushed = await a.sync(server);
    expect(pushed.pushed, 4); // note, task, link, vault entry
    for (final r in server.received) {
      final text = latin1.decode(r.payload);
      for (final secret in ['Secret plan', 'Pay rent', 'hunter2', 'Bank']) {
        expect(text.contains(secret), isFalse, reason: r.entityType);
      }
      expect(text.contains(note.id), isFalse, reason: 'link ids sealed');
    }

    final pulled = await b.sync(server); // pages of 3 → has_more loop
    expect(pulled.pulled, 4);
    expect(pulled.newConflicts, 0);
    final notes = await b.container.read(notesStateProvider.future);
    expect(notes.single.title, 'Secret plan');
    final tasks = await b.container.read(tasksStateProvider.future);
    expect(tasks.single.title, 'Pay rent');
    await b.container.read(taskLinksProvider.future);
    expect(b.container.read(taskLinksProvider.notifier).of(task.id), [
      (type: LinkType.note, id: note.id),
    ]);
    final vault = await b.container.read(vaultEntriesProvider.future);
    expect(vault.single.entry?.password, 'hunter2-very-secret');

    // Nothing left to push on either side; echoes are skipped.
    expect(await SyncLocalStore(a.db).pendingChanges(), isEmpty);
    expect(await SyncLocalStore(b.db).pendingChanges(), isEmpty);
    expect((await a.sync(server)).pulled, 0);
  });

  test('edits on both devices become a conflict on the later one', () async {
    final note = await a.container
        .read(notesStateProvider.notifier)
        .create(title: 'Draft', content: 'v1');
    await a.sync(server);
    await b.sync(server);
    await b.container.read(notesStateProvider.future);

    await a.container
        .read(notesStateProvider.notifier)
        .save(note.copyWith(content: 'from A'));
    final onB = b.container.read(notesStateProvider.notifier).byId(note.id)!;
    await b.container
        .read(notesStateProvider.notifier)
        .save(onB.copyWith(content: 'from B'));

    await a.sync(server);
    final result = await b.sync(server);
    expect(result.newConflicts, 1);

    final store = SyncLocalStore(b.db);
    final conflict = (await store.conflicts()).single;
    expect(conflict.id, note.id);
    expect(await store.pendingChanges(), isEmpty, reason: 'not pushed');

    // Keep local → B overwrites the server; A receives B's text.
    await store.keepLocal(conflict);
    await b.sync(server);
    await a.sync(server);
    final onA = await a.container.read(notesStateProvider.future);
    expect(onA.single.content, 'from B');
    expect(await store.conflictCount(), 0);
  });

  test('use remote replaces the local copy', () async {
    final note = await a.container
        .read(notesStateProvider.notifier)
        .create(title: 'Draft', content: 'v1');
    await a.sync(server);
    await b.sync(server);
    await b.container.read(notesStateProvider.future);
    await a.container
        .read(notesStateProvider.notifier)
        .save(note.copyWith(content: 'from A'));
    final onB = b.container.read(notesStateProvider.notifier).byId(note.id)!;
    await b.container
        .read(notesStateProvider.notifier)
        .save(onB.copyWith(content: 'from B'));
    await a.sync(server);
    await b.sync(server);

    final store = SyncLocalStore(b.db);
    await store.useRemote((await store.conflicts()).single);
    b.container.invalidate(notesStateProvider);
    expect(
      (await b.container.read(notesStateProvider.future)).single.content,
      'from A',
    );
    expect(await store.pendingChanges(), isEmpty);
  });

  test('deletes propagate, then synced tombstones are purged', () async {
    final note = await a.container
        .read(notesStateProvider.notifier)
        .create(title: 'Old', content: '');
    await a.sync(server);
    await b.sync(server);

    await a.container.read(notesStateProvider.notifier).delete(note.id);
    await a.sync(server);
    await b.sync(server);
    expect(await b.container.read(notesStateProvider.future), isEmpty);
    expect(await b.db.getNote(note.id), isNotNull, reason: 'kept < 1 min');

    a.now = a.now.add(const Duration(minutes: 2));
    await a.sync(server);
    expect(await a.db.getNote(note.id), isNull, reason: 'purged');
  });

  test('a removed link reaches the other device through a tombstone', () async {
    final note = await a.container
        .read(notesStateProvider.notifier)
        .create(title: 'Doc', content: '');
    final task = await a.container
        .read(tasksStateProvider.notifier)
        .create(_task('Read doc'), links: [(type: LinkType.note, id: note.id)]);
    await a.sync(server);
    await b.sync(server);
    await b.container.read(taskLinksProvider.future);
    expect(
      b.container.read(taskLinksProvider.notifier).of(task.id),
      hasLength(1),
    );

    await a.container.read(taskLinksProvider.future);
    await a.container.read(taskLinksProvider.notifier).remove(task.id, (
      type: LinkType.note,
      id: note.id,
    ));
    expect(await SyncLocalStore(a.db).pendingChanges(), hasLength(1));
    await a.sync(server);
    expect(await SyncLocalStore(a.db).pendingChanges(), isEmpty);

    await b.sync(server);
    await b.container.read(taskLinksProvider.future);
    expect(b.container.read(taskLinksProvider.notifier).of(task.id), isEmpty);
  });

  test('an attachment arriving before its note waits for it', () async {
    final notes = a.container.read(notesStateProvider.notifier);
    final note = await notes.create(title: 'With file', content: '');
    await a.container
        .read(notesRepositoryProvider)
        .addAttachment(
          noteId: note.id,
          bytes: Uint8List.fromList(List.filled(1000, 7)),
          name: 'scan.pdf',
          mimeType: 'application/pdf',
          workspaceKey: a.container.read(workspaceLockStateProvider)!,
        );
    await a.sync(server);
    // Editing the note moves it after the attachment in `seq` order.
    await notes.save(note.copyWith(content: 'edited'));
    await a.sync(server);

    await b.sync(server);
    final attachments = await b.container
        .read(notesRepositoryProvider)
        .listAttachments(
          note.id,
          b.container.read(workspaceLockStateProvider)!,
        );
    expect(attachments.single.name, 'scan.pdf');
    expect(attachments.single.size, 1000);
  });
}
