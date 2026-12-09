// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami
library;

import 'package:cryptography/cryptography.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/entities/task_tag.dart';

/// Every method that reads or writes content takes the Workspace Key.
/// Decryption failures are thrown, never skipped (security.md).
abstract class TasksRepository {
  // Tasks
  Future<List<Task>> listTasks(SecretKey workspaceKey);

  /// Inserts or updates; bumps `version` and `updated_at`.
  Future<Task> saveTask(Task task, SecretKey workspaceKey);

  /// Saves several tasks in one transaction (recurring completion, §4).
  Future<List<Task>> saveTasks(Iterable<Task> tasks, SecretKey workspaceKey);

  /// Soft delete (§4); links of the tasks are removed and returned so Undo
  /// can put them back.
  Future<List<EntityLink>> deleteTasks(Iterable<String> ids);
  Future<void> restoreTasks(
    Iterable<String> ids, {
    List<EntityLink> links = const [],
  });

  // Tags
  Future<List<TaskTag>> listTags(SecretKey workspaceKey);
  Future<TaskTag> createTag(String name, SecretKey workspaceKey);
  Future<TaskTag> saveTag(TaskTag tag, SecretKey workspaceKey);
  Future<void> deleteTag(String id);

  // Links (D-010): ids only
  Future<List<EntityLink>> listLinks();
  Future<void> addLinks(Iterable<EntityLink> links);
  Future<void> removeLink(EntityLink link);
}
