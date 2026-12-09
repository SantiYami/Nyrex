// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Settings (`/settings`): Appearance, Security (auto-lock D-007, change
/// master password D-006), Sync (Account, D-002/D-041–D-046), Modules
/// (D-015), About (D-019).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/app/app_version_provider.dart';
import 'package:nyrex/core/constants/api_constants.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/core/security/biometric_unlock.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/core/sync/conflict_flow.dart';
import 'package:nyrex/core/sync/sync_api.dart';
import 'package:nyrex/core/sync/sync_controller.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';
import 'package:nyrex/design_system/theme/theme_provider.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/modules/settings/presentation/widgets/change_password_dialog.dart';
import 'package:nyrex/modules/settings/presentation/widgets/sync_account_dialog.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    return ListView(
      padding: const EdgeInsets.all(kSpace2xl),
      children: [
        const NxSectionHeader(breadcrumb: 'SETTINGS'),
        const SizedBox(height: kSpaceLg),
        Text('Settings', style: nxH1().copyWith(color: c.textHigh)),
        const SizedBox(height: kSpace2xl),
        Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _AppearanceSection(),
                SizedBox(height: kSpace2xl),
                _SecuritySection(),
                SizedBox(height: kSpace2xl),
                _SyncSection(),
                SizedBox(height: kSpace2xl),
                _ModulesSection(),
                SizedBox(height: kSpace2xl),
                _AboutSection(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Building blocks
// ---------------------------------------------------------------------------

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title.toUpperCase(),
          style: nxMonoCap().copyWith(color: c.textLow),
        ),
        const SizedBox(height: kSpaceSm),
        Container(
          decoration: BoxDecoration(
            color: c.bg1,
            borderRadius: kRadiusMd,
            border: Border.all(color: c.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) Divider(height: 1, color: c.divider),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    this.subtitle,
    this.icon,
    required this.trailing,
    this.wideTrailing = false,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget trailing;

  /// A wide control (segmented button) moves under the title on phones.
  final bool wideTrailing;

  static const double _stackBelow = 480;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    const padding = EdgeInsets.symmetric(
      horizontal: kSpaceLg,
      vertical: kSpaceMd,
    );
    if (wideTrailing && MediaQuery.sizeOf(context).width < _stackBelow) {
      return Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: nxBody().copyWith(color: c.textHigh)),
            const SizedBox(height: kSpaceSm),
            trailing,
          ],
        ),
      );
    }
    return Padding(
      padding: padding,
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: c.textMedium),
            const SizedBox(width: kSpaceMd),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: nxBody().copyWith(color: c.textHigh)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: nxSecondary().copyWith(color: c.textLow),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: kSpaceLg),
          trailing,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sections
// ---------------------------------------------------------------------------

class _AppearanceSection extends ConsumerWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final variant = ref.watch(themeProvider);
    return _Section(
      title: 'Appearance',
      children: [
        _Row(
          title: 'Theme',
          wideTrailing: true,
          trailing: SegmentedButton<NyrexThemeVariant>(
            showSelectedIcon: false,
            segments: [
              for (final v in NyrexThemeVariant.values)
                ButtonSegment(value: v, label: Text(v.label)),
            ],
            selected: {variant},
            onSelectionChanged: (s) =>
                ref.read(themeProvider.notifier).setVariant(s.first),
          ),
        ),
      ],
    );
  }
}

String _timeoutLabel(Duration? d) => d == null ? 'Never' : '${d.inMinutes} min';

