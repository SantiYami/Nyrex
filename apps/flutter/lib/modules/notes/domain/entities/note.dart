// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Note (`modules/notes.md`). Content is Markdown (D-027).
library;

import 'package:flutter/foundation.dart';

@immutable
class Note {
  const Note({
    required this.id,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    this.folderId,
    this.tagIds = const [],
    this.version = 1,
  });

  final String id;
  final String title;
  final String content;
  final String? folderId;
  final List<String> tagIds;
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Title shown when the note has none.
  String get displayTitle => title.trim().isEmpty ? 'Untitled' : title.trim();

  Note copyWith({
    String? title,
    String? content,
    String? Function()? folderId,
    List<String>? tagIds,
    int? version,
    DateTime? updatedAt,
  }) => Note(
    id: id,
    title: title ?? this.title,
    content: content ?? this.content,
    folderId: folderId != null ? folderId() : this.folderId,
    tagIds: tagIds ?? this.tagIds,
    version: version ?? this.version,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toPayload() => {
    'title': title,
    'content': content,
    'folder_id': folderId,
    'tag_ids': tagIds,
  };

  factory Note.fromPayload(
    Map<String, Object?> json, {
    required String id,
    required int version,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) => Note(
    id: id,
    title: json['title']! as String,
    content: json['content']! as String,
    folderId: json['folder_id'] as String?,
    tagIds: [
      for (final t in (json['tag_ids'] as List?) ?? const []) t as String,
    ],
    version: version,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
