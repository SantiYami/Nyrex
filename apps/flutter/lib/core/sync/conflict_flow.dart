// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Walks the pending sync conflicts with `NxConflictModal`, one per record
/// (D-042). Used by the shell after a sync and by Settings → Sync →
/// `Resolve N conflicts`.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/sync/sync_controller.dart';
import 'package:nyrex/design_system/organisms/organisms.dart';

bool _open = false;

/// Returns when every conflict is resolved or the user closes the modal.
Future<void> resolveSyncConflicts(BuildContext context, WidgetRef ref) async {
  if (_open) return;
  _open = true;
  try {
    final controller = ref.read(syncControllerProvider.notifier);
    final views = await controller.conflictViews();
    bool? applyAll;
    for (var i = 0; i < views.length; i++) {
      final view = views[i];
      var keepLocal = applyAll;
      if (keepLocal == null) {
        if (!context.mounted) return;
        final choice = await showNxConflictModal(
          context,
          module: view.module,
          title: view.local.deleted ? view.remote.title : view.local.title,
          local: NxConflictVersion(
            updatedAt: view.local.updatedAt,
            deleted: view.local.deleted,
          ),
          remote: NxConflictVersion(
            updatedAt: view.remote.updatedAt,
            deleted: view.remote.deleted,
          ),
          remaining: views.length - i - 1,
        );
        // Closed: postponed, Settings → Sync shows `Resolve N conflicts`.
        if (choice == null) return;
        keepLocal = choice.keepLocal;
        if (choice.applyToRest) applyAll = keepLocal;
      }
      await controller.resolve(view, keepLocal: keepLocal);
    }
  } finally {
    _open = false;
  }
}
