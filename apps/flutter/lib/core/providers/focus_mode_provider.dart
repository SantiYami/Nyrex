// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'focus_mode_provider.g.dart';

/// Focus mode (`design/navigation.md`, `⌘⇧F`). Auto-dispose: it resets when
/// the shell goes away (e.g. on lock) and is never persisted.
@riverpod
class FocusMode extends _$FocusMode {
  @override
  bool build() => false;

  void toggle() {
    state = !state;
  }

  void enable() {
    state = true;
  }

  void disable() {
    state = false;
  }
}
