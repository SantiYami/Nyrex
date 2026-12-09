// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Sync identity of a `links` row (D-045): every device derives the same id
/// for the same four columns, so a link created twice converges.
library;

import 'package:uuid/uuid.dart';

/// Fixed namespace for link ids (random, generated once for Nyrex).
const _linkNamespace = '6f1d6c2e-8f3a-4b7e-9c51-2a0d4e8b7f13';

String linkSyncId(
  String sourceType,
  String sourceId,
  String targetType,
  String targetId,
) => const Uuid().v5(
  _linkNamespace,
  '$sourceType|$sourceId|$targetType|$targetId',
);

/// Plain JSON of a link (ids and type names only), encrypted before it
/// leaves the device.
Map<String, Object?> linkJson(
  String sourceType,
  String sourceId,
  String targetType,
  String targetId,
) => {
  'source_type': sourceType,
  'source_id': sourceId,
  'target_type': targetType,
  'target_id': targetId,
};
