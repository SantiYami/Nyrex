// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami
library;

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:nyrex/core/sync/link_ids.dart';
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_database.g.dart';

/// Notes (`modules/notes.md`, D-027). Payload: `{title, content, folder_id,
/// tag_ids}` encrypted with the Workspace Key (`security.md` §3).
@DataClassName('NoteRow')
class Notes extends Table {
  TextColumn get id => text()(); // UUID v4
  BlobColumn get payload => blob()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  /// Last version agreed with the sync server (D-045); 0 = never synced.
  IntColumn get remoteVersion => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()(); // D-029

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Note folders. Payload: `{name, parent_id}`.
@DataClassName('NoteFolderRow')
class NoteFolders extends Table {
  TextColumn get id => text()();
  BlobColumn get payload => blob()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  /// Last version agreed with the sync server (D-045); 0 = never synced.
  IntColumn get remoteVersion => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Note tags (D-028). Payload: `{name, color}`.
@DataClassName('NoteTagRow')
class NoteTags extends Table {
  TextColumn get id => text()();
  BlobColumn get payload => blob()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  /// Last version agreed with the sync server (D-045); 0 = never synced.
  IntColumn get remoteVersion => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Note snapshots (S3.5, D-031). Payload: `{title, content}`.
@DataClassName('NoteVersionRow')
class NoteVersions extends Table {
  TextColumn get id => text()();
  TextColumn get noteId =>
      text().references(Notes, #id, onDelete: KeyAction.cascade)();
  BlobColumn get payload => blob()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// `[[wikilinks]]` between notes, rebuilt from the text on save (D-030).
/// Ids only — no user content.
@DataClassName('NoteLinkRow')
class NoteLinks extends Table {
  TextColumn get sourceNoteId =>
      text().references(Notes, #id, onDelete: KeyAction.cascade)();
  TextColumn get targetNoteId =>
      text().references(Notes, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column<Object>> get primaryKey => {sourceNoteId, targetNoteId};
}

/// Encrypted files attached to a note (glossary: Attachment). `meta` is the
/// encrypted `{name, mime_type}`; `file_cipher` the encrypted bytes.
@DataClassName('AttachmentRow')
class Attachments extends Table {
  TextColumn get id => text()();
  TextColumn get noteId =>
      text().references(Notes, #id, onDelete: KeyAction.cascade)();
  BlobColumn get meta => blob()();
  BlobColumn get fileCipher => blob()();
  IntColumn get fileSize => integer()();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  /// Last version agreed with the sync server (D-045); 0 = never synced.
  IntColumn get remoteVersion => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tasks (`modules/tasks.md` §2). Payload: every user field, subtasks
/// included, encrypted with the Workspace Key.
@DataClassName('TaskRow')
class Tasks extends Table {
  TextColumn get id => text()(); // UUID v4
  BlobColumn get payload => blob()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  /// Last version agreed with the sync server (D-045); 0 = never synced.
  IntColumn get remoteVersion => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Task tags. Payload: `{name, color}`.
@DataClassName('TaskTagRow')
class TaskTags extends Table {
  TextColumn get id => text()();
  BlobColumn get payload => blob()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  /// Last version agreed with the sync server (D-045); 0 = never synced.
  IntColumn get remoteVersion => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Generic entity ↔ entity links (D-010, D-032). Ids and type names only;
/// URLs live in the encrypted payloads.
@DataClassName('LinkRow')
class Links extends Table {
  TextColumn get sourceType => text()();
  TextColumn get sourceId => text()();
  TextColumn get targetType => text()();
  TextColumn get targetId => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  /// Last version agreed with the sync server (D-045); 0 = never synced.
  IntColumn get remoteVersion => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {
    sourceType,
    sourceId,
    targetType,
    targetId,
  };
}

/// Finance records (`modules/finance.md` §2, D-040): every entity in one
/// table. `entity_type` names the type only; the payload is encrypted with
/// AAD `finance_{type}:{id}:1`.
@DataClassName('FinanceRecordRow')
class FinanceRecords extends Table {
  TextColumn get id => text()(); // UUID v4
  TextColumn get entityType => text()();
  BlobColumn get payload => blob()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  /// Last version agreed with the sync server (D-045); 0 = never synced.
  IntColumn get remoteVersion => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Key material of the Workspace Lock (`docs/architecture/security.md` §2).
///
/// Exactly one row. Nothing here is secret on its own: the Workspace Key is
/// stored wrapped and the verifier is encrypted with it.
@DataClassName('WorkspaceKeyMetadataRow')
class WorkspaceKeyMetadata extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get kdfVersion => integer()();
  IntColumn get kdfMemoryKib => integer()();
  IntColumn get kdfIterations => integer()();
  IntColumn get kdfParallelism => integer()();
  BlobColumn get salt => blob()();
  BlobColumn get wrappedWk => blob()();
  BlobColumn get verifier => blob()();
  IntColumn get lockTimeoutSeconds =>
      integer().withDefault(const Constant(600))();

  /// Mobile background lock grace period (D-026); 0 = immediately.
  IntColumn get backgroundGraceSeconds =>
      integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Encrypted credentials of the Vault module (glossary: Vault Entry).
///
/// `modules/vault.md` §2: only sync metadata is stored in clear; every user
/// field (type included) lives in [payload], AES-GCM with AAD
/// `vault_entry:{id}:{schema}`.
@DataClassName('VaultEntryRow')
class VaultEntries extends Table {
  TextColumn get id => text()(); // UUID v4
  BlobColumn get payload => blob()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  /// Last version agreed with the sync server (D-045); 0 = never synced.
  IntColumn get remoteVersion => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()(); // soft delete

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Vault tags (name + color), encrypted like entries.
@DataClassName('VaultTagRow')
class VaultTags extends Table {
  TextColumn get id => text()(); // UUID v4
  BlobColumn get payload => blob()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  TextColumn get syncStatus => text().withDefault(const Constant('pending'))();

  /// Last version agreed with the sync server (D-045); 0 = never synced.
  IntColumn get remoteVersion => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The Account this device syncs with (`architecture/sync.md` §2, D-046).
/// At most one row; none = `Local only`. Tokens live in secure storage.
@DataClassName('SyncAccountRow')
class SyncAccount extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverUrl => text()();
  TextColumn get email => text()();
  TextColumn get userId => text()();
  IntColumn get keyVersion => integer().withDefault(const Constant(1))();

  /// Pull cursor: highest server `seq` applied.
  IntColumn get cursor => integer().withDefault(const Constant(0))();
  DateTimeColumn get lastSyncAt => dateTime().nullable()();

  /// Refresh failed (`Session ended. Sign in again.`); sync is paused.
  BoolColumn get sessionEnded => boolean().withDefault(const Constant(false))();
}

/// Server copy of a record in conflict (D-042) until the user picks a side.
@DataClassName('SyncConflictRow')
class SyncConflicts extends Table {
  TextColumn get entityType => text()();
  TextColumn get id => text()();
  BlobColumn get payload => blob()();
  IntColumn get version => integer()();
  BoolColumn get deleted => boolean()();
  DateTimeColumn get remoteUpdatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Hard-deleted rows that had reached the server (links): pushed as
/// `deleted` records, then removed (D-045).
@DataClassName('SyncTombstoneRow')
class SyncTombstones extends Table {
  TextColumn get entityType => text()();
  TextColumn get id => text()();
  IntColumn get remoteVersion => integer()();
  BlobColumn get payload => blob()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Row counts shown in the Reset Workspace modal. Nothing is decrypted.
typedef LocalDataCounts = ({
  int notes,
  int vaultEntries,
  int tasks,
  int transactions,
});

@DriftDatabase(
  tables: [
    Notes,
    NoteFolders,
    NoteTags,
    NoteVersions,
    NoteLinks,
    Attachments,
    WorkspaceKeyMetadata,
    VaultEntries,
    VaultTags,
    Tasks,
    TaskTags,
    Links,
    FinanceRecords,
    SyncAccount,
    SyncConflicts,
    SyncTombstones,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// 1 — pre-Workspace-Lock layout. 2 — Workspace Lock (D-024).
  /// 3 — Vault model of `modules/vault.md` (UUID ids, tags, soft delete).
  /// 4 — background lock grace period (D-026); additive, keeps data.
  /// 5 — Notes model of `modules/notes.md` (D-024: pre-v1 notes dropped).
  /// 6 — Tasks (`modules/tasks.md`) and the generic `links` table (D-010).
  /// 7 — Finance (`modules/finance.md`, D-040).
  /// 8 — Sync (D-045): `remote_version` on synced tables, link sync state,
  ///     account, conflicts and tombstones; additive, keeps data.
  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        // D-024: schema-1 data cannot be verified or re-wrapped. Drop it.
        for (final table in const [
          'vault_entries',
          'vault_credential_entries',
          'vault_metadata',
          'note_entries',
        ]) {
          await customStatement('DROP TABLE IF EXISTS $table');
        }
        await m.createAll();
        return;
      }
      if (from < 3) {
        // D-024 (pre-v1): the Vault table changes shape; test data is dropped.
        await customStatement('DROP TABLE IF EXISTS vault_entries');
        await m.createTable(vaultEntries);
        await m.createTable(vaultTags);
      }
      if (from < 4) {
        await m.addColumn(
          workspaceKeyMetadata,
          workspaceKeyMetadata.backgroundGraceSeconds,
        );
      }
      if (from < 5) {
        // D-024 (pre-v1): notes move to UUID ids + encrypted payloads.
        await customStatement('DROP TABLE IF EXISTS attachments');
        await customStatement('DROP TABLE IF EXISTS note_entries');
        await m.createTable(notes);
        await m.createTable(noteFolders);
        await m.createTable(noteTags);
        await m.createTable(noteVersions);
        await m.createTable(noteLinks);
        await m.createTable(attachments);
      }
      if (from < 6) {
        await m.createTable(tasks);
        await m.createTable(taskTags);
        await m.createTable(links);
      }
      if (from < 7) {
        await m.createTable(financeRecords);
      }
      if (from < 8) {
        await m.addColumn(notes, notes.remoteVersion);
        await m.addColumn(noteFolders, noteFolders.remoteVersion);
        await m.addColumn(noteTags, noteTags.remoteVersion);
        await m.addColumn(attachments, attachments.remoteVersion);
        await m.addColumn(tasks, tasks.remoteVersion);
        await m.addColumn(taskTags, taskTags.remoteVersion);
        await m.addColumn(financeRecords, financeRecords.remoteVersion);
        await m.addColumn(vaultEntries, vaultEntries.remoteVersion);
        await m.addColumn(vaultTags, vaultTags.remoteVersion);
        await m.addColumn(links, links.syncStatus);
        await m.addColumn(links, links.remoteVersion);
        await m.createTable(syncAccount);
        await m.createTable(syncConflicts);
        await m.createTable(syncTombstones);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  // Notes (deleted rows are kept until purged by sync, D-029)
  Future<List<NoteRow>> getActiveNotes() =>
      (select(notes)..where((t) => t.deletedAt.isNull())).get();
  Future<NoteRow?> getNote(String id) =>
      (select(notes)..where((t) => t.id.equals(id))).getSingleOrNull();
  Future<void> upsertNote(NotesCompanion row) =>
      into(notes).insertOnConflictUpdate(row);

  /// Soft-deletes (or restores with `null`) notes and folders in one batch;
  /// one Undo restores all of them (D-029).
  Future<void> setNotesAndFoldersDeleted({
    required Iterable<String> noteIds,
    required Iterable<String> folderIds,
    required DateTime? deletedAt,
  }) => transaction(() async {
    final now = DateTime.now();
    await (update(notes)..where((t) => t.id.isIn(noteIds))).write(
      NotesCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(now),
        syncStatus: const Value('pending'),
      ),
    );
    await (update(noteFolders)..where((t) => t.id.isIn(folderIds))).write(
      NoteFoldersCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(now),
        syncStatus: const Value('pending'),
      ),
    );
  });

  // Note folders
  Future<List<NoteFolderRow>> getActiveNoteFolders() =>
      (select(noteFolders)..where((t) => t.deletedAt.isNull())).get();
  Future<void> upsertNoteFolder(NoteFoldersCompanion row) =>
      into(noteFolders).insertOnConflictUpdate(row);

  // Note tags
  Future<List<NoteTagRow>> getActiveNoteTags() =>
      (select(noteTags)..where((t) => t.deletedAt.isNull())).get();
  Future<int> countAllNoteTags() async {
    final row = await (selectOnly(
      noteTags,
    )..addColumns([noteTags.id.count()])).getSingle();
    return row.read(noteTags.id.count()) ?? 0;
  }

  Future<void> upsertNoteTag(NoteTagsCompanion row) =>
      into(noteTags).insertOnConflictUpdate(row);
  Future<int> setNoteTagDeleted(String id) =>
      (update(noteTags)..where((t) => t.id.equals(id))).write(
        NoteTagsCompanion(
          deletedAt: Value(DateTime.now()),
          updatedAt: Value(DateTime.now()),
          syncStatus: const Value('pending'),
        ),
      );

  // Note versions (newest first)
  Future<List<NoteVersionRow>> getNoteVersions(String noteId) =>
      (select(noteVersions)
            ..where((t) => t.noteId.equals(noteId))
            // Timestamps have 1 s precision: insertion order breaks ties.
            ..orderBy([
              (t) => OrderingTerm.desc(t.createdAt),
              (_) => OrderingTerm.desc(const CustomExpression<int>('rowid')),
            ]))
          .get();
  Future<void> insertNoteVersion(NoteVersionsCompanion row) =>
      into(noteVersions).insert(row);

  /// Keeps the newest [keep] snapshots of [noteId].
  Future<void> pruneNoteVersions(String noteId, int keep) async {
    final rows = await getNoteVersions(noteId);
    if (rows.length <= keep) return;
    final drop = rows.skip(keep).map((r) => r.id);
    await (delete(noteVersions)..where((t) => t.id.isIn(drop))).go();
  }

  // Note links (D-030)
  Future<void> replaceNoteLinks(String sourceId, Set<String> targetIds) =>
      transaction(() async {
        await (delete(
          noteLinks,
        )..where((t) => t.sourceNoteId.equals(sourceId))).go();
        for (final target in targetIds) {
          await into(noteLinks).insert(
            NoteLinksCompanion.insert(
              sourceNoteId: sourceId,
              targetNoteId: target,
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
      });
  Future<List<String>> getBacklinkSourceIds(String targetId) async {
    final rows = await (select(
      noteLinks,
    )..where((t) => t.targetNoteId.equals(targetId))).get();
    return [for (final r in rows) r.sourceNoteId];
  }

  // Attachments
  Future<void> insertAttachment(AttachmentsCompanion row) =>
      into(attachments).insert(row);
  Future<List<AttachmentRow>> getActiveAttachments(String noteId) => (select(
    attachments,
  )..where((t) => t.noteId.equals(noteId) & t.deletedAt.isNull())).get();
  Future<AttachmentRow?> getAttachment(String id) =>
      (select(attachments)..where((t) => t.id.equals(id))).getSingleOrNull();
  Future<int> setAttachmentDeleted(String id) =>
      (update(attachments)..where((t) => t.id.equals(id))).write(
        AttachmentsCompanion(
          deletedAt: Value(DateTime.now()),
          syncStatus: const Value('pending'),
        ),
      );

  // Tasks (deleted rows are kept until purged by sync)
  Future<List<TaskRow>> getActiveTasks() =>
      (select(tasks)..where((t) => t.deletedAt.isNull())).get();
  Future<TaskRow?> getTask(String id) =>
      (select(tasks)..where((t) => t.id.equals(id))).getSingleOrNull();
  Future<void> upsertTask(TasksCompanion row) =>
      into(tasks).insertOnConflictUpdate(row);
  Future<int> setTasksDeleted(Iterable<String> ids, DateTime? deletedAt) =>
      (update(tasks)..where((t) => t.id.isIn(ids))).write(
        TasksCompanion(
          deletedAt: Value(deletedAt),
          updatedAt: Value(DateTime.now()),
          syncStatus: const Value('pending'),
        ),
      );

  // Task tags
  Future<List<TaskTagRow>> getActiveTaskTags() =>
      (select(taskTags)..where((t) => t.deletedAt.isNull())).get();
  Future<int> countAllTaskTags() async {
    final row = await (selectOnly(
      taskTags,
    )..addColumns([taskTags.id.count()])).getSingle();
    return row.read(taskTags.id.count()) ?? 0;
  }

  Future<void> upsertTaskTag(TaskTagsCompanion row) =>
      into(taskTags).insertOnConflictUpdate(row);
  Future<int> setTaskTagDeleted(String id) =>
      (update(taskTags)..where((t) => t.id.equals(id))).write(
        TaskTagsCompanion(
          deletedAt: Value(DateTime.now()),
          updatedAt: Value(DateTime.now()),
          syncStatus: const Value('pending'),
        ),
      );

  // Links (D-010)
  Future<List<LinkRow>> getAllLinks() => select(links).get();
  Future<List<LinkRow>> getLinksOf(String type, String id) =>
      (select(links)..where(
            (t) =>
                (t.sourceType.equals(type) & t.sourceId.equals(id)) |
                (t.targetType.equals(type) & t.targetId.equals(id)),
          ))
          .get();

  /// Inserts links. A link deleted and re-created before the deletion was
  /// pushed keeps its server version (its tombstone is consumed).
  Future<void> insertLinks(Iterable<LinksCompanion> rows) =>
      transaction(() async {
        for (final row in rows) {
          final id = linkSyncId(
            row.sourceType.value,
            row.sourceId.value,
            row.targetType.value,
            row.targetId.value,
          );
          final tombstone = await (select(
            syncTombstones,
          )..where((t) => t.id.equals(id))).getSingleOrNull();
          var insert = row.copyWith(syncStatus: const Value('pending'));
          if (tombstone != null) {
            await (delete(syncTombstones)..where((t) => t.id.equals(id))).go();
            insert = insert.copyWith(
              remoteVersion: Value(tombstone.remoteVersion),
            );
          }
          await into(links).insert(insert, mode: InsertMode.insertOrIgnore);
        }
      });

  Future<int> deleteLink(LinkRow row) => _deleteLinks(
    (t) =>
        t.sourceType.equals(row.sourceType) &
        t.sourceId.equals(row.sourceId) &
        t.targetType.equals(row.targetType) &
        t.targetId.equals(row.targetId),
  );

  Future<int> deleteLinksOf(String type, String id) => _deleteLinks(
    (t) =>
        (t.sourceType.equals(type) & t.sourceId.equals(id)) |
        (t.targetType.equals(type) & t.targetId.equals(id)),
  );

  /// Links are hard-deleted; the ones the server knows leave a tombstone so
  /// the deletion reaches other devices (D-045).
  Future<int> _deleteLinks(Expression<bool> Function(Links) where) =>
      transaction(() async {
        final rows = await (select(links)..where(where)).get();
        for (final r in rows.where((r) => r.remoteVersion > 0)) {
          await into(syncTombstones).insertOnConflictUpdate(
            SyncTombstonesCompanion.insert(
              entityType: 'link',
              id: linkSyncId(
                r.sourceType,
                r.sourceId,
                r.targetType,
                r.targetId,
              ),
              remoteVersion: r.remoteVersion,
              payload: utf8.encode(
                jsonEncode(
                  linkJson(r.sourceType, r.sourceId, r.targetType, r.targetId),
                ),
              ),
            ),
          );
        }
        return (delete(links)..where(where)).go();
      });

  // Finance (deleted rows are kept until purged by sync)
  Future<List<FinanceRecordRow>> getActiveFinanceRecords() =>
      (select(financeRecords)..where((t) => t.deletedAt.isNull())).get();
  Future<List<FinanceRecordRow>> getFinanceRecords(Iterable<String> ids) =>
      (select(financeRecords)..where((t) => t.id.isIn(ids))).get();
  Future<int> countFinanceRecords(String type) async {
    final row =
        await (selectOnly(financeRecords)
              ..addColumns([financeRecords.id.count()])
              ..where(financeRecords.entityType.equals(type)))
            .getSingle();
    return row.read(financeRecords.id.count()) ?? 0;
  }

  Future<void> upsertFinanceRecord(FinanceRecordsCompanion row) =>
      into(financeRecords).insertOnConflictUpdate(row);
  Future<int> setFinanceRecordsDeleted(
    Iterable<String> ids,
    DateTime? deletedAt,
  ) => (update(financeRecords)..where((t) => t.id.isIn(ids))).write(
    FinanceRecordsCompanion(
      deletedAt: Value(deletedAt),
      updatedAt: Value(DateTime.now()),
      syncStatus: const Value('pending'),
    ),
  );

  // Workspace key metadata
  Future<WorkspaceKeyMetadataRow?> getWorkspaceKeyMetadata() =>
      (select(workspaceKeyMetadata)..limit(1)).getSingleOrNull();
  Future<int> insertWorkspaceKeyMetadata(WorkspaceKeyMetadataCompanion entry) =>
      into(workspaceKeyMetadata).insert(entry);
  Future<void> updateWorkspaceKeyMetadata(
    int id,
    WorkspaceKeyMetadataCompanion entry,
  ) => (update(
    workspaceKeyMetadata,
  )..where((t) => t.id.equals(id))).write(entry);

  // Vault entries (deleted rows are kept until purged by sync)
  Future<List<VaultEntryRow>> getActiveVaultEntries() =>
      (select(vaultEntries)..where((t) => t.deletedAt.isNull())).get();
  Future<VaultEntryRow?> getVaultEntry(String id) =>
      (select(vaultEntries)..where((t) => t.id.equals(id))).getSingleOrNull();
  Future<void> upsertVaultEntry(VaultEntriesCompanion entry) =>
      into(vaultEntries).insertOnConflictUpdate(entry);
  Future<int> setVaultEntryDeleted(String id, DateTime? deletedAt) =>
      (update(vaultEntries)..where((t) => t.id.equals(id))).write(
        VaultEntriesCompanion(
          deletedAt: Value(deletedAt),
          updatedAt: Value(DateTime.now()),
          syncStatus: const Value('pending'),
        ),
      );

  // Vault tags
  Future<List<VaultTagRow>> getActiveVaultTags() =>
      (select(vaultTags)..where((t) => t.deletedAt.isNull())).get();
  Future<int> countAllVaultTags() async {
    final row = await (selectOnly(
      vaultTags,
    )..addColumns([vaultTags.id.count()])).getSingle();
    return row.read(vaultTags.id.count()) ?? 0;
  }

  Future<void> upsertVaultTag(VaultTagsCompanion tag) =>
      into(vaultTags).insertOnConflictUpdate(tag);
  Future<int> setVaultTagDeleted(String id) =>
      (update(vaultTags)..where((t) => t.id.equals(id))).write(
        VaultTagsCompanion(
          deletedAt: Value(DateTime.now()),
          updatedAt: Value(DateTime.now()),
          syncStatus: const Value('pending'),
        ),
      );

  /// Size of the local database in bytes (Home → System Health). Attachments
  /// are stored inside it, so this is the whole local footprint.
  Future<int> databaseSizeBytes() async {
    final pages = await customSelect('PRAGMA page_count').getSingle();
    final size = await customSelect('PRAGMA page_size').getSingle();
    return pages.read<int>('page_count') * size.read<int>('page_size');
  }

  Future<LocalDataCounts> countLocalData() async {
    final noteCount =
        await (selectOnly(notes)
              ..addColumns([notes.id.count()])
              ..where(notes.deletedAt.isNull()))
            .getSingle();
    final vault =
        await (selectOnly(vaultEntries)
              ..addColumns([vaultEntries.id.count()])
              ..where(vaultEntries.deletedAt.isNull()))
            .getSingle();
    final taskCount =
        await (selectOnly(tasks)
              ..addColumns([tasks.id.count()])
              ..where(tasks.deletedAt.isNull()))
            .getSingle();
    final txCount =
        await (selectOnly(financeRecords)
              ..addColumns([financeRecords.id.count()])
              ..where(
                financeRecords.deletedAt.isNull() &
                    financeRecords.entityType.equals('transaction'),
              ))
            .getSingle();
    return (
      notes: noteCount.read(notes.id.count()) ?? 0,
      vaultEntries: vault.read(vaultEntries.id.count()) ?? 0,
      tasks: taskCount.read(tasks.id.count()) ?? 0,
      transactions: txCount.read(financeRecords.id.count()) ?? 0,
    );
  }

  /// `Replace this device's data` (D-041): every content row and the sync
  /// state go; the key metadata row stays (it is overwritten next).
  Future<void> clearWorkspaceContent() async {
    await transaction(() async {
      await delete(attachments).go();
      await delete(noteLinks).go();
      await delete(noteVersions).go();
      await delete(notes).go();
      await delete(noteFolders).go();
      await delete(noteTags).go();
      await delete(vaultEntries).go();
      await delete(vaultTags).go();
      await delete(links).go();
      await delete(tasks).go();
      await delete(taskTags).go();
      await delete(financeRecords).go();
      await delete(syncConflicts).go();
      await delete(syncTombstones).go();
      await delete(syncAccount).go();
    });
  }

  /// Reset Workspace: deletes every local row, key material included.
  Future<void> clearAllData() async {
    await transaction(() async {
      await delete(attachments).go();
      await delete(noteLinks).go();
      await delete(noteVersions).go();
      await delete(notes).go();
      await delete(noteFolders).go();
      await delete(noteTags).go();
      await delete(vaultEntries).go();
      await delete(vaultTags).go();
      await delete(links).go();
      await delete(tasks).go();
      await delete(taskTags).go();
      await delete(financeRecords).go();
      await delete(syncConflicts).go();
      await delete(syncTombstones).go();
      await delete(syncAccount).go();
      await delete(workspaceKeyMetadata).go();
    });
  }
}

QueryExecutor _openConnection() {
  return driftDatabase(
    name: 'nyrex_vault',
    native: DriftNativeOptions(
      databaseDirectory: getApplicationSupportDirectory,
    ),
  );
}

@Riverpod(keepAlive: true)
AppDatabase appDatabase(Ref ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
}
