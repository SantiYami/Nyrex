// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Biometric unlock on Android/iOS (D-007, D-048).
///
/// The Workspace Key is kept in OS secure storage that itself requires
/// biometrics (Android Keystore key with strong-biometric authentication;
/// iOS Keychain item with `biometryCurrentSet`, this device only). Every
/// unlock also shows the system biometric prompt (`local_auth`), so a key
/// cached by the platform during the process lifetime is never used without
/// a fresh prompt. The Master Password always works.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/core/security/secure_storage.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'biometric_unlock.g.dart';

/// The user dismissed the prompt or it failed: keep the option, fall back
/// to the password.
class BiometricCancelledException implements Exception {
  const BiometricCancelledException();
}

/// The stored key is gone or no longer valid (biometrics re-enrolled, the
/// Workspace replaced). The option has been turned off.
class BiometricInvalidatedException implements Exception {
  const BiometricInvalidatedException();
  @override
  String toString() => 'Biometrics changed. Unlock with your master password.';
}

/// Platform access, replaceable in tests.
abstract interface class BiometricKeyStore {
  /// Android/iOS with biometrics enrolled.
  Future<bool> available();

  /// The system prompt. `false` when dismissed or failed.
  Future<bool> authenticate(String reason);

  Future<void> write(List<int> workspaceKey);

  /// `null` when missing or invalidated. Throws
  /// [BiometricCancelledException] when the platform prompt is dismissed.
  Future<List<int>?> read();

  Future<void> delete();
}

const _wkKey = 'nyrex_biometric_wk';

class PlatformBiometricKeyStore implements BiometricKeyStore {
  PlatformBiometricKeyStore();

  final _auth = LocalAuthentication();

  static bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions.biometric(
      enforceBiometrics: true,
      biometricType: AndroidBiometricType.strongBiometricOnly,
      storageNamespace: 'nyrex_biometric',
      biometricPromptTitle: 'Unlock Nyrex',
      biometricPromptNegativeButton: 'Use password',
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.passcode,
      accessControlFlags: [AccessControlFlag.biometryCurrentSet],
    ),
  );

  @override
  Future<bool> available() async {
    if (!_mobile) return false;
    try {
      return await _auth.canCheckBiometrics &&
          (await _auth.getAvailableBiometrics()).isNotEmpty;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
      );
    } on Object {
      return false;
    }
  }

  @override
  Future<void> write(List<int> workspaceKey) =>
      _storage.write(key: _wkKey, value: base64Encode(workspaceKey));

  @override
  Future<List<int>?> read() async {
    try {
      final value = await _storage.read(key: _wkKey);
      return value == null ? null : base64Decode(value);
    } on PlatformException catch (e) {
      // Android reports a dismissed prompt as "Biometric authentication
      // error [code]"; anything else means the key cannot be used.
      if ((e.message ?? '').contains('Biometric authentication error')) {
        throw const BiometricCancelledException();
      }
      return null;
    }
  }

  @override
  Future<void> delete() async {
    try {
      await _storage.delete(key: _wkKey);
    } on Object {
      // Nothing stored or the key is already gone.
    }
  }
}

@Riverpod(keepAlive: true)
BiometricKeyStore biometricKeyStore(Ref ref) => PlatformBiometricKeyStore();

/// Marker in the regular secure storage (no prompt to read it); erased by
/// Reset Local Data with everything else there.
const _enabledKey = 'nyrex_biometric_enabled';

typedef BiometricStatus = ({bool available, bool enabled});

@Riverpod(keepAlive: true)
class BiometricUnlock extends _$BiometricUnlock {
  BiometricKeyStore get _store => ref.read(biometricKeyStoreProvider);
  FlutterSecureStorage get _flags => ref.read(secureStorageProvider);

  @override
  Future<BiometricStatus> build() async {
    final available = await _store.available();
    final enabled = available && await _flags.read(key: _enabledKey) == 'true';
    return (available: available, enabled: enabled);
  }

  /// Settings → Security → `Unlock with biometrics` on. Needs the
  /// Workspace unlocked. Returns `false` when the prompt was dismissed.
  Future<bool> enable() async {
    final key = ref.read(workspaceLockStateProvider);
    if (key == null) return false;
    if (!await _store.authenticate('Turn on biometric unlock')) return false;
    // A copy: extractBytes exposes the live key, which must stay intact.
    final bytes = Uint8List.fromList(await key.extractBytes());
    try {
      await _store.write(bytes);
    } on Object {
      return false;
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
    await _flags.write(key: _enabledKey, value: 'true');
    ref.invalidateSelf();
    return true;
  }

  /// Off, and whenever the stored key must not be used again (D-048).
  Future<void> disable() async {
    await _store.delete();
    await _flags.delete(key: _enabledKey);
    ref.invalidateSelf();
  }

  /// Auth Gateway → `Use biometric`. Throws [BiometricCancelledException]
  /// or [BiometricInvalidatedException].
  Future<void> unlock() async {
    if (!await _store.authenticate('Unlock your Workspace')) {
      throw const BiometricCancelledException();
    }
    final wk = await _store.read();
    if (wk == null) {
      await disable();
      throw const BiometricInvalidatedException();
    }
    try {
      final opened = await ref
          .read(workspaceKeyRepositoryProvider)
          .openWithKey(wk);
      ref.read(workspaceLockStateProvider.notifier).openWorkspace(opened);
    } on InvalidMasterKeyException {
      await disable();
      throw const BiometricInvalidatedException();
    } finally {
      if (wk is Uint8List) wk.fillRange(0, wk.length, 0);
    }
  }
}
