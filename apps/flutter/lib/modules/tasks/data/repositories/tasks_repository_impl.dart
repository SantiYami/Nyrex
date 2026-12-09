// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/crypto/workspace_crypto.dart';
import 'package:nyrex/design_system/tokens/colors.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/entities/task_tag.dart';
import 'package:nyrex/modules/tasks/domain/repositories/tasks_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'tasks_repository_impl.g.dart';

/// Payload schema version, part of the AAD (`security.md` §3).
const int _schemaVersion = 1;

List<int> _aad(String entityType, String id) =>
    utf8.encode('$entityType:$id:$_schemaVersion');

/// New task / subtask id (UUID v4).
String newTaskId() => const Uuid().v4();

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

class TasksRepositoryImpl implements TasksRepository {
  TasksRepositoryImpl(this._db);

  final AppDatabase _db;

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

  // ── Tasks ─────────────────────────────────────────────────────────────

  @override
  Future<List<Task>> listTasks(SecretKey workspaceKey) async {
    final rows = await _db.getActiveTasks();
    return [
      for (final r in rows)
        Task.fromPayload(
          await _open(r.payload, 'task', r.id, workspaceKey),
          id: r.id,
          version: r.version,
          createdAt: r.createdAt,
          updatedAt: r.updatedAt,
        ),
    ];
  }

  @override
  Future<Task> saveTask(Task task, SecretKey workspaceKey) async {
    final existing = await _db.getTask(task.id);
    final saved = task.copyWith(
      version: (existing?.version ?? 0) + 1,
      updatedAt: DateTime.now(),
    );
    await _db.upsertTask(
      TasksCompanion(
        id: Value(saved.id),
        payload: Value(
          await _seal(saved.toPayload(), 'task', saved.id, workspaceKey),
        ),
        version: Value(saved.version),
        syncStatus: const Value('pending'),
        createdAt: Value(saved.createdAt),
        updatedAt: Value(saved.updatedAt),
        deletedAt: const Value(null),
      ),
    );
    return saved;
  }

  @override
  Future<List<Task>> saveTasks(Iterable<Task> tasks, SecretKey workspaceKey) =>
      _db.transaction(() async {
        return [for (final t in tasks) await saveTask(t, workspaceKey)];
      });

  @override
  Future<List<EntityLink>> deleteTasks(Iterable<String> ids) =>
      _db.transaction(() async {
        final removed = <EntityLink>{};
        for (final id in ids) {
          final rows = await _db.getLinksOf(LinkType.task.storageName, id);
          removed.addAll(rows.map(_fromRow));
          await _db.deleteLinksOf(LinkType.task.storageName, id);
        }
        await _db.setTasksDeleted(ids, DateTime.now());
        return removed.toList();
      });

  @override
  Future<void> restoreTasks(
    Iterable<String> ids, {
    List<EntityLink> links = const [],
  }) => _db.transaction(() async {
    await _db.setTasksDeleted(ids, null);
    await _db.insertLinks(links.map(_toRow));
  });

  // ── Tags ──────────────────────────────────────────────────────────────

  @override
  Future<List<TaskTag>> listTags(SecretKey workspaceKey) async {
    final rows = await _db.getActiveTaskTags();
    final tags = [
      for (final r in rows)
        TaskTag.fromPayload(
          await _open(r.payload, 'task_tag', r.id, workspaceKey),
          id: r.id,
          createdAt: r.createdAt,
        ),
    ];
    tags.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return tags;
  }

  @override
  Future<TaskTag> createTag(String name, SecretKey workspaceKey) async {
    // D-025: palette colors in creation order, deleted tags included.
    final count = await _db.countAllTaskTags();
    return saveTag(
      TaskTag(
        id: newTaskId(),
        name: name.trim(),
        colorIndex: count % kTagPalette.length,
        createdAt: DateTime.now(),
      ),
      workspaceKey,
    );
  }

  @override
  Future<TaskTag> saveTag(TaskTag tag, SecretKey workspaceKey) async {
    await _db.upsertTaskTag(
      TaskTagsCompanion(
        id: Value(tag.id),
        payload: Value(
          await _seal(tag.toPayload(), 'task_tag', tag.id, workspaceKey),
        ),
        syncStatus: const Value('pending'),
        createdAt: Value(tag.createdAt),
        updatedAt: Value(DateTime.now()),
      ),
    );
    return tag;
  }

  @override
  Future<void> deleteTag(String id) => _db.setTaskTagDeleted(id);

  // ── Links ─────────────────────────────────────────────────────────────

  @override
  Future<List<EntityLink>> listLinks() async =>
      (await _db.getAllLinks()).map(_fromRow).toList();

  @override
  Future<void> addLinks(Iterable<EntityLink> links) =>
      _db.insertLinks(links.map(_toRow));

  @override
  Future<void> removeLink(EntityLink link) => _db.deleteLink(
    LinkRow(
      sourceType: link.sourceType.storageName,
      sourceId: link.sourceId,
      targetType: link.targetType.storageName,
      targetId: link.targetId,
      createdAt: DateTime.now(),
      syncStatus: 'pending',
      remoteVersion: 0,
    ),
  );
}

@Riverpod(keepAlive: true)
TasksRepository tasksRepository(Ref ref) =>
    TasksRepositoryImpl(ref.watch(appDatabaseProvider));
