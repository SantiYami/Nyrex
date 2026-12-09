// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Notes state (`modules/notes.md`). Everything here watches the Workspace
/// Lock: when it locks, decrypted notes, folders and tags are dropped.
library;

import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:nyrex/core/sync/workspace_revision.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/modules/notes/data/repositories/notes_repository_impl.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/domain/entities/note_attachment.dart';
import 'package:nyrex/modules/notes/domain/entities/note_folder.dart';
import 'package:nyrex/modules/notes/domain/entities/note_tag.dart';
import 'package:nyrex/modules/notes/domain/entities/note_version.dart';
import 'package:nyrex/modules/notes/domain/repositories/notes_repository.dart';
import 'package:nyrex/modules/notes/domain/wikilinks.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'notes_provider.g.dart';

SecretKey _requireKey(Ref ref) {
  final key = ref.read(workspaceLockStateProvider);
  if (key == null) throw StateError('Workspace is locked');
  return key;
}

/// What one delete removed, so one Undo restores it (D-029).
typedef NotesDeleteBatch = ({List<String> noteIds, List<String> folderIds});

// ── Notes ───────────────────────────────────────────────────────────────

/// Active notes, most recently updated first.
@Riverpod(keepAlive: true)
class NotesState extends _$NotesState {
  /// Newest snapshot per note seen this session (D-031 rate limit).
  final _lastSnapshot = <String, DateTime>{};

  @override
  Future<List<Note>> build() async {
    final key = ref.watch(workspaceLockStateProvider);
    final revision = ref.watch(workspaceRevisionProvider);
    _lastSnapshot.clear();
    if (key == null) return const [];
    final notes = await ref.read(notesRepositoryProvider).listNotes(key);
    if (revision != _linkedRevision) {
      // Notes from another device: rebuild the backlink index (D-030).
      _linkedRevision = revision;
      Future.microtask(_rebuildAllLinks);
    }
    return _sorted(notes);
  }

  /// Revision whose notes were last indexed for backlinks.
  int _linkedRevision = 0;

  NotesRepository get _repo => ref.read(notesRepositoryProvider);

  List<Note> get _current => state.value ?? const [];

  static List<Note> _sorted(List<Note> notes) =>
      [...notes]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  void _put(Iterable<Note> changed) {
    final byId = {for (final n in _current) n.id: n};
    for (final n in changed) {
      byId[n.id] = n;
    }
    state = AsyncData(_sorted(byId.values.toList()));
  }

  Note? byId(String id) {
    for (final n in _current) {
      if (n.id == id) return n;
    }
    return null;
  }

  /// Creates a note (empty by default) and returns it.
  Future<Note> create({
    String title = '',
    String content = '',
    String? folderId,
  }) async {
    final now = DateTime.now();
    final note = await _repo.saveNote(
      Note(
        id: newNoteId(),
        title: title,
        content: content,
        folderId: folderId,
        createdAt: now,
        updatedAt: now,
      ),
      _requireKey(ref),
    );
    _put([note]);
    await _rebuildAllLinks();
    return note;
  }

  /// Saves an edited note (auto-save). Renames rewrite `[[links]]` in other
  /// notes (D-030); snapshots at most every 5 minutes (D-031).
  Future<Note> save(Note edited) async {
    final key = _requireKey(ref);
    final before = byId(edited.id);
    final saved = await _repo.saveNote(edited, key);
    final changed = <Note>[saved];

    final renamed =
        before != null &&
        before.title.trim().isNotEmpty &&
        before.title.trim().toLowerCase() != saved.title.trim().toLowerCase();
    if (renamed) {
      for (final other in _current) {
        if (other.id == saved.id) continue;
        final rewritten = renameWikiLinks(
          other.content,
          before.title,
          saved.title,
        );
        if (rewritten != other.content) {
          changed.add(
            await _repo.saveNote(other.copyWith(content: rewritten), key),
          );
        }
      }
    }
    _put(changed);

    await _maybeSnapshot(saved, key);
    if (renamed || before?.title != saved.title) {
      await _rebuildAllLinks();
    } else {
      await _rebuildLinks(saved);
    }
    return saved;
  }

