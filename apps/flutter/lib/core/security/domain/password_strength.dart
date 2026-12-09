// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Master password strength meter (`security.md` §Workspace setup).
///
/// Advisory only: the hard rule is the minimum length
/// (`WorkspaceKeyRepository.minPasswordLength`).
library;

import 'dart:math' as math;

enum PasswordStrength { weak, fair, good, strong }

/// Rough entropy estimate: length × log2(character pool), dropped one level
/// when most characters repeat.
PasswordStrength estimatePasswordStrength(String password) {
  if (password.length < 8) return PasswordStrength.weak;

  var pool = 0;
  if (password.contains(RegExp('[a-z]'))) pool += 26;
  if (password.contains(RegExp('[A-Z]'))) pool += 26;
  if (password.contains(RegExp('[0-9]'))) pool += 10;
  if (password.contains(RegExp('[^a-zA-Z0-9]'))) pool += 33;

  final bits = password.length * math.log(pool) / math.ln2;
  var level = switch (bits) {
    < 40 => 0,
    < 56 => 1,
    < 72 => 2,
    _ => 3,
  };
  if (password.split('').toSet().length * 2 < password.length) {
    level = math.max(0, level - 1);
  }
  return PasswordStrength.values[level];
}
