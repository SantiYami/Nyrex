// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Local side of sync (`architecture/sync.md` §2): reads changed rows of
/// every synced table and applies server records, without decrypting
/// anything except the `link` bodies (done by the engine).
library;

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/sync/link_ids.dart';
import 'package:nyrex/core/sync/sync_record.dart';

/// Tables whose rows share the standard sync columns
/// (`id, payload, version, sync_status, created_at, updated_at, deleted_at,
/// remote_version`), by entity type.
const Map<String, String> standardTables = {
  'note': 'notes',
  'note_folder': 'note_folders',
  'note_tag': 'note_tags',
  'task': 'tasks',
  'task_tag': 'task_tags',
  'vault_entry': 'vault_entries',
  'vault_tag': 'vault_tags',
};

const String _financePrefix = 'finance_';
const int _gcmOverhead = 28;

/// Rows deleted and synced longer ago than this are purged (D-045).
const Duration purgeAfter = Duration(minutes: 1);

/// One local row that has to reach the server.
@immutable
class LocalChange {
  const LocalChange({
    required this.entityType,
    required this.id,
    required this.body,
    required this.createdAt,
    required this.updatedAt,
    required this.deleted,
    required this.remoteVersion,
    this.isTombstone = false,
    this.plainLink = false,
  });

  final String entityType;
  final String id;

  /// Encrypted body, or the plain link JSON when [plainLink] (the engine
  /// seals it before sending).
  final Uint8List body;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool deleted;
  final int remoteVersion;
  final bool isTombstone;
  final bool plainLink;
}

/// What the device holds for a record id.
@immutable
class LocalState {
  const LocalState({
    required this.status,
    required this.remoteVersion,
    required this.deleted,
  });

  final String status;
  final int remoteVersion;
  final bool deleted;

  bool get dirty => status != 'synced';
}

String? financeKind(String entityType) => entityType.startsWith(_financePrefix)
    ? entityType.substring(_financePrefix.length)
    : null;

bool isSyncedType(String entityType) =>
    standardTables.containsKey(entityType) ||
    entityType == 'attachment' ||
    entityType == 'link' ||
    (financeKind(entityType)?.isNotEmpty ?? false);

class SyncLocalStore {
  SyncLocalStore(this._db);

  final AppDatabase _db;

  DateTime _date(QueryRow row, String column) => row.read<DateTime>(column);
  DateTime? _dateOrNull(QueryRow row, String column) =>
      row.readNullable<DateTime>(column);

  // ── Reading changes ───────────────────────────────────────────────────

