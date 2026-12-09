// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Creates and opens the Workspace Key (`docs/architecture/security.md`).
///
/// Master Password → Argon2id → KEK → HKDF("nyrex/wrap/v1") → Wrap Key,
/// which unwraps the random Workspace Key (WK). A verifier encrypted with
/// the WK proves the password is right (D-005).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show immutable;
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/crypto/workspace_crypto.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'workspace_key_repository.g.dart';

/// Wrong Master Password: the WK did not unwrap or the verifier did not
/// decrypt. UI copy: `Invalid master key.`
class InvalidMasterKeyException implements Exception {
  const InvalidMasterKeyException();

  @override
  String toString() => 'Invalid master key.';
}

/// Workspace key metadata as stored with an Account (`security.md` §2,
/// D-046). Opaque without the Master Password.
@immutable
class KeyMaterial {
  const KeyMaterial({
    required this.kdfVersion,
    required this.params,
    required this.salt,
    required this.wrappedWk,
    required this.verifier,
  });

  factory KeyMaterial.fromJson(Map<String, dynamic> json) => KeyMaterial(
    kdfVersion: json['kdf_version'] as int,
    params: KdfParams(
      memoryKib: json['kdf_memory_kib'] as int,
      iterations: json['kdf_iterations'] as int,
      parallelism: json['kdf_parallelism'] as int,
    ),
    salt: base64Decode(json['salt'] as String),
    wrappedWk: base64Decode(json['wrapped_wk'] as String),
    verifier: base64Decode(json['verifier'] as String),
  );

  factory KeyMaterial.fromRow(WorkspaceKeyMetadataRow row) => KeyMaterial(
    kdfVersion: row.kdfVersion,
    params: KdfParams(
      memoryKib: row.kdfMemoryKib,
      iterations: row.kdfIterations,
      parallelism: row.kdfParallelism,
    ),
    salt: row.salt,
    wrappedWk: row.wrappedWk,
    verifier: row.verifier,
  );

  final int kdfVersion;
  final KdfParams params;
  final Uint8List salt;
  final Uint8List wrappedWk;
  final Uint8List verifier;

  Map<String, Object> toJson() => {
    'kdf_version': kdfVersion,
    'kdf_memory_kib': params.memoryKib,
    'kdf_iterations': params.iterations,
    'kdf_parallelism': params.parallelism,
    'salt': base64Encode(salt),
    'wrapped_wk': base64Encode(wrappedWk),
    'verifier': base64Encode(verifier),
  };
}

/// Auth Key + key material for Account calls. [authKey] must be zeroed by
/// the caller once sent ([wipe]).
class AccountCredentials {
  AccountCredentials({required this.authKey, required this.key});

  final Uint8List authKey;
  final KeyMaterial key;

  void wipe() => authKey.fillRange(0, authKey.length, 0);
}

/// A Master Password change computed but not yet stored (D-046): the server
/// is updated first, then [commit] writes the new key metadata locally.
class PasswordChange {
  PasswordChange._(this.current, this.next, this._commit);

  /// Auth Key of the current password and the new credentials.
  final Uint8List current;
  final AccountCredentials next;
  final Future<void> Function() _commit;

  Future<void> commit() => _commit();

  void wipe() {
    current.fillRange(0, current.length, 0);
    next.wipe();
  }
}

/// The WK plus the settings the lock needs once unlocked.
class OpenedWorkspace {
  const OpenedWorkspace({
    required this.workspaceKey,
    required this.lockTimeout,
    this.backgroundGrace = Duration.zero,
  });

  final SecretKeyData workspaceKey;

  /// Auto-lock after inactivity; `null` = never (D-007).
  final Duration? lockTimeout;

  /// Mobile: time in background before locking (D-026).
  final Duration backgroundGrace;
}

/// Stored as seconds; 0 means "never".
Duration? _lockTimeoutFromSeconds(int seconds) =>
    seconds <= 0 ? null : Duration(seconds: seconds);

