// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Create / edit entry (`docs/modules/vault.md` §3.3). Modal on wide
/// screens, bottom sheet on narrow ones.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/vault/data/repositories/vault_repository_impl.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_tag.dart';
import 'package:nyrex/modules/vault/domain/password_generator.dart';
import 'package:nyrex/modules/vault/domain/repositories/vault_repository.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';
import 'package:nyrex/modules/vault/presentation/widgets/vault_tag_selector.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

/// Opens the form. Returns the saved entry, or null if cancelled.
Future<VaultEntry?> showVaultEntryForm(
  BuildContext context, {
  VaultEntry? entry,
}) {
  final narrow = MediaQuery.sizeOf(context).width < 600;
  final form = VaultEntryForm(entry: entry);
  if (narrow) {
    return showModalBottomSheet<VaultEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => form,
    );
  }
  return showDialog<VaultEntry>(
    context: context,
    builder: (context) => Dialog(
      backgroundColor: NxColors.of(context).bg1,
      shape: const RoundedRectangleBorder(borderRadius: kRadiusLg),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 720),
        child: form,
      ),
    ),
  );
}

class VaultEntryForm extends ConsumerStatefulWidget {
  const VaultEntryForm({super.key, this.entry});

  /// Null = create.
  final VaultEntry? entry;

  @override
  ConsumerState<VaultEntryForm> createState() => _VaultEntryFormState();
}

class _VaultEntryFormState extends ConsumerState<VaultEntryForm> {
  late VaultEntryType _type = widget.entry?.type ?? VaultEntryType.standard;
  late SsoProvider? _provider = widget.entry?.ssoProvider;
  late List<String> _tagIds = [...?widget.entry?.tagIds];

  late final _title = TextEditingController(text: widget.entry?.title);
  late final _url = TextEditingController(text: widget.entry?.loginUrl);
  late final _username = TextEditingController(text: widget.entry?.username);
  late final _password = TextEditingController(text: widget.entry?.password);
  late final _email = TextEditingController(text: widget.entry?.accountEmail);
  late final _totp = TextEditingController(text: widget.entry?.totpSecret);
  late final _notes = TextEditingController(text: widget.entry?.notes);