  /// Every row with local changes (`pending`), tombstones included.
  Future<List<LocalChange>> pendingChanges() async {
    final changes = <LocalChange>[];

    for (final MapEntry(key: type, value: table) in standardTables.entries) {
      final rows = await _db
          .customSelect(
            'SELECT * FROM $table WHERE sync_status = ?',
            variables: [const Variable<String>('pending')],
          )
          .get();
      for (final r in rows) {
        changes.add(
          LocalChange(
            entityType: type,
            id: r.read<String>('id'),
            body: r.read<Uint8List>('payload'),
            createdAt: _date(r, 'created_at'),
            updatedAt: _date(r, 'updated_at'),
            deleted: _dateOrNull(r, 'deleted_at') != null,
            remoteVersion: r.read<int>('remote_version'),
          ),
        );
      }
    }

    final finance = await _db
        .customSelect(
          'SELECT * FROM finance_records WHERE sync_status = ?',
          variables: [const Variable<String>('pending')],
        )
        .get();
    for (final r in finance) {
      changes.add(
        LocalChange(
          entityType: '$_financePrefix${r.read<String>('entity_type')}',
          id: r.read<String>('id'),
          body: r.read<Uint8List>('payload'),
          createdAt: _date(r, 'created_at'),
          updatedAt: _date(r, 'updated_at'),
          deleted: _dateOrNull(r, 'deleted_at') != null,
          remoteVersion: r.read<int>('remote_version'),
        ),
      );
    }

    final attachments = await (_db.select(
      _db.attachments,
    )..where((t) => t.syncStatus.equals('pending'))).get();
    for (final a in attachments) {
      changes.add(
        LocalChange(
          entityType: 'attachment',
          id: a.id,
          body: AttachmentBody(
            noteId: a.noteId,
            meta: a.meta,
            fileCipher: a.fileCipher,
          ).encode(),
          createdAt: a.createdAt,
          updatedAt: a.deletedAt ?? a.createdAt,
          deleted: a.deletedAt != null,
          remoteVersion: a.remoteVersion,
        ),
      );
    }

    final links = await (_db.select(
      _db.links,
    )..where((t) => t.syncStatus.equals('pending'))).get();
    for (final l in links) {
      changes.add(
        LocalChange(
          entityType: 'link',
          id: linkSyncId(l.sourceType, l.sourceId, l.targetType, l.targetId),
          body: _linkBytes(l.sourceType, l.sourceId, l.targetType, l.targetId),
          createdAt: l.createdAt,
          updatedAt: l.createdAt,
          deleted: false,
          remoteVersion: l.remoteVersion,
          plainLink: true,
        ),
      );
    }

    final tombstones = await _db.select(_db.syncTombstones).get();
    final now = DateTime.now();
    for (final t in tombstones) {
      changes.add(
        LocalChange(
          entityType: t.entityType,
          id: t.id,
          body: t.payload,
          createdAt: now,
          updatedAt: now,
          deleted: true,
          remoteVersion: t.remoteVersion,
          isTombstone: true,
          plainLink: t.entityType == 'link',
        ),
      );
    }
    return changes;
  }

  /// Cheap check used by the change trigger: is anything waiting?
  Future<bool> hasPending() async {
    for (final table in [
      ...standardTables.values,
      'finance_records',
      'attachments',
      'links',
    ]) {
      final row = await _db
          .customSelect(
            "SELECT 1 FROM $table WHERE sync_status = 'pending' LIMIT 1",
          )
          .getSingleOrNull();
      if (row != null) return true;
    }
    final tombstone = await (_db.select(
      _db.syncTombstones,
    )..limit(1)).getSingleOrNull();
    return tombstone != null;
  }

  /// Local side of a conflict: stored body, last edit and deletion.
  Future<({Uint8List body, DateTime updatedAt, bool deleted})?> localSide(
    String entityType,
    String id,
  ) async {
    if (entityType == 'attachment') {
      final a = await _db.getAttachment(id);
      if (a == null) return null;
      return (
        body: AttachmentBody(
          noteId: a.noteId,
          meta: a.meta,
          fileCipher: a.fileCipher,
        ).encode(),
        updatedAt: a.deletedAt ?? a.createdAt,
        deleted: a.deletedAt != null,
      );
    }
    final row = await _db
        .customSelect(
          'SELECT payload, updated_at, deleted_at FROM ${_tableOf(entityType)} '
          'WHERE id = ?',
          variables: [Variable<String>(id)],
        )
        .getSingleOrNull();
    if (row == null) return null;
    return (
      body: row.read<Uint8List>('payload'),
      updatedAt: _date(row, 'updated_at'),
      deleted: _dateOrNull(row, 'deleted_at') != null,
    );
  }

  Uint8List _linkBytes(String st, String si, String tt, String ti) =>
      utf8.encode(jsonEncode(linkJson(st, si, tt, ti)));

