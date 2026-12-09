// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami
library;

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:nyrex/core/network/api_client.dart';
import 'package:nyrex/modules/auth/data/models/auth_session.dart';
import 'package:nyrex/modules/auth/domain/repositories/auth_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_repository_impl.g.dart';

const _kSessionKey = 'nyrex_auth_session';

/// Account session (JWT + refresh token). Stored only in the OS secure
/// storage, never in SharedPreferences (security.md §5).
class AuthRepositoryImpl implements AuthRepository {
  final Dio _client;
  final FlutterSecureStorage _storage;

  AuthRepositoryImpl(this._client, this._storage);

  @override
  Future<AuthSession?> getSession() async {
    final rawSession = await _storage.read(key: _kSessionKey);
    if (rawSession != null) {
      try {
        return AuthSession.fromJson(
          jsonDecode(rawSession) as Map<String, dynamic>,
        );
      } catch (_) {
        await _storage.delete(key: _kSessionKey);
      }
    }
    return null;
  }

  @override
  Future<AuthSession> login(String email, String password) async {
    final response = await _client.post(
      '/auth/login',
      data: {'email': email, 'password': password},
    );
    final session = AuthSession.fromJson(response.data);
    await _storage.write(
      key: _kSessionKey,
      value: jsonEncode(session.toJson()),
    );
    return session;
  }

  @override
  Future<AuthSession> register(
    String email,
    String username,
    String password,
  ) async {
    final response = await _client.post(
      '/auth/register',
      data: {'email': email, 'username': username, 'password': password},
    );
    final session = AuthSession.fromJson(response.data);
    await _storage.write(
      key: _kSessionKey,
      value: jsonEncode(session.toJson()),
    );
    return session;
  }

  @override
  Future<void> logout() => _storage.delete(key: _kSessionKey);
}

@Riverpod(keepAlive: true)
FlutterSecureStorage secureStorage(Ref ref) => const FlutterSecureStorage();

@riverpod
Future<AuthRepository> authRepository(Ref ref) async {
  final client = ref.watch(dioClientProvider);
  return AuthRepositoryImpl(client, ref.watch(secureStorageProvider));
}
