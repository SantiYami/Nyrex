// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:nyrex/core/sync/sync_api.dart';
import 'package:nyrex/core/sync/sync_engine.dart';
import 'package:nyrex/core/sync/sync_record.dart';

/// In-memory copy of the server rules (`crates/sync`, D-045): one account,
/// per-record versions, a global `seq`.
class FakeSyncServer {
  final Map<String, RemoteRecord> records = {};
  int _seq = 0;

  /// Requests seen, for assertions about what left the device.
  final List<OutgoingRecord> received = [];

  SyncTransport device() => _Transport(this);

  List<PushResult> push(List<OutgoingRecord> batch) {
    final results = <PushResult>[];
    for (final r in batch) {
      received.add(r);
      final current = records[r.id];
      if (current != null && current.version != r.baseVersion) {
        results.add(PushConflict(r.id, current));
        continue;
      }
      final version = (current?.version ?? r.baseVersion) + 1;
      records[r.id] = RemoteRecord(
        id: r.id,
        entityType: r.entityType,
        payload: r.payload,
        version: version,
        deleted: r.deleted,
        seq: ++_seq,
        updatedAt: DateTime.now(),
      );
      results.add(PushAccepted(r.id, version));
    }
    return results;
  }

  ({List<RemoteRecord> records, bool hasMore}) pull(
    int after, {
    int limit = 3,
  }) {
    final newer = records.values.where((r) => r.seq > after).toList()
      ..sort((a, b) => a.seq.compareTo(b.seq));
    return (records: newer.take(limit).toList(), hasMore: newer.length > limit);
  }
}

class _Transport implements SyncTransport {
  _Transport(this._server);
  final FakeSyncServer _server;

  @override
  Future<List<PushResult>> push(List<OutgoingRecord> records) async =>
      _server.push(records);

  @override
  Future<({List<RemoteRecord> records, bool hasMore})> pull(int after) async =>
      _server.pull(after);
}
