// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// A row of the generic `links` table (D-010, D-032): ids only.
library;

import 'package:flutter/foundation.dart';

/// Entity types a link can point at. Strings are stored in clear, so they
/// name the type only — never user content.
enum LinkType {
  task('task'),
  note('note'),
  vaultEntry('vault_entry'),
  financeItem('finance_item'),
  financeTransaction('finance_transaction'),
  financeDebt('finance_debt');

  const LinkType(this.storageName);
  final String storageName;

  static LinkType fromStorage(String s) =>
      values.firstWhere((t) => t.storageName == s);
}

@immutable
class EntityLink {
  const EntityLink({
    required this.sourceType,
    required this.sourceId,
    required this.targetType,
    required this.targetId,
  });

  final LinkType sourceType;
  final String sourceId;
  final LinkType targetType;
  final String targetId;

  /// The end that is not ([type], [id]).
  ({LinkType type, String id}) otherEnd(LinkType type, String id) =>
      sourceType == type && sourceId == id
      ? (type: targetType, id: targetId)
      : (type: sourceType, id: sourceId);

  @override
  bool operator ==(Object other) =>
      other is EntityLink &&
      other.sourceType == sourceType &&
      other.sourceId == sourceId &&
      other.targetType == targetType &&
      other.targetId == targetId;

  @override
  int get hashCode => Object.hash(sourceType, sourceId, targetType, targetId);
}
