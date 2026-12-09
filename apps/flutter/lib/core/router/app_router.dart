// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami
///
/// Declarative routing configuration using GoRouter.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/core/router/app_shell_wrapper.dart';
import 'package:nyrex/core/security/presentation/pages/unlock_page.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/modules/finance/presentation/pages/finance_page.dart';
import 'package:nyrex/modules/home/presentation/pages/home_dashboard_page.dart';
import 'package:nyrex/modules/home/presentation/pages/restore_account_page.dart';
import 'package:nyrex/modules/home/presentation/pages/empty_onboarding_page.dart';
import 'package:nyrex/modules/home/presentation/pages/setup_wizard_page.dart';
import 'package:nyrex/modules/home/presentation/providers/setup_progress_provider.dart';
import 'package:nyrex/modules/notes/presentation/pages/notes_page.dart';
import 'package:nyrex/modules/settings/presentation/pages/settings_page.dart';
import 'package:nyrex/modules/tasks/presentation/pages/tasks_page.dart';
import 'package:nyrex/modules/vault/presentation/pages/vault_page.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_router.g.dart';

class RouterListenable extends ChangeNotifier {
  void update() => notifyListeners();
}

const _splashPath = '/splash';
const _unlockPath = '/unlock';
const _firstRunPaths = {'/onboarding', '/wizard', '/restore'};

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  final routerListenable = RouterListenable();
  ref.onDispose(routerListenable.dispose);

  ref.listen(
    workspaceLockStateProvider,
    (prev, next) => routerListenable.update(),
  );
  ref.listen(
    isWorkspaceInitializedProvider,
    (prev, next) => routerListenable.update(),
  );
  ref.listen(enabledModulesProvider, (prev, next) => routerListenable.update());
  ref.listen(
    setupInProgressProvider,
    (prev, next) => routerListenable.update(),
  );

  return GoRouter(
    initialLocation: '/home',
    refreshListenable: routerListenable,
    redirect: (context, state) {
      final path = state.uri.path;
      final initialized = ref.read(isWorkspaceInitializedProvider);

      // Until we know whether a Workspace exists, show the splash and keep
      // the requested location so we can resume it.
      if (initialized.isLoading && !initialized.hasValue) {
        if (path == _splashPath) return null;
        return Uri(
          path: _splashPath,
          queryParameters: {'from': state.uri.toString()},
        ).toString();
      }
      final pending = path == _splashPath
          ? state.uri.queryParameters['from'] ?? '/home'
          : state.uri.toString();
      final pendingPath = Uri.parse(pending).path;

      // A database error is not "no workspace": never offer first-run setup
      // over existing key material. Show the gateway, which surfaces errors.
      final isInitialized =
          initialized.hasError || (initialized.value ?? false);
      if (!isInitialized) {
        return _firstRunPaths.contains(path) ? null : '/onboarding';
      }

      final isUnlocked = ref.read(workspaceLockStateProvider) != null;
      if (!isUnlocked) {
        if (path == _unlockPath) return null;
        final from =
            _firstRunPaths.contains(pendingPath) || pendingPath == _unlockPath
            ? '/home'
            : pending;
        return Uri(
          path: _unlockPath,
          queryParameters: {'from': from},
        ).toString();
      }

      // Unlocked: the gateway navigates itself after its success animation.
      if (path == _unlockPath) return null;
      if (path == _splashPath) return pending;
      if (_firstRunPaths.contains(path)) {
        // The wizard keeps running after it creates the Workspace.
        final inSetup = ref.read(setupInProgressProvider);
        return inSetup && path == '/wizard' ? null : '/home';
      }
      // D-015: disabled modules are unreachable.
      final module = AppModule.forLocation(path);
      if (module != null &&
          !ref.read(enabledModulesProvider).contains(module)) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: _splashPath,
        pageBuilder: (context, state) => _instant(state, const _SplashPage()),
      ),
      GoRoute(
        path: _unlockPath,
        pageBuilder: (context, state) => _instant(
          state,
          UnlockPage(from: state.uri.queryParameters['from']),
        ),
      ),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) =>
            _instant(state, const EmptyOnboardingPage()),
      ),
      GoRoute(
        path: '/restore',
        pageBuilder: (context, state) =>
            _instant(state, const RestoreAccountPage()),
      ),
      GoRoute(
        path: '/wizard',
        pageBuilder: (context, state) => _instant(
          state,
          SetupWizardPage(blank: state.uri.queryParameters['mode'] == 'blank'),
        ),
      ),
      // Shell — wraps all module content
      ShellRoute(
        builder: (context, state, child) =>
            AppShellWrapper(state: state, child: child),
        routes: [
          GoRoute(
            path: '/home',
            pageBuilder: (context, state) =>
                _instant(state, const HomeDashboardPage()),
          ),
          GoRoute(
            path: '/notes',
            pageBuilder: (context, state) => _instant(state, const NotesPage()),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) =>
                _instant(state, const SettingsPage()),
          ),
          GoRoute(
            path: '/vault',
            pageBuilder: (context, state) => _instant(state, const VaultPage()),
          ),
          GoRoute(
            path: '/tasks',
            pageBuilder: (context, state) => _instant(state, const TasksPage()),
          ),
          GoRoute(
            path: '/finance',
            pageBuilder: (context, state) =>
                _instant(state, const FinancePage()),
          ),
        ],
      ),
    ],
  );
}

/// Route pages switch instantly: the default Material transition (zoom +
/// fade, ~300 ms on desktop) briefly shows the old and new screens at once.
/// See D-053.
Page<void> _instant(GoRouterState state, Widget child) =>
    NoTransitionPage<void>(key: state.pageKey, child: child);

/// Shown for the few milliseconds it takes to open the local database.
class _SplashPage extends StatelessWidget {
  const _SplashPage();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