  Future<void> _maybeSnapshot(Note note, SecretKey key) async {
    final last = _lastSnapshot[note.id] ?? await _repo.lastSnapshotAt(note.id);
    final now = DateTime.now();
    if (last != null && now.difference(last) < NoteVersion.snapshotInterval) {
      _lastSnapshot[note.id] = last;
      return;
    }
    await _repo.snapshot(note, key);
    _lastSnapshot[note.id] = now;
  }

  Set<String> _targetsOf(Note note) => {
    for (final title in extractLinkTitles(note.content))
      if (resolveWikiLink(title, _current) case final target?)
        if (target.id != note.id) target.id,
  };

  Future<void> _rebuildLinks(Note note) =>
      _repo.setLinks(note.id, _targetsOf(note));

  /// A title change can resolve or break links in any note (D-030).
  Future<void> _rebuildAllLinks() async {
    for (final n in _current) {
      await _rebuildLinks(n);
    }
  }

  Future<Note> moveToFolder(String id, String? folderId) =>
      save(byId(id)!.copyWith(folderId: () => folderId));

  Future<Note> duplicate(String id) {
    final source = byId(id)!;
    return create(
      title: '${source.displayTitle} (copy)',
      content: source.content,
      folderId: source.folderId,
    );
  }

  /// Soft-deletes one note (D-029). Returns the batch for Undo.
  Future<NotesDeleteBatch> delete(String id) async {
    await _repo.deleteBatch(noteIds: [id]);
    state = AsyncData([
      for (final n in _current)
        if (n.id != id) n,
    ]);
    await _rebuildAllLinks();
    return (noteIds: [id], folderIds: const <String>[]);
  }

  /// Undo of a note or folder delete.
  Future<void> restore(NotesDeleteBatch batch) async {
    await _repo.restoreBatch(
      noteIds: batch.noteIds,
      folderIds: batch.folderIds,
    );
    ref.invalidate(noteFoldersProvider);
    ref.invalidateSelf();
    await future;
    await _rebuildAllLinks();
  }

  /// Removes a deleted tag from every note (D-028).
  Future<void> removeTag(String tagId) async {
    final key = _requireKey(ref);
    final changed = <Note>[];
    for (final n in _current) {
      if (!n.tagIds.contains(tagId)) continue;
      changed.add(
        await _repo.saveNote(
          n.copyWith(tagIds: [...n.tagIds]..remove(tagId)),
          key,
        ),
      );
    }
    _put(changed);
  }

  /// Snapshots the current content, then restores [version] (S3.5).
  Future<Note> restoreVersion(Note current, NoteVersion version) async {
    final key = _requireKey(ref);
    await _repo.snapshot(current, key);
    _lastSnapshot[current.id] = DateTime.now();
    return save(
      current.copyWith(title: version.title, content: version.content),
    );
  }

  /// Notes deleted together with folders leave the list (D-029).
  void dropDeleted(Iterable<String> ids) {
    final gone = ids.toSet();
    state = AsyncData([
      for (final n in _current)
        if (!gone.contains(n.id)) n,
    ]);
  }

  /// Rebuilds links after a folder delete or restore.
  Future<void> refreshLinks() => _rebuildAllLinks();
}

/// Notes linking to [noteId] (D-030), computed from the decrypted text.
@riverpod
List<Note> noteBacklinks(Ref ref, String noteId) {
  final notes = ref.watch(notesStateProvider).value ?? const <Note>[];
  return [
    for (final n in notes)
      if (n.id != noteId &&
          extractLinkTitles(
            n.content,
          ).any((t) => resolveWikiLink(t, notes)?.id == noteId))
        n,
  ];
}

