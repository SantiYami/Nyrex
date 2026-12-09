// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Vault tag (`docs/modules/vault.md` §2, D-011). Color is an index into the
/// tag palette (D-025, `nxTagColor`).
library;

import 'package:flutter/foundation.dart';

@immutable
class VaultTag {
  const VaultTag({
    required this.id,
    required this.name,
    required this.colorIndex,
    required this.createdAt,
  });

  final String id;
  final String name;
  final int colorIndex;
  final DateTime createdAt;

  /// Seeded on first run (D-011, D-025): name → palette index.
  static const seeds = [('Personal', 0), ('Work', 2), ('Finance', 1)];

  VaultTag copyWith({String? name, int? colorIndex}) => VaultTag(
    id: id,
    name: name ?? this.name,
    colorIndex: colorIndex ?? this.colorIndex,
    createdAt: createdAt,
  );

  Map<String, Object?> toPayload() => {'name': name, 'color': colorIndex};

  factory VaultTag.fromPayload(
    Map<String, Object?> json, {
    required String id,
    required DateTime createdAt,
  }) => VaultTag(
    id: id,
    name: json['name']! as String,
    colorIndex: json['color']! as int,
    createdAt: createdAt,
  );
}