  bool _showPassword = false;
  bool _showGenerator = false;
  PasswordOptions _genOptions = const PasswordOptions();
  String _generated = '';
  Set<VaultEntryError> _errors = {};
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [
      _title,
      _url,
      _username,
      _password,
      _email,
      _totp,
      _notes,
    ]) {
      c.clear(); // security.md §5: don't leave secrets in controllers
      c.dispose();
    }
    super.dispose();
  }

  /// URL parsing: pre-fill the title from the domain when it is empty.
  void _onUrlChanged(String _) {
    final domain = parseDomain(_url.text);
    if (domain != null && _title.text.trim().isEmpty) {
      final name = domain.split('.').first;
      _title.text = name.isEmpty
          ? domain
          : name[0].toUpperCase() + name.substring(1);
    }
    setState(() => _errors.remove(VaultEntryError.loginUrlInvalid));
  }

  VaultEntry _build() {
    final now = DateTime.now();
    final base = widget.entry;
    return VaultEntry(
      id: base?.id ?? newVaultEntryId(),
      type: _type,
      title: _title.text,
      loginUrl: _url.text,
      username: _username.text,
      password: _password.text,
      ssoProvider: _provider,
      accountEmail: _email.text,
      totpSecret: _totp.text,
      notes: _notes.text,
      tagIds: _tagIds,
      lastUsedAt: base?.lastUsedAt,
      createdAt: base?.createdAt ?? now,
      updatedAt: now,
    ).normalized();
  }

  Future<void> _save() async {
    final entry = _build();
    final errors = entry.validate();
    if (errors.isNotEmpty) {
      setState(() => _errors = errors.toSet());
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await ref.read(vaultEntriesProvider.notifier).save(entry);
      if (mounted) Navigator.of(context).pop(saved);
    } on InvalidVaultEntryException catch (e) {
      if (mounted) setState(() => _errors = e.errors.toSet());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _errorFor(List<VaultEntryError> which) {
    for (final e in which) {
      if (_errors.contains(e)) {
        return switch (e) {
          VaultEntryError.titleRequired => 'Required',
          VaultEntryError.loginUrlRequired => 'Required for SSO',
          VaultEntryError.loginUrlInvalid => 'Enter a valid URL',
          VaultEntryError.passwordRequired => 'Required',
          VaultEntryError.passwordForbidden => 'SSO entries have no password',
          VaultEntryError.ssoProviderRequired => 'Choose a provider',
          VaultEntryError.accountEmailRequired => 'Required',
        };
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    // vault.md §4: an open form is discarded when the Workspace locks.
    ref.listen(workspaceLockStateProvider, (_, key) {
      if (key == null) Navigator.of(context).maybePop();
    });
    final tags = ref.watch(vaultTagsProvider).value ?? const <VaultTag>[];
    final domain = parseDomain(_url.text);
    final titleLabel = switch (_type) {
      VaultEntryType.standard => 'Website name',
      VaultEntryType.sso => 'App name',
      VaultEntryType.email => 'Service name',
    };

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(kSpaceXl),
        children: [
          Text(
            widget.entry == null ? 'New entry' : 'Edit entry',
            style: nxH2().copyWith(color: c.textHigh),
          ),
          const SizedBox(height: kSpaceLg),
          SegmentedButton<VaultEntryType>(
            segments: [
              for (final t in VaultEntryType.values)
                ButtonSegment(value: t, label: Text(t.label)),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() {
              _type = s.first;
              _errors = {};
            }),
          ),
          const SizedBox(height: kSpaceLg),
          _input(
            controller: _title,
            label: titleLabel,
            error: _errorFor([VaultEntryError.titleRequired]),
            autofocus: widget.entry == null,
          ),
          if (_type != VaultEntryType.email) ...[
            _input(
              controller: _url,
              label: 'Login URL',
              keyboardType: TextInputType.url,
              onChanged: _onUrlChanged,
              helper: domain == null ? null : '→ $domain',
              error: _errorFor([
                VaultEntryError.loginUrlRequired,
                VaultEntryError.loginUrlInvalid,
              ]),
            ),
          ],
          if (_type == VaultEntryType.standard) ...[
            _input(controller: _username, label: 'Username'),
            _input(
              controller: _password,
              label: 'Password',
              obscure: !_showPassword,
              mono: true,
              error: _errorFor([VaultEntryError.passwordRequired]),
              suffix: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: _showPassword ? 'Hide' : 'Show',
                    icon: Icon(
                      _showPassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 18,
                    ),
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _showGenerator = !_showGenerator;
                      if (_showGenerator) {
                        _generated = generatePassword(_genOptions);
                      }
                    }),
                    child: const Text('Generate'),
                  ),
                ],
              ),
            ),
            if (_showGenerator) _generator(c),
            _input(
              controller: _totp,
              label: '2FA secret (optional)',
              mono: true,
            ),
          ],
          if (_type == VaultEntryType.sso) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: kSpaceMd),
              child: DropdownButtonFormField<SsoProvider>(
                mouseCursor: kNxClickable,
                dropdownMenuItemMouseCursor: kNxClickable,
                initialValue: _provider,
                decoration: InputDecoration(
                  labelText: 'Provider',
                  errorText: _errorFor([VaultEntryError.ssoProviderRequired]),
                  border: const OutlineInputBorder(
                    borderRadius: kRadiusDefault,
                  ),
                ),
                items: [
                  for (final p in SsoProvider.values)
                    DropdownMenuItem(value: p, child: Text(p.label)),
                ],
                onChanged: (p) => setState(() => _provider = p),
              ),
            ),
          ],
          if (_type != VaultEntryType.standard)
            _input(
              controller: _email,
              label: _type == VaultEntryType.sso
                  ? 'Associated email'
                  : 'Email address',
              keyboardType: TextInputType.emailAddress,
              error: _errorFor([VaultEntryError.accountEmailRequired]),
            ),
          _input(controller: _notes, label: 'Notes', maxLines: 3),
          Wrap(
            spacing: kSpaceSm,
            runSpacing: kSpaceSm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final t in tags.where((t) => _tagIds.contains(t.id)))
                VaultTagPill(tag: t),
              ActionChip(
                avatar: const Icon(Icons.sell_outlined, size: 14),
                label: const Text('Tags'),
                onPressed: () async {
                  final ids = await showVaultTagSelector(
                    context,
                    selectedIds: _tagIds,
                  );
                  if (ids != null && mounted) setState(() => _tagIds = ids);
                },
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
                onPressed: _saving ? null : () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: kSpaceSm),
              NxButton(label: 'Save', onPressed: _saving ? null : _save),
            ],
          ),
        ],
      ),
    );
  }

  Widget _generator(NxColors c) {
    void regenerate([PasswordOptions? options]) {
      setState(() {
        if (options != null) _genOptions = options;
        _generated = generatePassword(_genOptions);
      });
    }

    final preview = _generated;
    return Container(
      margin: const EdgeInsets.only(bottom: kSpaceMd),
      padding: const EdgeInsets.all(kSpaceMd),
      decoration: BoxDecoration(
        color: c.bg2,
        borderRadius: kRadiusDefault,
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelectableText(preview, style: nxMono().copyWith(color: c.textHigh)),
          Row(
            children: [
              Text(
                'Length ${_genOptions.length}',
                style: nxCaption().copyWith(color: c.textMedium),
              ),
              Expanded(
                child: Slider(
                  min: PasswordOptions.minLength.toDouble(),
                  max: PasswordOptions.maxLength.toDouble(),
                  divisions:
                      PasswordOptions.maxLength - PasswordOptions.minLength,
                  value: _genOptions.length.toDouble(),
                  onChanged: (v) =>
                      regenerate(_genOptions.copyWith(length: v.round())),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: kSpaceSm,
            children: [
              FilterChip(
                label: const Text('A-Z'),
                selected: _genOptions.uppercase,
                onSelected: (v) =>
                    regenerate(_genOptions.copyWith(uppercase: v)),
              ),
              FilterChip(
                label: const Text('0-9'),
                selected: _genOptions.digits,
                onSelected: (v) => regenerate(_genOptions.copyWith(digits: v)),
              ),
              FilterChip(
                label: const Text('!@#'),
                selected: _genOptions.symbols,
                onSelected: (v) => regenerate(_genOptions.copyWith(symbols: v)),
              ),
              FilterChip(
                label: const Text('Avoid ambiguous'),
                selected: _genOptions.avoidAmbiguous,
                onSelected: (v) =>
                    regenerate(_genOptions.copyWith(avoidAmbiguous: v)),
              ),
            ],
          ),
          const SizedBox(height: kSpaceSm),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => regenerate(),
                child: const Text('Regenerate'),
              ),
              const SizedBox(width: kSpaceSm),
              FilledButton(
                onPressed: () => setState(() {
                  _password.text = preview;
                  _showGenerator = false;
                  _generated = '';
                  _errors.remove(VaultEntryError.passwordRequired);
                }),
                child: const Text('Use'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _input({
    required TextEditingController controller,
    required String label,
    String? error,
    String? helper,
    bool obscure = false,
    bool mono = false,
    bool autofocus = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
    Widget? suffix,
  }) {
    final c = NxColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: kSpaceMd),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        autofocus: autofocus,
        maxLines: obscure ? 1 : maxLines,
        keyboardType: keyboardType,
        onChanged: onChanged,
        autocorrect: false,
        enableSuggestions: !obscure,
        style: (mono ? nxMono() : nxBody()).copyWith(color: c.textHigh),
        decoration: InputDecoration(
          labelText: label,
          errorText: error,
          helperText: helper,
          suffixIcon: suffix,
          border: const OutlineInputBorder(borderRadius: kRadiusDefault),
        ),
      ),
    );
  }
}
