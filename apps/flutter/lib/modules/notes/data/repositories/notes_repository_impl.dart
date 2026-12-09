// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/crypto/workspace_crypto.dart';
import 'package:nyrex/design_system/tokens/colors.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/domain/entities/note_attachment.dart';
import 'package:nyrex/modules/notes/domain/entities/note_folder.dart';
import 'package:nyrex/modules/notes/domain/entities/note_tag.dart';
import 'package:nyrex/modules/notes/domain/entities/note_version.dart';
import 'package:nyrex/modules/notes/domain/repositories/notes_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'notes_repository_impl.g.dart';

/// Payload schema version, part of the AAD (`security.md` §3).
const int _schemaVersion = 1;

List<int> _aad(String entityType, String id) =>
    utf8.encode('$entityType:$id:$_schemaVersion');

/// New note id (UUID v4).
String newNoteId() => const Uuid().v4();

class NotesRepositoryImpl implements NotesRepository {
  NotesRepositoryImpl(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  Future<Uint8List> _seal(
    Map<String, Object?> json,
    String type,
    String id,
    SecretKey key,
  ) => WorkspaceCrypto.encrypt(jsonEncode(json), key, aad: _aad(type, id));

  Future<Map<String, Object?>> _open(
    Uint8List blob,
    String type,
    String id,
    SecretKey key,
  ) async =>
      jsonDecode(await WorkspaceCrypto.decrypt(blob, key, aad: _aad(type, id)))
          as Map<String, Object?>;

  // ── Notes ─────────────────────────────────────────────────────────────

  @override
  Future<List<Note>> listNotes(SecretKey workspaceKey) async {
    final rows = await _db.getActiveNotes();
    return [
      for (final r in rows)
        Note.fromPayload(
          await _open(r.payload, 'note', r.id, workspaceKey),
          id: r.id,
          version: r.version,
          createdAt: r.createdAt,
          updatedAt: r.updatedAt,
        ),
    ];
  }

  @override
  Future<Note> saveNote(Note note, SecretKey workspaceKey) async {
    final existing = await _db.getNote(note.id);
    final saved = note.copyWith(
      version: (existing?.version ?? 0) + 1,
      updatedAt: DateTime.now(),
    );
    await _db.upsertNote(
      NotesCompanion(
        id: Value(saved.id),
        payload: Value(
          await _seal(saved.toPayload(), 'note', saved.id, workspaceKey),
        ),
        version: Value(saved.version),
        syncStatus: const Value('pending'),
        createdAt: Value(saved.createdAt),
        updatedAt: Value(saved.updatedAt),
      ),
    );
    return saved;
  }

  @override
  Future<void> deleteBatch({
    Iterable<String> noteIds = const [],
    Iterable<String> folderIds = const [],
  }) => _db.setNotesAndFoldersDeleted(
    noteIds: noteIds,
    folderIds: folderIds,
    deletedAt: DateTime.now(),
  );

  @override
  Future<void> restoreBatch({
    Iterable<String> noteIds = const [],
    Iterable<String> folderIds = const [],
  }) => _db.setNotesAndFoldersDeleted(
    noteIds: noteIds,
    folderIds: folderIds,
    deletedAt: null,
  );

  // ── Folders ───────────────────────────────────────────────────────────

  @override
  Future<List<NoteFolder>> listFolders(SecretKey workspaceKey) async {
    final rows = await _db.getActiveNoteFolders();
    return [
      for (final r in rows)
        NoteFolder.fromPayload(
          await _open(r.payload, 'note_folder', r.id, workspaceKey),
          id: r.id,
          createdAt: r.createdAt,
        ),
    ];
  }

  @override
  Future<NoteFolder> saveFolder(
    NoteFolder folder,
    SecretKey workspaceKey,
  ) async {
    await _db.upsertNoteFolder(
      NoteFoldersCompanion(
        id: Value(folder.id),
        payload: Value(
          await _seal(
            folder.toPayload(),
            'note_folder',
            folder.id,
            workspaceKey,
          ),
        ),
        syncStatus: const Value('pending'),
        createdAt: Value(folder.createdAt),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return folder;
  }

  // ── Tags (D-028) ──────────────────────────────────────────────────────

  @override
  Future<List<NoteTag>> listTags(SecretKey workspaceKey) async {
    final rows = await _db.getActiveNoteTags();
    final tags = [
      for (final r in rows)
        NoteTag.fromPayload(
          await _open(r.payload, 'note_tag', r.id, workspaceKey),
          id: r.id,
          createdAt: r.createdAt,
        ),
    ];
    tags.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return tags;
  }

  @override
  Future<NoteTag> createTag(String name, SecretKey workspaceKey) async {
    // D-025: palette colors in creation order (deleted tags count too, so a
    // recreated tag does not repeat the previous color).
    final count = await _db.countAllNoteTags();
    final tag = NoteTag(
      id: _uuid.v4(),
      name: name.trim(),
      colorIndex: count % kTagPalette.length,
      createdAt: DateTime.now(),
    );
    return saveTag(tag, workspaceKey);
  }

  @override
  Future<NoteTag> saveTag(NoteTag tag, SecretKey workspaceKey) async {
    await _db.upsertNoteTag(
      NoteTagsCompanion(
        id: Value(tag.id),
        payload: Value(
          await _seal(tag.toPayload(), 'note_tag', tag.id, workspaceKey),
        ),
        syncStatus: const Value('pending'),
        createdAt: Value(tag.createdAt),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return tag;
  }

  @override
  Future<void> deleteTag(String id) => _db.setNoteTagDeleted(id);

  // ── Versions (D-031) ──────────────────────────────────────────────────

  @override
  Future<void> snapshot(Note note, SecretKey workspaceKey) async {
    final id = _uuid.v4();
    await _db.insertNoteVersion(
      NoteVersionsCompanion.insert(
        id: id,
        noteId: note.id,
        payload: await _seal(
          {'title': note.title, 'content': note.content},
          'note_version',
          id,
          workspaceKey,
        ),
        createdAt: DateTime.now(),
      ),
    );
    await _db.pruneNoteVersions(note.id, NoteVersion.maxPerNote);
  }

  @override
  Future<List<NoteVersion>> listVersions(
    String noteId,
    SecretKey workspaceKey,
  ) async {
    final rows = await _db.getNoteVersions(noteId);
    return [
      for (final r in rows)
        await () async {
          final json = await _open(
            r.payload,
            'note_version',
            r.id,
            workspaceKey,
          );
          return NoteVersion(
            id: r.id,
            noteId: r.noteId,
            title: json['title']! as String,
            content: json['content']! as String,
            createdAt: r.createdAt,
          );
        }(),
    ];
  }

  @override
  Future<DateTime?> lastSnapshotAt(String noteId) async {
    final rows = await _db.getNoteVersions(noteId);
    return rows.isEmpty ? null : rows.first.createdAt;
  }

  // ── Links (D-030) ─────────────────────────────────────────────────────

  @override
  Future<void> setLinks(String sourceId, Set<String> targetIds) =>
      _db.replaceNoteLinks(sourceId, targetIds);

  @override
  Future<List<String>> backlinkSourceIds(String targetId) =>
      _db.getBacklinkSourceIds(targetId);

  // ── Attachments ───────────────────────────────────────────────────────

  @override
  Future<NoteAttachment> addAttachment({
    required String noteId,
    required Uint8List bytes,
    required String name,
    required String mimeType,
    required SecretKey workspaceKey,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await _db.insertAttachment(
      AttachmentsCompanion.insert(
        id: id,
        noteId: noteId,
        meta: await _seal(
          {'name': name, 'mime_type': mimeType},
          'attachment_meta',
          id,
          workspaceKey,
        ),
        fileCipher: await WorkspaceCrypto.encryptBytes(
          bytes,
          workspaceKey,
          aad: _aad('attachment_file', id),
        ),
        fileSize: bytes.length,
        createdAt: Value(now),
      ),
    );
    return NoteAttachment(
      id: id,
      noteId: noteId,
      name: name,
      mimeType: mimeType,
      size: bytes.length,
      createdAt: now,
    );
  }

  @override
  Future<List<NoteAttachment>> listAttachments(
    String noteId,
    SecretKey workspaceKey,
  ) async {
    final rows = await _db.getActiveAttachments(noteId);
    return [
      for (final r in rows)
        await () async {
          final meta = await _open(
            r.meta,
            'attachment_meta',
            r.id,
            workspaceKey,
          );
          return NoteAttachment(
            id: r.id,
            noteId: r.noteId,
            name: meta['name']! as String,
            mimeType: meta['mime_type']! as String,
            size: r.fileSize,
            createdAt: r.createdAt,
          );
        }(),
    ];
  }

  @override
  Future<void> deleteAttachment(String id) => _db.setAttachmentDeleted(id);
}

@Riverpod(keepAlive: true)
NotesRepository notesRepository(Ref ref) =>
    NotesRepositoryImpl(ref.watch(appDatabaseProvider));