class _SecuritySection extends ConsumerWidget {
  const _SecuritySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timeout = ref.watch(lockTimeoutSettingProvider);
    return _Section(
      title: 'Security',
      children: [
        _Row(
          title: 'Auto-lock',
          subtitle: 'Lock the Workspace after this much inactivity.',
          trailing: timeout.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const Text('—'),
            // Seconds, 0 = never: DropdownButton treats a null value as
            // "nothing selected".
            data: (value) => DropdownButton<int>(
              mouseCursor: kNxClickable,
              dropdownMenuItemMouseCursor: kNxClickable,
              value: value?.inSeconds ?? 0,
              underline: const SizedBox.shrink(),
              items: [
                for (final option in WorkspaceKeyRepository.lockTimeoutOptions)
                  DropdownMenuItem(
                    value: option?.inSeconds ?? 0,
                    child: Text(_timeoutLabel(option)),
                  ),
              ],
              onChanged: (seconds) => ref
                  .read(workspaceLockStateProvider.notifier)
                  .setLockTimeout(
                    seconds == null || seconds == 0
                        ? null
                        : Duration(seconds: seconds),
                  ),
            ),
          ),
        ),
        if (lockOnBackgroundSupported) const _BackgroundGraceRow(),
        const _BiometricRow(),
        _Row(
          title: 'Master password',
          subtitle:
              'Changing it re-wraps the Workspace Key; your data is not '
              're-encrypted.',
          trailing: NxButton(
            label: 'Change',
            variant: NxButtonVariant.secondary,
            onPressed: () => showChangePasswordDialog(context),
          ),
        ),
        _Row(
          title: 'Lock now',
          subtitle: 'Shortcut: Ctrl/⌘ + L',
          trailing: NxButton(
            label: 'Lock',
            variant: NxButtonVariant.ghost,
            onPressed: () =>
                ref.read(workspaceLockStateProvider.notifier).lock(),
          ),
        ),
      ],
    );
  }
}

String _graceLabel(Duration d) => d == Duration.zero
    ? 'Immediately'
    : d.inMinutes == 0
    ? '${d.inSeconds} s'
    : '${d.inMinutes} min';

/// D-048: only on Android/iOS with biometrics enrolled.
class _BiometricRow extends ConsumerWidget {
  const _BiometricRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(biometricUnlockProvider).value;
    if (status == null || !status.available) return const SizedBox.shrink();
    return _Row(
      title: 'Unlock with biometrics',
      subtitle: 'Your master password always works too.',
      trailing: NxToggle(
        value: status.enabled,
        onChanged: (on) async {
          final notifier = ref.read(biometricUnlockProvider.notifier);
          if (!on) return notifier.disable();
          if (!await notifier.enable() && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Biometric unlock was not turned on.'),
              ),
            );
          }
        },
      ),
    );
  }
}

