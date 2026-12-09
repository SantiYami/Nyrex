// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// HTTP client for the Account and sync endpoints
/// (`architecture/auth_sso.md` §2, `architecture/sync.md`). Bodies are never
/// logged: they carry Auth Keys, tokens and ciphertext (`security.md` §5).
library;

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:nyrex/core/constants/api_constants.dart';
import 'package:nyrex/core/security/crypto/workspace_crypto.dart'
    show KdfParams;
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/core/sync/sync_engine.dart' show SyncTransport;
import 'package:nyrex/core/sync/sync_record.dart';

/// The server could not be reached (or timed out).
class ServerUnreachableException implements Exception {
  const ServerUnreachableException();
  @override
  String toString() => "Can't reach the server.";
}

/// Wrong email or Master Password (one message for both, D-046).
class InvalidCredentialsException implements Exception {
  const InvalidCredentialsException();
  @override
  String toString() => 'Invalid email or master password.';
}

class EmailTakenException implements Exception {
  const EmailTakenException();
  @override
  String toString() => 'An Account with this email already exists.';
}

/// The refresh token was rejected: the user must sign in again.
class SessionEndedException implements Exception {
  const SessionEndedException();
  @override
  String toString() => 'Session ended. Sign in again.';
}

class SyncApiException implements Exception {
  const SyncApiException(this.statusCode);
  final int? statusCode;
  @override
  String toString() => 'Sync server error (${statusCode ?? 'no status'}).';
}

/// Returns an error message for an invalid server URL, else `null`
/// (D-043: HTTPS except for local development hosts).
String? serverUrlError(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
    return 'Enter a full URL, e.g. https://sync.example.com';
  }
  const localHosts = {'localhost', '127.0.0.1', '10.0.2.2'};
  if (uri.scheme == 'https') return null;
  if (uri.scheme == 'http' && localHosts.contains(uri.host)) return null;
  return 'Use https:// (http:// only for localhost).';
}

String normalizeServerUrl(String raw) {
  final trimmed = raw.trim();
  return trimmed.endsWith('/')
      ? trimmed.substring(0, trimmed.length - 1)
      : trimmed;
}

/// Access + refresh token of an Account session.
@immutable
class SyncSession {
  const SyncSession({required this.accessToken, required this.refreshToken});

  factory SyncSession.fromJson(Map<String, dynamic> json) => SyncSession(
    accessToken: json['access_token'] as String,
    refreshToken: json['refresh_token'] as String,
  );

  final String accessToken;
  final String refreshToken;

  Map<String, String> toJson() => {
    'access_token': accessToken,
    'refresh_token': refreshToken,
  };
}

/// Result of register / login / refresh / key change.
@immutable
class AuthResult {
  const AuthResult({
    required this.session,
    required this.userId,
    required this.keyVersion,
    required this.key,
  });

  factory AuthResult.fromJson(Map<String, dynamic> json) => AuthResult(
    session: SyncSession.fromJson(json),
    userId: json['user_id'] as String,
    keyVersion: json['key_version'] as int,
    key: KeyMaterial.fromJson(json['key'] as Map<String, dynamic>),
  );

  final SyncSession session;
  final String userId;
  final int keyVersion;
  final KeyMaterial key;
}

/// Tokens in the OS secure storage. Erased by Reset Local Data
/// (`deleteAll`) and on sign out.
class SyncSessionStore {
  SyncSessionStore(this._storage);

  static const _key = 'nyrex_sync_session';
  final FlutterSecureStorage _storage;

  Future<SyncSession?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    try {
      return SyncSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      await _storage.delete(key: _key);
      return null;
    }
  }

  Future<void> write(SyncSession session) =>
      _storage.write(key: _key, value: jsonEncode(session.toJson()));

  Future<void> clear() => _storage.delete(key: _key);
}

/// Outcome of one pushed record.
sealed class PushResult {
  const PushResult(this.id);
  final String id;
}

class PushAccepted extends PushResult {
  const PushAccepted(super.id, this.version);
  final int version;
}

class PushConflict extends PushResult {
  const PushConflict(super.id, this.record);
  final RemoteRecord record;
}

class PushRejected extends PushResult {
  const PushRejected(super.id, this.reason);
  final String reason;
}

/// One record to push.
@immutable
class OutgoingRecord {
  const OutgoingRecord({
    required this.id,
    required this.entityType,
    required this.payload,
    required this.baseVersion,
    required this.deleted,
  });

  final String id;
  final String entityType;
  final Uint8List payload;
  final int baseVersion;
  final bool deleted;

  Map<String, Object> toJson() => {
    'id': id,
    'entity_type': entityType,
    'payload': base64Encode(payload),
    'base_version': baseVersion,
    'deleted': deleted,
  };
}

class SyncApi implements SyncTransport {
  SyncApi(String serverUrl, this._sessions, {Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: normalizeServerUrl(serverUrl),
              connectTimeout: ApiConstants.connectTimeout,
              receiveTimeout: ApiConstants.receiveTimeout,
              contentType: 'application/json',
            ),
          );

  final Dio _dio;
  final SyncSessionStore _sessions;
  Future<SyncSession>? _refreshing;

  // ── Account ───────────────────────────────────────────────────────────

  Future<void> health() =>
      _send(() => _dio.get<void>('/health'), authorized: false);

