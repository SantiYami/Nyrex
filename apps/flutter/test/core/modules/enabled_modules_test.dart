// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all four modules are enabled by default (D-015)', () {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(enabledModulesProvider), AppModule.values.toSet());
  });

  test('changes persist and reset restores the default', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(enabledModulesProvider.notifier);

    await notifier.set(AppModule.finance, enabled: false);
    expect(
      container.read(enabledModulesProvider),
      isNot(contains(AppModule.finance)),
    );

    // A fresh container (new app launch) reads the stored set.
    final next = ProviderContainer();
    addTearDown(next.dispose);
    next.read(enabledModulesProvider);
    await Future<void>.delayed(Duration.zero);
    expect(next.read(enabledModulesProvider), {
      AppModule.notes,
      AppModule.vault,
      AppModule.tasks,
    });

    await notifier.reset();
    expect(container.read(enabledModulesProvider), AppModule.values.toSet());
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('nyrex_enabled_modules'), isNull);
  });

  test('forLocation maps nested routes to their module', () {
    expect(AppModule.forLocation('/vault'), AppModule.vault);
    expect(AppModule.forLocation('/notes/edit'), AppModule.notes);
    expect(AppModule.forLocation('/home'), isNull);
    expect(AppModule.forLocation('/vaults'), isNull);
  });
}
