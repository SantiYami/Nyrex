// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/security/crypto/workspace_crypto.dart';

void main() {
  test('round trip with matching AAD', () async {
    final key = WorkspaceCrypto.generateKey();
    final aad = utf8.encode('note:1:1');

    final blob = await WorkspaceCrypto.encrypt('hello', key, aad: aad);

    expect(await WorkspaceCrypto.decrypt(blob, key, aad: aad), 'hello');
  });

  test('a ciphertext moved to another record fails (AAD mismatch)', () async {
    final key = WorkspaceCrypto.generateKey();
    final blob = await WorkspaceCrypto.encrypt(
      'hello',
      key,
      aad: utf8.encode('note:1:1'),
    );

    expect(
      () => WorkspaceCrypto.decrypt(blob, key, aad: utf8.encode('note:2:1')),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
  });

  test('every encryption uses a fresh nonce', () async {
    final key = WorkspaceCrypto.generateKey();
    final a = await WorkspaceCrypto.encrypt('same', key);
    final b = await WorkspaceCrypto.encrypt('same', key);

    expect(WorkspaceCrypto.nonceOf(a), isNot(WorkspaceCrypto.nonceOf(b)));
  });

  test('truncated blob is rejected', () async {
    final key = WorkspaceCrypto.generateKey();
    final blob = await WorkspaceCrypto.encrypt('hello', key);

    expect(
      () => WorkspaceCrypto.decrypt(blob.sublist(0, 20), key),
      throwsA(isA<SecretBoxAuthenticationError>()),
    );
  });

  test('sub-keys match HKDF with no salt (existing Workspaces)', () async {
    final key = SecretKeyData(List<int>.generate(32, (i) => i));
    final noSalt = await Hkdf(
      hmac: Hmac.sha256(),
      outputLength: 32,
    ).deriveKey(secretKey: key, nonce: const <int>[], info: utf8.encode('x'));

    final sub = await WorkspaceCrypto.deriveSubkey(key, 'x');

    expect(sub.bytes, await noSalt.extractBytes());
  });
}
