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
  ///
  /// TODO(phase-g): also rotate the server Auth Key once Accounts exist.
  Future<void> changePassword(String oldPassword, String newPassword) async {
    if (newPassword.length < minPasswordLength) {
      throw ArgumentError.value(
        '<redacted>',
        'newPassword',
        'must be at least $minPasswordLength characters',
      );
    }
    final meta = await _requireMetadata();
    final opened = await unlock(oldPassword);
    final workspaceKey = opened.workspaceKey;
    const params = KdfParams.current;
    final salt = WorkspaceCrypto.randomBytes(_saltLength);
    final wrapKey = await _deriveWrapKey(newPassword, salt, params);
    try {
      final wkBytes = Uint8List.fromList(workspaceKey.bytes);
      final wrappedWk = await WorkspaceCrypto.encryptBytes(
        wkBytes,
        wrapKey,
        aad: _wkAad,
      );
      wkBytes.fillRange(0, wkBytes.length, 0);
      // One row update = one local transaction.
      await _db.updateWorkspaceKeyMetadata(
        meta.id,
        WorkspaceKeyMetadataCompanion(
          kdfVersion: const Value(_kdfVersion),
          kdfMemoryKib: Value(params.memoryKib),
          kdfIterations: Value(params.iterations),
          kdfParallelism: Value(params.parallelism),
          salt: Value(salt),
          wrappedWk: Value(wrappedWk),
        ),
      );
    } finally {
      wrapKey.destroy();
      workspaceKey.destroy();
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
