// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Note folder (S3.2). Nested up to [maxDepth] levels.
library;

import 'package:flutter/foundation.dart';

@immutable
class NoteFolder {
  const NoteFolder({
    required this.id,
    required this.name,
    required this.createdAt,
    this.parentId,
  });

  /// "Max 3 levels for UX sanity" (S3.2).
  static const maxDepth = 3;

  final String id;
  final String name;
  final String? parentId;
  final DateTime createdAt;

  NoteFolder copyWith({String? name, String? Function()? parentId}) =>
      NoteFolder(
        id: id,
        name: name ?? this.name,
        parentId: parentId != null ? parentId() : this.parentId,
        createdAt: createdAt,
      );

  Map<String, Object?> toPayload() => {'name': name, 'parent_id': parentId};

  factory NoteFolder.fromPayload(
    Map<String, Object?> json, {
    required String id,
    required DateTime createdAt,
  }) => NoteFolder(
    id: id,
    name: json['name']! as String,
    parentId: json['parent_id'] as String?,
    createdAt: createdAt,
  );
}