// ── Folders ─────────────────────────────────────────────────────────────

class FolderDepthException implements Exception {
  const FolderDepthException();
  @override
  String toString() => 'Folders nest at most ${NoteFolder.maxDepth} levels.';
}

@Riverpod(keepAlive: true)
class NoteFolders extends _$NoteFolders {
  @override
  Future<List<NoteFolder>> build() async {
    final key = ref.watch(workspaceLockStateProvider);
    ref.watch(workspaceRevisionProvider); // reload after sync
    if (key == null) return const [];
    final folders = await ref.read(notesRepositoryProvider).listFolders(key);
    folders.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return folders;
  }

  List<NoteFolder> get _current => state.value ?? const [];

  /// 1 for a root folder.
  int depthOf(String? folderId) {
    var depth = 0;
    var id = folderId;
    while (id != null) {
      depth++;
      id = _current.where((f) => f.id == id).firstOrNull?.parentId;
    }
    return depth;
  }

  /// Ids of [folderId] and every folder below it.
  Set<String> subtree(String folderId) {
    final out = {folderId};
    var grew = true;
    while (grew) {
      grew = false;
      for (final f in _current) {
        if (f.parentId != null && out.contains(f.parentId) && out.add(f.id)) {
          grew = true;
        }
      }
    }
    return out;
  }

  /// Height of the subtree rooted at [folderId] (1 = no subfolders).
  int _height(String folderId) {
    final children = _current.where((f) => f.parentId == folderId);
    if (children.isEmpty) return 1;
    return 1 +
        children.map((c) => _height(c.id)).reduce((a, b) => a > b ? a : b);
  }

  Future<NoteFolder> create(String name, {String? parentId}) async {
    if (depthOf(parentId) + 1 > NoteFolder.maxDepth) {
      throw const FolderDepthException();
    }
    final folder = await ref
        .read(notesRepositoryProvider)
        .saveFolder(
          NoteFolder(
            id: const Uuid().v4(),
            name: name.trim(),
            parentId: parentId,
            createdAt: DateTime.now(),
          ),
          _requireKey(ref),
        );
    ref.invalidateSelf();
    return folder;
  }

  Future<void> rename(NoteFolder folder, String name) async {
    await ref
        .read(notesRepositoryProvider)
        .saveFolder(folder.copyWith(name: name.trim()), _requireKey(ref));
    ref.invalidateSelf();
  }

  /// Moves [folder] under [parentId] (null = root). Refuses cycles and
  /// nesting deeper than [NoteFolder.maxDepth].
  Future<void> move(NoteFolder folder, String? parentId) async {
    if (parentId != null && subtree(folder.id).contains(parentId)) return;
    if (depthOf(parentId) + _height(folder.id) > NoteFolder.maxDepth) {
      throw const FolderDepthException();
    }
    await ref
        .read(notesRepositoryProvider)
        .saveFolder(
          folder.copyWith(parentId: () => parentId),
          _requireKey(ref),
        );
    ref.invalidateSelf();
  }

  /// Notes inside [folderId] and its subfolders (for the confirmation).
  List<Note> notesIn(String folderId) {
    final ids = subtree(folderId);
    final notes = ref.read(notesStateProvider).value ?? const <Note>[];
    return [
      for (final n in notes)
        if (n.folderId != null && ids.contains(n.folderId)) n,
    ];
  }

  /// Soft-deletes the folder, its subfolders and their notes (D-029).
  Future<NotesDeleteBatch> delete(String folderId) async {
    final folderIds = subtree(folderId).toList();
    final noteIds = [for (final n in notesIn(folderId)) n.id];
    await ref
        .read(notesRepositoryProvider)
        .deleteBatch(noteIds: noteIds, folderIds: folderIds);
    final notes = ref.read(notesStateProvider.notifier)..dropDeleted(noteIds);
    ref.invalidateSelf();
    await notes.refreshLinks();
    return (noteIds: noteIds, folderIds: folderIds);
  }
}

