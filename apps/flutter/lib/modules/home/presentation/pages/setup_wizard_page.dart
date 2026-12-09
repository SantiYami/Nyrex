// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// SetupWizardPage — first-launch configuration (`empty_onboarding.md`).
///
/// Full mode: Theme → Master Password → Modules → First Note → Home.
/// Blank mode (`Start Blank`): Master Password → Home.
///
/// The Workspace (salt, Workspace Key, verifier) is created at the master
/// password step; from then on there is no way back to it.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/core/security/data/workspace_key_repository.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/core/security/presentation/widgets/password_strength_meter.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/feedback/nx_wizard_stepper.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';
import 'package:nyrex/design_system/theme/theme_provider.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';
import 'package:nyrex/modules/home/presentation/providers/setup_progress_provider.dart';
import 'package:nyrex/modules/notes/data/repositories/notes_repository_impl.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/vault/data/repositories/vault_repository_impl.dart';

enum _Step { theme, password, modules, note }

// ---------------------------------------------------------------------------
// Root Page
// ---------------------------------------------------------------------------

class SetupWizardPage extends ConsumerStatefulWidget {
  const SetupWizardPage({super.key, this.blank = false});

  /// `Start Blank`: only the master password step.
  final bool blank;

  @override
  ConsumerState<SetupWizardPage> createState() => _SetupWizardPageState();
}

class _SetupWizardPageState extends ConsumerState<SetupWizardPage> {
  int _index = 0;
  bool _isSaving = false;
  bool _workspaceCreated = false;

  String _selectedTheme = 'dark';
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  Set<AppModule> _modules = AppModule.values.toSet();
  final _noteTitleController = TextEditingController();
  final _noteContentController = TextEditingController();

  /// The note step only makes sense with Notes enabled.
  List<_Step> get _steps => widget.blank
      ? const [_Step.password]
      : [
          _Step.theme,
          _Step.password,
          _Step.modules,
          if (_modules.contains(AppModule.notes)) _Step.note,
        ];

  _Step get _step => _steps[_index];
  bool get _isLast => _index == _steps.length - 1;

