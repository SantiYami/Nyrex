// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// UnlockPage — the Auth Gateway (`docs/screens/auth_gateway.md`).
///
/// Unlocks the Workspace Lock with the Master Password. Wrong password →
/// `Invalid master key.` (D-005). Also hosts the destructive Reset Workspace
/// flow.
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/core/app/app_version_provider.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/core/notifications/reminder_notifications.dart';
import 'package:nyrex/core/security/biometric_unlock.dart';
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/core/security/secure_storage.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';

/// A custom high-performance horizontal shaking widget for error states.
class ShakeWidget extends StatefulWidget {
  const ShakeWidget({
    super.key,
    required this.child,
    this.shakeOffset = 16.0,
    this.duration = const Duration(milliseconds: 420),
  });

  final Widget child;
  final double shakeOffset;
  final Duration duration;

  @override
  State<ShakeWidget> createState() => ShakeWidgetState();
}

class ShakeWidgetState extends State<ShakeWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void shake() {
    // Respect the OS "reduce motion" setting.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    _controller.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final double t = _controller.value;
        if (t == 0.0 || t == 1.0) return widget.child;

        // Decaying high-fidelity horizontal physical shake
        final double dx =
            widget.shakeOffset * math.sin(t * math.pi * 6) * (1 - t);
        return Transform.translate(
          offset: Offset(dx, 0.0),
          child: widget.child,
        );
      },
      child: widget.child,
    );
  }
}

class UnlockPage extends ConsumerStatefulWidget {
  const UnlockPage({super.key, this.from});

  /// Route to return to after unlocking (set by the router redirect).
  final String? from;

  @override
  ConsumerState<UnlockPage> createState() => _UnlockPageState();
}

