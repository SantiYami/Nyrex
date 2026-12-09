// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Copy / Login actions shared by the list card and the detail
/// (`docs/modules/vault.md` §3.1–3.2).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/security/secret_clipboard.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';
import 'package:url_launcher/url_launcher.dart';

/// Copies [value] with auto-clear after 30 s. When [usesEntry] the entry's
/// `last_used_at` is updated (copy secret / copy email).
Future<void> copyVaultValue(
  WidgetRef ref,
  VaultEntry entry,
  String value, {
  bool usesEntry = true,
}) async {
  await ref.read(secretClipboardProvider).copy(value);
  if (usesEntry) await ref.read(vaultEntriesProvider.notifier).markUsed(entry);
}

/// `Login`: opens the login URL in the system browser and copies the username
/// (standard) or account email (sso). Returns false if the URL can't open.
Future<bool> loginWithVaultEntry(WidgetRef ref, VaultEntry entry) async {
  final uri = loginUri(entry.loginUrl);
  if (uri == null) return false;
  final identity = entry.loginIdentity;
  if (identity != null) await ref.read(secretClipboardProvider).copy(identity);
  final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  await ref.read(vaultEntriesProvider.notifier).markUsed(entry);
  return opened;
}
