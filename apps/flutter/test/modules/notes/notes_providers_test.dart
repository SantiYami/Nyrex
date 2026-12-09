// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late ProviderContainer container;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    await container
        .read(workspaceLockStateProvider.notifier)
        .setup('correct horse battery');
    await container.read(notesStateProvider.future);
    await container.read(noteFoldersProvider.future);
    await container.read(noteTagsProvider.future);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  NotesState notes() => container.read(notesStateProvider.notifier);

  test('rename rewrites [[links]] and keeps backlinks (D-030)', () async {
    final plan = await notes().create(title: 'Plan');
    final idea = await notes().create(title: 'Idea', content: 'see [[plan]]');
    expect(container.read(noteBacklinksProvider(plan.id)).single.id, idea.id);
    expect(await db.getBacklinkSourceIds(plan.id), [idea.id]);

    await notes().save(notes().byId(plan.id)!.copyWith(title: 'Roadmap'));
    expect(notes().byId(idea.id)!.content, 'see [[Roadmap]]');
    expect(container.read(noteBacklinksProvider(plan.id)).single.id, idea.id);
    expect(await db.getBacklinkSourceIds(plan.id), [idea.id]);
  });

  test('a new note resolves links that were dangling (D-030)', () async {
    final a = await notes().create(title: 'A', content: '[[Later]]');
    expect(await db.getBacklinkSourceIds(a.id), isEmpty);
    final later = await notes().create(title: 'Later');
    expect(await db.getBacklinkSourceIds(later.id), [a.id]);
  });

  test(
    'snapshots at most once per 5 minutes; restore keeps the current (D-031)',
    () async {
      final n = await notes().create(title: 'T', content: 'one');
      await notes().save(notes().byId(n.id)!.copyWith(content: 'two'));
      await notes().save(notes().byId(n.id)!.copyWith(content: 'three'));
      var versions = await container.read(noteVersionsProvider(n.id).future);
      expect(versions.map((v) => v.content), ['two']);

      final restored = await notes().restoreVersion(
        notes().byId(n.id)!,
        versions.single,
      );
      expect(restored.content, 'two');
      container.invalidate(noteVersionsProvider(n.id));
      versions = await container.read(noteVersionsProvider(n.id).future);
      expect(versions.first.content, 'three');
    },
  );

  test('deleting a tag removes it from every note (D-028)', () async {
    final tag = await container.read(noteTagsProvider.notifier).create('Work');
    final n = await notes().create(title: 'Tagged');
    await notes().save(notes().byId(n.id)!.copyWith(tagIds: [tag.id]));
    await container.read(noteTagsProvider.notifier).delete(tag.id);
    expect(notes().byId(n.id)!.tagIds, isEmpty);
    expect(await container.read(noteTagsProvider.future), isEmpty);
  });

  test(
    'folder delete takes subfolders and notes; undo restores (D-029)',
    () async {
      final folders = container.read(noteFoldersProvider.notifier);
      final top = await folders.create('Top');
      await container.read(noteFoldersProvider.future);
      final sub = await folders.create('Sub', parentId: top.id);
      await container.read(noteFoldersProvider.future);
      await notes().create(title: 'Deep', folderId: sub.id);
      await notes().create(title: 'Root');

      final batch = await folders.delete(top.id);
      expect(batch.folderIds.toSet(), {top.id, sub.id});
      expect(container.read(notesStateProvider).value!.map((n) => n.title), [
        'Root',
      ]);

      await notes().restore(batch);
      expect((await container.read(notesStateProvider.future)).length, 2);
      expect((await container.read(noteFoldersProvider.future)).length, 2);
    },
  );

  test('folders nest at most 3 levels (S3.2)', () async {
    final folders = container.read(noteFoldersProvider.notifier);
    final a = await folders.create('A');
    await container.read(noteFoldersProvider.future);
    final b = await folders.create('B', parentId: a.id);
    await container.read(noteFoldersProvider.future);
    final c = await folders.create('C', parentId: b.id);
    await container.read(noteFoldersProvider.future);
    expect(
      () => folders.create('D', parentId: c.id),
      throwsA(isA<FolderDepthException>()),
    );
    final other = await folders.create('Other');
    await container.read(noteFoldersProvider.future);
    // Other under C would be a 4th level.
    await expectLater(
      folders.move(other, c.id),
      throwsA(isA<FolderDepthException>()),
    );
    // B (with C below it) under Other stays at 3 levels.
    final bNow = (await container.read(
      noteFoldersProvider.future,
    )).firstWhere((f) => f.id == b.id);
    await folders.move(bNow, other.id);
    await container.read(noteFoldersProvider.future);
    expect(folders.depthOf(c.id), 3);
  });

  test('lock drops decrypted notes', () async {
    await notes().create(title: 'Secret');
    container.read(workspaceLockStateProvider.notifier).lock();
    expect(await container.read(notesStateProvider.future), isEmpty);
  });
}
