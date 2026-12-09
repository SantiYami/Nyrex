// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Local database size for Home → System Health (`screens/dashboard_home.md`
/// §4). Recomputed when Home is shown again or a sync changes data.
library;

import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/sync/workspace_revision.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'storage_usage_provider.g.dart';

@riverpod
Future<int> storageUsage(Ref ref) {
  ref.watch(workspaceRevisionProvider);
  return ref.read(appDatabaseProvider).databaseSizeBytes();
}

/// `48 MB`, `512 KB`.
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  final mb = bytes / (1024 * 1024);
  return mb < 10 ? '${mb.toStringAsFixed(1)} MB' : '${mb.round()} MB';
}