class _UnlockPageState extends ConsumerState<UnlockPage>
    with SingleTickerProviderStateMixin {
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();
  final _shakeKey = GlobalKey<ShakeWidgetState>();

  bool _isPasswordVisible = false;
  bool _isLoading = false;
  bool _isSuccess = false;
  String? _errorText;
  int _failedAttempts = 0;

  late final AnimationController _orbitController;

  @override
  void initState() {
    super.initState();
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    // Keep updating button state as typing happens
    _passwordController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _passwordController.clear();
    _passwordController.dispose();
    _passwordFocus.dispose();
    _orbitController.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_isLoading ||
        _passwordController.text.length <
            WorkspaceKeyRepository.minPasswordLength) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorText = null;
    });
    _orbitController.repeat();

    try {
      await ref
          .read(workspaceLockStateProvider.notifier)
          .unlock(_passwordController.text);
      _passwordController.clear();
      await _onUnlocked();
    } on InvalidMasterKeyException {
      _onFailure('Invalid master key.', countsAsAttempt: true);
    } catch (_) {
      _onFailure('Could not unlock. Try again.', countsAsAttempt: false);
    }
  }

  Future<void> _onUnlocked() async {
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _isSuccess = true;
    });
    _orbitController.stop();

    // Let the success state cross-fade before leaving.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (mounted) context.go(_safeReturnRoute(widget.from));
  }

  /// `Use biometric` (D-048). A dismissed prompt changes nothing.
  Future<void> _unlockWithBiometrics() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _errorText = null;
    });
    _orbitController.repeat();
    try {
      await ref.read(biometricUnlockProvider.notifier).unlock();
      await _onUnlocked();
    } on BiometricCancelledException {
      if (mounted) setState(() => _isLoading = false);
      _orbitController.stop();
    } on BiometricInvalidatedException catch (e) {
      _onFailure(e.toString(), countsAsAttempt: false);
    } catch (_) {
      _onFailure('Could not unlock. Try again.', countsAsAttempt: false);
    }
  }

  void _onFailure(String message, {required bool countsAsAttempt}) {
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _errorText = message;
      if (countsAsAttempt) _failedAttempts++;
    });
    _orbitController.stop();
    _shakeKey.currentState?.shake();
    // Select the field so the user can retype.
    _passwordFocus.requestFocus();
    _passwordController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _passwordController.text.length,
    );
  }

  /// Only in-app routes; never back to the gateway itself.
  static String _safeReturnRoute(String? from) {
    if (from == null || !from.startsWith('/') || from.startsWith('//')) {
      return '/home';
    }
    if (from.startsWith('/unlock')) return '/home';
    return from;
  }

  Future<void> _showResetDialog() async {
    final db = ref.read(appDatabaseProvider);
    final counts = await db.countLocalData();
    if (!mounted) return;
    final c = NxColors.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 420),
            decoration: BoxDecoration(
              color: c.bg1,
              borderRadius: kRadiusLg,
              border: Border.all(color: kColorError, width: 1.5),
            ),
            padding: const EdgeInsets.all(kSpace2xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.cancel_outlined,
                      color: kColorError,
                      size: 24,
                    ),
                    const SizedBox(width: kSpaceMd),
                    Text(
                      'Reset Workspace?',
                      style: nxH2().copyWith(color: c.textHigh),
                    ),
                  ],
                ),
                const SizedBox(height: kSpaceLg),
                Text(
                  'Resetting deletes all local data in every module. It is encrypted with your master password — without it nothing can be recovered. This cannot be undone.',
                  style: nxBody().copyWith(color: c.textMedium),
                ),
                const SizedBox(height: kSpaceLg),
                Container(
                  padding: const EdgeInsets.all(kSpaceMd),
                  decoration: BoxDecoration(
                    color: c.bg2,
                    borderRadius: kRadiusDefault,
                    border: Border.all(color: c.divider),
                  ),
                  child: Text(
                    'YOU WILL LOSE\n'
                    '· ${counts.notes} notes\n'
                    '· ${counts.vaultEntries} vault entries\n'
                    '· ${counts.tasks} tasks\n'
                    '· ${counts.transactions} transactions',
                    style: nxMonoSm().copyWith(color: kColorError, height: 1.6),
                  ),
                ),
                const SizedBox(height: kSpace2xl),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    NxButton(
                      label: 'Cancel',
                      onPressed: () => Navigator.pop(dialogContext),
                      variant: NxButtonVariant.ghost,
                    ),
                    const SizedBox(width: kSpaceMd),
                    NxButton(
                      label: 'Yes, reset workspace',
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        await _resetWorkspace();
                      },
                      variant: NxButtonVariant.danger,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _resetWorkspace() async {
    ref.read(workspaceLockStateProvider.notifier).lock();
    // D-048: the biometric copy of the WK goes first (own storage area).
    await ref.read(biometricUnlockProvider.notifier).disable();
    await ref.read(appDatabaseProvider).clearAllData();
    // security.md §4: secure-storage entries (Account session) go too.
    await ref.read(secureStorageProvider).deleteAll();
    await ref.read(enabledModulesProvider.notifier).reset();
    await ref.read(reminderNotificationsProvider.notifier).clear();
    ref.invalidate(isWorkspaceInitializedProvider);
    if (mounted) context.go('/onboarding');
  }

  InputDecoration _getInputDecoration({
    required String hint,
    required IconData leadingIcon,
    Widget? suffixIcon,
    required NxColors c,
    bool hasError = false,
  }) {
    final borderColor = hasError ? kColorError : c.border;
    return InputDecoration(
      hintText: hint,
      hintStyle: nxBody().copyWith(color: c.textLow),
      filled: true,
      fillColor: c.bg0,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: kSpaceMd,
        vertical: kSpaceMd,
      ),
      prefixIcon: Icon(leadingIcon, size: 18, color: c.textMedium),
      prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      suffixIcon: suffixIcon,
      suffixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      border: OutlineInputBorder(
        borderRadius: kRadiusDefault,
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: kRadiusDefault,
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: kRadiusDefault,
        borderSide: BorderSide(
          color: hasError ? kColorError : kColorPrimary,
          width: 1.2,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final l10n = AppLocalizations.of(context);

    // Disable interactions during background computation
    final bool inputsDisabled = _isLoading || _isSuccess;
    final biometricEnabled =
        ref.watch(biometricUnlockProvider).value?.enabled ?? false;
    final bool isUnlockEnabled =
        _passwordController.text.length >= 8 && !inputsDisabled;

    return Scaffold(
      backgroundColor: c.bg0,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(kSpace2xl),
          child: ShakeWidget(
            key: _shakeKey,
            child: Container(
              width: 400,
              decoration: BoxDecoration(
                color: c.bg1,
                borderRadius: kRadiusLg,
                border: Border.all(color: c.divider),
              ),
              padding: const EdgeInsets.all(kSpace3xl),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 150),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: _isSuccess
                    ? Column(
                        key: const ValueKey('success_state'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: kSpaceLg),
                          const Icon(
                            Icons.verified_user_outlined,
                            size: 52,
                            color: kColorSuccess,
                          ),
                          const SizedBox(height: kSpaceLg),
                          Text(
                            'WORKSPACE UNLOCKED · LOADING DASHBOARD…',
                            style: nxMonoSm().copyWith(color: kColorSuccess),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: kSpaceLg),
                        ],
                      )
                    : IgnorePointer(
                        ignoring: inputsDisabled,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 150),
                          opacity: inputsDisabled ? 0.6 : 1.0,
                          child: Column(
                            key: const ValueKey('default_state'),
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Orbit Shield Logo Stack
                              Center(
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (_isLoading)
                                      RotationTransition(
                                        turns: _orbitController,
                                        child: const SizedBox(
                                          width: 60,
                                          height: 60,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.5,
                                            valueColor: AlwaysStoppedAnimation(
                                              Color(0xFF8B5CF6),
                                            ),
                                          ),
                                        ),
                                      ),
                                    const Icon(
                                      Icons.shield,
                                      size: 40,
                                      color: Color(0xFF8B5CF6),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: kSpaceXl),
                              Text(
                                l10n.appName.toUpperCase(),
                                style: nxDisplay().copyWith(
                                  color: c.textHigh,
                                  letterSpacing: 4,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: kSpaceSm),
                              Text(
                                'LOCAL WORKSPACE · END-TO-END ENCRYPTED',
                                style: nxMonoSm().copyWith(color: c.textMedium),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: kSpace2xl),

                              // Password (Master Key input)
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    l10n.labelMasterPassword.toUpperCase(),
                                    style: nxH3().copyWith(color: c.textHigh),
                                  ),
                                  if (_errorText != null)
                                    Text(
                                      _errorText!,
                                      style: nxMonoSm().copyWith(
                                        color: kColorError,
                                        fontWeight: kWeightBold,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: kSpaceXs),
                              SizedBox(
                                height: 36,
                                child: TextField(
                                  controller: _passwordController,
                                  focusNode: _passwordFocus,
                                  autofocus: true,
                                  obscureText: !_isPasswordVisible,
                                  onSubmitted: (_) => _unlock(),
                                  style: nxBody().copyWith(color: c.textHigh),
                                  decoration: _getInputDecoration(
                                    hint: l10n.hintPassword,
                                    leadingIcon: Icons.lock_outline,
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _isPasswordVisible
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                        size: 16,
                                        color: c.textMedium,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _isPasswordVisible =
                                              !_isPasswordVisible;
                                        });
                                      },
                                    ),
                                    c: c,
                                    hasError: _errorText != null,
                                  ),
                                ),
                              ),
                              const SizedBox(height: kSpace2xl),

                              // Biometric (mobile only, D-007/D-048).
                              if (biometricEnabled) ...[
                                NxButton(
                                  label: 'Use biometric',
                                  icon: Icons.fingerprint,
                                  variant: NxButtonVariant.secondary,
                                  onPressed: inputsDisabled
                                      ? null
                                      : _unlockWithBiometrics,
                                ),
                                const SizedBox(height: kSpaceMd),
                              ],

                              // Actions
                              NxButton(
                                label: _isLoading
                                    ? 'Unlocking...'
                                    : l10n.actionUnlock,
                                onPressed: isUnlockEnabled ? _unlock : null,
                              ),
                              if (_failedAttempts >= 3) ...[
                                const SizedBox(height: kSpaceMd),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Failed attempts: $_failedAttempts',
                                      style: nxMonoSm().copyWith(
                                        color: c.textMedium,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _showResetDialog,
                                      child: Text(
                                        'Forgot master password?',
                                        style: nxMonoSm().copyWith(
                                          color: kColorError,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: kSpace3xl),

                              // Isolated card footer
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  // Wraps instead of overflowing: the build
                                  // version has no fixed length.
                                  Expanded(
                                    child: Text(
                                      // D-019: version from the build.
                                      '${ref.watch(appVersionProvider).value ?? ''}'
                                      ' · OFFLINE READY · ZERO TELEMETRY',
                                      style: nxMonoSm().copyWith(
                                        color: c.textLow,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: kSpaceMd),
                                  MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: GestureDetector(
                                      onTap: inputsDisabled
                                          ? null
                                          : _showResetDialog,
                                      child: Text(
                                        'Reset local data',
                                        style: nxMonoSm().copyWith(
                                          color: kColorError,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
