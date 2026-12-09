// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/modules/vault/data/repositories/vault_repository_impl.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late ProviderContainer container;

  VaultEntry make(VaultEntryType type, String title) {
    final now = DateTime.now();
    return VaultEntry(
      id: newVaultEntryId(),
      type: type,
      title: title,
      loginUrl: type == VaultEntryType.email ? null : 'https://$title.com',
      username: type == VaultEntryType.standard ? 'me' : null,
      password: type == VaultEntryType.standard ? 'pw' : null,
      ssoProvider: type == VaultEntryType.sso ? SsoProvider.google : null,
      accountEmail: type == VaultEntryType.standard ? null : 'me@$title.com',
      createdAt: now,
      updatedAt: now,
    );
  }

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    await container
        .read(workspaceLockStateProvider.notifier)
        .setup('correct horse battery');
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('§6.4 filters by type, tag and search reactively', () async {
    final entries = container.read(vaultEntriesProvider.notifier);
    await container.read(vaultEntriesProvider.future);
    final tag = await container.read(vaultTagsProvider.notifier).create('Work');

    await entries.save(make(VaultEntryType.standard, 'github'));
    final figma = await entries.save(make(VaultEntryType.sso, 'figma'));
    await entries.save(figma.copyWith(tagIds: [tag.id]));
    await entries.save(make(VaultEntryType.email, 'proton'));
    await container.read(vaultEntriesProvider.future);
    await container.read(vaultTagsProvider.future);

    List<String> titles() => container
        .read(filteredVaultEntriesProvider)
        .value!
        .map((r) => r.entry!.title)
        .toList();

    expect(titles(), ['figma', 'github', 'proton']);

    final filter = container.read(vaultFilterProvider.notifier);
    filter.byType(VaultEntryType.sso);
    expect(titles(), ['figma']);

    filter.byTag(tag.id);
    expect(titles(), ['figma']);

    filter.showAll();
    filter.search('PROTON');
    expect(titles(), ['proton']);

    filter.search('work'); // matches the tag name
    expect(titles(), ['figma']);
  });

  test('§6.6 locking removes all Vault data from memory', () async {
    await container.read(vaultEntriesProvider.future);
    await container
        .read(vaultEntriesProvider.notifier)
        .save(make(VaultEntryType.standard, 'github'));
    expect(await container.read(vaultEntriesProvider.future), hasLength(1));

    container.read(workspaceLockStateProvider.notifier).lock();

    expect(await container.read(vaultEntriesProvider.future), isEmpty);
    expect(await container.read(vaultTagsProvider.future), isEmpty);
  });
}
