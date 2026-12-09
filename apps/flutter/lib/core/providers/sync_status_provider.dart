// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// SyncStatusProvider — Manages the global synchronization state.
///
/// States:
///   synced  — data is up-to-date with the backend.
///   pending — a sync operation is in-flight or queued.
///   offline — the device has no reachable backend.
///
/// In this local-first stage, the backend connectivity is determined by a
/// periodic health-check against the API base URL. The state starts as
/// [NxSyncState.offline] and transitions once the first check completes.
library;

import 'dart:async';

import 'package:nyrex/core/network/api_client.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'sync_status_provider.g.dart';

/// Sync state exposed by [SyncStatus] provider.
enum NxSyncState { synced, pending, offline }

/// How often to re-check backend connectivity (idle poll).
const _kPollInterval = Duration(seconds: 30);

/// How long to show "syncing" after a sync trigger before resolving.
const _kSyncDuration = Duration(seconds: 3);

@Riverpod(keepAlive: true)
class SyncStatus extends _$SyncStatus {
  Timer? _pollTimer;
  Timer? _syncTimer;

  @override
  NxSyncState build() {
    // Start the idle poll on first use.
    _startPolling();

    // Cancel timers when this provider is disposed.
    ref.onDispose(() {
      _pollTimer?.cancel();
      _syncTimer?.cancel();
    });

    // Assume offline until the first health-check completes.
    return NxSyncState.offline;
  }

  // ── Public API ──────────────────────────────────────────────────────────

  /// Trigger a manual sync. Temporarily moves to [NxSyncState.pending] for
  /// [_kSyncDuration] then resolves based on connectivity.
  Future<void> triggerSync() async {
    _syncTimer?.cancel();
    state = NxSyncState.pending;
    _syncTimer = Timer(_kSyncDuration, _checkConnectivity);
  }

  // ── Internal ────────────────────────────────────────────────────────────

  void _startPolling() {
    Future.delayed(
      Duration.zero,
      () => _checkConnectivity(),
    ); // immediate check after build
    _pollTimer = Timer.periodic(_kPollInterval, (_) => _checkConnectivity());
  }

  Future<void> _checkConnectivity() async {
    // Don't overwrite "pending" — let the sync timer resolve it.
    if (state == NxSyncState.pending) return;

    try {
      final client = ref.read(apiClientProvider);
      await client.healthCheck();
      if (ref.mounted) state = NxSyncState.synced;
    } catch (_) {
      if (ref.mounted) state = NxSyncState.offline;
    }
  }
}