  Future<({KdfParams params, Uint8List salt})> prelogin(String email) async {
    final res = await _send(
      () => _dio.post<Map<String, dynamic>>(
        '/auth/prelogin',
        data: {'email': email.trim()},
      ),
      authorized: false,
    );
    final json = res.data!;
    return (
      params: KdfParams(
        memoryKib: json['kdf_memory_kib'] as int,
        iterations: json['kdf_iterations'] as int,
        parallelism: json['kdf_parallelism'] as int,
      ),
      salt: base64Decode(json['salt'] as String),
    );
  }

  Future<AuthResult> register(
    String email,
    Uint8List authKey,
    KeyMaterial key,
  ) => _auth('/auth/register', {
    'email': email.trim(),
    'auth_key': base64Encode(authKey),
    'key': key.toJson(),
  }, onConflict: const EmailTakenException());

  Future<AuthResult> login(String email, Uint8List authKey) => _auth(
    '/auth/login',
    {'email': email.trim(), 'auth_key': base64Encode(authKey)},
  );

  /// Master Password change (D-046). Revokes the other sessions.
  Future<AuthResult> changeKey(
    Uint8List currentAuthKey,
    AccountCredentials next,
  ) async {
    final res = await _send(
      () => _dio.post<Map<String, dynamic>>(
        '/auth/key',
        data: {
          'current_auth_key': base64Encode(currentAuthKey),
          'new_auth_key': base64Encode(next.authKey),
          'key': next.key.toJson(),
        },
      ),
    );
    final result = AuthResult.fromJson(res.data!);
    await _sessions.write(result.session);
    return result;
  }

  /// Revokes this device's session (best effort) and forgets the tokens.
  Future<void> logout() async {
    final session = await _sessions.read();
    if (session != null) {
      try {
        await _send(
          () => _dio.post<void>(
            '/auth/logout',
            data: {'refresh_token': session.refreshToken},
          ),
        );
      } on Object {
        // Offline or already revoked: the local session goes anyway.
      }
    }
    await _sessions.clear();
  }

  Future<AuthResult> _auth(
    String path,
    Map<String, Object> body, {
    Exception? onConflict,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(path, data: body);
      final result = AuthResult.fromJson(res.data!);
      await _sessions.write(result.session);
      return result;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401) throw const InvalidCredentialsException();
      if (status == 409 && onConflict != null) throw onConflict;
      throw _mapError(e);
    }
  }

  // ── Sync ──────────────────────────────────────────────────────────────

  @override
  Future<List<PushResult>> push(List<OutgoingRecord> records) async {
    final res = await _send(
      () => _dio.post<Map<String, dynamic>>(
        '/sync/push',
        data: {
          'records': [for (final r in records) r.toJson()],
        },
      ),
    );
    return [
      for (final raw in res.data!['results'] as List)
        _pushResult(raw as Map<String, dynamic>),
    ];
  }

  PushResult _pushResult(Map<String, dynamic> json) {
    final id = json['id'] as String;
    return switch (json['status']) {
      'accepted' => PushAccepted(id, json['version'] as int),
      'conflict' => PushConflict(
        id,
        RemoteRecord.fromJson(json['record'] as Map<String, dynamic>),
      ),
      _ => PushRejected(id, json['reason'] as String? ?? 'rejected'),
    };
  }

  @override
  Future<({List<RemoteRecord> records, bool hasMore})> pull(int after) async {
    final res = await _send(
      () => _dio.get<Map<String, dynamic>>(
        '/sync/pull',
        queryParameters: {'after': after},
      ),
    );
    final json = res.data!;
    return (
      records: [
        for (final raw in json['records'] as List)
          RemoteRecord.fromJson(raw as Map<String, dynamic>),
      ],
      hasMore: json['has_more'] as bool,
    );
  }

  // ── Transport ─────────────────────────────────────────────────────────

  /// Sends a request with the access token; on `401` refreshes once (shared
  /// by concurrent requests) and retries.
  Future<Response<T>> _send<T>(
    Future<Response<T>> Function() request, {
    bool authorized = true,
  }) async {
    if (!authorized) {
      try {
        return await request();
      } on DioException catch (e) {
        throw _mapError(e);
      }
    }
    final session = await _sessions.read();
    if (session == null) throw const SessionEndedException();
    try {
      _authorize(session);
      return await request();
    } on DioException catch (e) {
      if (e.response?.statusCode != 401) throw _mapError(e);
    }
    final fresh = await _refresh(session);
    try {
      _authorize(fresh);
      return await request();
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) throw const SessionEndedException();
      throw _mapError(e);
    }
  }

  void _authorize(SyncSession session) =>
      _dio.options.headers['Authorization'] = 'Bearer ${session.accessToken}';

  Future<SyncSession> _refresh(SyncSession stale) {
    return _refreshing ??= () async {
      try {
        final res = await _dio.post<Map<String, dynamic>>(
          '/auth/refresh',
          data: {'refresh_token': stale.refreshToken},
          options: Options(headers: {'Authorization': null}),
        );
        final result = AuthResult.fromJson(res.data!);
        await _sessions.write(result.session);
        return result.session;
      } on DioException catch (e) {
        if (e.response?.statusCode == 401) {
          await _sessions.clear();
          throw const SessionEndedException();
        }
        throw _mapError(e);
      } finally {
        _refreshing = null;
      }
    }();
  }

  Exception _mapError(DioException e) => switch (e.type) {
    DioExceptionType.connectionError ||
    DioExceptionType.connectionTimeout ||
    DioExceptionType.receiveTimeout ||
    DioExceptionType.sendTimeout => const ServerUnreachableException(),
    _ => SyncApiException(e.response?.statusCode),
  };
}
