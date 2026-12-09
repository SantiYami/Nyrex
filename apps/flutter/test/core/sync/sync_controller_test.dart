// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Account flows of [SyncController] (D-041, D-046) against an in-memory
/// server: Create Account, Sign in (link / replace), Restore from Account
/// and the Master Password change while linked.
library;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/crypto/workspace_crypto.dart';
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/core/security/secure_storage.dart';
import 'package:nyrex/core/sync/sync_api.dart';
import 'package:nyrex/core/sync/sync_controller.dart';
import 'package:nyrex/core/sync/sync_record.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';

import 'fake_sync_server.dart';

const _password = 'correct horse battery';
const _email = 'me@example.com';
const _url = 'http://localhost:3000';

/// Secure storage in memory (the plugin is not available in tests).
class _MemoryStorage implements FlutterSecureStorage {
  final Map<String, String> values = {};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final key = invocation.namedArguments[#key] as String?;
    switch (invocation.memberName) {
      case #write:
        values[key!] = invocation.namedArguments[#value] as String;
        return Future<void>.value();
      case #read:
        return Future<String?>.value(values[key]);
      case #delete:
        values.remove(key);
        return Future<void>.value();
      case #deleteAll:
        values.clear();
        return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

/// The server side of one Account (`services/api`, D-046) plus its records.
class _FakeAccountServer {
  final records = FakeSyncServer();
  Uint8List? authKey;
  KeyMaterial? key;
  int keyVersion = 0;
  bool offline = false;

  AuthResult _result() => AuthResult(
    session: const SyncSession(accessToken: 'a', refreshToken: 'r'),
    userId: 'user-1',
    keyVersion: keyVersion,
    key: key!,
  );
}

class _FakeApi implements SyncApi {
  _FakeApi(this._server);
  final _FakeAccountServer _server;

  void _online() {
    if (_server.offline) throw const ServerUnreachableException();
  }

  @override
  Future<void> health() async => _online();

  @override
  Future<({KdfParams params, Uint8List salt})> prelogin(String email) async {
    _online();
    final key = _server.key;
    return key == null
        ? (params: KdfParams.current, salt: WorkspaceCrypto.randomBytes(16))
        : (params: key.params, salt: key.salt);
  }

  @override
  Future<AuthResult> register(
    String email,
    Uint8List authKey,
    KeyMaterial key,
  ) async {
    _online();
    if (_server.key != null) throw const EmailTakenException();
    _server
      ..authKey = Uint8List.fromList(authKey)
      ..key = key
      ..keyVersion = 1;
    return _server._result();
  }

  @override
  Future<AuthResult> login(String email, Uint8List authKey) async {
    _online();
    if (_server.key == null || !listEquals(_server.authKey, authKey)) {
      throw const InvalidCredentialsException();
    }
    return _server._result();
  }

  @override
  Future<AuthResult> changeKey(
    Uint8List currentAuthKey,
    AccountCredentials next,
  ) async {
    _online();
    if (!listEquals(_server.authKey, currentAuthKey)) {
      throw const InvalidCredentialsException();
    }
    _server
      ..authKey = Uint8List.fromList(next.authKey)
      ..key = next.key
      ..keyVersion += 1;
    return _server._result();
  }

  @override
  Future<void> logout() async {}

  @override
  Future<List<PushResult>> push(List<OutgoingRecord> records) async {
    _online();
    return _server.records.device().push(records);
  }

  @override
  Future<({List<RemoteRecord> records, bool hasMore})> pull(int after) async {
    _online();
    return _server.records.device().pull(after);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Device {
  _Device._(this.db, this.container);

  final AppDatabase db;
  final ProviderContainer container;

  static Future<_Device> create({bool workspace = true}) async {
    final db = AppDatabase(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        secureStorageProvider.overrideWithValue(_MemoryStorage()),
      ],
    );
    container.listen(syncControllerProvider, (_, _) {});
    if (workspace) {
      await container
          .read(workspaceLockStateProvider.notifier)
          .setup(_password);
    }
    return _Device._(db, container);
  }

  SyncController get sync => container.read(syncControllerProvider.notifier);

  Future<int> notes() async => (await db.countLocalData()).notes;

  Future<void> addNote(String title) => container
      .read(notesStateProvider.notifier)
      .create(title: title, content: 'body');

  Future<void> dispose() async {
    container.dispose();
    await db.close();
  }
}

Future<void> _waitFor(Future<bool> Function() done) async {
  for (var i = 0; i < 200; i++) {
    if (await done()) return;
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  fail('condition not reached');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late _FakeAccountServer server;
  final devices = <_Device>[];

  Future<_Device> device({bool workspace = true}) async {
    final d = await _Device.create(workspace: workspace);
    devices.add(d);
    return d;
  }

  setUp(() {
    server = _FakeAccountServer();
    SyncController.apiFactory = (_, _) => _FakeApi(server);
  });

  tearDown(() async {
    for (final d in devices) {
      await d.dispose();
    }
    devices.clear();
    SyncController.apiFactory = SyncApi.new;
  });

  test('Create Account pushes the Workspace; Restore pulls it', () async {
    final a = await device();
    await a.addNote('Plan');
    await a.sync.createAccount(
      serverUrl: _url,
      email: _email,
      password: _password,
    );

    expect(server.records.records, isNotEmpty);
    expect(a.container.read(syncControllerProvider).signedIn, isTrue);

    // Onboarding → Restore from Account on a fresh device.
    final c = await device(workspace: false);
    await c.sync.restore(serverUrl: _url, email: _email, password: _password);
    expect(c.container.read(workspaceLockStateProvider), isNotNull);
    await _waitFor(() async => await c.notes() == 1);
  });

  test('a wrong password is refused without touching the device', () async {
    final a = await device();
    await a.sync.createAccount(
      serverUrl: _url,
      email: _email,
      password: _password,
    );

    final c = await device(workspace: false);
    await expectLater(
      c.sync.restore(serverUrl: _url, email: _email, password: 'wrong horse'),
      throwsA(isA<InvalidCredentialsException>()),
    );
    expect(c.container.read(workspaceLockStateProvider), isNull);
  });

  test('Sign in with another Workspace asks to replace it (D-041)', () async {
    final a = await device();
    await a.addNote('From A');
    await a.sync.createAccount(
      serverUrl: _url,
      email: _email,
      password: _password,
    );

    final b = await device();
    await b.addNote('Only on B');
    await b.addNote('Also on B');

    await expectLater(
      b.sync.signIn(serverUrl: _url, email: _email, password: _password),
      throwsA(
        isA<ReplaceRequiredException>().having(
          (e) => e.counts.notes,
          'notes',
          2,
        ),
      ),
    );
    expect(b.container.read(syncControllerProvider).signedIn, isFalse);
    expect(await b.notes(), 2);

    await b.sync.signIn(
      serverUrl: _url,
      email: _email,
      password: _password,
      replace: true,
    );
    expect(await b.notes(), 1); // A's note only
    expect(
      await b.container
          .read(workspaceKeyRepositoryProvider)
          .sharesWorkspaceKey(
            server.key!,
            b.container.read(workspaceLockStateProvider)!,
          ),
      isTrue,
    );
  });

  test('Sign in with the same Workspace links without replacing', () async {
    final a = await device();
    await a.addNote('Shared');
    await a.sync.createAccount(
      serverUrl: _url,
      email: _email,
      password: _password,
    );
    await a.sync.signOut();
    expect(a.container.read(syncControllerProvider).signedIn, isFalse);

    await a.sync.signIn(serverUrl: _url, email: _email, password: _password);
    expect(a.container.read(syncControllerProvider).signedIn, isTrue);
    expect(await a.notes(), 1);
  });

  test('changing the password updates the Account first (D-046)', () async {
    final a = await device();
    await a.sync.createAccount(
      serverUrl: _url,
      email: _email,
      password: _password,
    );

    server.offline = true;
    await expectLater(
      a.sync.changeMasterPassword(_password, 'new staple 2026'),
      throwsA(isA<AccountOfflineException>()),
    );
    // Nothing changed locally.
    final repo = a.container.read(workspaceKeyRepositoryProvider);
    (await repo.unlock(_password)).workspaceKey.destroy();

    server.offline = false;
    await a.sync.changeMasterPassword(_password, 'new staple 2026');
    expect(server.keyVersion, 2);
    (await repo.unlock('new staple 2026')).workspaceKey.destroy();

    // Another device signs in with the new password only.
    final c = await device(workspace: false);
    await expectLater(
      c.sync.restore(serverUrl: _url, email: _email, password: _password),
      throwsA(isA<InvalidCredentialsException>()),
    );
    await c.sync.restore(
      serverUrl: _url,
      email: _email,
      password: 'new staple 2026',
    );
    expect(c.container.read(workspaceLockStateProvider), isNotNull);
  });
}
