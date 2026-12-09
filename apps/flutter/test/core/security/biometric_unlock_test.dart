// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/biometric_unlock.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/core/security/secure_storage.dart';

const _password = 'correct horse battery';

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
    }
    return super.noSuchMethod(invocation);
  }
}

/// Stands in for Keystore/Keychain + the system prompt.
class _FakeBiometrics implements BiometricKeyStore {
  bool approve = true;
  List<int>? stored;

  @override
  Future<bool> available() async => true;

  @override
  Future<bool> authenticate(String reason) async => approve;

  @override
  Future<void> write(List<int> workspaceKey) async =>
      stored = List.of(workspaceKey);

  @override
  Future<List<int>?> read() async => stored == null ? null : List.of(stored!);

  @override
  Future<void> delete() async => stored = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late ProviderContainer container;
  late _FakeBiometrics biometrics;
  late _MemoryStorage flags;

  BiometricUnlock notifier() =>
      container.read(biometricUnlockProvider.notifier);
  Future<BiometricStatus> status() =>
      container.read(biometricUnlockProvider.future);
  WorkspaceLockState lock() =>
      container.read(workspaceLockStateProvider.notifier);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    biometrics = _FakeBiometrics();
    flags = _MemoryStorage();
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        secureStorageProvider.overrideWithValue(flags),
        biometricKeyStoreProvider.overrideWithValue(biometrics),
      ],
    );
    await lock().setup(_password);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test(
    'enable stores the WK; Use biometric unlocks without the password',
    () async {
      expect((await status()).enabled, isFalse);
      expect(await notifier().enable(), isTrue);
      expect((await status()).enabled, isTrue);
      expect(biometrics.stored, isNotNull);

      lock().lock();
      expect(container.read(workspaceLockStateProvider), isNull);
      await notifier().unlock();
      expect(container.read(workspaceLockStateProvider), isNotNull);
    },
  );

  test('a dismissed prompt keeps the option and stays locked', () async {
    await notifier().enable();
    lock().lock();
    biometrics.approve = false;
    await expectLater(
      notifier().unlock(),
      throwsA(isA<BiometricCancelledException>()),
    );
    expect(container.read(workspaceLockStateProvider), isNull);
    expect((await status()).enabled, isTrue);
  });

  test('enabling needs the prompt too', () async {
    biometrics.approve = false;
    expect(await notifier().enable(), isFalse);
    expect(biometrics.stored, isNull);
    expect((await status()).enabled, isFalse);
  });

  test('an invalidated key turns the option off (D-048)', () async {
    await notifier().enable();
    lock().lock();
    biometrics.stored = null; // e.g. biometrics re-enrolled
    await expectLater(
      notifier().unlock(),
      throwsA(isA<BiometricInvalidatedException>()),
    );
    expect((await status()).enabled, isFalse);
  });

  test('a key of another Workspace is rejected and removed', () async {
    await notifier().enable();
    lock().lock();
    biometrics.stored = List.filled(32, 7);
    await expectLater(
      notifier().unlock(),
      throwsA(isA<BiometricInvalidatedException>()),
    );
    expect(container.read(workspaceLockStateProvider), isNull);
    expect(biometrics.stored, isNull);
    expect((await status()).enabled, isFalse);
  });

  test('disable removes the stored key', () async {
    await notifier().enable();
    await notifier().disable();
    expect(biometrics.stored, isNull);
    expect((await status()).enabled, isFalse);
  });
}
