// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Detail panel (§3.4): slide-over on wide screens, full-screen modal on
/// mobile. The same panel is the create form ("More options") when it shows
/// a draft.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/money/money.dart';
import 'package:nyrex/modules/finance/domain/finance_calc.dart'
    show itemProgress;
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart'
    show FinanceSection;
import 'package:nyrex/modules/finance/presentation/widgets/finance_actions.dart'
    show openFinance;
import 'package:nyrex/modules/finance/presentation/widgets/finance_ui.dart'
    show LevelBar, levelColor;
import 'package:nyrex/core/security/secret_clipboard.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/organisms/organisms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/domain/wikilinks.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';
import 'package:nyrex/modules/notes/presentation/widgets/note_reading_view.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_actions.dart';
import 'package:nyrex/modules/tasks/data/repositories/tasks_repository_impl.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';
import 'package:nyrex/modules/tasks/domain/entities/task.dart';
import 'package:nyrex/modules/tasks/domain/entities/task_tag.dart';
import 'package:nyrex/modules/tasks/domain/recurrence.dart';
import 'package:nyrex/modules/tasks/domain/task_dates.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/quick_capture_dialog.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/recurrence_picker.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/task_card.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/task_links.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/tasks_actions.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_entry.dart';
import 'package:nyrex/modules/vault/presentation/vault_actions.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';

/// Width of the slide-over.
const kTaskPanelWidth = 400.0;

/// Shows the selected task or the draft; nothing when neither is set.
class TaskDetailPanel extends ConsumerWidget {
  const TaskDetailPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(taskDraftStateProvider);
    final selectedId = ref.watch(selectedTaskProvider);
    final tasks = ref.watch(tasksStateProvider).value ?? const <Task>[];
    if (draft != null) {
      return _Panel(
        key: ValueKey('draft-${draft.task.id}'),
        task: draft.task,
        isDraft: true,
        links: draft.links,
      );
    }
    final task = tasks.where((t) => t.id == selectedId).firstOrNull;
    if (task == null) return const SizedBox.shrink();
    return _Panel(
      key: ValueKey(task.id),
      task: task,
      isDraft: false,
      links: ref.watch(linksOfTaskProvider(task.id)),
    );
  }
}

class _Panel extends ConsumerStatefulWidget {
  const _Panel({
    super.key,
    required this.task,
    required this.isDraft,
    required this.links,
  });

  final Task task;
  final bool isDraft;
  final List<LinkTarget> links;

  @override
  ConsumerState<_Panel> createState() => _PanelState();
}

class _PanelState extends ConsumerState<_Panel> {
  late final _title = TextEditingController(text: widget.task.title);
  late final _description = TextEditingController(
    text: widget.task.description,
  );
  final _subtaskInput = TextEditingController();
  final _subtaskFocus = FocusNode();
  bool _editing = false;
  Timer? _debounce;
  // Read in initState: dispose() flushes edits and may not use `ref`.
  late final TasksState _tasks;
  late final TaskDraftState _draft;

  @override
  void initState() {
    super.initState();
    _editing = widget.isDraft && widget.task.description.isNotEmpty;
    _tasks = ref.read(tasksStateProvider.notifier);
    _draft = ref.read(taskDraftStateProvider.notifier);
  }

  @override
  void dispose() {
    _flushText();
    _title.dispose();
    _description.dispose();
    _subtaskInput.dispose();
    _subtaskFocus.dispose();
    super.dispose();
  }

  Task get _task => widget.task;

  /// Applies [change] to the newest copy of the task and saves it (draft:
  /// keeps it in memory until `Create`).
  Future<void> _update(Task Function(Task) change) async {
    if (widget.isDraft) {
      final current = ref.read(taskDraftStateProvider)?.task;
      if (current != null) _draft.update(change(current));
      return;
    }
    final current = _tasks.byId(_task.id);
    if (current != null) await _tasks.save(change(current));
  }

