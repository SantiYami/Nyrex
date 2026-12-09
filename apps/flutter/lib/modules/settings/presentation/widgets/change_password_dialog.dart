// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Settings → Security → Change master password (D-006, `security.md` §4).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/core/security/presentation/widgets/password_strength_meter.dart';
import 'package:nyrex/core/sync/sync_api.dart';
import 'package:nyrex/core/sync/sync_controller.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

/// Returns `true` when the password was changed.
Future<bool> showChangePasswordDialog(BuildContext context) async {
  final changed = await showDialog<bool>(
    context: context,
    builder: (_) => const _ChangePasswordDialog(),
  );
  if (changed == true && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Master password changed.')));
  }
  return changed ?? false;
}

class _ChangePasswordDialog extends ConsumerStatefulWidget {
  const _ChangePasswordDialog();

  @override
  ConsumerState<_ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<_ChangePasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _currentError;
  String? _nextError;

  @override
  void initState() {
    super.initState();
    // The Workspace locking mid-dialog drops the WK: close without changes.
    ref.listenManual(workspaceLockStateProvider, (_, key) {
      if (key == null && mounted) Navigator.of(context).pop(false);
    });
  }

  @override
  void dispose() {
    // security.md §5: clear password controllers.
    for (final c in [_current, _next, _confirm]) {
      c.clear();
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final next = _next.text;
    String? nextError;
    if (next.length < WorkspaceKeyRepository.minPasswordLength) {
      nextError =
          'Use at least ${WorkspaceKeyRepository.minPasswordLength} characters.';
    } else if (next != _confirm.text) {
      nextError = 'Passwords do not match.';
    } else if (next == _current.text) {
      nextError = 'The new password must be different.';
    }
    setState(() {
      _currentError = _current.text.isEmpty
          ? 'Enter your current password.'
          : null;
      _nextError = nextError;
    });
    if (_currentError != null || _nextError != null) return;

    setState(() => _saving = true);
    try {
      // With an Account the server is updated first (D-046).
      await ref
          .read(syncControllerProvider.notifier)
          .changeMasterPassword(_current.text, next);
      if (mounted) Navigator.of(context).pop(true);
    } on AccountOfflineException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _nextError = e.message;
        });
      }
    } on SessionEndedException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _nextError = e.toString();
        });
      }
    } on InvalidMasterKeyException {
      if (mounted) {
        setState(() {
          _saving = false;
          _currentError = 'Invalid master key.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _nextError = 'Could not change the password. Try again.';
        });
      }
    }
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
                'Change master password',
                style: nxH2().copyWith(color: c.textHigh),
              ),
              const SizedBox(height: kSpaceSm),
              Text(
                'Your data is not re-encrypted; only the Workspace Key is '
                'wrapped again.',
                style: nxSecondary().copyWith(color: c.textMedium),
              ),
              const SizedBox(height: kSpaceXl),
              NxInput(
                controller: _current,
                label: 'Current password',
                obscureText: true,
                leadingIcon: Icons.lock_outline,
                helperText: _currentError,
                inputState: _currentError == null
                    ? NxInputState.normal
                    : NxInputState.error,
              ),
              const SizedBox(height: kSpaceLg),
              NxInput(
                controller: _next,
                label: 'New password',
                hint:
                    'At least ${WorkspaceKeyRepository.minPasswordLength} characters',
                obscureText: true,
                leadingIcon: Icons.lock_reset,
              ),
              const SizedBox(height: kSpaceSm),
              PasswordStrengthMeter(controller: _next),
              const SizedBox(height: kSpaceLg),
              NxInput(
                controller: _confirm,
                label: 'Confirm new password',
                obscureText: true,
                leadingIcon: Icons.lock_reset,
                helperText: _nextError,
                inputState: _nextError == null
                    ? NxInputState.normal
                    : NxInputState.error,
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: kSpaceMd),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 14,
                    color: kColorWarning,
                  ),
                  const SizedBox(width: kSpaceXs),
                  Expanded(
                    child: Text(
                      'If you forget it, your data cannot be recovered.',
                      style: nxCaption().copyWith(color: kColorWarning),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: kSpaceXl),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  NxButton(
                    label: 'Cancel',
                    variant: NxButtonVariant.ghost,
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: kSpaceMd),
                  NxButton(
                    label: _saving ? 'Changing...' : 'Change password',
                    onPressed: _saving ? null : _submit,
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