// ── Tags (D-028) ────────────────────────────────────────────────────────

@Riverpod(keepAlive: true)
class NoteTags extends _$NoteTags {
  @override
  Future<List<NoteTag>> build() async {
    final key = ref.watch(workspaceLockStateProvider);
    ref.watch(workspaceRevisionProvider); // reload after sync
    if (key == null) return const [];
    return ref.read(notesRepositoryProvider).listTags(key);
  }

  Future<NoteTag> create(String name) async {
    final tag = await ref
        .read(notesRepositoryProvider)
        .createTag(name, _requireKey(ref));
    ref.invalidateSelf();
    return tag;
  }

  Future<void> rename(NoteTag tag, String name) async {
    await ref
        .read(notesRepositoryProvider)
        .saveTag(tag.copyWith(name: name.trim()), _requireKey(ref));
    ref.invalidateSelf();
  }

  Future<void> recolor(NoteTag tag, int colorIndex) async {
    await ref
        .read(notesRepositoryProvider)
        .saveTag(tag.copyWith(colorIndex: colorIndex), _requireKey(ref));
    ref.invalidateSelf();
  }

  /// Deletes the tag and removes it from every note (D-028).
  Future<void> delete(String id) async {
    await ref.read(notesRepositoryProvider).deleteTag(id);
    await ref.read(notesStateProvider.notifier).removeTag(id);
    ref.invalidateSelf();
  }
}

// ── Versions & attachments ──────────────────────────────────────────────

@riverpod
Future<List<NoteVersion>> noteVersions(Ref ref, String noteId) async {
  final key = ref.watch(workspaceLockStateProvider);
  if (key == null) return const [];
  return ref.read(notesRepositoryProvider).listVersions(noteId, key);
}

@riverpod
class NoteAttachments extends _$NoteAttachments {
  @override
  Future<List<NoteAttachment>> build(String noteId) async {
    final key = ref.watch(workspaceLockStateProvider);
    ref.watch(workspaceRevisionProvider); // reload after sync
    if (key == null) return const [];
    return ref.read(notesRepositoryProvider).listAttachments(noteId, key);
  }

  Future<void> add({
    required Uint8List bytes,
    required String name,
    required String mimeType,
  }) async {
    await ref
        .read(notesRepositoryProvider)
        .addAttachment(
          noteId: noteId,
          bytes: bytes,
          name: name,
          mimeType: mimeType,
          workspaceKey: _requireKey(ref),
        );
    ref.invalidateSelf();
  }

  Future<void> remove(String id) async {
    await ref.read(notesRepositoryProvider).deleteAttachment(id);
    ref.invalidateSelf();
  }
}

// ── UI state ────────────────────────────────────────────────────────────

/// Sidebar tag filter (S3.3); `null` = all notes.
@Riverpod(keepAlive: true)
class NotesTagFilter extends _$NotesTagFilter {
  @override
  String? build() {
    ref.watch(workspaceLockStateProvider);
    return null;
  }

  void set(String? tagId) => state = tagId;
}

/// Expanded folders in the tree (kept while unlocked).
@Riverpod(keepAlive: true)
class ExpandedNoteFolders extends _$ExpandedNoteFolders {
  @override
  Set<String> build() {
    ref.watch(workspaceLockStateProvider);
    return const {};
  }

  void toggle(String id) =>
      state = state.contains(id) ? ({...state}..remove(id)) : {...state, id};

  void expandAll(Iterable<String> ids) => state = {...state, ...ids};
}

/// The note open in the editor.
@Riverpod(keepAlive: true)
class SelectedNote extends _$SelectedNote {
  @override
  String? build() {
    ref.watch(workspaceLockStateProvider);
    return null;
  }

  void select(String? id) => state = id;
}
