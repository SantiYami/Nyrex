// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Quick capture (§3.3): one line, parsed on every keystroke into editable
/// badges. Badges edit the text itself (change = rewrite the token, remove
/// = delete it), so what is typed is always what gets saved. `Enter` saves.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/tasks/data/repositories/tasks_repository_impl.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/quick_capture_parser.dart';
import 'package:nyrex/modules/tasks/domain/recurrence.dart';
import 'package:nyrex/modules/tasks/domain/task_dates.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/recurrence_picker.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/task_links.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';

/// Reminder offsets offered everywhere (minutes).
const kReminderOffsets = [5, 10, 15, 30, 60, 120, 1440];

String reminderLabel(int minutes) => switch (minutes) {
  >= 1440 when minutes % 1440 == 0 =>
    '${minutes ~/ 1440} day${minutes == 1440 ? '' : 's'}',
  >= 60 when minutes % 60 == 0 =>
    '${minutes ~/ 60} hour${minutes == 60 ? '' : 's'}',
  _ => '$minutes min',
};

/// Opens quick capture; returns the created task (`null` when cancelled or
/// handed over to the panel with `More options`).
Future<Task?> showQuickCapture(
  BuildContext context, {
  String initialText = '',
  BoardColumn? column,
  List<LinkTarget> links = const [],
}) => showDialog<Task>(
  context: context,
  barrierColor: Colors.black54,
  builder: (_) => _QuickCapture(
    initialText: initialText,
    column: column,
    links: links,
    // The shell context survives the dialog (snackbars, navigation).
    hostContext: context,
  ),
);

class _QuickCapture extends ConsumerStatefulWidget {
  const _QuickCapture({
    required this.initialText,
    required this.column,
    required this.links,
    required this.hostContext,
  });

  final String initialText;
  final BoardColumn? column;
  final List<LinkTarget> links;
  final BuildContext hostContext;

  @override
  ConsumerState<_QuickCapture> createState() => _QuickCaptureState();
}

