// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Clipboard for secrets copied by Nyrex (`docs/modules/vault.md`,
/// `docs/architecture/security.md` §4): cleared after [clearAfter] and on
/// Workspace Lock, but only if the clipboard still holds what we copied.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'secret_clipboard.g.dart';

class SecretClipboard {
  static const Duration clearAfter = Duration(seconds: 30);

  String? _copied;
  Timer? _timer;

  Future<void> copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    _copied = text;
    _timer?.cancel();
    _timer = Timer(clearAfter, () => unawaited(clearIfOwned()));
  }

  /// Clears the system clipboard if it still holds the last secret copied.
  Future<void> clearIfOwned() async {
    _timer?.cancel();
    _timer = null;
    final copied = _copied;
    _copied = null;
    if (copied == null) return;
    final current = await Clipboard.getData(Clipboard.kTextPlain);
    if (current?.text == copied) {
      await Clipboard.setData(const ClipboardData(text: ''));
    }
  }

  void dispose() => _timer?.cancel();
}

@Riverpod(keepAlive: true)
SecretClipboard secretClipboard(Ref ref) {
  final clipboard = SecretClipboard();
  ref.onDispose(clipboard.dispose);
  return clipboard;
}
