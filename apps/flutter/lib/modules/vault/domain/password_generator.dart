// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Password generator (`docs/modules/vault.md` §3.3). CSPRNG only.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';

@immutable
class PasswordOptions {
  const PasswordOptions({
    this.length = 20,
    this.uppercase = true,
    this.digits = true,
    this.symbols = true,
    this.avoidAmbiguous = false,
  });

  static const int minLength = 8;
  static const int maxLength = 64;

  final int length;
  final bool uppercase;
  final bool digits;
  final bool symbols;
  final bool avoidAmbiguous;

  PasswordOptions copyWith({
    int? length,
    bool? uppercase,
    bool? digits,
    bool? symbols,
    bool? avoidAmbiguous,
  }) => PasswordOptions(
    length: length ?? this.length,
    uppercase: uppercase ?? this.uppercase,
    digits: digits ?? this.digits,
    symbols: symbols ?? this.symbols,
    avoidAmbiguous: avoidAmbiguous ?? this.avoidAmbiguous,
  );
}

const _lower = 'abcdefghijklmnopqrstuvwxyz';
const _upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
const _digits = '0123456789';
const _symbols = r'!@#$%^&*()-_=+[]{};:,.?/';
const _ambiguous = 'Il1O0o';

/// Generates a password with at least one character of every enabled set.
String generatePassword(PasswordOptions options, {Random? random}) {
  final rng = random ?? Random.secure();
  final length = options.length.clamp(
    PasswordOptions.minLength,
    PasswordOptions.maxLength,
  );

  String clean(String set) => options.avoidAmbiguous
      ? set.split('').where((c) => !_ambiguous.contains(c)).join()
      : set;

  final sets = [
    clean(_lower),
    if (options.uppercase) clean(_upper),
    if (options.digits) clean(_digits),
    if (options.symbols) _symbols,
  ];
  final all = sets.join();

  final chars = [
    for (final set in sets) set[rng.nextInt(set.length)],
    for (var i = sets.length; i < length; i++) all[rng.nextInt(all.length)],
  ];
  // Fisher–Yates so the guaranteed characters are not always first.
  for (var i = chars.length - 1; i > 0; i--) {
    final j = rng.nextInt(i + 1);
    final tmp = chars[i];
    chars[i] = chars[j];
    chars[j] = tmp;
  }
  return chars.join();
}