class _QuickCaptureState extends ConsumerState<_QuickCapture> {
  late final _text = TextEditingController(text: widget.initialText);
  final _focus = FocusNode();
  final _keep = <String>{};
  final _subtasks = <TextEditingController>[];
  RecurrenceRule? _rule;
  bool _ruleCleared = false;
  int? _reminder;
  bool _saving = false;
  late ParsedCapture _parsed = _parse();

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() => _parsed = _parse()));
    _text.selection = TextSelection.collapsed(offset: _text.text.length);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    for (final s in _subtasks) {
      s.dispose();
    }
    super.dispose();
  }

  DateTime get _now => ref.read(taskClockProvider)();

  ParsedCapture _parse() =>
      parseQuickCapture(_text.text, _now, keepAsText: _keep);

  RecurrenceRule? get _effectiveRule =>
      _ruleCleared ? null : (_rule ?? _parsed.recurrence);

  // ── Badge edits rewrite the text ──────────────────────────────────────

  void _replaceToken(CaptureToken t, String replacement) {
    final s = _text.text;
    var next = s.replaceRange(t.start, t.end, replacement);
    next = next.replaceAll(RegExp(r'  +'), ' ');
    _text.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  void _keepAsText(CaptureToken t) => setState(() {
    _keep.add(t.text.toLowerCase().trim());
    _parsed = _parse();
  });

  Future<void> _change(CaptureToken t) async {
    switch (t.kind) {
      case CaptureTokenKind.date:
        final d = await showDatePicker(
          context: context,
          initialDate: _parsed.dueDate ?? _now,
          firstDate: DateTime(_now.year - 1),
          lastDate: DateTime(_now.year + 20),
        );
        if (d != null) _replaceToken(t, formatDate(d));
      case CaptureTokenKind.time:
        final m = _parsed.dueMinutes ?? 9 * 60;
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
        );
        if (picked != null) {
          _replaceToken(t, formatMinutes(picked.hour * 60 + picked.minute));
        }
      case CaptureTokenKind.priority:
        final p = await _pickPriority();
        if (p != null) _replaceToken(t, '!${p.name}');
      case CaptureTokenKind.recurrence:
        await _repeat();
      case CaptureTokenKind.tag || CaptureTokenKind.link:
        break;
    }
    _focus.requestFocus();
  }

  Future<TaskPriority?> _pickPriority() => showDialog<TaskPriority>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Priority'),
      children: [
        for (final p in TaskPriority.values.skip(1))
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, p),
            child: Text(p.label),
          ),
      ],
    ),
  );

  Future<void> _repeat() async {
    final choice = await showRecurrencePicker(
      context,
      initial: _effectiveRule,
      start: _parsed.dueDate ?? _now,
    );
    if (choice == null) return;
    setState(() {
      _rule = choice.rule;
      _ruleCleared = choice.rule == null;
    });
  }

  Future<void> _pickReminder() async {
    final m = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Remind me before'),
        children: [
          for (final o in kReminderOffsets)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, o),
              child: Text(reminderLabel(o)),
            ),
        ],
      ),
    );
    if (m != null) setState(() => _reminder = m);
    _focus.requestFocus();
  }

  void _addSubtask() => setState(() => _subtasks.add(TextEditingController()));

  // ── Save ──────────────────────────────────────────────────────────────

  Future<Task> _build() async {
    final p = _parsed;
    final rule = _effectiveRule;
    var due = p.dueDate;
    if (due == null && rule != null) due = firstOccurrence(rule, _now);
    final tagIds = await ref.read(taskTagsProvider.notifier).resolve(p.tags);
    final base = ref
        .read(tasksStateProvider.notifier)
        .draft(
          title: p.title.isEmpty ? _text.text.trim() : p.title,
          dueDate: due,
          dueMinutes: p.dueMinutes,
        );
    return base.copyWith(
      priority: p.priority,
      tagIds: tagIds,
      recurrence: () => rule,
      reminderOffsetMin: () => _reminder,
      boardColumn: widget.column,
      subtasks: [
        for (final s in _subtasks)
          if (s.text.trim().isNotEmpty)
            Subtask(id: newTaskId(), title: s.text.trim()),
      ],
    );
  }

  List<LinkTarget> _links() => {
    ...widget.links,
    for (final l in _parsed.links) ?resolveLinkRef(ref, l),
  }.toList();

  Future<void> _save() async {
    if (_text.text.trim().isEmpty || _saving) return;
    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final task = await ref
        .read(tasksStateProvider.notifier)
        .create(await _build(), links: _links());
    navigator.pop(task);
    final host = widget.hostContext;
    if (!host.mounted) return;
    final onTasks = GoRouter.of(host).state.uri.path.startsWith('/tasks');
    if (!onTasks) {
      ScaffoldMessenger.of(host)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Task created.'),
            action: SnackBarAction(
              label: 'Open',
              onPressed: () {
                ref.read(selectedTaskProvider.notifier).open(task.id);
                GoRouter.of(host).go('/tasks');
              },
            ),
          ),
        );
    }
  }

  /// `More options`: the detail panel in create mode with this draft.
  Future<void> _moreOptions() async {
    final navigator = Navigator.of(context);
    final router = GoRouter.of(widget.hostContext);
    final draft = await _build();
    ref.read(taskDraftStateProvider.notifier).start(draft, links: _links());
    navigator.pop();
    router.go('/tasks');
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(workspaceLockStateProvider, (_, key) {
      if (key == null) Navigator.of(context).maybePop();
    });
    final c = NxColors.of(context);
    final hasText = _text.text.trim().isNotEmpty;
    final rule = _effectiveRule;
    final width = MediaQuery.sizeOf(context).width;

    // Link tokens and parsed links are both in input order.
    final linkTokens = [
      for (final t in _parsed.tokens)
        if (t.kind == CaptureTokenKind.link) t,
    ];
    bool resolved(CaptureToken t) {
      final i = linkTokens.indexOf(t);
      return i < 0 || resolveLinkRef(ref, _parsed.links[i]) != null;
    }

    final badges = <Widget>[
      for (final t in _parsed.tokens)
        if (!(t.kind == CaptureTokenKind.recurrence &&
            (_rule != null || _ruleCleared)))
          _Badge(
            token: t,
            resolved: resolved(t),
            onChange: () => _change(t),
            onKeep: () => _keepAsText(t),
            onRemove: () => _replaceToken(t, ''),
          ),
      if (_rule != null)
        _PlainBadge(
          icon: Icons.repeat,
          label:
              _rule!.presetLabel ?? _rule!.summary.replaceFirst('Repeats ', ''),
          onTap: _repeat,
          onRemove: () => setState(() {
            _rule = null;
            _ruleCleared = true;
          }),
        ),
      if (_reminder != null)
        _PlainBadge(
          icon: Icons.notifications_none,
          label: '${reminderLabel(_reminder!)} before',
          onTap: _pickReminder,
          onRemove: () => setState(() => _reminder = null),
        ),
      for (final l in resolveLinks(ref, widget.links))
        _PlainBadge(icon: l.icon, label: l.label),
    ];

    return Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: EdgeInsets.only(
          top: width < kBreakpointCompact ? kSpaceLg : 96,
          left: kSpaceLg,
          right: kSpaceLg,
        ),
        child: Material(
          color: c.bg1,
          borderRadius: kRadiusMd,
          elevation: 12,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 600),
            decoration: BoxDecoration(
              borderRadius: kRadiusMd,
              border: Border.all(color: c.border),
            ),
            padding: const EdgeInsets.all(kSpaceLg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.escape): () =>
                        Navigator.of(context).maybePop(),
                  },
                  child: TextField(
                    key: const Key('quick-capture-field'),
                    controller: _text,
                    focusNode: _focus,
                    autofocus: true,
                    style: nxBody().copyWith(color: c.textHigh, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: 'Buy groceries tomorrow at 5pm #personal !high',
                      hintStyle: nxBody().copyWith(color: c.textLow),
                      prefixIcon: Icon(
                        Icons.add_task,
                        color: c.textMedium,
                        size: 18,
                      ),
                      border: InputBorder.none,
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                  ),
                ),
                if (badges.isNotEmpty) ...[
                  const SizedBox(height: kSpaceSm),
                  Wrap(
                    spacing: kSpaceXs,
                    runSpacing: kSpaceXs,
                    children: badges,
                  ),
                ],
                if (rule != null && _parsed.dueDate == null)
                  Padding(
                    padding: const EdgeInsets.only(top: kSpaceXs),
                    child: Text(
                      'Starts ${formatDueLabel(firstDue(rule), null, _now)}',
                      style: nxCaption().copyWith(color: c.textLow),
                    ),
                  ),
                for (final (i, s) in _subtasks.indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: kSpaceXs),
                    child: Row(
                      children: [
                        Icon(
                          Icons.subdirectory_arrow_right,
                          size: 14,
                          color: c.textLow,
                        ),
                        const SizedBox(width: kSpaceXs),
                        Expanded(
                          child: TextField(
                            controller: s,
                            autofocus: true,
                            style: nxBody().copyWith(color: c.textHigh),
                            decoration: const InputDecoration(
                              isDense: true,
                              hintText: 'Subtask',
                              border: InputBorder.none,
                            ),
                            onSubmitted: (_) => _addSubtask(),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove subtask',
                          iconSize: 14,
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() {
                            _subtasks.removeAt(i).dispose();
                          }),
                        ),
                      ],
                    ),
                  ),
                if (hasText) ...[
                  const SizedBox(height: kSpaceMd),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: kSpaceXs,
                          runSpacing: kSpaceXs,
                          children: [
                            NxButton(
                              label: '+ Subtask',
                              variant: NxButtonVariant.ghost,
                              size: NxButtonSize.sm,
                              onPressed: _addSubtask,
                            ),
                            NxButton(
                              label: '+ Reminder',
                              variant: NxButtonVariant.ghost,
                              size: NxButtonSize.sm,
                              onPressed: _pickReminder,
                            ),
                            NxButton(
                              label: '+ Repeat',
                              variant: NxButtonVariant.ghost,
                              size: NxButtonSize.sm,
                              onPressed: _repeat,
                            ),
                            NxButton(
                              label: 'More options',
                              variant: NxButtonVariant.ghost,
                              size: NxButtonSize.sm,
                              onPressed: _moreOptions,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: kSpaceSm),
                      NxButton(
                        label: 'Cancel',
                        variant: NxButtonVariant.ghost,
                        size: NxButtonSize.sm,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: kSpaceXs),
                      NxButton(
                        key: const Key('quick-capture-save'),
                        label: 'Save',
                        size: NxButtonSize.sm,
                        onPressed: _saving ? null : _save,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  DateTime firstDue(RecurrenceRule rule) => firstOccurrence(rule, _now);
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.token,
    required this.resolved,
    required this.onChange,
    required this.onKeep,
    required this.onRemove,
  });

  final CaptureToken token;

  /// Links whose entity is missing are dim (no link is created).
  final bool resolved;
  final VoidCallback onChange;
  final VoidCallback onKeep;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final (icon, color) = switch (token.kind) {
      CaptureTokenKind.date => (Icons.event_outlined, kColorConfirmation),
      CaptureTokenKind.time => (Icons.schedule, kColorConfirmation),
      CaptureTokenKind.priority => (Icons.flag_outlined, kColorWarning),
      CaptureTokenKind.tag => (Icons.tag, kColorAccentText),
      CaptureTokenKind.link => (Icons.link, kColorConfirmation),
      CaptureTokenKind.recurrence => (Icons.repeat, kColorAccentText),
    };
    final editable = switch (token.kind) {
      CaptureTokenKind.tag || CaptureTokenKind.link => false,
      _ => true,
    };
    final shown = resolved ? color : c.textLow;
    return PopupMenuButton<String>(
      tooltip: resolved
          ? 'Edit "${token.text}"'
          : 'Not found — no link will be created',
      onSelected: (v) => switch (v) {
        'change' => onChange(),
        'keep' => onKeep(),
        _ => onRemove(),
      },
      itemBuilder: (_) => [
        if (editable) const NxMenuItem(value: 'change', child: Text('Change…')),
        const NxMenuItem(value: 'keep', child: Text('Keep as text')),
        const NxMenuItem(value: 'remove', child: Text('Remove')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: kSpaceSm, vertical: 3),
        decoration: BoxDecoration(
          color: shown.withAlpha(28),
          borderRadius: kRadiusSm,
          border: Border.all(color: shown.withAlpha(90)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: shown),
            const SizedBox(width: 4),
            Text(
              token.label,
              style: nxCaption().copyWith(
                color: shown,
                decoration: token.kind == CaptureTokenKind.link && resolved
                    ? TextDecoration.underline
                    : null,
                decorationColor: shown,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlainBadge extends StatelessWidget {
  const _PlainBadge({
    required this.icon,
    required this.label,
    this.onTap,
    this.onRemove,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        mouseCursor: kNxClickable,
        borderRadius: kRadiusSm,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: kSpaceSm,
            vertical: 3,
          ),
          decoration: BoxDecoration(
            color: kColorAccentText.withAlpha(28),
            borderRadius: kRadiusSm,
            border: Border.all(color: kColorAccentText.withAlpha(90)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 12, color: kColorAccentText),
              const SizedBox(width: 4),
              Text(label, style: nxCaption().copyWith(color: kColorAccentText)),
              if (onRemove != null) ...[
                const SizedBox(width: 4),
                InkWell(
                  onTap: onRemove,
                  child: const Icon(
                    Icons.close,
                    size: 11,
                    color: kColorAccentText,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
