// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Note snapshot (S3.5, D-031).
library;

import 'package:flutter/foundation.dart';

@immutable
class NoteVersion {
  const NoteVersion({
    required this.id,
    required this.noteId,
    required this.title,
    required this.content,
    required this.createdAt,
  });

  /// At most one snapshot per window while editing (S3.5).
  static const snapshotInterval = Duration(minutes: 5);

  /// Oldest snapshots beyond this are dropped (S3.5).
  static const maxPerNote = 50;

  final String id;
  final String noteId;
  final String title;
  final String content;
  final DateTime createdAt;
}
