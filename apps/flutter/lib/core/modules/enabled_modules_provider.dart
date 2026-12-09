// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Module enablement (D-015). The rail, router and command palette show only
/// enabled modules. Changed only in Settings (and the setup wizard).
library;

import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'enabled_modules_provider.g.dart';

/// Optional modules in rail order (`design/navigation.md`). Home and Settings
/// are always present.
enum AppModule {
  notes('Notes', '/notes', Icons.edit_note_outlined, 'Note'),
  vault('Vault', '/vault', Icons.lock_outlined, 'Vault Entry'),
  tasks('Tasks', '/tasks', Icons.check_circle_outline, 'Task'),
  finance(
    'Finance',
    '/finance',
    Icons.account_balance_wallet_outlined,
    'Transaction',
  );

  const AppModule(this.label, this.route, this.icon, this.itemName);

  final String label;
  final String route;
  final IconData icon;

  /// Primary item, for `New <Item>` (D-016).
  final String itemName;

  /// The module owning [location], if any.
  static AppModule? forLocation(String location) {
    for (final m in values) {
      if (location == m.route || location.startsWith('${m.route}/')) return m;
    }
    return null;
  }
}

const _kEnabledModulesKey = 'nyrex_enabled_modules';

/// Not secret (no user content), so SharedPreferences is fine. Cleared by
/// Reset Workspace.
@Riverpod(keepAlive: true)
class EnabledModules extends _$EnabledModules {
  @override
  Set<AppModule> build() {
    _load();
    return AppModule.values.toSet(); // D-015 default: all four enabled
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList(_kEnabledModulesKey);
    if (stored == null || !ref.mounted) return;
    state = {
      for (final name in stored)
        ...AppModule.values.where((m) => m.name == name),
    };
  }

  Future<void> set(AppModule module, {required bool enabled}) async {
    final next = {...state};
    enabled ? next.add(module) : next.remove(module);
    await setAll(next);
  }

  Future<void> setAll(Set<AppModule> modules) async {
    state = {...modules};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kEnabledModulesKey, [
      for (final m in AppModule.values)
        if (modules.contains(m)) m.name,
    ]);
  }

  /// Reset Workspace: back to the default.
  Future<void> reset() async {
    state = AppModule.values.toSet();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kEnabledModulesKey);
  }
}
