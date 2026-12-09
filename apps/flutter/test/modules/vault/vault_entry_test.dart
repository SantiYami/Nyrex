// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/password_generator.dart';

VaultEntry entry(
  VaultEntryType type, {
  String title = 'GitHub',
  String? url,
  String? password,
  String? email,
  SsoProvider? provider,
}) {
  final now = DateTime(2026);
  return VaultEntry(
    id: 'id',
    type: type,
    title: title,
    loginUrl: url,
    password: password,
    accountEmail: email,
    ssoProvider: provider,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('acceptance §6.1 — field matrix', () {
    test('standard requires a password', () {
      expect(
        entry(VaultEntryType.standard).validate(),
        contains(VaultEntryError.passwordRequired),
      );
      expect(entry(VaultEntryType.standard, password: 'x').validate(), isEmpty);
    });

    test('sso cannot have a password', () {
      final sso = entry(
        VaultEntryType.sso,
        url: 'https://figma.com',
        email: 'me@x.com',
        provider: SsoProvider.google,
        password: 'secret',
      );
      expect(sso.validate(), contains(VaultEntryError.passwordForbidden));
      // Switching type in the form drops the password on save.
      expect(sso.normalized().password, isNull);
      expect(sso.normalized().validate(), isEmpty);
    });

    test('sso requires url, provider and email', () {
      expect(
        entry(VaultEntryType.sso).validate(),
        containsAll([
          VaultEntryError.loginUrlRequired,
          VaultEntryError.ssoProviderRequired,
          VaultEntryError.accountEmailRequired,
        ]),
      );
    });

    test('email requires the address and keeps no url', () {
      final e = entry(VaultEntryType.email, url: 'https://x.com');
      expect(e.validate(), contains(VaultEntryError.accountEmailRequired));
      expect(e.normalized().loginUrl, isNull);
    });

    test('title is required and invalid urls are rejected', () {
      final e = entry(
        VaultEntryType.standard,
        title: '  ',
        url: 'not a url',
        password: 'x',
      );
      expect(
        e.validate(),
        containsAll([
          VaultEntryError.titleRequired,
          VaultEntryError.loginUrlInvalid,
        ]),
      );
    });
  });

  test('domain parsing (D-013)', () {
    expect(parseDomain('https://www.GitHub.com/login'), 'github.com');
    expect(parseDomain('figma.com'), 'figma.com');
    expect(parseDomain('localhost'), isNull);
    expect(parseDomain('ftp://x.com'), isNull);
    expect(entry(VaultEntryType.standard, url: 'github.com').avatarLetter, 'G');
  });

  test('payload round trip keeps every field', () {
    final e = VaultEntry(
      id: 'id',
      type: VaultEntryType.sso,
      title: 'Figma',
      loginUrl: 'https://figma.com',
      ssoProvider: SsoProvider.google,
      accountEmail: 'me@x.com',
      notes: 'personal',
      tagIds: const ['t1'],
      lastUsedAt: DateTime.utc(2026, 5, 2),
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    final back = VaultEntry.fromPayload(
      e.toPayload(),
      id: 'id',
      createdAt: e.createdAt,
      updatedAt: e.updatedAt,
    );
    expect(back.toPayload(), e.toPayload());
  });

  group('password generator', () {
    test('respects length and includes every enabled set', () {
      for (var i = 0; i < 50; i++) {
        final p = generatePassword(const PasswordOptions(length: 12));
        expect(p, hasLength(12));
        expect(p, matches(RegExp('[a-z]')));
        expect(p, matches(RegExp('[A-Z]')));
        expect(p, matches(RegExp('[0-9]')));
        expect(p, matches(RegExp(r'[^a-zA-Z0-9]')));
      }
    });

    test('clamps length and can avoid ambiguous characters', () {
      expect(generatePassword(const PasswordOptions(length: 3)), hasLength(8));
      final p = generatePassword(
        const PasswordOptions(length: 64, avoidAmbiguous: true, symbols: false),
        random: Random(1),
      );
      expect(p, hasLength(64));
      expect(p, isNot(matches(RegExp('[Il1O0o]'))));
    });
  });
}
