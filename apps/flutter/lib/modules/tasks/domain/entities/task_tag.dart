// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Task tag: same shape as Vault/Note tags, separate set (`modules/tasks.md`
/// §2). Color is an index into the tag palette (D-025).
library;

import 'package:flutter/foundation.dart';

@immutable
class TaskTag {
  const TaskTag({
    required this.id,
    required this.name,
    required this.colorIndex,
    required this.createdAt,
  });

  final String id;
  final String name;
  final int colorIndex;
  final DateTime createdAt;

  TaskTag copyWith({String? name, int? colorIndex}) => TaskTag(
    id: id,
    name: name ?? this.name,
    colorIndex: colorIndex ?? this.colorIndex,
    createdAt: createdAt,
  );

  Map<String, Object?> toPayload() => {'name': name, 'color': colorIndex};

  factory TaskTag.fromPayload(
    Map<String, Object?> json, {
    required String id,
    required DateTime createdAt,
  }) => TaskTag(
    id: id,
    name: json['name']! as String,
    colorIndex: json['color']! as int,
    createdAt: createdAt,
  );
}
