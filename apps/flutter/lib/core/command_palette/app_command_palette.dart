// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Feeds [NxCommandPalette] with real data (`screens/command_palette.md`).
///
/// Empty query: MODULES (enabled only), QUICK ACTIONS, RECENT CONTEXT.
/// Typing: matching modules/actions, then RESULTS per enabled module (note
/// titles; Vault entry titles/domains with Copy password / Open login; tasks;
/// Finance items, debts and savings). Slash commands: `/task`, `/expense`,
/// `/budget`, `/debt`, `/savings` (`modules/finance.md` §5).
/// Everything is searched in memory after decryption (`security.md` §3).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/core/app/app_version_provider.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/core/providers/focus_mode_provider.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/core/security/secret_clipboard.dart';
import 'package:nyrex/design_system/organisms/organisms.dart';
import 'package:nyrex/modules/finance/domain/finance_data.dart';
import 'package:nyrex/modules/finance/domain/money.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_actions.dart';
import 'package:nyrex/modules/finance/presentation/widgets/quick_entry.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_actions.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/tasks_actions.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/repositories/vault_repository.dart';
import 'package:nyrex/modules/vault/presentation/pages/vault_page.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';
import 'package:nyrex/modules/vault/presentation/vault_actions.dart';

/// `/task …` in the palette.
final _taskCommand = RegExp(r'^/task(?:\s+(.*))?$', caseSensitive: false);

/// `/expense [amount]` · `/budget [name]` · `/debt [name]` ·
/// `/savings [amount]` (`modules/finance.md` §5).
final _financeCommand = RegExp(
  r'^/(expense|budget|debt|savings)(?:\s+(.*))?$',
  caseSensitive: false,
);

/// Max matches per module in RESULTS.
const _kMaxPerModule = 5;
const _kRecentCount = 3;

/// `⌘N` / `⌘⇧F` on macOS, `Ctrl+N` / `Ctrl+Shift+F` elsewhere.
String shortcutLabel(String key, {bool shift = false}) {
  if (defaultTargetPlatform == TargetPlatform.macOS) {
    return '⌘${shift ? '⇧' : ''}$key';
  }
  return 'Ctrl+${shift ? 'Shift+' : ''}$key';
}

/// Opens the palette over the shell. [shellContext] stays valid after the
/// palette closes, so actions (navigation, dialogs, snackbars) use it.
/// [location] is the current route (for the contextual `New <Item>`).
Future<void> showAppCommandPalette(
  BuildContext shellContext, {
  required String location,
}) {
  return NxCommandPalette.show(
    shellContext,
    builder: (_) =>
        _AppCommandPalette(shellContext: shellContext, location: location),
  );
}

class _AppCommandPalette extends ConsumerWidget {
  const _AppCommandPalette({
    required this.shellContext,
    required this.location,
  });

  final BuildContext shellContext;
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(enabledModulesProvider);
    final notes = enabled.contains(AppModule.notes)
        ? ref.watch(notesStateProvider).value ?? const <Note>[]
        : const <Note>[];
    final entries = enabled.contains(AppModule.vault)
        ? <VaultEntry>[
            for (final r
                in ref.watch(vaultEntriesProvider).value ??
                    const <VaultEntryResult>[])
              if (r.entry != null) r.entry!,
          ]
        : const <VaultEntry>[];
    final tasks = enabled.contains(AppModule.tasks)
        ? ref.watch(tasksStateProvider).value ?? const <Task>[]
        : const <Task>[];
    final finance = enabled.contains(AppModule.finance)
        ? ref.watch(financeStateProvider).value ?? const FinanceData()
        : const FinanceData();
    final version = ref.watch(appVersionProvider).value;

    final commands = _Commands(
      shellContext: shellContext,
      ref: ref,
      enabled: enabled,
      location: location,
      notes: notes,
      entries: entries,
      tasks: tasks,
      finance: finance,
    );

    return NxCommandPalette(
      search: commands.search,
      footerLabel: version == null ? 'NYREX' : 'NYREX · $version',
      maxWidth: MediaQuery.sizeOf(context).width < 600 ? double.infinity : 540,
    );
  }
}

class _Commands {
  _Commands({
    required this.shellContext,
    required this.ref,
    required this.enabled,
    required this.location,
    required this.notes,
    required this.entries,
    required this.tasks,
    required this.finance,
  });