  void _textChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _flushText);
  }

  /// Saves pending title/description edits (also on dispose).
  void _flushText() {
    _debounce?.cancel();
    _debounce = null;
    final title = _title.text.trim();
    final description = _description.text;
    if (widget.isDraft) {
      // Also runs in dispose, where `ref` may not be used: the widget holds
      // the newest draft.
      final current = widget.task;
      if (current.title != title || current.description != description) {
        _draft.update(
          current.copyWith(
            title: title.isEmpty ? current.title : title,
            description: description,
          ),
        );
      }
      return;
    }
    final current = _tasks.byId(_task.id);
    if (current == null) return;
    if ((title.isNotEmpty && current.title != title) ||
        current.description != description) {
      _tasks.save(
        current.copyWith(
          title: title.isEmpty ? current.title : title,
          description: description,
        ),
      );
    }
  }

  void _close() {
    _flushText();
    if (widget.isDraft) {
      _draft.close();
    } else {
      ref.read(selectedTaskProvider.notifier).close();
    }
  }

  // ── Actions ───────────────────────────────────────────────────────────

  Future<void> _create() async {
    _flushText();
    final draft = ref.read(taskDraftStateProvider);
    if (draft == null) return;
    if (draft.task.title.trim().isEmpty) {
      showNotesMessage(context, 'Give the task a title first.');
      return;
    }
    final saved = await _tasks.create(draft.task, links: draft.links);
    _draft.close();
    ref.read(selectedTaskProvider.notifier).open(saved.id);
  }

  Future<void> _pickDate() async {
    final now = ref.read(taskClockProvider)();
    final d = await showDatePicker(
      context: context,
      initialDate: _task.dueDate ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 20),
    );
    if (d != null) await _update((t) => t.copyWith(dueDate: () => d));
  }

  Future<void> _pickTime() async {
    final m = _task.dueMinutes ?? 9 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (picked == null) return;
    final now = ref.read(taskClockProvider)();
    await _update(
      (t) => t.copyWith(
        dueDate: () => t.dueDate ?? dateOnly(now),
        dueMinutes: () => picked.hour * 60 + picked.minute,
      ),
    );
  }

  Future<void> _repeat() async {
    final now = ref.read(taskClockProvider)();
    final choice = await showRecurrencePicker(
      context,
      initial: _task.recurrence,
      start: _task.dueDate ?? now,
    );
    if (choice == null) return;
    final rule = choice.rule;
    await _update(
      (t) => t.copyWith(
        recurrence: () => rule,
        dueDate: () =>
            t.dueDate ?? (rule == null ? null : firstOccurrence(rule, now)),
      ),
    );
  }

  Future<void> _addTag() async {
    final all = ref.read(taskTagsProvider).value ?? const <TaskTag>[];
    final available = [
      for (final t in all)
        if (!_task.tagIds.contains(t.id)) t,
    ];
    final picked = await showDialog<Object>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Add tag'),
        children: [
          for (final t in available)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, t),
              child: Row(
                children: [
                  NxTagDot(colorIndex: t.colorIndex),
                  const SizedBox(width: kSpaceSm),
                  Text(t.name),
                ],
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'new'),
            child: const Text('New tag…'),
          ),
        ],
      ),
    );
    if (!mounted || picked == null) return;
    String? id;
    if (picked is TaskTag) {
      id = picked.id;
    } else {
      final name = await showNxNameDialog(context, title: 'New tag');
      if (name == null) return;
      id = (await ref.read(taskTagsProvider.notifier).resolve([name])).single;
    }
    final tagId = id;
    await _update((t) => t.copyWith(tagIds: {...t.tagIds, tagId}.toList()));
  }

  Future<void> _addLink() async {
    final candidates = linkCandidates(ref);
    final picked = await showDialog<LinkTarget>(
      context: context,
      builder: (_) => _LinkPicker(candidates: candidates),
    );
    if (picked == null) return;
    if (widget.isDraft) {
      _draft.setLinks({...widget.links, picked}.toList());
    } else {
      await ref.read(taskLinksProvider.notifier).add(_task.id, [picked]);
    }
  }

  Future<void> _removeLink(LinkTarget target) async {
    if (widget.isDraft) {
      _draft.setLinks([
        for (final l in widget.links)
          if (l != target) l,
      ]);
    } else {
      await ref.read(taskLinksProvider.notifier).remove(_task.id, target);
    }
  }

  Future<void> _addUrl() async {
    final raw = await showNxNameDialog(context, title: 'Add URL');
    if (raw == null || !mounted) return;
    final url = normalizeUrl(raw);
    if (url == null) {
      showNotesMessage(context, 'That is not a valid web address.');
      return;
    }
    await _update((t) => t.copyWith(urls: {...t.urls, url}.toList()));
  }

  Future<void> _copyPassword(VaultEntry e) async {
    final password = e.password;
    if (password == null || password.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    await copyVaultValue(ref, e, password);
    showTasksMessage(
      messenger,
      'Password copied · clears in ${SecretClipboard.clearAfter.inSeconds} s',
      duration: const Duration(seconds: 4),
    );
  }

  void _addSubtask() {
    final title = _subtaskInput.text.trim();
    if (title.isEmpty) return;
    _subtaskInput.clear();
    _update(
      (t) => t.copyWith(
        subtasks: [
          ...t.subtasks,
          Subtask(id: newTaskId(), title: title),
        ],
      ),
    );
    _subtaskFocus.requestFocus();
  }

  Future<void> _menu(String action) async {
    switch (action) {
      case 'duplicate':
        final copy = await _tasks.duplicate(_task.id);
        ref.read(selectedTaskProvider.notifier).open(copy.id);
      case 'archive':
        await _tasks.archive(_task.id);
        ref.read(selectedTaskProvider.notifier).close();
      case 'delete':
        if (!mounted) return;
        await deleteTaskWithUndo(context, ref, _task);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final now = ref.watch(taskClockProvider)();
    final t = _task;
    final tags = ref.watch(taskTagsProvider).value ?? const <TaskTag>[];
    final links = resolveLinks(ref, widget.links);
    final notes = ref.watch(notesStateProvider).value ?? const <Note>[];

    Widget section(String title, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.only(top: kSpaceXl, bottom: kSpaceSm),
      child: Row(
        children: [
          Text(title, style: nxMonoCap().copyWith(color: c.textLow)),
          const Spacer(),
          ?trailing,
        ],
      ),
    );

    Widget smallButton(String label, VoidCallback onTap, {Key? key}) =>
        TextButton(
          key: key,
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: kSpaceSm),
            foregroundColor: kColorAccentText,
          ),
          onPressed: onTap,
          child: Text(label, style: nxCaption()),
        );

    final rule = t.recurrence;
    final nextDate = rule == null || t.dueDate == null
        ? null
        : nextOccurrence(rule, t.dueDate!)?.date;

    return Material(
      color: c.bg1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header ──────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(
              kSpaceLg,
              kSpaceMd,
              kSpaceSm,
              kSpaceMd,
            ),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.divider)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!widget.isDraft)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: TaskCheckbox(
                          size: 24,
                          done: t.isDone,
                          onChanged: () => toggleTaskDone(context, ref, t),
                        ),
                      ),
                    const SizedBox(width: kSpaceSm),
                    Expanded(
                      child: TextField(
                        key: const Key('task-title-field'),
                        controller: _title,
                        autofocus: widget.isDraft && t.title.isEmpty,
                        maxLines: null,
                        style: nxH2().copyWith(
                          color: c.textHigh,
                          decoration: t.isDone
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          isDense: true,
                          hintText: 'Task title',
                          hintStyle: nxH2().copyWith(color: c.textLow),
                        ),
                        onChanged: (_) => _textChanged(),
                        onSubmitted: (_) => _flushText(),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      iconSize: 18,
                      icon: Icon(Icons.close, color: c.textMedium),
                      onPressed: _close,
                    ),
                  ],
                ),
                const SizedBox(height: kSpaceSm),
                Wrap(
                  spacing: kSpaceSm,
                  runSpacing: kSpaceXs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PopupMenuButton<TaskPriority>(
                      tooltip: 'Priority',
                      onSelected: (p) =>
                          _update((t) => t.copyWith(priority: p)),
                      itemBuilder: (_) => [
                        for (final p in TaskPriority.values)
                          NxMenuItem(value: p, child: Text(p.label)),
                      ],
                      child: _Chip(
                        leading: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: priorityColor(t.priority, c),
                            shape: BoxShape.circle,
                          ),
                        ),
                        label: t.priority == TaskPriority.none
                            ? 'No priority'
                            : t.priority.label,
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: t.dueDate == null
                          ? 'Set due date'
                          : formatAbsolute(t.dueDate!, t.dueMinutes),
                      onSelected: (v) => switch (v) {
                        'date' => _pickDate(),
                        'time' => _pickTime(),
                        'clear-time' => _update(
                          (t) => t.copyWith(dueMinutes: () => null),
                        ),
                        _ => _update(
                          (t) => t.copyWith(
                            dueDate: () => null,
                            dueMinutes: () => null,
                          ),
                        ),
                      },
                      itemBuilder: (_) => [
                        const NxMenuItem(
                          value: 'date',
                          child: Text('Pick date…'),
                        ),
                        const NxMenuItem(
                          value: 'time',
                          child: Text('Set time…'),
                        ),
                        if (t.dueMinutes != null)
                          const NxMenuItem(
                            value: 'clear-time',
                            child: Text('Clear time'),
                          ),
                        if (t.dueDate != null)
                          const NxMenuItem(
                            value: 'clear',
                            child: Text('Clear date'),
                          ),
                      ],
                      child: _DueBadge(task: t, now: now),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // ── Body + meta ─────────────────────────────────────────────
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                kSpaceLg,
                0,
                kSpaceLg,
                kSpaceLg,
              ),
              children: [
                section(
                  'DESCRIPTION',
                  trailing: _editing
                      ? smallButton('Done', () {
                          _flushText();
                          setState(() => _editing = false);
                        })
                      : null,
                ),
                if (_editing)
                  TextField(
                    key: const Key('task-description-field'),
                    controller: _description,
                    autofocus: true,
                    maxLines: null,
                    minLines: 4,
                    style: nxBody().copyWith(color: c.textHigh, height: 1.5),
                    decoration: InputDecoration(
                      hintText: 'Markdown description',
                      hintStyle: nxBody().copyWith(color: c.textLow),
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => _textChanged(),
                  )
                else if (t.description.trim().isEmpty)
                  NxPressable(
                    onTap: () => setState(() => _editing = true),
                    child: Text(
                      'No description. Edit to add one.',
                      style: nxSecondary().copyWith(color: c.textLow),
                    ),
                  )
                else
                  NoteReadingView(
                    content: t.description,
                    isResolved: (title) =>
                        resolveWikiLink(title, notes) != null,
                    onWikiLink: (title) {
                      final target = resolveWikiLink(title, notes);
                      if (target != null) openNote(context, ref, target.id);
                    },
                  ),
                section(
                  t.subtasks.isEmpty
                      ? 'SUBTASKS'
                      : 'SUBTASKS · ${t.doneSubtasks}/${t.subtasks.length} done',
                ),
                if (t.subtasks.isNotEmpty)
                  ClipRRect(
                    borderRadius: kRadiusSm,
                    child: LinearProgressIndicator(
                      value: t.doneSubtasks / t.subtasks.length,
                      minHeight: 3,
                      color: kColorConfirmation,
                      backgroundColor: c.bg2,
                    ),
                  ),
                for (final s in t.subtasks)
                  _SubtaskRow(
                    subtask: s,
                    onToggle: () => _update(
                      (t) => t.copyWith(
                        subtasks: [
                          for (final x in t.subtasks)
                            x.id == s.id ? x.copyWith(isDone: !x.isDone) : x,
                        ],
                      ),
                    ),
                    onDelete: () => _update(
                      (t) => t.copyWith(
                        subtasks: [
                          for (final x in t.subtasks)
                            if (x.id != s.id) x,
                        ],
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Icon(Icons.add, size: 16, color: c.textLow),
                    const SizedBox(width: kSpaceSm),
                    Expanded(
                      child: TextField(
                        key: const Key('task-subtask-input'),
                        controller: _subtaskInput,
                        focusNode: _subtaskFocus,
                        style: nxBody().copyWith(color: c.textHigh),
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          hintText: 'Add subtask',
                          hintStyle: nxBody().copyWith(color: c.textLow),
                        ),
                        onSubmitted: (_) => _addSubtask(),
                      ),
                    ),
                  ],
                ),
                section('TAGS', trailing: smallButton('+ Add', _addTag)),
                Wrap(
                  spacing: kSpaceXs,
                  runSpacing: kSpaceXs,
                  children: [
                    for (final id in t.tagIds)
                      if (tags.where((x) => x.id == id).firstOrNull
                          case final tag?)
                        _Chip(
                          leading: NxTagDot(colorIndex: tag.colorIndex),
                          label: tag.name,
                          onRemove: () => _update(
                            (t) => t.copyWith(
                              tagIds: [...t.tagIds]..remove(tag.id),
                            ),
                          ),
                        ),
                    if (t.tagIds.isEmpty)
                      Text(
                        'No tags.',
                        style: nxSecondary().copyWith(color: c.textLow),
                      ),
                  ],
                ),
                section(
                  'LINKED TO',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      smallButton('+ Link', _addLink),
                      smallButton('+ URL', _addUrl),
                    ],
                  ),
                ),
                for (final l in links)
                  _LinkRow(
                    icon: l.icon,
                    label: l.label,
                    actionLabel: l.note != null || l.finance != null
                        ? 'Open'
                        : (l.entry?.password?.isNotEmpty ?? false)
                        ? 'Copy'
                        : null,
                    finance: l.finance,
                    onAction: () {
                      if (l.note case final n?) {
                        _flushText();
                        openNote(context, ref, n.id);
                      } else if (l.entry case final e?) {
                        _copyPassword(e);
                      } else if (l.finance != null) {
                        _flushText();
                        openFinance(
                          context,
                          ref,
                          section: FinanceSection.items,
                        );
                      }
                    },
                    onRemove: () => _removeLink(l.target),
                  ),
                for (final url in t.urls)
                  _LinkRow(
                    icon: Icons.link,
                    label: url,
                    actionLabel: 'Open',
                    onAction: () async {
                      final ok = await openTaskUrl(url);
                      if (!ok && context.mounted) {
                        showNotesMessage(context, 'Could not open the URL.');
                      }
                    },
                    onRemove: () => _update(
                      (t) => t.copyWith(urls: [...t.urls]..remove(url)),
                    ),
                  ),
                if (links.isEmpty && t.urls.isEmpty)
                  Text(
                    'Nothing linked.',
                    style: nxSecondary().copyWith(color: c.textLow),
                  ),
                section('REPEAT'),
                if (rule == null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: smallButton('+ Repeat', _repeat),
                  )
                else
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        [
                          rule.summary,
                          if (nextDate != null)
                            'Next: ${formatShortDate(nextDate, now)}',
                          if (rule.adjustWeekends) 'Skips weekends',
                        ].join(' · '),
                        style: nxSecondary().copyWith(color: c.textMedium),
                      ),
                      smallButton('Edit', _repeat),
                    ],
                  ),
                section('REMINDER'),
                if (t.dueDate == null || t.dueMinutes == null)
                  Text(
                    'Set a due time to get a reminder.',
                    style: nxSecondary().copyWith(color: c.textLow),
                  )
                else
                  Row(
                    children: [
                      Text(
                        'Notify',
                        style: nxSecondary().copyWith(color: c.textMedium),
                      ),
                      const SizedBox(width: kSpaceSm),
                      DropdownButton<int>(
                        mouseCursor: kNxClickable,
                        dropdownMenuItemMouseCursor: kNxClickable,
                        isDense: true,
                        value: t.reminderOffsetMin ?? 30,
                        items: [
                          for (final o in {
                            ...kReminderOffsets,
                            ?t.reminderOffsetMin,
                          })
                            DropdownMenuItem(
                              value: o,
                              child: Text(reminderLabel(o)),
                            ),
                        ],
                        onChanged: (o) => _update(
                          (t) => t.copyWith(reminderOffsetMin: () => o),
                        ),
                      ),
                      const SizedBox(width: kSpaceSm),
                      Text(
                        'before',
                        style: nxSecondary().copyWith(color: c.textMedium),
                      ),
                      const Spacer(),
                      Switch(
                        value: t.reminderOffsetMin != null,
                        onChanged: (on) => _update(
                          (t) => t.copyWith(
                            reminderOffsetMin: () => on ? 30 : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                if (!widget.isDraft) ...[
                  const SizedBox(height: kSpaceXl),
                  Text(
                    'Created ${formatAbsolute(t.createdAt, null)} · '
                    'Updated ${formatAbsolute(t.updatedAt, t.updatedAt.hour * 60 + t.updatedAt.minute)}',
                    style: nxCaption().copyWith(color: c.textLow),
                  ),
                ],
              ],
            ),
          ),
          // ── Footer ──────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(kSpaceMd),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.divider)),
            ),
            child: Row(
              children: widget.isDraft
                  ? [
                      const Spacer(),
                      NxButton(
                        label: 'Cancel',
                        variant: NxButtonVariant.ghost,
                        size: NxButtonSize.sm,
                        onPressed: _close,
                      ),
                      const SizedBox(width: kSpaceSm),
                      NxButton(
                        key: const Key('task-create'),
                        label: 'Create',
                        size: NxButtonSize.sm,
                        onPressed: _create,
                      ),
                    ]
                  : [
                      NxButton(
                        key: const Key('task-complete'),
                        label: t.isDone ? 'Reopen' : 'Complete',
                        size: NxButtonSize.sm,
                        icon: t.isDone ? Icons.undo : Icons.check,
                        onPressed: () => toggleTaskDone(context, ref, t),
                      ),
                      const SizedBox(width: kSpaceSm),
                      NxButton(
                        label: _editing ? 'Done' : 'Edit',
                        variant: NxButtonVariant.secondary,
                        size: NxButtonSize.sm,
                        onPressed: () {
                          _flushText();
                          setState(() => _editing = !_editing);
                        },
                      ),
                      const Spacer(),
                      PopupMenuButton<String>(
                        key: const Key('task-more'),
                        tooltip: 'More',
                        icon: Icon(Icons.more_horiz, color: c.textMedium),
                        onSelected: _menu,
                        itemBuilder: (_) => const [
                          NxMenuItem(
                            value: 'duplicate',
                            child: Text('Duplicate'),
                          ),
                          NxMenuItem(value: 'archive', child: Text('Archive')),
                          NxMenuItem(
                            value: 'delete',
                            destructive: true,
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                    ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({this.leading, required this.label, this.onRemove});

  final Widget? leading;
  final String label;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: kSpaceSm, vertical: 4),
      decoration: BoxDecoration(
        color: c.bg2,
        borderRadius: kRadiusSm,
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 6)],
          Text(label, style: nxCaption().copyWith(color: c.textHigh)),
          if (onRemove != null) ...[
            const SizedBox(width: 4),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                mouseCursor: kNxClickable,
                onTap: onRemove,
                child: Icon(Icons.close, size: 12, color: c.textLow),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Relative due date; absolute on hover (tooltip of the menu); overdue
/// pulses with a red 10 % background (§3.4).
class _DueBadge extends StatefulWidget {
  const _DueBadge({required this.task, required this.now});

  final Task task;
  final DateTime now;

  @override
  State<_DueBadge> createState() => _DueBadgeState();
}

class _DueBadgeState extends State<_DueBadge>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_DueBadge old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final pulse =
        widget.task.isOverdueAt(widget.now) &&
        !MediaQuery.of(context).disableAnimations;
    if (pulse && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!pulse && _pulse.isAnimating) {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final t = widget.task;
    final overdue = t.isOverdueAt(widget.now);
    final color = overdue ? kColorError : kColorConfirmation;
    final label = t.dueDate == null
        ? 'No date'
        : formatDueLabel(t.dueDate!, t.dueMinutes, widget.now);
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: kSpaceSm, vertical: 4),
        decoration: BoxDecoration(
          color: overdue
              ? kColorError.withAlpha((10 + 16 * _pulse.value).round())
              : c.bg2,
          borderRadius: kRadiusSm,
          border: Border.all(
            color: t.dueDate == null ? c.border : color.withAlpha(110),
          ),
        ),
        child: child,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.event_outlined,
            size: 13,
            color: t.dueDate == null ? c.textLow : color,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: nxCaption().copyWith(
              color: t.dueDate == null ? c.textMedium : color,
            ),
          ),
        ],
      ),
    );
  }
}

