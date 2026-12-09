// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Primitives of the Workspace Lock key hierarchy
/// (`docs/architecture/security.md` §1, §3). Thin wrappers over the
/// `cryptography` package — no custom crypto.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';

/// Argon2id cost parameters. Stored with the key metadata so they can be
/// raised later without breaking existing workspaces.
@immutable
class KdfParams {
  const KdfParams({
    required this.memoryKib,
    required this.iterations,
    required this.parallelism,
  });

  /// security.md §1: m = 19 MiB, t = 2, p = 1.
  static const current = KdfParams(
    memoryKib: 19456,
    iterations: 2,
    parallelism: 1,
  );

  final int memoryKib;
  final int iterations;
  final int parallelism;
}

/// Encrypted blob layout: `nonce (12) | mac (16) | ciphertext`.
abstract final class WorkspaceCrypto {
  static final _aes = AesGcm.with256bits();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

  static const int keyLength = 32;
  static const List<int> _zeroSalt = <int>[
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, //
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
  ];
  static const int _nonceLength = 12;
  static const int _macLength = 16;

  /// Cryptographically secure random bytes (salts, nonces).
  static Uint8List randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  /// A fresh random 256-bit key (the Workspace Key).
  static SecretKeyData generateKey() => SecretKeyData.random(length: keyLength);

  /// Master Password → KEK with Argon2id. Runs in a background isolate
  /// (`compute`), so the UI keeps animating during the ~1 s it takes.
  static Future<SecretKeyData> deriveKek(
    String password,
    List<int> salt,
    KdfParams params,
  ) async {
    final bytes = await compute(
      _argon2id,
      _Argon2Request(password, Uint8List.fromList(salt), params),
    );
    return SecretKeyData(bytes, overwriteWhenDestroyed: true);
  }

  /// HKDF-SHA256 sub-key of [key] for the given purpose ([info]).
  static Future<SecretKeyData> deriveSubkey(SecretKey key, String info) async {
    final derived = await _hkdf.deriveKey(
      secretKey: key,
      // RFC 5869: "no salt" is HashLen zero bytes — same output as an empty
      // salt, but the native Android HMAC (javax SecretKeySpec) rejects an
      // empty key, which broke Workspace setup on Android.
      nonce: _zeroSalt,
      info: utf8.encode(info),
    );
    return derived.extract();
  }

  static Future<Uint8List> encryptBytes(
    List<int> data,
    SecretKey key, {
    List<int> aad = const <int>[],
  }) async {
    final box = await _aes.encrypt(data, secretKey: key, aad: aad);
    return (BytesBuilder(copy: false)
          ..add(box.nonce)
          ..add(box.mac.bytes)
          ..add(box.cipherText))
        .toBytes();
  }

  /// Throws [SecretBoxAuthenticationError] if the key, the AAD or the blob
  /// is wrong.
  static Future<Uint8List> decryptBytes(
    Uint8List blob,
    SecretKey key, {
    List<int> aad = const <int>[],
  }) async {
    if (blob.length < _nonceLength + _macLength) {
      throw SecretBoxAuthenticationError(message: 'Ciphertext too short');
    }
    final box = SecretBox(
      blob.sublist(_nonceLength + _macLength),
      nonce: blob.sublist(0, _nonceLength),
      mac: Mac(blob.sublist(_nonceLength, _nonceLength + _macLength)),
    );
    final clear = await _aes.decrypt(box, secretKey: key, aad: aad);
    return Uint8List.fromList(clear);
  }

  static Future<Uint8List> encrypt(
    String plainText,
    SecretKey key, {
    List<int> aad = const <int>[],
  }) => encryptBytes(utf8.encode(plainText), key, aad: aad);

  static Future<String> decrypt(
    Uint8List blob,
    SecretKey key, {
    List<int> aad = const <int>[],
  }) async => utf8.decode(await decryptBytes(blob, key, aad: aad));

  /// The nonce prefix of a blob produced by [encryptBytes].
  static Uint8List nonceOf(Uint8List blob) => blob.sublist(0, _nonceLength);
}

class _Argon2Request {
  const _Argon2Request(this.password, this.salt, this.params);

  final String password;
  final Uint8List salt;
  final KdfParams params;
}

Future<Uint8List> _argon2id(_Argon2Request request) async {
  final algorithm = Argon2id(
    memory: request.params.memoryKib,
    iterations: request.params.iterations,
    parallelism: request.params.parallelism,
    hashLength: WorkspaceCrypto.keyLength,
  );
  final key = await algorithm.deriveKeyFromPassword(
    password: request.password,
    nonce: request.salt,
  );
  return Uint8List.fromList(await key.extractBytes());
}
