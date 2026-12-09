// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Attachment metadata (glossary: Attachment). Bytes are read on demand.
library;

import 'package:flutter/foundation.dart';

@immutable
class NoteAttachment {
  const NoteAttachment({
    required this.id,
    required this.noteId,
    required this.name,
    required this.mimeType,
    required this.size,
    required this.createdAt,
  });

  final String id;
  final String noteId;
  final String name;
  final String mimeType;
  final int size;
  final DateTime createdAt;
}
