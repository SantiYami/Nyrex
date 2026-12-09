// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// One sync cycle (`architecture/sync.md` §3–§6): push pending rows, pull
/// until caught up, purge. Only `link` bodies are decrypted here; every
/// other payload travels exactly as stored.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/crypto/workspace_crypto.dart';
import 'package:nyrex/core/sync/sync_api.dart';
import 'package:nyrex/core/sync/sync_local_store.dart';
import 'package:nyrex/core/sync/sync_record.dart';

/// What the engine needs from the server (implemented by [SyncApi]; tests
/// use an in-memory fake).
abstract interface class SyncTransport {
  Future<List<PushResult>> push(List<OutgoingRecord> records);
  Future<({List<RemoteRecord> records, bool hasMore})> pull(int after);
}

/// Largest push request (payload bytes), D-045.
const int maxPushBytes = 8 * 1024 * 1024;
const int maxPushRecords = 500;

/// Largest single record (an attachment of 32 MiB plus its envelope).
const int maxRecordBytes = 32 * 1024 * 1024 + 64 * 1024;

@immutable
class SyncCycleResult {
  const SyncCycleResult({
    required this.pushed,
    required this.pulled,
    required this.newConflicts,
    required this.changedTypes,
  });

  final int pushed;
  final int pulled;
  final int newConflicts;

  /// Entity types written locally from the server (providers reload).
  final Set<String> changedTypes;
}

class SyncEngine {
  SyncEngine({
    required SyncLocalStore store,
    required SyncTransport transport,
    required SecretKey workspaceKey,
    DateTime Function()? clock,
  }) : _store = store,
       _transport = transport,
       _key = workspaceKey,
       _clock = clock ?? DateTime.now;

  final SyncLocalStore _store;
  final SyncTransport _transport;
  final SecretKey _key;
  final DateTime Function() _clock;

  Future<SyncCycleResult> run() async {
    final changed = <String>{};
    var conflicts = 0;

    // ── Push ──
    final changes = await _store.pendingChanges();
    var pushed = 0;
    for (final batch in await _batches(changes)) {
      final results = await _transport.push([for (final b in batch) b.$2]);
      final byId = {for (final b in batch) b.$1.id: b.$1};
      for (final result in results) {
        final change = byId[result.id];
        if (change == null) continue;
        switch (result) {
          case PushAccepted(:final version):
            await _store.markAccepted(change, version);
            pushed++;
          case PushConflict(:final record):
            if (record.entityType == 'link') {
              await _applyLink(record);
              changed.add('link');
            } else {
              await _store.storeConflict(record);
              conflicts++;
            }
          case PushRejected(:final reason):
            // Metadata only: never payloads (`security.md` §5).
            debugPrint(
              'sync: ${change.entityType} ${change.id} rejected: $reason',
            );
        }
      }
    }

    // ── Pull ──
    final account = await _store.account();
    var cursor = account?.cursor ?? 0;
    var pulled = 0;
    final waiting = <RemoteRecord>[];
    while (true) {
      final page = await _transport.pull(cursor);
      for (final record in page.records) {
        switch (await _apply(record)) {
          case _Applied.written:
            changed.add(record.entityType);
            pulled++;
          case _Applied.conflict:
            conflicts++;
          case _Applied.waiting:
            waiting.add(record);
          case _Applied.skipped:
            break;
        }
        if (record.seq > cursor) cursor = record.seq;
      }
      await _store.updateAccount(SyncAccountCompanion(cursor: Value(cursor)));
      if (!page.hasMore || page.records.isEmpty) break;
    }
    // Attachments whose note arrived later in the same pull.
    for (final record in waiting) {
      if (await _apply(record) == _Applied.written) {
        changed.add(record.entityType);
        pulled++;
      }
    }

    // ── Purge ──
    await _store.purge(_clock());
    await _store.updateAccount(
      SyncAccountCompanion(lastSyncAt: Value(_clock())),
    );

    return SyncCycleResult(
      pushed: pushed,
      pulled: pulled,
      newConflicts: conflicts,
      changedTypes: changed,
    );
  }

