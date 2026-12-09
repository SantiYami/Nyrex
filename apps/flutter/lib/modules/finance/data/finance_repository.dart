// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Finance storage (D-040): one encrypted table for every entity. Each
/// payload is AES-256-GCM with the Workspace Key and AAD
/// `finance_{type}:{id}:1` (`security.md` §3).
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/crypto/workspace_crypto.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'finance_repository.g.dart';

const int _schemaVersion = 1;

List<int> _aad(String type, String id) =>
    utf8.encode('finance_$type:$id:$_schemaVersion');

/// New Finance record id (UUID v4).
String newFinanceId() => const Uuid().v4();

/// Link type of a Finance entity, when it can be a link end (D-010).
LinkType? financeLinkType(FinanceEntity e) => switch (e) {
  BudgetItem() => LinkType.financeItem,
  FinanceTransaction() => LinkType.financeTransaction,
  Debt() => LinkType.financeDebt,
  _ => null,
};

EntityLink _fromRow(LinkRow r) => EntityLink(
  sourceType: LinkType.fromStorage(r.sourceType),
  sourceId: r.sourceId,
  targetType: LinkType.fromStorage(r.targetType),
  targetId: r.targetId,
);

LinksCompanion _toRow(EntityLink l) => LinksCompanion.insert(
  sourceType: l.sourceType.storageName,
  sourceId: l.sourceId,
  targetType: l.targetType.storageName,
  targetId: l.targetId,
);

class FinanceRepository {
  FinanceRepository(this._db);

  final AppDatabase _db;

  Future<List<FinanceEntity>> loadAll(SecretKey key) async {
    final rows = await _db.getActiveFinanceRecords();
    final out = <FinanceEntity>[];
    for (final r in rows) {
      final json =
          jsonDecode(
                await WorkspaceCrypto.decrypt(
                  r.payload,
                  key,
                  aad: _aad(r.entityType, r.id),
                ),
              )
              as Map<String, Object?>;
      final e = decodeFinanceEntity(
        r.entityType,
        json,
        id: r.id,
        createdAt: r.createdAt,
      );
      if (e != null) out.add(e);
    }
    return out;
  }

  /// Rows ever written of [type], deleted ones included (seeding, palette).
  Future<int> countAll(String type) => _db.countFinanceRecords(type);

  /// Saves [records] in one transaction (wizard: budget + items, §7.2).
  Future<void> save(Iterable<FinanceEntity> records, SecretKey key) =>
      _db.transaction(() async {
        final list = records.toList();
        final existing = {
          for (final r in await _db.getFinanceRecords(list.map((e) => e.id)))
            r.id: r.version,
        };
        for (final e in list) {
          await _db.upsertFinanceRecord(
            FinanceRecordsCompanion(
              id: Value(e.id),
              entityType: Value(e.entityType),
              payload: Value(
                await WorkspaceCrypto.encrypt(
                  jsonEncode(e.toPayload()),
                  key,
                  aad: _aad(e.entityType, e.id),
                ),
              ),
              version: Value((existing[e.id] ?? 0) + 1),
              syncStatus: const Value('pending'),
              createdAt: Value(e.createdAt),
              updatedAt: Value(DateTime.now()),
              deletedAt: const Value(null),
            ),
          );
        }
      });

  /// Soft-deletes [records] and removes their links; returns the links so
  /// one Undo restores everything.
  Future<List<EntityLink>> delete(Iterable<FinanceEntity> records) =>
      _db.transaction(() async {
        final removed = <EntityLink>{};
        for (final e in records) {
          final type = financeLinkType(e);
          if (type == null) continue;
          final rows = await _db.getLinksOf(type.storageName, e.id);
          removed.addAll(rows.map(_fromRow));
          await _db.deleteLinksOf(type.storageName, e.id);
        }
        await _db.setFinanceRecordsDeleted(
          records.map((e) => e.id),
          DateTime.now(),
        );
        return removed.toList();
      });

  Future<void> restore(
    Iterable<FinanceEntity> records, {
    List<EntityLink> links = const [],
  }) => _db.transaction(() async {
    await _db.setFinanceRecordsDeleted(records.map((e) => e.id), null);
    await _db.insertLinks(links.map(_toRow));
  });
}

@Riverpod(keepAlive: true)
FinanceRepository financeRepository(Ref ref) =>
    FinanceRepository(ref.watch(appDatabaseProvider));
