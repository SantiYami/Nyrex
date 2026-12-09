// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Global sync state for `NxSyncIndicator` and Home (`architecture/sync.md`
/// §7), derived from [SyncController].
library;

import 'package:nyrex/core/sync/sync_controller.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'sync_status_provider.g.dart';

enum NxSyncState { localOnly, synced, pending, offline, conflict }

@Riverpod(keepAlive: true)
NxSyncState syncStatus(Ref ref) {
  final sync = ref.watch(syncControllerProvider);
  if (!sync.signedIn) return NxSyncState.localOnly;
  if (sync.conflicts > 0) return NxSyncState.conflict;
  return switch (sync.phase) {
    SyncPhase.syncing => NxSyncState.pending,
    SyncPhase.offline || SyncPhase.sessionEnded => NxSyncState.offline,
    SyncPhase.idle => NxSyncState.synced,
  };
}
