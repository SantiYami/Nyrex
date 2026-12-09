// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami
library;

import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/domain/entities/note_attachment.dart';
import 'package:nyrex/modules/notes/domain/entities/note_folder.dart';
import 'package:nyrex/modules/notes/domain/entities/note_tag.dart';
import 'package:nyrex/modules/notes/domain/entities/note_version.dart';

/// Every method that reads or writes content takes the Workspace Key.
/// Decryption failures are thrown, never skipped (security.md).
abstract class NotesRepository {
  // Notes
  Future<List<Note>> listNotes(SecretKey workspaceKey);

  /// Inserts or updates; bumps `version` and `updated_at`.
  Future<Note> saveNote(Note note, SecretKey workspaceKey);

  /// Soft-deletes notes and folders as one batch (D-029).
  Future<void> deleteBatch({
    Iterable<String> noteIds = const [],
    Iterable<String> folderIds = const [],
  });
  Future<void> restoreBatch({
    Iterable<String> noteIds = const [],
    Iterable<String> folderIds = const [],
  });

  // Folders
  Future<List<NoteFolder>> listFolders(SecretKey workspaceKey);
  Future<NoteFolder> saveFolder(NoteFolder folder, SecretKey workspaceKey);

  // Tags (D-028)
  Future<List<NoteTag>> listTags(SecretKey workspaceKey);
  Future<NoteTag> createTag(String name, SecretKey workspaceKey);
  Future<NoteTag> saveTag(NoteTag tag, SecretKey workspaceKey);
  Future<void> deleteTag(String id);

  // Versions (D-031)
  Future<void> snapshot(Note note, SecretKey workspaceKey);
  Future<List<NoteVersion>> listVersions(String noteId, SecretKey workspaceKey);

  /// When the newest snapshot of [noteId] was taken (no decryption).
  Future<DateTime?> lastSnapshotAt(String noteId);

  // Links (D-030)
  Future<void> setLinks(String sourceId, Set<String> targetIds);
  Future<List<String>> backlinkSourceIds(String targetId);

  // Attachments
  Future<NoteAttachment> addAttachment({
    required String noteId,
    required Uint8List bytes,
    required String name,
    required String mimeType,
    required SecretKey workspaceKey,
  });
  Future<List<NoteAttachment>> listAttachments(
    String noteId,
    SecretKey workspaceKey,
  );
  Future<void> deleteAttachment(String id);
}