class WorkspaceKeyRepository {
  WorkspaceKeyRepository(this._db);

  final AppDatabase _db;

  static const int minPasswordLength = 8;
  static const int _kdfVersion = 1;
  static const int _saltLength = 16;
  static const String _wrapInfo = 'nyrex/wrap/v1';
  static const String _authInfo = 'nyrex/auth/v1';
  static const String _verifierPlaintext = 'nyrex-verifier-v1';
  static final List<int> _wkAad = utf8.encode('nyrex/wk/v1');
  static final List<int> _verifierAad = utf8.encode('nyrex/verifier/v1');

  Future<bool> isInitialized() async =>
      await _db.getWorkspaceKeyMetadata() != null;

  /// First run: generates salt and WK, stores the wrapped WK and verifier,
  /// and returns the open workspace.
  Future<OpenedWorkspace> create(String password) async {
    if (password.length < minPasswordLength) {
      throw ArgumentError.value(
        '<redacted>',
        'password',
        'must be at least $minPasswordLength characters',
      );
    }
    if (await isInitialized()) {
      throw StateError('Workspace is already initialized');
    }

    const params = KdfParams.current;
    final salt = WorkspaceCrypto.randomBytes(_saltLength);
    final workspaceKey = WorkspaceCrypto.generateKey();
    final wrapKey = await _deriveWrapKey(password, salt, params);
    try {
      final wkBytes = Uint8List.fromList(workspaceKey.bytes);
      final wrappedWk = await WorkspaceCrypto.encryptBytes(
        wkBytes,
        wrapKey,
        aad: _wkAad,
      );
      wkBytes.fillRange(0, wkBytes.length, 0);
      final verifier = await WorkspaceCrypto.encrypt(
        _verifierPlaintext,
        workspaceKey,
        aad: _verifierAad,
      );

      await _db.insertWorkspaceKeyMetadata(
        WorkspaceKeyMetadataCompanion.insert(
          kdfVersion: _kdfVersion,
          kdfMemoryKib: params.memoryKib,
          kdfIterations: params.iterations,
          kdfParallelism: params.parallelism,
          salt: salt,
          wrappedWk: wrappedWk,
          verifier: verifier,
        ),
      );
      final row = (await _db.getWorkspaceKeyMetadata())!;
      return OpenedWorkspace(
        workspaceKey: workspaceKey,
        lockTimeout: _lockTimeoutFromSeconds(row.lockTimeoutSeconds),
        backgroundGrace: Duration(seconds: row.backgroundGraceSeconds),
      );
    } catch (_) {
      workspaceKey.destroy();
      rethrow;
    } finally {
      wrapKey.destroy();
    }
  }

  /// Unlock: derives the Wrap Key, unwraps the WK and checks the verifier.
  /// Throws [InvalidMasterKeyException] on a wrong password; no data is read.
  Future<OpenedWorkspace> unlock(String password) async {
    final meta = await _db.getWorkspaceKeyMetadata();
    if (meta == null) {
      throw StateError('Workspace is not initialized');
    }

    final params = KdfParams(
      memoryKib: meta.kdfMemoryKib,
      iterations: meta.kdfIterations,
      parallelism: meta.kdfParallelism,
    );
    final wrapKey = await _deriveWrapKey(password, meta.salt, params);
    SecretKeyData? workspaceKey;
    try {
      final wkBytes = await WorkspaceCrypto.decryptBytes(
        meta.wrappedWk,
        wrapKey,
        aad: _wkAad,
      );
      workspaceKey = SecretKeyData(wkBytes, overwriteWhenDestroyed: true);
      final verifier = await WorkspaceCrypto.decrypt(
        meta.verifier,
        workspaceKey,
        aad: _verifierAad,
      );
      if (verifier != _verifierPlaintext) {
        throw const InvalidMasterKeyException();
      }
      return OpenedWorkspace(
        workspaceKey: workspaceKey,
        lockTimeout: _lockTimeoutFromSeconds(meta.lockTimeoutSeconds),
        backgroundGrace: Duration(seconds: meta.backgroundGraceSeconds),
      );
    } on SecretBoxAuthenticationError {
      workspaceKey?.destroy();
      throw const InvalidMasterKeyException();
    } catch (_) {
      workspaceKey?.destroy();
      rethrow;
    } finally {
      wrapKey.destroy();
    }
  }

