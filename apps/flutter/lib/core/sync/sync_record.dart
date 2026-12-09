// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Wire format of a synced record (`architecture/sync.md` §1, D-045).
///
/// The server stores an opaque `payload`. Nyrex puts an envelope around the
/// encrypted body so the clear timestamps of `security.md` §3 travel too:
///
/// `version (1) | created_at ms (8) | updated_at ms (8) | body`
///
/// The body is the row's AES-GCM payload as stored locally, except:
/// - `attachment`: `note_id (36, ASCII) | meta length (4) | meta | file`.
/// - `link`: the link columns as JSON, encrypted with AAD `link:{id}:1`.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

const int _envelopeVersion = 1;
const int _headerLength = 17;
const int _uuidLength = 36;

/// Record AAD (`security.md` §3) for types whose body Nyrex seals itself.
List<int> linkAad(String id) => utf8.encode('link:$id:1');

@immutable
class RecordEnvelope {
  const RecordEnvelope({
    required this.createdAt,
    required this.updatedAt,
    required this.body,
  });

  final DateTime createdAt;
  final DateTime updatedAt;
  final Uint8List body;

  Uint8List encode() {
    final header = ByteData(_headerLength)
      ..setUint8(0, _envelopeVersion)
      ..setInt64(1, createdAt.millisecondsSinceEpoch)
      ..setInt64(9, updatedAt.millisecondsSinceEpoch);
    return (BytesBuilder(copy: false)
          ..add(header.buffer.asUint8List())
          ..add(body))
        .toBytes();
  }

  /// Throws [FormatException] for an unknown or truncated envelope.
  static RecordEnvelope decode(Uint8List bytes) {
    if (bytes.length < _headerLength || bytes[0] != _envelopeVersion) {
      throw const FormatException('Unknown record envelope');
    }
    final header = ByteData.sublistView(bytes, 0, _headerLength);
    return RecordEnvelope(
      createdAt: DateTime.fromMillisecondsSinceEpoch(header.getInt64(1)),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(header.getInt64(9)),
      body: Uint8List.sublistView(bytes, _headerLength),
    );
  }
}

/// Body of an `attachment` record.
@immutable
class AttachmentBody {
  const AttachmentBody({
    required this.noteId,
    required this.meta,
    required this.fileCipher,
  });

  final String noteId;
  final Uint8List meta;
  final Uint8List fileCipher;

  Uint8List encode() {
    final id = ascii.encode(noteId);
    if (id.length != _uuidLength) {
      throw ArgumentError.value(noteId, 'noteId', 'must be a UUID');
    }
    final length = ByteData(4)..setUint32(0, meta.length);
    return (BytesBuilder(copy: false)
          ..add(id)
          ..add(length.buffer.asUint8List())
          ..add(meta)
          ..add(fileCipher))
        .toBytes();
  }

  static AttachmentBody decode(Uint8List bytes) {
    if (bytes.length < _uuidLength + 4) {
      throw const FormatException('Truncated attachment record');
    }
    final metaLength = ByteData.sublistView(
      bytes,
      _uuidLength,
      _uuidLength + 4,
    ).getUint32(0);
    final metaEnd = _uuidLength + 4 + metaLength;
    if (bytes.length < metaEnd) {
      throw const FormatException('Truncated attachment record');
    }
    return AttachmentBody(
      noteId: ascii.decode(bytes.sublist(0, _uuidLength)),
      meta: Uint8List.sublistView(bytes, _uuidLength + 4, metaEnd),
      fileCipher: Uint8List.sublistView(bytes, metaEnd),
    );
  }
}

/// A record as exchanged with the server.
@immutable
class RemoteRecord {
  const RemoteRecord({
    required this.id,
    required this.entityType,
    required this.payload,
    required this.version,
    required this.deleted,
    required this.seq,
    required this.updatedAt,
  });

  factory RemoteRecord.fromJson(Map<String, dynamic> json) => RemoteRecord(
    id: json['id'] as String,
    entityType: json['entity_type'] as String,
    payload: base64Decode(json['payload'] as String),
    version: json['version'] as int,
    deleted: json['deleted'] as bool,
    seq: json['seq'] as int,
    updatedAt: DateTime.parse(json['updated_at'] as String),
  );

  final String id;
  final String entityType;
  final Uint8List payload;
  final int version;
  final bool deleted;
  final int seq;
  final DateTime updatedAt;
}