  final BuildContext shellContext;
  final WidgetRef ref;
  final Set<AppModule> enabled;
  final String location;
  final List<Note> notes;
  final List<VaultEntry> entries;
  final List<Task> tasks;
  final FinanceData finance;

  void _go(String route) => shellContext.go(route);

  void _toast(String message) {
    if (!shellContext.mounted) return;
    ScaffoldMessenger.of(shellContext)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  List<NxCommandResult> search(String query) {
    final q = query.toLowerCase();
    bool matches(String? text) =>
        text != null && text.toLowerCase().contains(q);

    if (q.isEmpty) {
      return [..._modules(), ..._quickActions(), ..._recent()];
    }
    // `/task <text>` opens quick capture with the text (§3.3).
    final slash = _taskCommand.firstMatch(query.trimLeft());
    if (slash != null && enabled.contains(AppModule.tasks)) {
      final text = slash[1]?.trim() ?? '';
      return [
        NxCommandResult(
          title: text.isEmpty ? 'New task' : 'New task: $text',
          icon: AppModule.tasks.icon,
          group: 'QUICK ACTIONS',
          onSelected: () => newTask(
            shellContext,
            ref,
            initialText: text.isEmpty ? '' : '$text ',
          ),
        ),
      ];
    }
    final fin = _financeCommand.firstMatch(query.trimLeft());
    if (fin != null && enabled.contains(AppModule.finance)) {
      return _financeCommandResults(
        fin[1]!.toLowerCase(),
        fin[2]?.trim() ?? '',
      );
    }
    return [
      ..._modules().where((r) => matches(r.title)),
      ..._quickActions().where((r) => matches(r.title)),
      ..._noteResults(matches),
      ..._taskResults(matches),
      ..._vaultResults(matches),
      ..._financeResults(matches),
    ];
  }

  // ── FINANCE COMMANDS (§5) ────────────────────────────────────
  String get _currency =>
      defaultCurrency(finance, ref.read(currentBudgetOfProvider));

  List<NxCommandResult> _financeCommandResults(String cmd, String arg) {
    const group = 'QUICK ACTIONS';
    final icon = AppModule.finance.icon;
    final q = arg.toLowerCase();
    switch (cmd) {
      case 'expense':
        final amount = parseMinor(arg, _currency);
        return [
          NxCommandResult(
            title: amount == null || amount <= 0
                ? 'Log Expense'
                : 'Log Expense: ${formatMinor(amount, _currency)}',
            icon: Icons.receipt_long_outlined,
            group: group,
            shortcut: shortcutLabel('E'),
            onSelected: () => logExpense(
              shellContext,
              ref,
              amount: amount == null || amount <= 0 ? null : amount,
            ),
          ),
        ];
      case 'budget':
        return [
          for (final b in finance.budgets)
            if (q.isEmpty || b.name.toLowerCase().contains(q))
              NxCommandResult(
                title: 'Switch budget: ${b.name}',
                subtitle: b.isActive ? 'Active' : 'Closed',
                icon: icon,
                group: group,
                onSelected: () {
                  ref.read(selectedBudgetProvider.notifier).select(b.id);
                  openFinance(shellContext, ref);
                },
              ),
          NxCommandResult(
            title: 'New Budget',
            icon: Icons.add,
            group: group,
            onSelected: () {
              _go('/finance');
              openBudgetWizard(shellContext, ref);
            },
          ),
        ];
      case 'debt':
        return [
          for (final d in finance.debts)
            if (q.isEmpty || d.name.toLowerCase().contains(q))
              NxCommandResult(
                title: d.name,
                subtitle: d.kind.label,
                icon: Icons.credit_card_outlined,
                group: 'RESULTS · FINANCE',
                onSelected: () => openFinance(
                  shellContext,
                  ref,
                  section: FinanceSection.debts,
                  debtId: d.id,
                ),
              ),
        ];
      case 'savings':
        final amount = parseMinor(arg, _currency);
        return [
          for (final s in finance.savings)
            NxCommandResult(
              title: amount == null || amount <= 0
                  ? 'Add contribution · ${s.name}'
                  : 'Add ${formatMinor(amount, s.currency)} · ${s.name}',
              icon: Icons.savings_outlined,
              group: group,
              onSelected: () => openQuickEntry(
                shellContext,
                ref,
                request: QuickEntryRequest(
                  savingsId: s.id,
                  amount: amount == null || amount <= 0 ? null : amount,
                ),
              ),
            ),
        ];
    }
    return const [];
  }

  // ── MODULES ──────────────────────────────────────────────────
  List<NxCommandResult> _modules() => [
    for (final m in AppModule.values)
      if (enabled.contains(m))
        NxCommandResult(
          title: m.label,
          icon: m.icon,
          group: 'MODULES',
          onSelected: () => _go(m.route),
        ),
  ];

  // ── QUICK ACTIONS ────────────────────────────────────────────
  List<NxCommandResult> _quickActions() {
    final module = AppModule.forLocation(location);
    final inVault = module == AppModule.vault;
    return [
      // D-016: contextual New <Item>.
      if (module == AppModule.tasks)
        NxCommandResult(
          title: 'New ${AppModule.tasks.itemName}',
          icon: Icons.add,
          group: 'QUICK ACTIONS',
          shortcut: shortcutLabel('N'),
          onSelected: () => newTask(shellContext, ref),
        )
      else if (module == AppModule.finance)
        NxCommandResult(
          title: 'New ${AppModule.finance.itemName}',
          icon: Icons.add,
          group: 'QUICK ACTIONS',
          shortcut: shortcutLabel('N'),
          onSelected: () => logExpense(shellContext, ref),
        )
      else if (inVault)
        NxCommandResult(
          title: 'New ${AppModule.vault.itemName}',
          icon: Icons.add,
          group: 'QUICK ACTIONS',
          shortcut: shortcutLabel('N'),
          onSelected: () => createVaultEntry(shellContext, ref),
        )
      else if (enabled.contains(AppModule.notes))
        NxCommandResult(
          title: 'New ${AppModule.notes.itemName}',
          icon: Icons.add,
          group: 'QUICK ACTIONS',
          shortcut: shortcutLabel('N'),
          onSelected: () => createNote(shellContext, ref),
        ),
      if (enabled.contains(AppModule.finance))
        NxCommandResult(
          title: 'Log Expense',
          icon: Icons.receipt_long_outlined,
          group: 'QUICK ACTIONS',
          shortcut: shortcutLabel('E'),
          onSelected: () => logExpense(shellContext, ref),
        ),
      NxCommandResult(
        title: 'Lock Workspace',
        icon: Icons.lock_outline,
        group: 'QUICK ACTIONS',
        shortcut: shortcutLabel('L'),
        onSelected: () => ref.read(workspaceLockStateProvider.notifier).lock(),
      ),
      // Focus mode is desktop-only (the mobile shell has no sidebar/Esc).
      if (MediaQuery.sizeOf(shellContext).width >= 600)
        NxCommandResult(
          title: ref.read(focusModeProvider) ? 'Exit Focus Mode' : 'Focus',
          icon: Icons.center_focus_strong_outlined,
          group: 'QUICK ACTIONS',
          shortcut: shortcutLabel('F', shift: true),
          onSelected: () => ref.read(focusModeProvider.notifier).toggle(),
        ),
      NxCommandResult(
        title: 'Settings',
        icon: Icons.settings_outlined,
        group: 'QUICK ACTIONS',
        onSelected: () => _go('/settings'),
      ),
    ];
  }

  // ── RESULTS ──────────────────────────────────────────────────
  void _openNote(Note note) => openNote(shellContext, ref, note.id);

  void _openEntry(VaultEntry entry) {
    ref.read(vaultFilterProvider.notifier).clear();
    ref.read(selectedVaultEntryProvider.notifier).select(entry.id);
    _go('/vault');
  }

  Iterable<NxCommandResult> _noteResults(bool Function(String?) matches) =>
      notes
          .where((n) => matches(n.title))
          .take(_kMaxPerModule)
          .map(
            (n) => NxCommandResult(
              title: n.displayTitle,
              icon: AppModule.notes.icon,
              group: 'RESULTS · NOTES',
              onSelected: () => _openNote(n),
            ),
          );

  Iterable<NxCommandResult> _taskResults(bool Function(String?) matches) =>
      tasks
          .where((t) => t.status != TaskStatus.archived && matches(t.title))
          .take(_kMaxPerModule)
          .map(
            (t) => NxCommandResult(
              title: t.title,
              subtitle: t.isDone ? 'Completed' : null,
              icon: AppModule.tasks.icon,
              group: 'RESULTS · TASKS',
              onSelected: () => openTask(shellContext, ref, t.id),
            ),
          );

  Iterable<NxCommandResult> _vaultResults(
    bool Function(String?) matches,
  ) sync* {
    final hits = entries
        .where((e) => matches(e.title) || matches(e.domain))
        .take(_kMaxPerModule);
    for (final e in hits) {
      yield NxCommandResult(
        title: e.title,
        subtitle: e.domain,
        icon: AppModule.vault.icon,
        group: 'RESULTS · VAULT',
        onSelected: () => _openEntry(e),
      );
      final password = e.password;
      if (e.type == VaultEntryType.standard &&
          password != null &&
          password.isNotEmpty) {
        yield NxCommandResult(
          title: 'Copy password · ${e.title}',
          icon: Icons.copy_outlined,
          group: 'RESULTS · VAULT',
          onSelected: () async {
            await copyVaultValue(ref, e, password);
            _toast(
              'Password copied · clears in '
              '${SecretClipboard.clearAfter.inSeconds} s',
            );
          },
        );
      }
      final loginUrl = e.loginUrl;
      if (loginUrl != null && isValidLoginUrl(loginUrl)) {
        yield NxCommandResult(
          title: 'Open login · ${e.title}',
          icon: Icons.open_in_new,
          group: 'RESULTS · VAULT',
          onSelected: () async {
            final opened = await loginWithVaultEntry(ref, e);
            if (!opened) _toast('Could not open the login URL.');
          },
        );
      }
    }
  }

  Iterable<NxCommandResult> _financeResults(
    bool Function(String?) matches,
  ) sync* {
    final budget = ref.read(currentBudgetOfProvider);
    if (budget != null) {
      final items = finance
          .itemsOf(budget.id)
          .where((i) => matches(i.name))
          .take(_kMaxPerModule);
      for (final i in items) {
        yield NxCommandResult(
          title: i.name,
          subtitle: budget.name,
          icon: AppModule.finance.icon,
          group: 'RESULTS · FINANCE',
          onSelected: () =>
              openFinance(shellContext, ref, section: FinanceSection.items),
        );
        if (i.isActive && budget.isActive) {
          yield NxCommandResult(
            title: 'Record · ${i.name}',
            icon: Icons.add_card_outlined,
            group: 'RESULTS · FINANCE',
            onSelected: () => recordFromItem(shellContext, ref, i.id),
          );
        }
      }
    }
    for (final d
        in finance.debts.where((d) => matches(d.name)).take(_kMaxPerModule)) {
      yield NxCommandResult(
        title: d.name,
        subtitle: d.kind.label,
        icon: Icons.credit_card_outlined,
        group: 'RESULTS · FINANCE',
        onSelected: () => openFinance(
          shellContext,
          ref,
          section: FinanceSection.debts,
          debtId: d.id,
        ),
      );
    }
    for (final s
        in finance.savings.where((s) => matches(s.name)).take(_kMaxPerModule)) {
      yield NxCommandResult(
        title: s.name,
        subtitle: 'Savings',
        icon: Icons.savings_outlined,
        group: 'RESULTS · FINANCE',
        onSelected: () =>
            openFinance(shellContext, ref, section: FinanceSection.savings),
      );
    }
  }

  // ── RECENT CONTEXT ───────────────────────────────────────────
  List<NxCommandResult> _recent() {
    final items = <(DateTime, NxCommandResult)>[
      for (final n in notes)
        (
          n.updatedAt,
          NxCommandResult(
            title: n.displayTitle,
            subtitle: _ago(n.updatedAt),
            icon: AppModule.notes.icon,
            group: 'RECENT CONTEXT',
            onSelected: () => _openNote(n),
          ),
        ),
      for (final e in entries)
        (
          e.lastUsedAt ?? e.updatedAt,
          NxCommandResult(
            title: e.title,
            subtitle: _ago(e.lastUsedAt ?? e.updatedAt),
            icon: AppModule.vault.icon,
            group: 'RECENT CONTEXT',
            onSelected: () => _openEntry(e),
          ),
        ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final (_, r) in items.take(_kRecentCount)) r];
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }
}