  @override
  void initState() {
    super.initState();
    _selectedTheme = ref.read(themeProvider).name;
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    _noteTitleController.dispose();
    _noteContentController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      // Theme snackbar (bg-2) + error icon: a red fill made the text unreadable.
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, size: 16, color: kColorError),
            const SizedBox(width: kSpaceSm),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  Future<void> _next() async {
    if (_isSaving) return;
    // An error from a previous attempt must not follow the user forward.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    switch (_step) {
      case _Step.theme:
        setState(() => _index++);
      case _Step.password:
        if (!await _createWorkspace()) return;
        if (_isLast) return _complete();
        setState(() => _index++);
      case _Step.modules:
        await ref.read(enabledModulesProvider.notifier).setAll(_modules);
        if (_isLast) return _complete();
        setState(() => _index++);
      case _Step.note:
        await _complete(saveFirstNote: true);
    }
  }

  /// Back is allowed until the Workspace exists, and between later steps.
  bool get _hasBack {
    if (_index == 0) return !_workspaceCreated;
    return _steps[_index - 1] != _Step.password;
  }

  void _back() {
    if (_isSaving || !_hasBack) return;
    if (_index == 0) {
      context.go('/onboarding');
    } else {
      setState(() => _index--);
    }
  }

  /// Creates the Workspace and seeds the default Vault tags (D-011).
  Future<bool> _createWorkspace() async {
    final l10n = AppLocalizations.of(context);
    final password = _passwordController.text;
    if (password.length < WorkspaceKeyRepository.minPasswordLength) {
      _showError(l10n.errorPasswordTooShort);
      return false;
    }
    if (password != _confirmController.text) {
      _showError(l10n.errorPasswordMismatch);
      return false;
    }

    setState(() => _isSaving = true);
    // Keep the router on /wizard once the Workspace exists and unlocks.
    ref.read(setupInProgressProvider.notifier).start();
    try {
      await ref.read(workspaceLockStateProvider.notifier).setup(password);
      _passwordController.clear();
      _confirmController.clear();
      final workspaceKey = ref.read(workspaceLockStateProvider);
      if (workspaceKey != null) {
        await ref.read(vaultRepositoryProvider).seedDefaultTags(workspaceKey);
      }
      _workspaceCreated = true;
      return true;
    } catch (_) {
      ref.read(setupInProgressProvider.notifier).finish();
      if (mounted) _showError('Could not create the Workspace. Try again.');
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _complete({bool saveFirstNote = false}) async {
    setState(() => _isSaving = true);
    try {
      final workspaceKey = ref.read(workspaceLockStateProvider);
      final title = _noteTitleController.text.trim();
      if (saveFirstNote && title.isNotEmpty && workspaceKey != null) {
        final now = DateTime.now();
        await ref
            .read(notesRepositoryProvider)
            .saveNote(
              Note(
                id: newNoteId(),
                title: title,
                content: _noteContentController.text.trim(),
                createdAt: now,
                updatedAt: now,
              ),
              workspaceKey,
            );
      }
    } catch (_) {
      if (mounted) _showError('Could not save the note.');
    }
    ref.read(setupInProgressProvider.notifier).finish();
    if (mounted) context.go('/home');
  }

  String _stepTitle(AppLocalizations l10n, _Step step) => switch (step) {
    _Step.theme => l10n.wizardStepTheme,
    _Step.password => l10n.wizardStepPassword,
    _Step.modules => l10n.wizardStepModules,
    _Step.note => l10n.wizardStepNote,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = NxColors.of(context);
    final steps = _steps;

    final Widget stepContent = switch (_step) {
      _Step.theme => _ThemeSelectionStep(
        selectedTheme: _selectedTheme,
        onThemeSelected: (t) {
          setState(() => _selectedTheme = t);
          final variant = NyrexThemeVariant.values.firstWhere(
            (v) => v.name == t,
            orElse: () => NyrexThemeVariant.dark,
          );
          ref.read(themeProvider.notifier).setVariant(variant);
        },
      ),
      _Step.password => _MasterPasswordStep(
        passwordController: _passwordController,
        confirmController: _confirmController,
        onSubmitted: _next,
      ),
      _Step.modules => _ModulesStep(
        enabled: _modules,
        onChanged: (m) => setState(() => _modules = m),
      ),
      _Step.note => _FirstNoteStep(
        titleController: _noteTitleController,
        contentController: _noteContentController,
      ),
    };

    final nextLabel = _isSaving
        ? 'Working...'
        : _isLast
        ? l10n.wizardActionFinish
        : l10n.wizardActionNext;

    return Scaffold(
      backgroundColor: c.bg0,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: kSpace3xl,
              vertical: kSpace2xl,
            ),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 600),
              padding: const EdgeInsets.all(kSpace3xl),
              decoration: BoxDecoration(
                color: c.bg1,
                borderRadius: kRadiusXl,
                border: Border.all(color: c.divider),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Stepper header ───────────────────────────
                  if (steps.length > 1) ...[
                    Center(
                      child: NxWizardStepper(
                        steps: [
                          for (var i = 0; i < steps.length; i++)
                            NxWizardStep(
                              title: _stepTitle(l10n, steps[i]),
                              isCompleted: i < _index,
                            ),
                        ],
                        currentStepIndex: _index,
                      ),
                    ),
                    const SizedBox(height: kSpace3xl),
                  ],

                  // ── Step content ─────────────────────────────
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, animation) =>
                        FadeTransition(opacity: animation, child: child),
                    child: KeyedSubtree(
                      key: ValueKey(_step),
                      child: stepContent,
                    ),
                  ),
                  const SizedBox(height: kSpace3xl),

                  // ── Footer controls ──────────────────────────
                  Row(
                    children: [
                      if (_hasBack)
                        NxButton(
                          label: l10n.wizardActionBack,
                          onPressed: _isSaving ? null : _back,
                          variant: NxButtonVariant.ghost,
                        ),
                      const Spacer(),
                      if (_step == _Step.note) ...[
                        NxButton(
                          label: l10n.wizardActionSkip,
                          onPressed: _isSaving ? null : _complete,
                          variant: NxButtonVariant.ghost,
                        ),
                        const SizedBox(width: kSpaceMd),
                      ],
                      NxButton(
                        label: nextLabel,
                        onPressed: _isSaving ? null : _next,
                        variant: NxButtonVariant.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Theme
// ---------------------------------------------------------------------------

class _ThemeSelectionStep extends StatelessWidget {
  const _ThemeSelectionStep({
    required this.selectedTheme,
    required this.onThemeSelected,
  });

  final String selectedTheme;
  final ValueChanged<String> onThemeSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = NxColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.wizardThemeTitle, style: nxH2().copyWith(color: c.textHigh)),
        const SizedBox(height: kSpaceSm),
        Text(
          l10n.wizardThemeSubtitle,
          style: nxBody().copyWith(color: c.textMedium),
        ),
        const SizedBox(height: kSpaceXl),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _ThemeOption(
              label: l10n.wizardThemeDark,
              themeKey: 'dark',
              previewColor: kColorDarkBg0,
              accentColor: kColorDarkBg2,
              selectedTheme: selectedTheme,
              onTap: () => onThemeSelected('dark'),
            ),
            _ThemeOption(
              label: l10n.wizardThemeLight,
              themeKey: 'light',
              previewColor: kColorLightBg0,
              accentColor: kColorLightBg2,
              selectedTheme: selectedTheme,
              onTap: () => onThemeSelected('light'),
            ),
            _ThemeOption(
              label: l10n.wizardThemeAmoled,
              themeKey: 'amoled',
              previewColor: kColorAmoledBg0,
              accentColor: kColorAmoledBg2,
              selectedTheme: selectedTheme,
              onTap: () => onThemeSelected('amoled'),
            ),
          ],
        ),
      ],
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.label,
    required this.themeKey,
    required this.previewColor,
    required this.accentColor,
    required this.selectedTheme,
    required this.onTap,
  });

  final String label;
  final String themeKey;
  final Color previewColor;
  final Color accentColor;
  final String selectedTheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final isSelected = themeKey == selectedTheme;

    return NxPressable(
      scale: 0.98,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.all(kSpaceSm),
        decoration: BoxDecoration(
          borderRadius: kRadiusLg,
          border: Border.all(
            color: isSelected ? kColorPrimary : c.border,
            width: isSelected ? 2 : 1,
          ),
          color: isSelected ? kColorPrimarySoft : Colors.transparent,
        ),
        child: Column(
          children: [
            // Mini preview of the theme
            Container(
              width: 80,
              height: 56,
              decoration: BoxDecoration(
                color: previewColor,
                borderRadius: kRadiusMd,
                border: Border.all(color: c.border),
              ),
              child: Column(
                children: [
                  Container(
                    height: 12,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(kRadiusMdValue),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: accentColor,
                              borderRadius: kRadiusSm,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 14,
                          height: 6,
                          decoration: BoxDecoration(
                            color: kColorPrimary.withValues(alpha: 0.5),
                            borderRadius: kRadiusSm,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
              ),
            ),
            const SizedBox(height: kSpaceSm),
            Text(
              label,
              style: nxCaption().copyWith(
                color: isSelected ? kColorPrimary : c.textMedium,
                fontWeight: isSelected ? kWeightSemiBold : kWeightRegular,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(height: 2),
              Icon(Icons.check_circle, size: 14, color: kColorPrimary),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Master Password — creates the Workspace
// ---------------------------------------------------------------------------

class _MasterPasswordStep extends StatelessWidget {
  const _MasterPasswordStep({
    required this.passwordController,
    required this.confirmController,
    required this.onSubmitted,
  });

  final TextEditingController passwordController;
  final TextEditingController confirmController;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = NxColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.wizardPasswordTitle,
          style: nxH2().copyWith(color: c.textHigh),
        ),
        const SizedBox(height: kSpaceSm),
        Text(
          l10n.wizardPasswordSubtitle,
          style: nxBody().copyWith(color: c.textMedium),
        ),
        const SizedBox(height: kSpaceXl),
        NxInput(
          controller: passwordController,
          label: l10n.labelMasterPassword,
          hint:
              'At least ${WorkspaceKeyRepository.minPasswordLength} characters',
          obscureText: true,
          leadingIcon: Icons.lock_outline,
        ),
        const SizedBox(height: kSpaceSm),
        PasswordStrengthMeter(controller: passwordController),
        const SizedBox(height: kSpaceLg),
        NxInput(
          controller: confirmController,
          label: 'Confirm password',
          hint: 'Repeat your password',
          obscureText: true,
          leadingIcon: Icons.lock_outline,
          onSubmitted: (_) => onSubmitted(),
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
                l10n.wizardPasswordWarning,
                style: nxCaption().copyWith(color: kColorWarning),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Modules (D-015)
// ---------------------------------------------------------------------------

class _ModulesStep extends StatelessWidget {
  const _ModulesStep({required this.enabled, required this.onChanged});

  final Set<AppModule> enabled;
  final ValueChanged<Set<AppModule>> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = NxColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.wizardModulesTitle,
          style: nxH2().copyWith(color: c.textHigh),
        ),
        const SizedBox(height: kSpaceSm),
        Text(
          l10n.wizardModulesSubtitle,
          style: nxBody().copyWith(color: c.textMedium),
        ),
        const SizedBox(height: kSpaceXl),
        for (final module in AppModule.values)
          Padding(
            padding: const EdgeInsets.only(bottom: kSpaceSm),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: kSpaceLg,
                vertical: kSpaceMd,
              ),
              decoration: BoxDecoration(
                color: c.bg2,
                borderRadius: kRadiusMd,
                border: Border.all(color: c.divider),
              ),
              child: Row(
                children: [
                  Icon(module.icon, size: 18, color: c.textMedium),
                  const SizedBox(width: kSpaceMd),
                  Expanded(
                    child: Text(
                      module.label,
                      style: nxBody().copyWith(color: c.textHigh),
                    ),
                  ),
                  NxToggle(
                    value: enabled.contains(module),
                    onChanged: (on) => onChanged(
                      on
                          ? {...enabled, module}
                          : ({...enabled}..remove(module)),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// First Note (optional)
// ---------------------------------------------------------------------------

class _FirstNoteStep extends StatelessWidget {
  const _FirstNoteStep({
    required this.titleController,
    required this.contentController,
  });

  final TextEditingController titleController;
  final TextEditingController contentController;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = NxColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.wizardNoteTitle, style: nxH2().copyWith(color: c.textHigh)),
        const SizedBox(height: kSpaceSm),
        Text(
          l10n.wizardNoteSubtitle,
          style: nxBody().copyWith(color: c.textMedium),
        ),
        const SizedBox(height: kSpaceXl),
        NxInput(
          controller: titleController,
          label: 'Note Title',
          hint: 'e.g., My first thought',
          leadingIcon: Icons.edit_note,
        ),
        const SizedBox(height: kSpaceLg),
        NxInput(
          controller: contentController,
          label: 'Content',
          hint: 'Write something here...',
          maxLines: 5,
          keyboardType: TextInputType.multiline,
        ),
      ],
    );
  }
}
