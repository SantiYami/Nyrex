// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxSyncIndicator — Synchronization status pill with live state.
///
/// States:
///   localOnly → neutral badge (no Account).
///   synced    → teal badge, static.
///   pending   → yellow badge with a repeating pulse animation.
///   offline   → red badge, static.
///   conflict  → yellow badge, static (D-042).
///
/// Reads from [SyncStatus] provider automatically via [NxSyncIndicator.live].
/// Also available as a dumb [NxSyncIndicator] if you need to pass state manually.
///
/// Per spec (dashboard_home.md):
///   "Sync pill pulses every 10s if actively syncing."
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/providers/sync_status_provider.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';

export 'package:nyrex/core/providers/sync_status_provider.dart'
    show NxSyncState, syncStatusProvider;

// ---------------------------------------------------------------------------
// Dumb display widget (accepts state externally)
// ---------------------------------------------------------------------------

class NxSyncIndicator extends StatelessWidget {
  const NxSyncIndicator({super.key, required this.state});

  final NxSyncState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final (String label, NxBadgeVariant variant) = switch (state) {
      NxSyncState.localOnly => (
        l10n.syncIndicatorLocalOnly,
        NxBadgeVariant.normal,
      ),
      NxSyncState.synced => (l10n.syncIndicatorSynced, NxBadgeVariant.saved),
      NxSyncState.pending => (l10n.syncStatusSyncing, NxBadgeVariant.warning),
      NxSyncState.offline => (l10n.syncIndicatorOffline, NxBadgeVariant.over),
      NxSyncState.conflict => (
        l10n.syncIndicatorConflicts,
        NxBadgeVariant.warning,
      ),
    };

    if (state == NxSyncState.pending) {
      return _PulsingBadge(label: label, variant: variant);
    }

    return NxBadge(label: label, variant: variant);
  }
}

// ---------------------------------------------------------------------------
// Live widget — auto-reads from SyncStatus provider
// ---------------------------------------------------------------------------

class NxSyncIndicatorLive extends ConsumerWidget {
  const NxSyncIndicatorLive({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(syncStatusProvider);
    return NxSyncIndicator(state: syncState);
  }
}

// ---------------------------------------------------------------------------
// Internal: pulsing wrapper for the "pending" state
// ---------------------------------------------------------------------------

class _PulsingBadge extends StatefulWidget {
  const _PulsingBadge({required this.label, required this.variant});

  final String label;
  final NxBadgeVariant variant;

  @override
  State<_PulsingBadge> createState() => _PulsingBadgeState();
}

class _PulsingBadgeState extends State<_PulsingBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);

    _opacity = Tween<double>(
      begin: 1.0,
      end: 0.4,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: NxBadge(label: widget.label, variant: widget.variant),
    );
  }
}

// ---------------------------------------------------------------------------
// Compact row version for sidebars (label + indicator inline)
// ---------------------------------------------------------------------------

class NxSyncRow extends ConsumerWidget {
  const NxSyncRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(syncStatusProvider);
    final l10n = AppLocalizations.of(context);
    final c = NxColors.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(l10n.dashSync, style: nxCaption().copyWith(color: c.textMedium)),
        NxSyncIndicator(state: syncState),
      ],
    );
  }
}
