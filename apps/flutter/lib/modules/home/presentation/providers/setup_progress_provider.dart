// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// True while the setup wizard runs past the master password step: the
/// Workspace already exists and is unlocked, but the router must keep the
/// user on `/wizard` until it finishes.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'setup_progress_provider.g.dart';

@Riverpod(keepAlive: true)
class SetupInProgress extends _$SetupInProgress {
  @override
  bool build() => false;

  void start() => state = true;

  void finish() => state = false;
}
