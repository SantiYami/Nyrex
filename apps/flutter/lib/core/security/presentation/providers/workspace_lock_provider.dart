// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Workspace Lock state (glossary). Holds the Workspace Key in memory while
/// unlocked; `null` means locked. Lifecycle: `docs/architecture/security.md` §4.
library;

import 'dart:async';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/core/security/secret_clipboard.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'workspace_lock_provider.g.dart';

/// Whether the first-run setup has created the Workspace Key.
@Riverpod(keepAlive: true)
Future<bool> isWorkspaceInitialized(Ref ref) =>
    ref.watch(workspaceKeyRepositoryProvider).isInitialized();

/// Auto-lock setting shown in Settings; `null` = never (D-007).
@Riverpod(keepAlive: true)
Future<Duration?> lockTimeoutSetting(Ref ref) =>
    ref.watch(workspaceKeyRepositoryProvider).getLockTimeout();

/// Background grace period shown in Settings (D-026).
@Riverpod(keepAlive: true)
Future<Duration> backgroundGraceSetting(Ref ref) =>
    ref.watch(workspaceKeyRepositoryProvider).getBackgroundGrace();

/// D-007: on mobile the Workspace also locks when the app goes to background,
/// after the grace period of D-026.
bool get lockOnBackgroundSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

@Riverpod(keepAlive: true)
class WorkspaceLockState extends _$WorkspaceLockState {
  Timer? _lockTimer;
  Duration? _lockTimeout = const Duration(minutes: 10);
  bool _listening = false;
  AppLifecycleListener? _lifecycle;
  Duration _backgroundGrace = Duration.zero;
  Timer? _backgroundTimer;

  @override
  SecretKey? build() {
    ref.onDispose(_reset);
    return null;
  }

  bool get isLocked => state == null;

  /// First run (setup wizard): creates the Workspace Key and unlocks.
  Future<void> setup(String password) async {
    final repo = ref.read(workspaceKeyRepositoryProvider);
    _open(await repo.create(password));
    ref.invalidate(isWorkspaceInitializedProvider);
  }

  /// Auth Gateway. Throws [InvalidMasterKeyException] on a wrong password.
  Future<void> unlock(String password) async {
    final repo = ref.read(workspaceKeyRepositoryProvider);
    _open(await repo.unlock(password));
  }

  /// Manual lock (`⌘L`, D-017) and auto-lock (D-007). Providers that watch
  /// this state drop their decrypted data when it becomes `null`.
  void lock() {
    _reset();
    unawaited(ref.read(secretClipboardProvider).clearIfOwned());
    if (state != null) {
      state!.destroy();
      state = null;
    }
  }

  /// Settings → Security → Auto-lock. Applies immediately.
  Future<void> setLockTimeout(Duration? timeout) async {
    await ref.read(workspaceKeyRepositoryProvider).setLockTimeout(timeout);
    _lockTimeout = timeout;
    ref.invalidate(lockTimeoutSettingProvider);
    if (!isLocked) _restartTimer();
  }

  /// Settings → Security → Lock in background (D-026, mobile).
  Future<void> setBackgroundGrace(Duration grace) async {
    await ref.read(workspaceKeyRepositoryProvider).setBackgroundGrace(grace);
    _backgroundGrace = grace;
    ref.invalidate(backgroundGraceSettingProvider);
  }

  /// Settings → Security → Change master password (D-006). Throws
  /// [InvalidMasterKeyException] if [oldPassword] is wrong. The Workspace
  /// stays unlocked: the WK does not change.
  Future<void> changePassword(String oldPassword, String newPassword) => ref
      .read(workspaceKeyRepositoryProvider)
      .changePassword(oldPassword, newPassword);

  /// User activity: restarts the auto-lock timer.
  void poke() {
    if (!isLocked) _restartTimer();
  }

  void _open(OpenedWorkspace opened) {
    state?.destroy();
    _lockTimeout = opened.lockTimeout;
    _backgroundGrace = opened.backgroundGrace;
    state = opened.workspaceKey;
    _restartTimer();
    _startActivityListeners();
  }

  void _restartTimer() {
    _lockTimer?.cancel();
    final timeout = _lockTimeout;
    _lockTimer = timeout == null ? null : Timer(timeout, lock);
  }

  void _reset() {
    _lockTimer?.cancel();
    _lockTimer = null;
    _stopActivityListeners();
  }

  // Any pointer or key event anywhere in the app counts as activity, so no
  // module has to remember to call poke().
  void _startActivityListeners() {
    if (_listening) return;
    _listening = true;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    HardwareKeyboard.instance.addHandler(_onKey);
    if (lockOnBackgroundSupported) {
      _lifecycle = AppLifecycleListener(
        onHide: _onBackground,
        onShow: _onForeground,
      );
    }
  }

  void _stopActivityListeners() {
    if (!_listening) return;
    _listening = false;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    HardwareKeyboard.instance.removeHandler(_onKey);
    _lifecycle?.dispose();
    _lifecycle = null;
    _backgroundTimer?.cancel();
    _backgroundTimer = null;
  }

  void _onBackground() {
    if (_backgroundGrace == Duration.zero) return lock();
    _backgroundTimer?.cancel();
    _backgroundTimer = Timer(_backgroundGrace, lock);
  }

  void _onForeground() {
    _backgroundTimer?.cancel();
    _backgroundTimer = null;
  }

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent || event is PointerSignalEvent) poke();
  }

  bool _onKey(KeyEvent event) {
    poke();
    return false; // never consume the event
  }
}
