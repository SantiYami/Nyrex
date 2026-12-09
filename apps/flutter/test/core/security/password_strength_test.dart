// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/security/domain/password_strength.dart';

void main() {
  test('below the minimum length is always weak', () {
    expect(estimatePasswordStrength(''), PasswordStrength.weak);
    expect(estimatePasswordStrength('Ab1!xyz'), PasswordStrength.weak);
  });

  test('more length and character classes score higher', () {
    expect(estimatePasswordStrength('abcdefgh'), PasswordStrength.weak);
    expect(estimatePasswordStrength('abcdefgh12'), PasswordStrength.fair);
    expect(estimatePasswordStrength('Abcdefgh12'), PasswordStrength.good);
    expect(estimatePasswordStrength('Tr0ub4dor&3xyz'), PasswordStrength.strong);
  });

  test('mostly repeated characters drop a level', () {
    expect(
      estimatePasswordStrength('aaaaaaaaaaaaaaaaaaaaaaaa'),
      PasswordStrength.good,
    );
  });
}