  /// Local state of a record, or `null` when the device does not have it.
  Future<LocalState?> stateOf(String entityType, String id) async {
    if (entityType == 'link') {
      final tombstone = await (_db.select(
        _db.syncTombstones,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (tombstone != null) {
        return LocalState(
          status: 'pending',
          remoteVersion: tombstone.remoteVersion,
          deleted: true,
        );
      }
      final link = await _findLink(id);
      return link == null
          ? null
          : LocalState(
              status: link.syncStatus,
              remoteVersion: link.remoteVersion,
              deleted: false,
            );
    }
    final table = _tableOf(entityType);
    final row = await _db
        .customSelect(
          'SELECT sync_status, remote_version, deleted_at FROM $table '
          'WHERE id = ?',
          variables: [Variable<String>(id)],
        )
        .getSingleOrNull();
    if (row == null) return null;
    return LocalState(
      status: row.read<String>('sync_status'),
      remoteVersion: row.read<int>('remote_version'),
      deleted: _dateOrNull(row, 'deleted_at') != null,
    );
  }

  /// Links have no id column; the id is derived from the columns.
  Future<LinkRow?> _findLink(String id) async {
    for (final l in await _db.select(_db.links).get()) {
      if (linkSyncId(l.sourceType, l.sourceId, l.targetType, l.targetId) ==
          id) {
        return l;
      }
    }
    return null;
  }

  String _tableOf(String entityType) {
    if (standardTables[entityType] case final table?) return table;
    if (entityType == 'attachment') return 'attachments';
    if (financeKind(entityType) != null) return 'finance_records';
    throw ArgumentError.value(entityType, 'entityType', 'not synced');
  }

  // ── Push results ──────────────────────────────────────────────────────

  /// The server stored [change] as [version]. The row becomes `synced`
  /// unless it changed again while the request was in flight.
  Future<void> markAccepted(LocalChange change, int version) =>
      _db.transaction(() async {
        if (change.isTombstone) {
          await (_db.delete(
            _db.syncTombstones,
          )..where((t) => t.id.equals(change.id))).go();
          return;
        }
        if (change.entityType == 'link') {
          final link = jsonDecode(utf8.decode(change.body)) as Map;
          final updated =
              await (_db.update(_db.links)..where(
                    (t) =>
                        t.sourceType.equals(link['source_type'] as String) &
                        t.sourceId.equals(link['source_id'] as String) &
                        t.targetType.equals(link['target_type'] as String) &
                        t.targetId.equals(link['target_id'] as String),
                  ))
                  .write(
                    LinksCompanion(
                      syncStatus: const Value('synced'),
                      remoteVersion: Value(version),
                    ),
                  );
          if (updated == 0) {
            // Deleted meanwhile: its tombstone must carry the new base.
            await (_db.update(_db.syncTombstones)
                  ..where((t) => t.id.equals(change.id)))
                .write(SyncTombstonesCompanion(remoteVersion: Value(version)));
          }
          return;
        }

        final table = _tableOf(change.entityType);
        await _db.customUpdate(
          'UPDATE $table SET remote_version = ? WHERE id = ?',
          variables: [Variable<int>(version), Variable<String>(change.id)],
          updates: {},
        );
        final unchanged = change.entityType == 'attachment'
            ? '(deleted_at IS NOT NULL) = ?'
            : 'payload = ? AND (deleted_at IS NOT NULL) = ?';
        await _db.customUpdate(
          "UPDATE $table SET sync_status = 'synced' "
          "WHERE id = ? AND sync_status = 'pending' AND $unchanged",
          variables: [
            Variable<String>(change.id),
            if (change.entityType != 'attachment')
              Variable<Uint8List>(_localBody(change)),
            Variable<bool>(change.deleted),
          ],
          updates: {},
        );
      });

  /// The payload column value that produced [change] (attachments and
  /// links are rebuilt, so they are not compared by payload).
  Uint8List _localBody(LocalChange change) => change.body;

  /// The server rejected [change] (logged without content by the engine).
  /// It stays `pending`; nothing to write.
  Future<void> markRejected(LocalChange change) async {}

  // ── Conflicts (D-042) ─────────────────────────────────────────────────

  Future<void> storeConflict(RemoteRecord remote) => _db.transaction(() async {
    await _db
        .into(_db.syncConflicts)
        .insertOnConflictUpdate(
          SyncConflictsCompanion.insert(
            entityType: remote.entityType,
            id: remote.id,
            payload: remote.payload,
            version: remote.version,
            deleted: remote.deleted,
            remoteUpdatedAt: remote.updatedAt,
          ),
        );
    final table = _tableOf(remote.entityType);
    await _db.customUpdate(
      "UPDATE $table SET sync_status = 'conflict' WHERE id = ?",
      variables: [Variable<String>(remote.id)],
      updates: {},
    );
  });

  Future<List<SyncConflictRow>> conflicts() =>
      _db.select(_db.syncConflicts).get();

  Future<int> conflictCount() async {
    final count = _db.syncConflicts.id.count();
    final row = await (_db.selectOnly(
      _db.syncConflicts,
    )..addColumns([count])).getSingle();
    return row.read(count) ?? 0;
  }

  /// `Keep local`: the local row is pushed on top of the server version.
  Future<void> keepLocal(SyncConflictRow conflict) => _db.transaction(() async {
    final table = _tableOf(conflict.entityType);
    await _db.customUpdate(
      "UPDATE $table SET sync_status = 'pending', remote_version = ? "
      'WHERE id = ?',
      variables: [
        Variable<int>(conflict.version),
        Variable<String>(conflict.id),
      ],
      updates: {},
    );
    await _deleteConflict(conflict.id);
  });

  /// `Use remote`: the server copy replaces the local row.
  Future<void> useRemote(SyncConflictRow conflict) => _db.transaction(() async {
    final envelope = RecordEnvelope.decode(conflict.payload);
    await applyRemote(
      entityType: conflict.entityType,
      id: conflict.id,
      envelope: envelope,
      version: conflict.version,
      deleted: conflict.deleted,
      force: true,
    );
    await _deleteConflict(conflict.id);
  });

  Future<void> _deleteConflict(String id) =>
      (_db.delete(_db.syncConflicts)..where((t) => t.id.equals(id))).go();

  // ── Applying server records ───────────────────────────────────────────

  /// Writes a server record as `synced`. Returns `false` when it could not
  /// be applied yet (an attachment whose note has not arrived).
  ///
  /// A deleted record the device never had is not inserted, unless [force]
  /// (conflict resolution) asks to keep the row as deleted.
  Future<bool> applyRemote({
    required String entityType,
    required String id,
    required RecordEnvelope envelope,
    required int version,
    required bool deleted,
    bool force = false,
  }) async {
    final exists = await stateOf(entityType, id) != null;
    if (!exists && deleted && !force) return true;
    final deletedAt = deleted ? envelope.updatedAt : null;

    if (entityType == 'attachment') {
      final body = AttachmentBody.decode(envelope.body);
      final note = await _db.getNote(body.noteId);
      if (note == null) return false;
      await _db
          .into(_db.attachments)
          .insertOnConflictUpdate(
            AttachmentsCompanion(
              id: Value(id),
              noteId: Value(body.noteId),
              meta: Value(body.meta),
              fileCipher: Value(body.fileCipher),
              fileSize: Value(
                (body.fileCipher.length - _gcmOverhead).clamp(0, 1 << 31),
              ),
              syncStatus: const Value('synced'),
              remoteVersion: Value(version),
              createdAt: Value(envelope.createdAt),
              deletedAt: Value(deletedAt),
            ),
          );
      return true;
    }

    final table = _tableOf(entityType);
    final kind = financeKind(entityType);
    await _db.customInsert(
      'INSERT INTO $table (id, ${kind != null ? 'entity_type, ' : ''}payload, '
      'version, sync_status, created_at, updated_at, deleted_at, '
      'remote_version) VALUES (?, ${kind != null ? '?, ' : ''}?, ?, '
      "'synced', ?, ?, ?, ?) "
      'ON CONFLICT(id) DO UPDATE SET payload = excluded.payload, '
      "version = excluded.version, sync_status = 'synced', "
      'updated_at = excluded.updated_at, deleted_at = excluded.deleted_at, '
      'remote_version = excluded.remote_version',
      variables: [
        Variable<String>(id),
        if (kind != null) Variable<String>(kind),
        Variable<Uint8List>(envelope.body),
        Variable<int>(version),
        Variable<DateTime>(envelope.createdAt),
        Variable<DateTime>(envelope.updatedAt),
        Variable<DateTime>(deletedAt),
        Variable<int>(version),
      ],
      updates: {},
    );
    return true;
  }

  /// Applies a decrypted `link` record. Links never wait for a user choice:
  /// they are relations without user content, so the server copy wins.
  Future<void> applyRemoteLink({
    required String id,
    required Map<String, dynamic>? link,
    required int version,
    required bool deleted,
  }) => _db.transaction(() async {
    await (_db.delete(_db.syncTombstones)..where((t) => t.id.equals(id))).go();
    final existing = await _findLink(id);
    if (deleted) {
      if (existing != null) {
        await (_db.delete(_db.links)..where(
              (t) =>
                  t.sourceType.equals(existing.sourceType) &
                  t.sourceId.equals(existing.sourceId) &
                  t.targetType.equals(existing.targetType) &
                  t.targetId.equals(existing.targetId),
            ))
            .go();
      }
      return;
    }
    if (link == null) return;
    await _db
        .into(_db.links)
        .insertOnConflictUpdate(
          LinksCompanion.insert(
            sourceType: link['source_type'] as String,
            sourceId: link['source_id'] as String,
            targetType: link['target_type'] as String,
            targetId: link['target_id'] as String,
            syncStatus: const Value('synced'),
            remoteVersion: Value(version),
          ),
        );
  });

  // ── Housekeeping ──────────────────────────────────────────────────────

  /// Hard-deletes rows deleted and synced more than [purgeAfter] ago.
  Future<void> purge(DateTime now) async {
    final before = Variable<DateTime>(now.subtract(purgeAfter));
    for (final table in [...standardTables.values, 'finance_records']) {
      await _db.customUpdate(
        'DELETE FROM $table WHERE deleted_at IS NOT NULL '
        "AND sync_status = 'synced' AND deleted_at < ?",
        variables: [before],
        updates: {},
      );
    }
    await _db.customUpdate(
      'DELETE FROM attachments WHERE deleted_at IS NOT NULL '
      "AND sync_status = 'synced' AND deleted_at < ?",
      variables: [before],
      updates: {},
    );
  }

  /// A new Account starts empty: every row is pushed again from version 0.
  Future<void> resetForNewAccount() => _db.transaction(() async {
    for (final table in [
      ...standardTables.values,
      'finance_records',
      'attachments',
      'links',
    ]) {
      await _db.customUpdate(
        "UPDATE $table SET sync_status = 'pending', remote_version = 0",
        updates: {},
      );
    }
    await _db.delete(_db.syncTombstones).go();
    await _db.delete(_db.syncConflicts).go();
  });

  // ── Account ───────────────────────────────────────────────────────────

  Future<SyncAccountRow?> account() =>
      (_db.select(_db.syncAccount)..limit(1)).getSingleOrNull();

  Future<void> saveAccount({
    required String serverUrl,
    required String email,
    required String userId,
    required int keyVersion,
  }) => _db.transaction(() async {
    final current = await account();
    if (current != null && current.userId == userId) {
      await (_db.update(
        _db.syncAccount,
      )..where((t) => t.id.equals(current.id))).write(
        SyncAccountCompanion(
          serverUrl: Value(serverUrl),
          email: Value(email),
          keyVersion: Value(keyVersion),
          sessionEnded: const Value(false),
        ),
      );
      return;
    }
    await _db.delete(_db.syncAccount).go();
    await _db
        .into(_db.syncAccount)
        .insert(
          SyncAccountCompanion.insert(
            serverUrl: serverUrl,
            email: email,
            userId: userId,
            keyVersion: Value(keyVersion),
          ),
        );
  });

  Future<void> updateAccount(SyncAccountCompanion changes) =>
      _db.update(_db.syncAccount).write(changes);

  /// Sign out keeps the sync state of the rows (D-046), only the link goes.
  Future<void> forgetAccount() => _db.delete(_db.syncAccount).go();
}
