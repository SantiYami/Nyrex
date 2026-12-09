// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Vault Entry (`docs/modules/vault.md` §2): how you log into something.
library;

import 'package:flutter/foundation.dart';

enum VaultEntryType {
  standard('Standard'),
  sso('SSO'),
  email('Email');

  const VaultEntryType(this.label);
  final String label;
}

enum SsoProvider {
  google('Google'),
  microsoft('Microsoft'),
  apple('Apple'),
  github('GitHub'),
  other('Other');

  const SsoProvider(this.label);
  final String label;
}

/// A rule of the field matrix that an entry breaks.
enum VaultEntryError {
  titleRequired,
  loginUrlRequired,
  loginUrlInvalid,
  passwordRequired,
  passwordForbidden,
  ssoProviderRequired,
  accountEmailRequired,
}

@immutable
class VaultEntry {
  const VaultEntry({
    required this.id,
    required this.type,
    required this.title,
    this.loginUrl,
    this.username,
    this.password,
    this.ssoProvider,
    this.accountEmail,
    this.totpSecret,
    this.notes,
    this.tagIds = const [],
    this.lastUsedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final VaultEntryType type;
  final String title;
  final String? loginUrl;
  final String? username;
  final String? password;
  final SsoProvider? ssoProvider;
  final String? accountEmail;

  /// Stored only; code generation is [POST-V1] (D-014).
  final String? totpSecret;
  final String? notes;
  final List<String> tagIds;
  final DateTime? lastUsedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// The registrable host of [loginUrl] without `www.`, e.g. `github.com`.
  String? get domain => parseDomain(loginUrl);

  /// Square avatar letter: first letter of the domain, else of the title
  /// (D-013: no network favicons).
  String get avatarLetter {
    final source = domain ?? title;
    final trimmed = source.trim();
    return trimmed.isEmpty ? '?' : trimmed.substring(0, 1).toUpperCase();
  }

  /// Second line of the card: username (standard) or account email.
  String? get secondaryLine => switch (type) {
    VaultEntryType.standard => _blankToNull(username),
    VaultEntryType.sso || VaultEntryType.email => _blankToNull(accountEmail),
  };

  /// What `Login` copies: the username (standard) or the account email (sso).
  String? get loginIdentity => switch (type) {
    VaultEntryType.standard => _blankToNull(username),
    VaultEntryType.sso => _blankToNull(accountEmail),
    VaultEntryType.email => null,
  };

  /// Field matrix of `vault.md` §2. Empty list = valid.
  List<VaultEntryError> validate() {
    final errors = <VaultEntryError>[];
    if (title.trim().isEmpty) errors.add(VaultEntryError.titleRequired);

    final url = _blankToNull(loginUrl);
    if (url != null && !isValidLoginUrl(url)) {
      errors.add(VaultEntryError.loginUrlInvalid);
    }

    switch (type) {
      case VaultEntryType.standard:
        if (_blankToNull(password) == null) {
          errors.add(VaultEntryError.passwordRequired);
        }
      case VaultEntryType.sso:
        if (url == null) errors.add(VaultEntryError.loginUrlRequired);
        if (_blankToNull(password) != null) {
          errors.add(VaultEntryError.passwordForbidden);
        }
        if (ssoProvider == null) {
          errors.add(VaultEntryError.ssoProviderRequired);
        }
        if (_blankToNull(accountEmail) == null) {
          errors.add(VaultEntryError.accountEmailRequired);
        }
      case VaultEntryType.email:
        if (_blankToNull(accountEmail) == null) {
          errors.add(VaultEntryError.accountEmailRequired);
        }
    }
    return errors;
  }

  /// Keeps only the fields the type allows (switching type in the form keeps
  /// title, url, notes and tags; the rest is dropped on save).
  VaultEntry normalized() {
    String? keep(String? v) => _blankToNull(v?.trim());
    return VaultEntry(
      id: id,
      type: type,
      title: title.trim(),
      loginUrl: type == VaultEntryType.email ? null : keep(loginUrl),
      username: type == VaultEntryType.standard ? keep(username) : null,
      password: type == VaultEntryType.standard ? _blankToNull(password) : null,
      ssoProvider: type == VaultEntryType.sso ? ssoProvider : null,
      accountEmail: type == VaultEntryType.standard ? null : keep(accountEmail),
      totpSecret: type == VaultEntryType.standard ? keep(totpSecret) : null,
      notes: keep(notes),
      tagIds: List.unmodifiable(tagIds),
      lastUsedAt: lastUsedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  VaultEntry copyWith({
    VaultEntryType? type,
    String? title,
    List<String>? tagIds,
    DateTime? lastUsedAt,
    DateTime? updatedAt,
    String? id,
    DateTime? createdAt,
  }) => VaultEntry(
    id: id ?? this.id,
    type: type ?? this.type,
    title: title ?? this.title,
    loginUrl: loginUrl,
    username: username,
    password: password,
    ssoProvider: ssoProvider,
    accountEmail: accountEmail,
    totpSecret: totpSecret,
    notes: notes,
    tagIds: tagIds ?? this.tagIds,
    lastUsedAt: lastUsedAt ?? this.lastUsedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  /// Everything except the clear sync metadata (id, timestamps).
  Map<String, Object?> toPayload() => {
    'type': type.name,
    'title': title,
    'login_url': loginUrl,
    'username': username,
    'password': password,
    'sso_provider': ssoProvider?.name,
    'account_email': accountEmail,
    'totp_secret': totpSecret,
    'notes': notes,
    'tag_ids': tagIds,
    'last_used_at': lastUsedAt?.toUtc().toIso8601String(),
  };

  factory VaultEntry.fromPayload(
    Map<String, Object?> json, {
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) {
    final lastUsed = json['last_used_at'] as String?;
    return VaultEntry(
      id: id,
      type: VaultEntryType.values.byName(json['type']! as String),
      title: json['title']! as String,
      loginUrl: json['login_url'] as String?,
      username: json['username'] as String?,
      password: json['password'] as String?,
      ssoProvider: switch (json['sso_provider']) {
        final String name => SsoProvider.values.byName(name),
        _ => null,
      },
      accountEmail: json['account_email'] as String?,
      totpSecret: json['totp_secret'] as String?,
      notes: json['notes'] as String?,
      tagIds: List.unmodifiable(
        (json['tag_ids'] as List<Object?>? ?? const []).cast<String>(),
      ),
      lastUsedAt: lastUsed == null ? null : DateTime.parse(lastUsed).toLocal(),
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

String? _blankToNull(String? value) =>
    value == null || value.trim().isEmpty ? null : value;

/// Accepts `https://x.y/...`, `http://...` or a bare `x.y` (https assumed).
Uri? _parseLoginUri(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty || text.contains(' ')) return null;
  final withScheme = text.contains('://') ? text : 'https://$text';
  final uri = Uri.tryParse(withScheme);
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
    return null;
  }
  if (!uri.host.contains('.') || uri.host.startsWith('.')) return null;
  return uri;
}

bool isValidLoginUrl(String raw) => _parseLoginUri(raw) != null;

/// The URL to open for `Login`, with a scheme added when missing.
Uri? loginUri(String? raw) => _parseLoginUri(raw);

String? parseDomain(String? raw) {
  final host = _parseLoginUri(raw)?.host.toLowerCase();
  if (host == null) return null;
  return host.startsWith('www.') ? host.substring(4) : host;
}
