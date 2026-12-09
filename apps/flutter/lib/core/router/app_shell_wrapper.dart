// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/core/app/app_version_provider.dart';
import 'package:nyrex/core/command_palette/app_command_palette.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/core/providers/focus_mode_provider.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/core/sync/conflict_flow.dart';
import 'package:nyrex/core/sync/sync_controller.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/organisms/organisms.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_actions.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_sidebar.dart';
import 'package:nyrex/modules/home/presentation/widgets/home_sidebar.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_actions.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_sidebar.dart';
import 'package:nyrex/modules/vault/presentation/widgets/vault_sidebar.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/tasks_actions.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/tasks_sidebar.dart';
import 'package:nyrex/modules/vault/presentation/pages/vault_page.dart';

class AppShellWrapper extends ConsumerWidget {
  const AppShellWrapper({super.key, required this.child, required this.state});

  final Widget child;
  final GoRouterState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = state.uri.path;

    bool isActive(String path) => location.startsWith(path);

    void navigate(String path) => context.go(path);

    void showCommandPalette() =>
        showAppCommandPalette(context, location: location);

    final isFocusMode = ref.watch(focusModeProvider);

    // D-015: only enabled modules appear in the rail, in rail order.
    final enabled = ref.watch(enabledModulesProvider);
    final modules = [
      for (final m in AppModule.values)
        if (enabled.contains(m)) m,
    ];
    // Digits 1–n follow the visible rail: Home, then enabled modules.
    final railRoutes = ['/home', for (final m in modules) m.route];

    // security.md §4: nothing decrypted stays on screen after a lock — toasts
    // (e.g. "<title> deleted · Undo") live above the routes, so clear them.
    ref.listen(workspaceLockStateProvider, (_, key) {
      if (key == null) ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    });

    // D-042: a sync that found new conflicts opens NxConflictModal.
    ref.listen(syncControllerProvider.select((s) => s.conflictPrompt), (
      previous,
      next,
    ) {
      if (previous != null && next > previous) {
        resolveSyncConflicts(context, ref);
      }
    });

    // D-033: in-app reminder toast while unlocked, on every platform.
    if (enabled.contains(AppModule.tasks)) {
      ref.listen(taskRemindersProvider, (_, fired) {
        if (fired == null) return;
        ref.read(taskRemindersProvider.notifier).dismiss();
        final messenger = ScaffoldMessenger.maybeOf(context);
        if (messenger == null) return;
        showTasksMessage(
          messenger,
          'Due in ${fired.minutesLeft} min · ${fired.title}',
          duration: const Duration(seconds: 10),
          actions: [('Open', () => openTask(context, ref, fired.taskId))],
        );
      });
    }

    // Build module-specific sidebar content
    Widget? sidebarContent;
    if (isActive('/home')) {
      sidebarContent = HomeSidebar(
        onSearchTap: showCommandPalette,
        onQuickCaptureTap: () => createNote(context, ref),
        onNavigate: navigate,
      );
    } else if (isActive('/notes')) {
      sidebarContent = NotesSidebar(
        onSearchTap: showCommandPalette,
        onNewNoteTap: () => createNote(context, ref),
      );
    } else if (isActive('/vault')) {
      sidebarContent = VaultSidebar(
        onNewEntryTap: () => createVaultEntry(context, ref),
      );
    } else if (isActive('/tasks')) {
      sidebarContent = TasksSidebar(
        onSearchTap: showCommandPalette,
        onNewTaskTap: () => newTask(context, ref),
      );
    } else if (isActive('/finance')) {
      sidebarContent = const FinanceSidebar();
    }

    final isMac = defaultTargetPlatform == TargetPlatform.macOS;
    final modKey = isMac ? LogicalKeyboardKey.meta : LogicalKeyboardKey.control;

