// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/core/recent/recent_context.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';

void main() {
  DateTime at(int hour) => DateTime(2026, 12, 9, hour);

  test('newest three across modules; Vault uses last use (D-049)', () {
    final items = recentItems(
      entries: [
        VaultEntry(
          id: 'v1',
          type: VaultEntryType.standard,
          title: 'Bank',
          createdAt: at(1),
          updatedAt: at(1),
          lastUsedAt: at(9),
        ),
      ],
      tasks: [
        for (final (id, hour) in [('t1', 8), ('t2', 3), ('t3', 7)])
          Task(id: id, title: id, createdAt: at(1), updatedAt: at(hour)),
      ],
    );

    expect(items.map((i) => i.id), ['v1', 't1', 't3']);
    expect(items.first.module, AppModule.vault);
  });

  test('relative time', () {
    final now = at(12);
    expect(relativeTime(now, now: now), 'just now');
    expect(
      relativeTime(now.subtract(const Duration(minutes: 5)), now: now),
      '5m ago',
    );
    expect(
      relativeTime(now.subtract(const Duration(hours: 3)), now: now),
      '3h ago',
    );
    expect(
      relativeTime(now.subtract(const Duration(days: 2)), now: now),
      '2d ago',
    );
  });
}
