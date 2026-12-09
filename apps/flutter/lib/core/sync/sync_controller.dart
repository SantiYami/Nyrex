// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Runs sync while signed in and unlocked (`architecture/sync.md` §6) and
/// owns the Account flows (`architecture/auth_sso.md` §3, D-041, D-046).
library;

import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/biometric_unlock.dart';
import 'package:nyrex/core/security/crypto/workspace_crypto.dart';
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/core/security/secure_storage.dart';
import 'package:nyrex/core/sync/sync_api.dart';
import 'package:nyrex/core/sync/sync_engine.dart';
import 'package:nyrex/core/sync/sync_local_store.dart';
import 'package:nyrex/core/sync/sync_record.dart';
import 'package:nyrex/core/sync/workspace_revision.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'sync_controller.g.dart';

const Duration _pollInterval = Duration(seconds: 30);
const Duration _changeDelay = Duration(seconds: 2);

enum SyncPhase { idle, syncing, offline, sessionEnded }

@immutable
class SyncSnapshot {
  const SyncSnapshot({
    this.account,
    this.phase = SyncPhase.idle,
    this.conflicts = 0,
    this.conflictPrompt = 0,
  });

  final SyncAccountRow? account;
  final SyncPhase phase;
  final int conflicts;

  /// Incremented when a cycle finds new conflicts: the shell opens
  /// `NxConflictModal` (D-042).
  final int conflictPrompt;

  bool get signedIn => account != null;

  SyncSnapshot copyWith({
    SyncAccountRow? Function()? account,
    SyncPhase? phase,
    int? conflicts,
    int? conflictPrompt,
  }) => SyncSnapshot(
    account: account != null ? account() : this.account,
    phase: phase ?? this.phase,
    conflicts: conflicts ?? this.conflicts,
    conflictPrompt: conflictPrompt ?? this.conflictPrompt,
  );
}

/// Signing in found an Account with another Workspace Key (D-041).
class ReplaceRequiredException implements Exception {
  const ReplaceRequiredException(this.counts);
  final LocalDataCounts counts;
}

/// Master Password change refused while an Account is linked (D-046).
class AccountOfflineException implements Exception {
  const AccountOfflineException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// One conflict, decrypted for `NxConflictModal`.
@immutable
class ConflictView {
  const ConflictView({
    required this.row,
    required this.module,
    required this.local,
    required this.remote,
  });

  final SyncConflictRow row;
  final String module;
  final ConflictSide local;
  final ConflictSide remote;
}

@Riverpod(keepAlive: true)
class SyncController extends _$SyncController {
  Timer? _poll;
  Timer? _debounce;
  StreamSubscription<Object?>? _changes;
  bool _running = false;
  bool _again = false;

  AppDatabase get _db => ref.read(appDatabaseProvider);
  SyncLocalStore get _store => SyncLocalStore(_db);
  SyncSessionStore get _sessions =>
      SyncSessionStore(ref.read(secureStorageProvider));
  WorkspaceKeyRepository get _keys => ref.read(workspaceKeyRepositoryProvider);

  /// Test seam: the transport for a server URL.
  @visibleForTesting
  static SyncApi Function(String url, SyncSessionStore sessions) apiFactory =
      SyncApi.new;

  SyncApi _api(String url) => apiFactory(url, _sessions);

  @override
  SyncSnapshot build() {
    final key = ref.watch(workspaceLockStateProvider);
    ref.onDispose(_stop);
    if (key == null) return const SyncSnapshot();
    Future.microtask(_start);
    return const SyncSnapshot();
  }

  Future<void> _start() async {
    final account = await _store.account();
    if (!ref.mounted) return;
    state = state.copyWith(
      account: () => account,
      conflicts: await _store.conflictCount(),
      phase: account?.sessionEnded == true
          ? SyncPhase.sessionEnded
          : SyncPhase.idle,
    );
    if (account == null || account.sessionEnded) return;
    _poll = Timer.periodic(_pollInterval, (_) => unawaited(_cycle()));
    _changes = _db.tableUpdates().listen((_) {
      if (_running) return; // the cycle's own writes
      _debounce?.cancel();
      _debounce = Timer(
        _changeDelay,
        () => unawaited(_cycle(onlyIfPending: true)),
      );
    });
    await _cycle(); // on unlock
  }

  void _stop() {
    _poll?.cancel();
    _poll = null;
    _debounce?.cancel();
    _debounce = null;
    unawaited(_changes?.cancel());
    _changes = null;
  }

  /// Settings → Sync → `Sync now`.
  Future<void> syncNow() => _cycle();

