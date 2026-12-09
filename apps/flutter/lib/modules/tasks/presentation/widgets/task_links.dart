// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Names and actions of the entities a task links to (D-010). Names come
/// from the decrypted in-memory lists of each module.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/finance/domain/finance_calc.dart';
import 'package:nyrex/modules/finance/domain/finance_data.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/domain/quick_capture_parser.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/repositories/vault_repository.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';

/// A budget item as a link end: spent / planned in its budget period.
typedef FinanceItemLink = ({
  BudgetItem item,
  int spent,
  int planned,
  String currency,
});

/// A link as shown in the panel and the card.
typedef ResolvedLink = ({
  LinkTarget target,
  String label,
  IconData icon,
  Note? note,
  VaultEntry? entry,
  FinanceItemLink? finance,
});

IconData linkIcon(LinkType type) => switch (type) {
  LinkType.note => AppModule.notes.icon,
  LinkType.vaultEntry => AppModule.vault.icon,
  LinkType.financeItem ||
  LinkType.financeTransaction ||
  LinkType.financeDebt => AppModule.finance.icon,
  LinkType.task => AppModule.tasks.icon,
};

FinanceData _finance(WidgetRef ref) =>
    ref.watch(financeStateProvider).value ?? const FinanceData();

FinanceItemLink? _itemLink(FinanceData d, BudgetItem item) {
  final b = d.budget(item.budgetId);
  if (b == null) return null;
  return (
    item: item,
    spent: itemSpent(d, item, b),
    planned: periodPlanned(item.spec, b),
    currency: b.currency,
  );
}

List<Note> _notes(WidgetRef ref) =>
    ref.watch(notesStateProvider).value ?? const <Note>[];

List<VaultEntry> _entries(WidgetRef ref) => [
  for (final r
      in ref.watch(vaultEntriesProvider).value ?? const <VaultEntryResult>[])
    if (r.entry != null) r.entry!,
];

/// Resolves the links of a task; links whose entity is gone (deleted note,
/// locked module) are left out.
List<ResolvedLink> resolveLinks(WidgetRef ref, List<LinkTarget> targets) {
  final notes = _notes(ref);
  final entries = _entries(ref);
  final out = <ResolvedLink>[];
  for (final t in targets) {
    switch (t.type) {
      case LinkType.note:
        final n = notes.where((n) => n.id == t.id).firstOrNull;
        if (n != null) {
          out.add((
            target: t,
            label: n.displayTitle,
            icon: linkIcon(t.type),
            note: n,
            entry: null,
            finance: null,
          ));
        }
      case LinkType.vaultEntry:
        final e = entries.where((e) => e.id == t.id).firstOrNull;
        if (e != null) {
          out.add((
            target: t,
            label: e.title,
            icon: linkIcon(t.type),
            note: null,
            entry: e,
            finance: null,
          ));
        }
      case LinkType.financeItem:
        final d = _finance(ref);
        final item = d.item(t.id);
        if (item != null) {
          out.add((
            target: t,
            label: item.name,
            icon: linkIcon(t.type),
            note: null,
            entry: null,
            finance: _itemLink(d, item),
          ));
        }
      case LinkType.financeTransaction || LinkType.financeDebt || LinkType.task:
        break;
    }
  }
  return out;
}

/// `[Note:Project Brief]` / `[Vault:AWS]` / `[Finance:Groceries]` → the
/// matching entity (case-insensitive title; newest note wins; a budget item
/// of the shown budget first, then of the newest budget). `null` when
/// nothing matches.
LinkTarget? resolveLinkRef(WidgetRef ref, LinkRef link) {
  final name = link.name.trim().toLowerCase();
  switch (link.type) {
    case LinkType.note:
      final notes = [..._notes(ref)]
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      final n = notes
          .where((n) => n.displayTitle.toLowerCase() == name)
          .firstOrNull;
      return n == null ? null : (type: LinkType.note, id: n.id);
    case LinkType.vaultEntry:
      final e = _entries(
        ref,
      ).where((e) => e.title.toLowerCase() == name).firstOrNull;
      return e == null ? null : (type: LinkType.vaultEntry, id: e.id);
    case LinkType.financeItem:
      final d = _finance(ref);
      final current = ref.watch(currentBudgetOfProvider);
      final budgets = [?current, ...d.budgets.where((b) => b != current)];
      for (final b in budgets) {
        final i = d
            .itemsOf(b.id)
            .where((i) => i.name.toLowerCase() == name)
            .firstOrNull;
        if (i != null) return (type: LinkType.financeItem, id: i.id);
      }
      return null;
    case LinkType.financeTransaction || LinkType.financeDebt || LinkType.task:
      return null;
  }
}

/// Candidates for the `+ Link` picker: notes, Vault entries and the items
/// of the shown budget, for enabled modules.
List<({LinkTarget target, String label, IconData icon})> linkCandidates(
  WidgetRef ref,
) {
  final enabled = ref.watch(enabledModulesProvider);
  return [
    if (enabled.contains(AppModule.notes))
      for (final n in _notes(ref))
        (
          target: (type: LinkType.note, id: n.id),
          label: n.displayTitle,
          icon: linkIcon(LinkType.note),
        ),
    if (enabled.contains(AppModule.vault))
      for (final e in _entries(ref))
        (
          target: (type: LinkType.vaultEntry, id: e.id),
          label: e.title,
          icon: linkIcon(LinkType.vaultEntry),
        ),
    if (enabled.contains(AppModule.finance))
      if (ref.watch(currentBudgetOfProvider) case final b?)
        for (final i in _finance(ref).itemsOf(b.id))
          (
            target: (type: LinkType.financeItem, id: i.id),
            label: i.name,
            icon: linkIcon(LinkType.financeItem),
          ),
  ];
}
