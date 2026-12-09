// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Bumped when sync writes records from another device. Module data
/// providers watch it, so they reload from the database (`sync.md` §4).
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'workspace_revision.g.dart';

@Riverpod(keepAlive: true)
class WorkspaceRevision extends _$WorkspaceRevision {
  @override
  int build() => 0;

  void bump() => state++;
}