  /// Biometric unlock (D-048): opens the Workspace with a WK read from the
  /// OS secure storage. Throws [InvalidMasterKeyException] when it no longer
  /// matches this device's verifier (e.g. the Workspace was replaced).
  Future<OpenedWorkspace> openWithKey(List<int> wkBytes) async {
    final meta = await _requireMetadata();
    final workspaceKey = SecretKeyData(
      List<int>.of(wkBytes),
      overwriteWhenDestroyed: true,
    );
    if (!await sharesWorkspaceKey(KeyMaterial.fromRow(meta), workspaceKey)) {
      workspaceKey.destroy();
      throw const InvalidMasterKeyException();
    }
    return OpenedWorkspace(
      workspaceKey: workspaceKey,
      lockTimeout: _lockTimeoutFromSeconds(meta.lockTimeoutSeconds),
      backgroundGrace: Duration(seconds: meta.backgroundGraceSeconds),
    );
  }

  /// Auto-lock options offered in Settings (D-007); `null` = never.
  static const List<Duration?> lockTimeoutOptions = [
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 10),
    Duration(minutes: 30),
    null,
  ];

  /// Mobile background lock grace periods (D-026); zero = immediately.
  static const List<Duration> backgroundGraceOptions = [
    Duration.zero,
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 5),
  ];

  Future<Duration> getBackgroundGrace() async {
    final meta = await _requireMetadata();
    return Duration(seconds: meta.backgroundGraceSeconds);
  }

  Future<void> setBackgroundGrace(Duration grace) async {
    final meta = await _requireMetadata();
    await _db.updateWorkspaceKeyMetadata(
      meta.id,
      WorkspaceKeyMetadataCompanion(
        backgroundGraceSeconds: Value(grace.inSeconds),
      ),
    );
  }

  Future<Duration?> getLockTimeout() async {
    final meta = await _requireMetadata();
    return _lockTimeoutFromSeconds(meta.lockTimeoutSeconds);
  }

  Future<void> setLockTimeout(Duration? timeout) async {
    final meta = await _requireMetadata();
    await _db.updateWorkspaceKeyMetadata(
      meta.id,
      WorkspaceKeyMetadataCompanion(
        lockTimeoutSeconds: Value(timeout?.inSeconds ?? 0),
      ),
    );
  }

  /// D-006: verifies [oldPassword], then re-wraps the same WK under a new
  /// salt and the current KDF params. Content is not re-encrypted. Throws
  /// [InvalidMasterKeyException] if [oldPassword] is wrong.
  Future<void> changePassword(String oldPassword, String newPassword) async {
    final change = await preparePasswordChange(oldPassword, newPassword);
    try {
      await change.commit();
    } finally {
      change.wipe();
    }
  }

  /// Computes a Master Password change without storing it, so an Account
  /// can be updated first (D-046). Throws [InvalidMasterKeyException] if
  /// [oldPassword] is wrong.
  Future<PasswordChange> preparePasswordChange(
    String oldPassword,
    String newPassword,
  ) async {
    if (newPassword.length < minPasswordLength) {
      throw ArgumentError.value(
        '<redacted>',
        'newPassword',
        'must be at least $minPasswordLength characters',
      );
    }
    final meta = await _requireMetadata();
    final key = KeyMaterial.fromRow(meta);
    final kek = await WorkspaceCrypto.deriveKek(
      oldPassword,
      key.salt,
      key.params,
    );
    final SecretKeyData workspaceKey;
    final Uint8List currentAuthKey;
    try {
      workspaceKey = await _open(kek, key);
      currentAuthKey = await _authKey(kek);
    } finally {
      kek.destroy();
    }
    try {
      // The verifier depends only on the WK: keep it (D-006).
      final next = await _seal(
        workspaceKey,
        newPassword,
        verifier: key.verifier,
      );
      Future<void> commit() => _db.updateWorkspaceKeyMetadata(
        meta.id,
        WorkspaceKeyMetadataCompanion(
          kdfVersion: Value(next.key.kdfVersion),
          kdfMemoryKib: Value(next.key.params.memoryKib),
          kdfIterations: Value(next.key.params.iterations),
          kdfParallelism: Value(next.key.params.parallelism),
          salt: Value(next.key.salt),
          wrappedWk: Value(next.key.wrappedWk),
          verifier: Value(next.key.verifier),
        ),
      );
      return PasswordChange._(currentAuthKey, next, commit);
    } finally {
      workspaceKey.destroy();
    }
  }

  /// Wraps [workspaceKey] under [password] with a new salt and returns the
  /// resulting key material and Auth Key (one Argon2 run). A new verifier
  /// is created unless [verifier] is given.
  Future<AccountCredentials> _seal(
    SecretKeyData workspaceKey,
    String password, {
    Uint8List? verifier,
  }) async {
    const params = KdfParams.current;
    final salt = WorkspaceCrypto.randomBytes(_saltLength);
    final kek = await WorkspaceCrypto.deriveKek(password, salt, params);
    final wrapKey = await WorkspaceCrypto.deriveSubkey(kek, _wrapInfo);
    try {
      final wkBytes = Uint8List.fromList(workspaceKey.bytes);
      final wrappedWk = await WorkspaceCrypto.encryptBytes(
        wkBytes,
        wrapKey,
        aad: _wkAad,
      );
      wkBytes.fillRange(0, wkBytes.length, 0);
      final sealedVerifier =
          verifier ??
          await WorkspaceCrypto.encrypt(
            _verifierPlaintext,
            workspaceKey,
            aad: _verifierAad,
          );
      return AccountCredentials(
        authKey: await _authKey(kek),
        key: KeyMaterial(
          kdfVersion: _kdfVersion,
          params: params,
          salt: salt,
          wrappedWk: wrappedWk,
          verifier: sealedVerifier,
        ),
      );
    } finally {
      wrapKey.destroy();
      kek.destroy();
    }
  }

  // ── Account (D-046) ───────────────────────────────────────────────────

  /// Local key material and the Auth Key of [password]. Throws
  /// [InvalidMasterKeyException] when [password] does not open this
  /// Workspace.
  Future<AccountCredentials> accountCredentials(String password) async {
    final meta = await _requireMetadata();
    final key = KeyMaterial.fromRow(meta);
    final kek = await WorkspaceCrypto.deriveKek(password, key.salt, key.params);
    try {
      final opened = await _open(kek, key);
      opened.destroy();
      return AccountCredentials(authKey: await _authKey(kek), key: key);
    } finally {
      kek.destroy();
    }
  }

  /// Auth Key of [password] for an Account's salt and KDF params
  /// (`/auth/prelogin`). Nothing local is read.
  Future<Uint8List> authKeyFor(
    String password,
    Uint8List salt,
    KdfParams params,
  ) async {
    final kek = await WorkspaceCrypto.deriveKek(password, salt, params);
    try {
      return await _authKey(kek);
    } finally {
      kek.destroy();
    }
  }

  /// Whether [key] wraps the same Workspace Key as [workspaceKey] (its
  /// verifier decrypts with it, D-041).
  Future<bool> sharesWorkspaceKey(
    KeyMaterial key,
    SecretKey workspaceKey,
  ) async {
    try {
      final verifier = await WorkspaceCrypto.decrypt(
        key.verifier,
        workspaceKey,
        aad: _verifierAad,
      );
      return verifier == _verifierPlaintext;
    } on SecretBoxAuthenticationError {
      return false;
    }
  }

  /// Makes [key] (an Account's) this device's key metadata and opens it
  /// with [password]. Lock settings of an existing row are kept. Throws
  /// [InvalidMasterKeyException] when [password] does not open [key].
  Future<OpenedWorkspace> adopt(KeyMaterial key, String password) async {
    final kek = await WorkspaceCrypto.deriveKek(password, key.salt, key.params);
    final SecretKeyData workspaceKey;
    try {
      workspaceKey = await _open(kek, key);
    } finally {
      kek.destroy();
    }
    final companion = WorkspaceKeyMetadataCompanion(
      kdfVersion: Value(key.kdfVersion),
      kdfMemoryKib: Value(key.params.memoryKib),
      kdfIterations: Value(key.params.iterations),
      kdfParallelism: Value(key.params.parallelism),
      salt: Value(key.salt),
      wrappedWk: Value(key.wrappedWk),
      verifier: Value(key.verifier),
    );
    final meta = await _db.getWorkspaceKeyMetadata();
    if (meta == null) {
      await _db.insertWorkspaceKeyMetadata(companion);
    } else {
      await _db.updateWorkspaceKeyMetadata(meta.id, companion);
    }
    final row = (await _db.getWorkspaceKeyMetadata())!;
    return OpenedWorkspace(
      workspaceKey: workspaceKey,
      lockTimeout: _lockTimeoutFromSeconds(row.lockTimeoutSeconds),
      backgroundGrace: Duration(seconds: row.backgroundGraceSeconds),
    );
  }

  /// Unwraps the WK of [key] with [kek] and checks the verifier.
  Future<SecretKeyData> _open(SecretKeyData kek, KeyMaterial key) async {
    final wrapKey = await WorkspaceCrypto.deriveSubkey(kek, _wrapInfo);
    SecretKeyData? workspaceKey;
    try {
      final wkBytes = await WorkspaceCrypto.decryptBytes(
        key.wrappedWk,
        wrapKey,
        aad: _wkAad,
      );
      workspaceKey = SecretKeyData(wkBytes, overwriteWhenDestroyed: true);
      if (!await sharesWorkspaceKey(key, workspaceKey)) {
        throw const InvalidMasterKeyException();
      }
      return workspaceKey;
    } on SecretBoxAuthenticationError {
      workspaceKey?.destroy();
      throw const InvalidMasterKeyException();
    } catch (_) {
      workspaceKey?.destroy();
      rethrow;
    } finally {
      wrapKey.destroy();
    }
  }

  Future<Uint8List> _authKey(SecretKeyData kek) async {
    final authKey = await WorkspaceCrypto.deriveSubkey(kek, _authInfo);
    try {
      return Uint8List.fromList(authKey.bytes);
    } finally {
      authKey.destroy();
    }
  }

  Future<WorkspaceKeyMetadataRow> _requireMetadata() async {
    final meta = await _db.getWorkspaceKeyMetadata();
    if (meta == null) throw StateError('Workspace is not initialized');
    return meta;
  }

  Future<SecretKeyData> _deriveWrapKey(
    String password,
    List<int> salt,
    KdfParams params,
  ) async {
    final kek = await WorkspaceCrypto.deriveKek(password, salt, params);
    try {
      return await WorkspaceCrypto.deriveSubkey(kek, _wrapInfo);
    } finally {
      kek.destroy();
    }
  }
}

@Riverpod(keepAlive: true)
WorkspaceKeyRepository workspaceKeyRepository(Ref ref) =>
    WorkspaceKeyRepository(ref.watch(appDatabaseProvider));
