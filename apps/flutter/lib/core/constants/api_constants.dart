// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami
library;

import 'package:flutter/foundation.dart';

abstract final class ApiConstants {
  ApiConstants._();

  /// Build-time default (`--dart-define=API_URL=https://…`, D-043).
  static const String _defined = String.fromEnvironment('API_URL');

  /// Default sync server shown in Settings → Sync and Restore from Account.
  /// Without `API_URL`, the local development server (the Android emulator
  /// reaches the host at 10.0.2.2).
  static String get baseUrl {
    if (_defined.isNotEmpty) return _defined;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 30);
}