  Future<void> _cycle({bool onlyIfPending = false}) async {
    if (_running) {
      _again = true;
      return;
    }
    final key = ref.read(workspaceLockStateProvider);
    final account = await _store.account();
    if (key == null || account == null || account.sessionEnded) return;
    if (onlyIfPending && !await _store.hasPending()) return;
    if (!ref.mounted) return;

    _running = true;
    state = state.copyWith(phase: SyncPhase.syncing);
    try {
      final result = await SyncEngine(
        store: _store,
        transport: _api(account.serverUrl),
        workspaceKey: key,
      ).run();
      if (!ref.mounted) return;
      if (result.changedTypes.isNotEmpty) {
        ref.read(workspaceRevisionProvider.notifier).bump();
      }
      final conflicts = await _store.conflictCount();
      final refreshed = await _store.account();
      if (!ref.mounted) return;
      state = state.copyWith(
        account: () => refreshed,
        phase: SyncPhase.idle,
        conflicts: conflicts,
        conflictPrompt: result.newConflicts > 0
            ? state.conflictPrompt + 1
            : null,
      );
    } on ServerUnreachableException {
      if (ref.mounted) state = state.copyWith(phase: SyncPhase.offline);
    } on SessionEndedException {
      await _store.updateAccount(
        const SyncAccountCompanion(sessionEnded: Value(true)),
      );
      _stop();
      if (ref.mounted) {
        state = state.copyWith(phase: SyncPhase.sessionEnded);
        await _reloadAccount();
      }
    } on Object catch (e) {
      // Never log content; the type is enough to diagnose.
      debugPrint('sync: cycle failed (${e.runtimeType})');
      if (ref.mounted) state = state.copyWith(phase: SyncPhase.offline);
    } finally {
      _running = false;
    }
    if (_again) {
      _again = false;
      await _cycle();
    }
  }

  Future<void> _reloadAccount() async {
    final account = await _store.account();
    if (ref.mounted) state = state.copyWith(account: () => account);
  }

  // ── Account flows ─────────────────────────────────────────────────────

  /// Settings → Sync → `Create Account`: registers this Workspace and pushes
  /// everything. Throws [InvalidMasterKeyException], [EmailTakenException],
  /// [ServerUnreachableException].
  Future<void> createAccount({
    required String serverUrl,
    required String email,
    required String password,
  }) async {
    final url = normalizeServerUrl(serverUrl);
    final credentials = await _keys.accountCredentials(password);
    try {
      final result = await _api(
        url,
      ).register(email, credentials.authKey, credentials.key);
      await _store.resetForNewAccount();
      await _store.saveAccount(
        serverUrl: url,
        email: email.trim().toLowerCase(),
        userId: result.userId,
        keyVersion: result.keyVersion,
      );
      await _store.updateAccount(const SyncAccountCompanion(cursor: Value(0)));
    } finally {
      credentials.wipe();
    }
    await _restart();
  }

  /// Settings → Sync → `Sign in` on a device with its own Workspace.
  /// Throws [ReplaceRequiredException] when the Account holds another
  /// Workspace and [replace] is false (D-041).
  Future<void> signIn({
    required String serverUrl,
    required String email,
    required String password,
    bool replace = false,
  }) async {
    final url = normalizeServerUrl(serverUrl);
    final result = await _login(url, email, password);
    final currentKey = ref.read(workspaceLockStateProvider);
    final same =
        currentKey != null &&
        await _keys.sharesWorkspaceKey(result.key, currentKey);

    if (!same && !replace) {
      await _sessions.clear();
      throw ReplaceRequiredException(await _db.countLocalData());
    }
    if (same) {
      // Same Workspace; the Account may have a newer password (D-046).
      (await _keys.adopt(result.key, password)).workspaceKey.destroy();
    } else {
      // D-048: the stored biometric key belongs to the old Workspace.
      await ref.read(biometricUnlockProvider.notifier).disable();
      await _db.clearWorkspaceContent();
      final opened = await _keys.adopt(result.key, password);
      ref.read(workspaceLockStateProvider.notifier).openWorkspace(opened);
    }
    await _store.saveAccount(
      serverUrl: url,
      email: email.trim().toLowerCase(),
      userId: result.userId,
      keyVersion: result.keyVersion,
    );
    if (!same) ref.read(workspaceRevisionProvider.notifier).bump();
    await _restart();
  }

  /// Onboarding → `Restore from Account` (D-041): no local Workspace yet.
  Future<void> restore({
    required String serverUrl,
    required String email,
    required String password,
  }) async {
    final url = normalizeServerUrl(serverUrl);
    final result = await _login(url, email, password);
    await ref.read(biometricUnlockProvider.notifier).disable(); // D-048
    final opened = await _keys.adopt(result.key, password);
    await _store.saveAccount(
      serverUrl: url,
      email: email.trim().toLowerCase(),
      userId: result.userId,
      keyVersion: result.keyVersion,
    );
    ref.read(workspaceLockStateProvider.notifier).openWorkspace(opened);
    // The lock state change rebuilds this provider, which starts a cycle.
  }