    return Shortcuts(
      shortcuts: {
        LogicalKeySet(modKey, LogicalKeyboardKey.keyK):
            const CommandPaletteIntent(),
        LogicalKeySet(
          modKey,
          LogicalKeyboardKey.shift,
          LogicalKeyboardKey.keyF,
        ): const FocusModeIntent(),
        LogicalKeySet(modKey, LogicalKeyboardKey.keyN): const NewNoteIntent(),
        LogicalKeySet(modKey, LogicalKeyboardKey.keyE):
            const LogExpenseIntent(),
        LogicalKeySet(modKey, LogicalKeyboardKey.keyL):
            const LockWorkspaceIntent(),
      },
      child: Actions(
        actions: {
          CommandPaletteIntent: CallbackAction<CommandPaletteIntent>(
            onInvoke: (_) => showCommandPalette(),
          ),
          FocusModeIntent: CallbackAction<FocusModeIntent>(
            onInvoke: (_) => ref.read(focusModeProvider.notifier).toggle(),
          ),
          // D-016: ⌘N is contextual — a Vault entry in the Vault, a task in
          // Tasks, a transaction in Finance, else a note.
          NewNoteIntent: CallbackAction<NewNoteIntent>(
            onInvoke: (_) {
              if (isActive('/vault')) return createVaultEntry(context, ref);
              if (isActive('/tasks')) return newTask(context, ref);
              if (isActive('/finance')) return logExpense(context, ref);
              if (enabled.contains(AppModule.notes)) createNote(context, ref);
              return null;
            },
          ),
          // D-017: ⌘E logs an expense from anywhere (free quick entry).
          LogExpenseIntent: CallbackAction<LogExpenseIntent>(
            onInvoke: (_) {
              if (enabled.contains(AppModule.finance)) {
                return logExpense(context, ref);
              }
              return null;
            },
          ),
          LockWorkspaceIntent: CallbackAction<LockWorkspaceIntent>(
            onInvoke: (_) =>
                ref.read(workspaceLockStateProvider.notifier).lock(),
          ),
        },
        child: Focus(
          autofocus: true,
          onKeyEvent: (node, event) {
            // Focus mode exits with Esc (design/navigation.md). Overlays
            // (palette, dialogs) are separate routes and consume their own Esc.
            if (event is KeyDownEvent &&
                event.logicalKey == LogicalKeyboardKey.escape &&
                ref.read(focusModeProvider)) {
              ref.read(focusModeProvider.notifier).disable();
              return KeyEventResult.handled;
            }
            // Numeric shortcuts 1-5 for module switching
            if (event is KeyDownEvent &&
                !HardwareKeyboard.instance.isControlPressed &&
                !HardwareKeyboard.instance.isMetaPressed) {
              final primaryFocus = FocusManager.instance.primaryFocus;
              final isInputFocused =
                  primaryFocus != null &&
                  (primaryFocus.context?.widget is EditableText ||
                      primaryFocus.context
                              ?.findAncestorWidgetOfExactType<EditableText>() !=
                          null);
              if (isInputFocused) {
                return KeyEventResult.ignored;
              }

              final digits = [
                LogicalKeyboardKey.digit1,
                LogicalKeyboardKey.digit2,
                LogicalKeyboardKey.digit3,
                LogicalKeyboardKey.digit4,
                LogicalKeyboardKey.digit5,
              ];
              final slot = digits.indexOf(event.logicalKey);
              if (slot >= 0 && slot < railRoutes.length) {
                navigate(railRoutes[slot]);
                return KeyEventResult.handled;
              }
            }
            return KeyEventResult.ignored;
          },
          child: NxAppShell(
            isFocusMode: isFocusMode,
            onExitFocusMode: () =>
                ref.read(focusModeProvider.notifier).disable(),
            versionLabel: ref.watch(appVersionProvider).value ?? '',
            onCommandPaletteRequested: showCommandPalette,
            railItems: [
              NxRailItem(
                icon: Icons.home_outlined,
                label: 'Home',
                onTap: () => navigate('/home'),
                isActive: isActive('/home'),
              ),
              for (final m in modules)
                NxRailItem(
                  icon: m.icon,
                  label: m.label,
                  onTap: () => navigate(m.route),
                  isActive: isActive(m.route),
                ),
            ],
            bottomRailItem: NxRailItem(
              icon: Icons.settings_outlined,
              label: 'Settings',
              onTap: () => navigate('/settings'),
              isActive: isActive('/settings'),
            ),
            sidebarContent: sidebarContent == null
                ? null
                : NxSampleData(
                    enabled: _hasSampleSidebar(location),
                    child: sidebarContent,
                  ),
            child: child,
          ),
        ),
      ),
    );
  }
}

// Sidebars that still render hardcoded data (debug-only `SAMPLE DATA` tag).
// Every page reads real data since Phase G; the Home sidebar does not yet.

bool _hasSampleSidebar(String location) => location.startsWith('/home');

class CommandPaletteIntent extends Intent {
  const CommandPaletteIntent();
}

class FocusModeIntent extends Intent {
  const FocusModeIntent();
}

class NewNoteIntent extends Intent {
  const NewNoteIntent();
}

class LogExpenseIntent extends Intent {
  const LogExpenseIntent();
}

/// `⌘L` / `Ctrl+L` — Lock Workspace (D-017).
class LockWorkspaceIntent extends Intent {
  const LockWorkspaceIntent();
}
