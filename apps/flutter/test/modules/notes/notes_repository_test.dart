// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/crypto/workspace_crypto.dart';
import 'package:nyrex/modules/notes/data/repositories/notes_repository_impl.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/domain/entities/note_folder.dart';
import 'package:nyrex/modules/notes/domain/entities/note_version.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late NotesRepositoryImpl repo;
  final key = SecretKeyData.random(length: 32);

  Note make(String title, {String content = 'body', String? folderId}) {
    final now = DateTime.now();
    return Note(
      id: newNoteId(),
      title: title,
      content: content,
      folderId: folderId,
      createdAt: now,
      updatedAt: now,
    );
  }

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = NotesRepositoryImpl(db);
  });

  tearDown(() => db.close());

  test('payload is encrypted with the record AAD (security.md §3)', () async {
    final note = await repo.saveNote(make('Secret plan'), key);
    final row = (await db.getNote(note.id))!;
    expect(
      utf8.decode(row.payload, allowMalformed: true),
      isNot(contains('Secret')),
    );
    expect(row.version, 1);

    // The same ciphertext under another id fails (AAD binds the id).
    final other = make('x');
    await repo.saveNote(other, key);
    await db.upsertNote(
      NotesCompanion.insert(id: other.id, payload: row.payload),
    );
    await expectLater(
      repo.listNotes(key),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
  });

  test('save bumps the version; content round-trips', () async {
    final note = await repo.saveNote(make('A', content: '# Hi\n[[B]]'), key);
    final again = await repo.saveNote(note.copyWith(title: 'A2'), key);
    expect(again.version, 2);
    final listed = await repo.listNotes(key);
    expect(listed.single.title, 'A2');
    expect(listed.single.content, '# Hi\n[[B]]');
  });

  test(
    'folder batch delete hides notes and folders; restore brings them back (D-029)',
    () async {
      final now = DateTime.now();
      final folder = await repo.saveFolder(
        NoteFolder(id: 'f1', name: 'Work', createdAt: now),
        key,
      );
      final inside = await repo.saveNote(make('In', folderId: folder.id), key);
      await repo.saveNote(make('Out'), key);

      await repo.deleteBatch(noteIds: [inside.id], folderIds: [folder.id]);
      expect((await repo.listNotes(key)).map((n) => n.title), ['Out']);
      expect(await repo.listFolders(key), isEmpty);

      await repo.restoreBatch(noteIds: [inside.id], folderIds: [folder.id]);
      expect((await repo.listNotes(key)).length, 2);
      expect((await repo.listFolders(key)).single.name, 'Work');
    },
  );

  test('versions are encrypted and pruned to the newest 50 (S3.5)', () async {
    final note = await repo.saveNote(make('V'), key);
    for (var i = 0; i < NoteVersion.maxPerNote + 3; i++) {
      await repo.snapshot(note.copyWith(content: 'v$i'), key);
    }
    final versions = await repo.listVersions(note.id, key);
    expect(versions, hasLength(NoteVersion.maxPerNote));
    expect(versions.first.content, 'v${NoteVersion.maxPerNote + 2}');
    expect(await repo.lastSnapshotAt(note.id), isNotNull);
  });

  test('tags get D-025 colors in creation order', () async {
    final a = await repo.createTag('Ideas', key);
    final b = await repo.createTag('Work', key);
    expect([a.colorIndex, b.colorIndex], [0, 1]);
    await repo.deleteTag(a.id);
    final c = await repo.createTag('New', key);
    expect(c.colorIndex, 2);
    expect((await repo.listTags(key)).map((t) => t.name), ['Work', 'New']);
  });

  test('attachments store encrypted bytes and metadata', () async {
    final note = await repo.saveNote(make('With file'), key);
    final bytes = utf8.encode('file contents');
    await repo.addAttachment(
      noteId: note.id,
      bytes: bytes,
      name: 'notes.txt',
      mimeType: 'text/plain',
      workspaceKey: key,
    );
    final list = await repo.listAttachments(note.id, key);
    expect(list.single.name, 'notes.txt');
    expect(list.single.size, bytes.length);
    final row = (await db.getAttachment(list.single.id))!;
    expect(
      utf8.decode(row.fileCipher, allowMalformed: true),
      isNot(contains('contents')),
    );
    final clear = await WorkspaceCrypto.decryptBytes(
      row.fileCipher,
      key,
      aad: utf8.encode('attachment_file:${row.id}:1'),
    );
    expect(utf8.decode(clear), 'file contents');
  });
}