  Future<AuthResult> _login(String url, String email, String password) async {
    final api = _api(url);
    final pre = await api.prelogin(email);
    final authKey = await _keys.authKeyFor(password, pre.salt, pre.params);
    try {
      return await api.login(email, authKey);
    } finally {
      authKey.fillRange(0, authKey.length, 0);
    }
  }

  /// Settings → Sync → `Sign out` (D-046): local data stays.
  Future<void> signOut() async {
    final account = await _store.account();
    if (account != null) await _api(account.serverUrl).logout();
    await _sessions.clear();
    await _store.forgetAccount();
    _stop();
    if (ref.mounted) state = const SyncSnapshot();
  }

  /// Settings → Security → Change master password. With an Account the
  /// server is updated first (D-046).
  Future<void> changeMasterPassword(
    String oldPassword,
    String newPassword,
  ) async {
    final account = await _store.account();
    if (account == null) {
      await _keys.changePassword(oldPassword, newPassword);
      return;
    }
    if (account.sessionEnded) {
      throw const AccountOfflineException(
        'Sign in to your Account again before changing your password.',
      );
    }
    final change = await _keys.preparePasswordChange(oldPassword, newPassword);
    try {
      final AuthResult result;
      try {
        result = await _api(
          account.serverUrl,
        ).changeKey(change.current, change.next);
      } on ServerUnreachableException {
        throw const AccountOfflineException(
          'Connect to the server to change your password while an Account '
          'is linked.',
        );
      }
      await change.commit();
      await _store.updateAccount(
        SyncAccountCompanion(keyVersion: Value(result.keyVersion)),
      );
    } finally {
      change.wipe();
    }
    await _reloadAccount();
  }

  Future<void> _restart() async {
    _stop();
    await _start();
  }

  // ── Conflicts (D-042) ─────────────────────────────────────────────────

  Future<List<ConflictView>> conflictViews() async {
    final key = ref.read(workspaceLockStateProvider);
    if (key == null) return const [];
    final views = <ConflictView>[];
    for (final row in await _store.conflicts()) {
      final local = await _store.localSide(row.entityType, row.id);
      final remote = RecordEnvelope.decode(row.payload);
      views.add(
        ConflictView(
          row: row,
          module: moduleOf(row.entityType),
          local: ConflictSide(
            title: local == null
                ? 'Untitled'
                : await _title(row.entityType, row.id, local.body, key),
            updatedAt: local?.updatedAt ?? remote.updatedAt,
            deleted: local?.deleted ?? true,
          ),
          remote: ConflictSide(
            title: await _title(row.entityType, row.id, remote.body, key),
            updatedAt: remote.updatedAt,
            deleted: row.deleted,
          ),
        ),
      );
    }
    return views;
  }

  Future<String> _title(
    String type,
    String id,
    Uint8List body,
    SecretKey key,
  ) async {
    try {
      final clear = await WorkspaceCrypto.decrypt(
        bodyForTitle(type, body),
        key,
        aad: payloadAad(aadTypeForTitle(type), id),
      );
      return recordTitle(jsonDecode(clear) as Map<String, dynamic>);
    } on Object {
      return 'Untitled';
    }
  }

  /// Applies the user's choice. For a note, the side not kept is saved to
  /// its version history first.
  Future<void> resolve(ConflictView view, {required bool keepLocal}) async {
    final key = ref.read(workspaceLockStateProvider);
    if (key == null) return;
    final row = view.row;
    if (row.entityType == 'note') {
      final discarded = keepLocal
          ? RecordEnvelope.decode(row.payload).body
          : (await _store.localSide('note', row.id))?.body;
      if (discarded != null) await _snapshotNote(row.id, discarded, key);
    }
    if (keepLocal) {
      await _store.keepLocal(row);
    } else {
      await _store.useRemote(row);
      ref.read(workspaceRevisionProvider.notifier).bump();
    }
    if (!ref.mounted) return;
    state = state.copyWith(conflicts: await _store.conflictCount());
    unawaited(_cycle(onlyIfPending: true));
  }

  Future<void> _snapshotNote(
    String noteId,
    Uint8List body,
    SecretKey key,
  ) async {
    try {
      final json =
          jsonDecode(
                await WorkspaceCrypto.decrypt(
                  body,
                  key,
                  aad: payloadAad('note', noteId),
                ),
              )
              as Map<String, dynamic>;
      final versionId = const Uuid().v4();
      await _db.insertNoteVersion(
        NoteVersionsCompanion.insert(
          id: versionId,
          noteId: noteId,
          payload: await WorkspaceCrypto.encrypt(
            jsonEncode({'title': json['title'], 'content': json['content']}),
            key,
            aad: payloadAad('note_version', versionId),
          ),
          createdAt: DateTime.now(),
        ),
      );
      await _db.pruneNoteVersions(noteId, 50);
    } on Object {
      // History is a safety net; resolving must not fail because of it.
    }
  }
}
