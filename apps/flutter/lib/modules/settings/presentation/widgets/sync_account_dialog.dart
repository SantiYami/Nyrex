// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Settings → Sync → `Create Account` / `Sign in` (D-041, D-046,
/// `architecture/auth_sso.md` §3). Both ask for email + Master Password.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/database/app_database.dart';
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/core/sync/sync_api.dart';
import 'package:nyrex/core/sync/sync_controller.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

enum SyncAccountMode { create, signIn }

/// Returns `true` when the device is now linked to an Account.
Future<bool> showSyncAccountDialog(
  BuildContext context, {
  required SyncAccountMode mode,
  required String serverUrl,
}) async {
  final linked = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SyncAccountDialog(mode: mode, serverUrl: serverUrl),
  );
  if (linked == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          mode == SyncAccountMode.create
              ? 'Account created. Syncing…'
              : 'Signed in. Syncing…',
        ),
      ),
    );
  }
  return linked ?? false;
}

class _SyncAccountDialog extends ConsumerStatefulWidget {
  const _SyncAccountDialog({required this.mode, required this.serverUrl});

  final SyncAccountMode mode;
  final String serverUrl;

  @override
  ConsumerState<_SyncAccountDialog> createState() => _SyncAccountDialogState();
}

class _SyncAccountDialogState extends ConsumerState<_SyncAccountDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _emailError;
  String? _passwordError;
  String? _error;

  bool get _create => widget.mode == SyncAccountMode.create;

  @override
  void dispose() {
    // security.md §5: clear password controllers.
    _password.clear();
    _password.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _email.text.trim();
    setState(() {
      _emailError = email.contains('@') && email.length >= 3
          ? null
          : 'Enter a valid email.';
      _passwordError = _password.text.isEmpty
          ? 'Enter your master password.'
          : null;
      _error = null;
    });
    if (_emailError != null || _passwordError != null) return;

    setState(() => _busy = true);
    final controller = ref.read(syncControllerProvider.notifier);
    try {
      if (_create) {
        await controller.createAccount(
          serverUrl: widget.serverUrl,
          email: email,
          password: _password.text,
        );
      } else {
        await _signIn(controller, email);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on InvalidMasterKeyException {
      _fail(passwordError: 'Invalid master key.');
    } on InvalidCredentialsException catch (e) {
      _fail(error: e.toString());
    } on EmailTakenException catch (e) {
      _fail(emailError: e.toString());
    } on ServerUnreachableException catch (e) {
      _fail(error: e.toString());
    } on _Cancelled {
      _fail();
    } on Object {
      _fail(error: 'Something went wrong. Try again.');
    }
  }

  Future<void> _signIn(SyncController controller, String email) async {
    try {
      await controller.signIn(
        serverUrl: widget.serverUrl,
        email: email,
        password: _password.text,
      );
    } on ReplaceRequiredException catch (e) {
      if (!mounted || !await _confirmReplace(e.counts)) {
        throw const _Cancelled();
      }
      await controller.signIn(
        serverUrl: widget.serverUrl,
        email: email,
        password: _password.text,
        replace: true,
      );
    }
  }

  void _fail({String? error, String? emailError, String? passwordError}) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
      _emailError = emailError;
      _passwordError = passwordError;
    });
  }

  /// D-041: the Account holds another Workspace.
  Future<bool> _confirmReplace(LocalDataCounts counts) async {
    final c = NxColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Replace this device's data?"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'This Account holds another Workspace. Signing in deletes the '
              "data on this device and downloads the Account's data. This "
              'cannot be undone.',
              style: nxBody().copyWith(color: c.textMedium),
            ),
            const SizedBox(height: kSpaceLg),
            Text(
              'YOU WILL LOSE\n'
              '· ${counts.notes} notes\n'
              '· ${counts.vaultEntries} vault entries\n'
              '· ${counts.tasks} tasks\n'
              '· ${counts.transactions} transactions',
              style: nxMonoSm().copyWith(color: kColorError, height: 1.6),
            ),
          ],
        ),
        actions: [
          NxButton(
            label: 'Cancel',
            variant: NxButtonVariant.ghost,
            onPressed: () => Navigator.pop(dialogContext, false),
          ),
          NxButton(
            label: 'Replace',
            variant: NxButtonVariant.danger,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(kSpaceXl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _create ? 'Create Account' : 'Sign in',
                style: nxH2().copyWith(color: c.textHigh),
              ),
              const SizedBox(height: kSpaceSm),
              Text(
                _create
                    ? 'Your Workspace is uploaded encrypted. The server never '
                          'sees your master password or your data.'
                    : 'Use the email and master password of your Account.',
                style: nxSecondary().copyWith(color: c.textMedium),
              ),
              const SizedBox(height: kSpaceSm),
              Text(
                widget.serverUrl,
                style: nxMonoSm().copyWith(color: c.textLow),
              ),
              const SizedBox(height: kSpaceXl),
              NxInput(
                controller: _email,
                label: 'Email',
                leadingIcon: Icons.alternate_email,
                keyboardType: TextInputType.emailAddress,
                helperText: _emailError,
                inputState: _emailError == null
                    ? NxInputState.normal
                    : NxInputState.error,
              ),
              const SizedBox(height: kSpaceLg),
              NxInput(
                controller: _password,
                label: 'Master password',
                obscureText: true,
                leadingIcon: Icons.lock_outline,
                helperText: _passwordError,
                inputState: _passwordError == null
                    ? NxInputState.normal
                    : NxInputState.error,
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: kSpaceMd),
                Text(_error!, style: nxCaption().copyWith(color: kColorError)),
              ],
              const SizedBox(height: kSpaceXl),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  NxButton(
                    label: 'Cancel',
                    variant: NxButtonVariant.ghost,
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: kSpaceMd),
                  NxButton(
                    label: _busy
                        ? 'Working…'
                        : _create
                        ? 'Create Account'
                        : 'Sign in',
                    onPressed: _busy ? null : _submit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Cancelled implements Exception {
  const _Cancelled();
}
