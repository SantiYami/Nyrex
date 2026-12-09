// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Note tag (D-028). Color is an index into the tag palette (D-025).
library;

import 'package:flutter/foundation.dart';

@immutable
class NoteTag {
  const NoteTag({
    required this.id,
    required this.name,
    required this.colorIndex,
    required this.createdAt,
  });

  final String id;
  final String name;
  final int colorIndex;
  final DateTime createdAt;

  NoteTag copyWith({String? name, int? colorIndex}) => NoteTag(
    id: id,
    name: name ?? this.name,
    colorIndex: colorIndex ?? this.colorIndex,
    createdAt: createdAt,
  );

  Map<String, Object?> toPayload() => {'name': name, 'color': colorIndex};

  factory NoteTag.fromPayload(
    Map<String, Object?> json, {
    required String id,
    required DateTime createdAt,
  }) => NoteTag(
    id: id,
    name: json['name']! as String,
    colorIndex: json['color']! as int,
    createdAt: createdAt,
  );
}