class _SubtaskRow extends StatelessWidget {
  const _SubtaskRow({
    required this.subtask,
    required this.onToggle,
    required this.onDelete,
  });

  final Subtask subtask;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          TaskCheckbox(done: subtask.isDone, onChanged: onToggle, size: 16),
          const SizedBox(width: kSpaceSm),
          Expanded(
            child: Text(
              subtask.title,
              style: nxBody().copyWith(
                color: subtask.isDone ? c.textLow : c.textHigh,
                decoration: subtask.isDone ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Delete subtask',
            iconSize: 14,
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close, color: c.textLow),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.label,
    required this.actionLabel,
    required this.onAction,
    required this.onRemove,
    this.finance,
  });

  final IconData icon;
  final String label;
  final String? actionLabel;
  final VoidCallback onAction;
  final VoidCallback onRemove;

  /// Budget item: spent / planned bar under the label (§3.4 tasks).
  final FinanceItemLink? finance;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final f = finance;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 14, color: kColorConfirmation),
          const SizedBox(width: kSpaceSm),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: nxBody().copyWith(
                color: c.textHigh,
                decoration: TextDecoration.underline,
                decorationColor: kColorConfirmation,
              ),
            ),
          ),
          if (actionLabel != null)
            TextButton(
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              onPressed: onAction,
              child: Text(actionLabel!, style: nxCaption()),
            ),
          IconButton(
            tooltip: 'Remove link',
            iconSize: 14,
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close, color: c.textLow),
            onPressed: onRemove,
          ),
        ],
      ),
    );
    if (f == null) return row;
    final color = levelColor(itemProgress(f.spent, f.planned));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.only(left: 22, right: 40, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LevelBar(value: f.spent, total: f.planned, color: color),
              const SizedBox(height: 2),
              Text(
                '${formatMinor(f.spent, f.currency)} of '
                '${formatMinor(f.planned, f.currency)} spent',
                style: nxCaption().copyWith(color: color),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// `+ Link`: search notes, Vault entries and budget items by title.
class _LinkPicker extends StatefulWidget {
  const _LinkPicker({required this.candidates});

  final List<({LinkTarget target, String label, IconData icon})> candidates;

  @override
  State<_LinkPicker> createState() => _LinkPickerState();
}

class _LinkPickerState extends State<_LinkPicker> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.text.trim().toLowerCase();
    final hits = [
      for (final c in widget.candidates)
        if (q.isEmpty || c.label.toLowerCase().contains(q)) c,
    ].take(30).toList();
    return AlertDialog(
      title: const Text('Link to'),
      content: SizedBox(
        width: 360,
        height: 360,
        child: Column(
          children: [
            TextField(
              controller: _query,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search notes and Vault entries',
                prefixIcon: Icon(Icons.search, size: 18),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: kSpaceSm),
            Expanded(
              child: hits.isEmpty
                  ? const Center(child: Text('Nothing to link.'))
                  : ListView(
                      children: [
                        for (final h in hits)
                          ListTile(
                            dense: true,
                            leading: Icon(h.icon, size: 16),
                            title: Text(h.label),
                            onTap: () => Navigator.pop(context, h.target),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
