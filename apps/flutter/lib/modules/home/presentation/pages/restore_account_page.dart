// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// `/restore` — Onboarding → Restore from Account (D-041,
/// `screens/empty_onboarding.md`). On success the Workspace unlocks and the
/// router moves to Home; the first sync pulls everything.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/core/constants/api_constants.dart';
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/core/sync/sync_api.dart';
import 'package:nyrex/core/sync/sync_controller.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/layouts/scaffolds/nx_auth_layout.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

class RestoreAccountPage extends ConsumerStatefulWidget {
  const RestoreAccountPage({super.key});

  @override
  ConsumerState<RestoreAccountPage> createState() => _RestoreAccountPageState();
}

class _RestoreAccountPageState extends ConsumerState<RestoreAccountPage> {
  final _server = TextEditingController(text: ApiConstants.baseUrl);
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _serverError;
  String? _error;

  @override
  void dispose() {
    // security.md §5: clear password controllers.
    _password.clear();
    _password.dispose();
    _email.dispose();
    _server.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    if (_busy) return;
    final email = _email.text.trim();
    setState(() {
      _serverError = serverUrlError(_server.text);
      _error = !email.contains('@') || _password.text.isEmpty
          ? 'Enter your email and master password.'
          : null;
    });
    if (_serverError != null || _error != null) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(syncControllerProvider.notifier)
          .restore(
            serverUrl: _server.text,
            email: email,
            password: _password.text,
          );
      // The router leaves `/restore` once the Workspace is unlocked.
    } on InvalidCredentialsException catch (e) {
      _fail(e.toString());
    } on InvalidMasterKeyException {
      _fail(const InvalidCredentialsException().toString());
    } on ServerUnreachableException catch (e) {
      _fail(e.toString());
    } on Object {
      _fail('Something went wrong. Try again.');
    }
  }

  void _fail(String message) {
    if (mounted) {
      setState(() {
        _busy = false;
        _error = message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return NxAuthLayout(
      title: 'Restore from Account',
      subtitle: 'Download your encrypted Workspace to this device.',
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NxInput(
              controller: _server,
              label: 'Server',
              leadingIcon: Icons.dns_outlined,
              keyboardType: TextInputType.url,
              enabled: !_busy,
              helperText: _serverError,
              inputState: _serverError == null
                  ? NxInputState.normal
                  : NxInputState.error,
            ),
            const SizedBox(height: kSpaceLg),
            NxInput(
              controller: _email,
              label: 'Email',
              leadingIcon: Icons.alternate_email,
              keyboardType: TextInputType.emailAddress,
              enabled: !_busy,
            ),
            const SizedBox(height: kSpaceLg),
            NxInput(
              controller: _password,
              label: 'Master password',
              leadingIcon: Icons.lock_outline,
              obscureText: true,
              enabled: !_busy,
              onSubmitted: (_) => _restore(),
            ),
            if (_error != null) ...[
              const SizedBox(height: kSpaceMd),
              Text(_error!, style: nxCaption().copyWith(color: kColorError)),
            ],
            const SizedBox(height: kSpaceXl),
            NxButton(
              label: _busy ? 'Restoring…' : 'Restore',
              onPressed: _busy ? null : _restore,
            ),
            const SizedBox(height: kSpaceSm),
            NxButton(
              label: 'Back',
              variant: NxButtonVariant.ghost,
              onPressed: _busy ? null : () => context.go('/onboarding'),
            ),
            const SizedBox(height: kSpaceMd),
            Text(
              'Your master password never leaves this device.',
              textAlign: TextAlign.center,
              style: nxCaption().copyWith(color: c.textLow),
            ),
          ],
        ),
      ),
    );
  }
}