/// Mobile only (D-026).
class _BackgroundGraceRow extends ConsumerWidget {
  const _BackgroundGraceRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grace = ref.watch(backgroundGraceSettingProvider);
    return _Row(
      title: 'Lock in background',
      subtitle: 'After Nyrex leaves the screen.',
      trailing: grace.when(
        loading: () => const SizedBox.shrink(),
        error: (_, _) => const Text('—'),
        data: (value) => DropdownButton<int>(
          mouseCursor: kNxClickable,
          dropdownMenuItemMouseCursor: kNxClickable,
          value: value.inSeconds,
          underline: const SizedBox.shrink(),
          items: [
            for (final option in WorkspaceKeyRepository.backgroundGraceOptions)
              DropdownMenuItem(
                value: option.inSeconds,
                child: Text(_graceLabel(option)),
              ),
          ],
          onChanged: (seconds) => ref
              .read(workspaceLockStateProvider.notifier)
              .setBackgroundGrace(Duration(seconds: seconds ?? 0)),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sync (D-041 – D-046, `architecture/auth_sso.md` §3)
// ---------------------------------------------------------------------------

class _SyncSection extends ConsumerStatefulWidget {
  const _SyncSection();

  @override
  ConsumerState<_SyncSection> createState() => _SyncSectionState();
}

class _SyncSectionState extends ConsumerState<_SyncSection> {
  late final _server = TextEditingController(text: ApiConstants.baseUrl);
  String? _serverError;
  bool _signingOut = false;

  @override
  void dispose() {
    _server.dispose();
    super.dispose();
  }

  Future<void> _link(SyncAccountMode mode) async {
    final error = serverUrlError(_server.text);
    setState(() => _serverError = error);
    if (error != null) return;
    await showSyncAccountDialog(
      context,
      mode: mode,
      serverUrl: normalizeServerUrl(_server.text),
    );
  }

  Future<void> _signOut() async {
    setState(() => _signingOut = true);
    try {
      await ref.read(syncControllerProvider.notifier).signOut();
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(syncControllerProvider);
    final account = sync.account;
    if (account == null) {
      return _Section(
        title: 'Sync',
        children: [
          Padding(
            padding: const EdgeInsets.all(kSpaceLg),
            child: NxInput(
              controller: _server,
              label: 'Server',
              leadingIcon: Icons.dns_outlined,
              keyboardType: TextInputType.url,
              helperText:
                  _serverError ??
                  'Optional. Sync your Workspace, encrypted, across devices.',
              inputState: _serverError == null
                  ? NxInputState.normal
                  : NxInputState.error,
            ),
          ),
          _Row(
            title: 'Create Account',
            subtitle: 'Upload this Workspace and sync it from other devices.',
            trailing: NxButton(
              label: 'Create',
              variant: NxButtonVariant.secondary,
              onPressed: () => _link(SyncAccountMode.create),
            ),
          ),
          _Row(
            title: 'Sign in',
            subtitle: 'Link this device to an existing Account.',
            trailing: NxButton(
              label: 'Sign in',
              variant: NxButtonVariant.ghost,
              onPressed: () => _link(SyncAccountMode.signIn),
            ),
          ),
        ],
      );
    }

    final ended = sync.phase == SyncPhase.sessionEnded || account.sessionEnded;
    final last = account.lastSyncAt;
    return _Section(
      title: 'Sync',
      children: [
        _Row(
          icon: Icons.account_circle_outlined,
          title: account.email,
          subtitle: '${_statusLabel(sync, ended)} · ${account.serverUrl}',
          trailing: NxButton(
            label: _signingOut ? 'Signing out…' : 'Sign out',
            variant: NxButtonVariant.ghost,
            onPressed: _signingOut ? null : _signOut,
          ),
        ),
        if (ended)
          _Row(
            icon: Icons.error_outline,
            title: 'Session ended. Sign in again.',
            trailing: NxButton(
              label: 'Sign in',
              variant: NxButtonVariant.secondary,
              onPressed: () => showSyncAccountDialog(
                context,
                mode: SyncAccountMode.signIn,
                serverUrl: account.serverUrl,
              ),
            ),
          )
        else
          _Row(
            title: 'Last sync',
            subtitle: last == null ? 'Never' : _ago(last),
            trailing: NxButton(
              label: 'Sync now',
              variant: NxButtonVariant.secondary,
              onPressed: sync.phase == SyncPhase.syncing
                  ? null
                  : () => ref.read(syncControllerProvider.notifier).syncNow(),
            ),
          ),
        if (sync.conflicts > 0)
          _Row(
            icon: Icons.sync_problem,
            title:
                'Resolve ${sync.conflicts} '
                '${sync.conflicts == 1 ? 'conflict' : 'conflicts'}',
            subtitle: 'Changes on this device and another one collided.',
            trailing: NxButton(
              label: 'Resolve',
              onPressed: () => resolveSyncConflicts(context, ref),
            ),
          ),
      ],
    );
  }

  static String _statusLabel(SyncSnapshot sync, bool ended) {
    if (ended) return 'Signed out of sync';
    if (sync.conflicts > 0) {
      return '${sync.conflicts} ${sync.conflicts == 1 ? 'conflict' : 'conflicts'}';
    }
    return switch (sync.phase) {
      SyncPhase.syncing => 'Syncing',
      SyncPhase.offline => 'Offline',
      SyncPhase.sessionEnded => 'Signed out of sync',
      SyncPhase.idle => 'Synced',
    };
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }
}

class _ModulesSection extends ConsumerWidget {
  const _ModulesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(enabledModulesProvider);
    return _Section(
      title: 'Modules',
      children: [
        for (final m in AppModule.values)
          _Row(
            icon: m.icon,
            title: m.label,
            trailing: NxToggle(
              value: enabled.contains(m),
              onChanged: (on) =>
                  ref.read(enabledModulesProvider.notifier).set(m, enabled: on),
            ),
          ),
      ],
    );
  }
}

class _AboutSection extends ConsumerWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final version = ref.watch(appVersionProvider).value ?? '';
    return _Section(
      title: 'About',
      children: [
        _Row(
          title: 'Version',
          trailing: Text(
            version,
            style: nxMono().copyWith(color: c.textMedium),
          ),
        ),
      ],
    );
  }
}