  /// Groups changes into requests of at most [maxPushBytes] /
  /// [maxPushRecords]; oversized records stay local.
  Future<List<List<(LocalChange, OutgoingRecord)>>> _batches(
    List<LocalChange> changes,
  ) async {
    final batches = <List<(LocalChange, OutgoingRecord)>>[];
    var current = <(LocalChange, OutgoingRecord)>[];
    var bytes = 0;
    for (final change in changes) {
      final outgoing = await _outgoing(change);
      final size = outgoing.payload.length;
      if (size > maxRecordBytes) {
        debugPrint(
          'sync: ${change.entityType} ${change.id} too large, kept local',
        );
        continue;
      }
      if (current.isNotEmpty &&
          (bytes + size > maxPushBytes || current.length >= maxPushRecords)) {
        batches.add(current);
        current = [];
        bytes = 0;
      }
      current.add((change, outgoing));
      bytes += size;
    }
    if (current.isNotEmpty) batches.add(current);
    return batches;
  }

  Future<OutgoingRecord> _outgoing(LocalChange change) async {
    final body = change.plainLink
        ? await WorkspaceCrypto.encryptBytes(
            change.body,
            _key,
            aad: linkAad(change.id),
          )
        : change.body;
    return OutgoingRecord(
      id: change.id,
      entityType: change.entityType,
      payload: RecordEnvelope(
        createdAt: change.createdAt,
        updatedAt: change.updatedAt,
        body: body,
      ).encode(),
      baseVersion: change.remoteVersion,
      deleted: change.deleted,
    );
  }

  Future<_Applied> _apply(RemoteRecord record) async {
    if (!isSyncedType(record.entityType)) return _Applied.skipped;
    final local = await _store.stateOf(record.entityType, record.id);
    if (local != null && local.remoteVersion >= record.version) {
      return _Applied.skipped; // already have it (own push echoed back)
    }
    if (record.entityType == 'link') {
      await _applyLink(record);
      return _Applied.written;
    }
    if (local != null && local.dirty) {
      // Already in conflict (e.g. found by this cycle's push): keep the
      // newest server copy, but it is not a new conflict.
      await _store.storeConflict(record);
      return local.status == 'conflict' ? _Applied.skipped : _Applied.conflict;
    }
    final written = await _store.applyRemote(
      entityType: record.entityType,
      id: record.id,
      envelope: RecordEnvelope.decode(record.payload),
      version: record.version,
      deleted: record.deleted,
    );
    return written ? _Applied.written : _Applied.waiting;
  }

  Future<void> _applyLink(RemoteRecord record) async {
    final envelope = RecordEnvelope.decode(record.payload);
    final clear = await WorkspaceCrypto.decryptBytes(
      envelope.body,
      _key,
      aad: linkAad(record.id),
    );
    await _store.applyRemoteLink(
      id: record.id,
      link: jsonDecode(utf8.decode(clear)) as Map<String, dynamic>,
      version: record.version,
      deleted: record.deleted,
    );
  }
}

enum _Applied { written, conflict, waiting, skipped }

/// Decrypted view of one side of a conflict, for `NxConflictModal`.
@immutable
class ConflictSide {
  const ConflictSide({
    required this.title,
    required this.updatedAt,
    required this.deleted,
  });

  final String title;
  final DateTime updatedAt;
  final bool deleted;
}

/// Picks a human title from a decrypted payload (any module).
String recordTitle(Map<String, dynamic> json) {
  for (final key in const ['title', 'name', 'label', 'description', 'note']) {
    final value = json[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return 'Untitled';
}

/// Module label of an entity type, for the conflict modal.
String moduleOf(String entityType) => switch (entityType) {
  'note' || 'note_folder' || 'note_tag' || 'attachment' => 'Notes',
  'vault_entry' || 'vault_tag' => 'Vault',
  'task' || 'task_tag' => 'Tasks',
  _ when entityType.startsWith('finance_') => 'Finance',
  _ => 'Workspace',
};

/// AAD of a stored payload (`security.md` §3) for decrypting it in the
/// conflict modal. Attachments carry their metadata separately.
List<int> payloadAad(String entityType, String id) =>
    utf8.encode('$entityType:$id:1');

Uint8List bodyForTitle(String entityType, Uint8List body) =>
    entityType == 'attachment' ? AttachmentBody.decode(body).meta : body;

String aadTypeForTitle(String entityType) =>
    entityType == 'attachment' ? 'attachment_meta' : entityType;
