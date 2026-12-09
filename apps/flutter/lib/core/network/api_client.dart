// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami
library;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:nyrex/core/constants/api_constants.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'api_client.g.dart';

class ApiClient {
  final Dio dio;

  ApiClient(this.dio);

  /// Checks backend reachability. Throws on failure or timeout.
  Future<void> healthCheck() async {
    await dio.get<void>(
      '/health',
      options: Options(
        sendTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 5),
      ),
    );
  }

  // Future helpers (get, post, delete) can be added here
}

@riverpod
Dio dioClient(Ref ref) {
  final options = BaseOptions(
    baseUrl: ApiConstants.baseUrl,
    connectTimeout: ApiConstants.connectTimeout,
    receiveTimeout: ApiConstants.receiveTimeout,
    contentType: 'application/json',
  );

  final dio = Dio(options);
  // security.md §5: debug builds only, and never bodies or headers (they
  // carry ciphertext, tokens and credentials).
  if (kDebugMode) {
    dio.interceptors.add(
      LogInterceptor(
        request: true,
        requestHeader: false,
        requestBody: false,
        responseHeader: false,
        responseBody: false,
        logPrint: (line) => debugPrint(line.toString()),
      ),
    );
  }

  return dio;
}

@riverpod
ApiClient apiClient(Ref ref) {
  final dio = ref.watch(dioClientProvider);
  return ApiClient(dio);
}
