// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Note editor (S3.1, S3.3, D-027): title, tag chips, Markdown body with live
/// styling, slash menu, `[[` autocomplete, format toolbar on selection,
/// Edit/Read toggle, backlinks, attachments. Auto-saves 500 ms after the last
/// keystroke.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/modules/enabled_modules_provider.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/finance/domain/money.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/finance/presentation/widgets/finance_actions.dart';
import 'package:nyrex/modules/finance/presentation/widgets/quick_entry.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/domain/entities/note_attachment.dart';
import 'package:nyrex/modules/notes/domain/entities/note_folder.dart';
import 'package:nyrex/modules/notes/domain/entities/note_tag.dart';
import 'package:nyrex/modules/notes/domain/wikilinks.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';
import 'package:nyrex/modules/notes/presentation/widgets/markdown_controller.dart';
import 'package:nyrex/modules/notes/presentation/widgets/markdown_edits.dart';
import 'package:nyrex/modules/notes/presentation/widgets/note_reading_view.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_actions.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_tree.dart';
import 'package:nyrex/modules/tasks/domain/entities/entity_link.dart';
import 'package:nyrex/modules/tasks/presentation/providers/tasks_providers.dart';
import 'package:nyrex/modules/tasks/presentation/widgets/tasks_actions.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

/// Debounce of auto-save (S3.1).
const kNoteAutosaveDelay = Duration(milliseconds: 500);

/// `@task "title"` right before the caret (D-035).
final _taskTrigger = RegExp(r'@task\s+"([^"\n]+)"$');

/// `/expense [amount]` + Enter (`modules/finance.md` §5).
final _expenseTrigger = RegExp(r'(^|\s)/expense(?:\s+([0-9.,]+))?\s*$');

enum _Menu { none, slash, wiki }

class NoteEditor extends ConsumerStatefulWidget {
  const NoteEditor({
    super.key,
    required this.note,
    required this.onToggleHistory,
    this.onBack,
  });

  final Note note;
  final VoidCallback onToggleHistory;

  /// Mobile: back to the tree.
  final VoidCallback? onBack;

  @override
  ConsumerState<NoteEditor> createState() => NoteEditorState();
}

class NoteEditorState extends ConsumerState<NoteEditor> {
  late Note _note = widget.note;
  late final TextEditingController _title = TextEditingController(
    text: _note.title,
  );
  late final MarkdownEditingController _body;
  late final FocusNode _bodyFocus = FocusNode(onKeyEvent: _onBodyKey);
  late final NotesState _notes = ref.read(notesStateProvider.notifier);
  final _bodyKey = GlobalKey();
  final _stackKey = GlobalKey();

  Timer? _debounce;
  bool _dirty = false;
  bool _saving = false;
  bool _reading = false;

  // Floating menus.
  _Menu _menu = _Menu.none;
  String _query = '';
  int _menuIndex = 0;
  Offset? _caretPos;
  Offset? _selectionPos;

  @override
  void initState() {
    super.initState();
    _body = MarkdownEditingController(text: _note.content);
    _body.addListener(_onBodyChanged);
    _bodyFocus.addListener(_onBodyChanged);
    // A new empty note starts in the title.
    _startOnTitle = _note.title.isEmpty && _note.content.isEmpty;
  }

  late final bool _startOnTitle;

  @override
  void dispose() {
    _debounce?.cancel();
    if (_dirty) unawaited(_persist());
    _body.removeListener(_onBodyChanged);
    _title.dispose();
    _body.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  /// Replaces the fields after a version restore.
  void reload(Note note) {
    _debounce?.cancel();
    _dirty = false;
    setState(() {
      _note = note;
      _title.text = note.title;
      _body.text = note.content;
    });
  }

  // ── Saving ────────────────────────────────────────────────────────────

  void _changed() {
    _dirty = true;
    _debounce?.cancel();
    _debounce = Timer(kNoteAutosaveDelay, _persist);
    if (mounted) setState(() {});
  }

  Future<void> _persist() async {
    if (_saving) {
      // Run again once the current save ends.
      _debounce = Timer(kNoteAutosaveDelay, _persist);
      return;
    }
    if (!_dirty) return;
    _saving = true;
    _dirty = false;
    try {
      final saved = await _notes.save(
        _note.copyWith(title: _title.text, content: _body.text),
      );
      _note = saved;
    } on StateError {
      // Locked while typing: nothing decrypted may be written afterwards.
    } finally {
      _saving = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _setTags(List<String> tagIds) async {
    _note = _note.copyWith(tagIds: tagIds);
    _changed();
    _debounce?.cancel();
    await _persist();
  }

  // ── Floating menus & toolbar ──────────────────────────────────────────

  void _onBodyChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateOverlays();
      _maybeCreateTask();
    });
  }

  /// D-035: typing the closing `"` of `@task "title"` creates a task linked
  /// to this note and leaves the plain title in the text.
  Future<void> _maybeCreateTask() async {
    if (!mounted ||
        !ref.read(enabledModulesProvider).contains(AppModule.tasks)) {
      return;
    }
    final sel = _body.selection;
    if (!sel.isValid || !sel.isCollapsed) return;
    final before = _body.text.substring(0, sel.baseOffset);
    final m = _taskTrigger.firstMatch(before);
    if (m == null) return;
    final title = m[1]!.trim();
    if (title.isEmpty) return;
    final start = before.length - m[0]!.length;
    _body.value = TextEditingValue(
      text: _body.text.replaceRange(start, sel.baseOffset, title),
      selection: TextSelection.collapsed(offset: start + title.length),
    );
    _changed();
    final messenger = ScaffoldMessenger.of(context);
    final tasks = ref.read(tasksStateProvider.notifier);
    final task = await tasks.create(
      tasks.draft(title: title),
      links: [(type: LinkType.note, id: _note.id)],
    );
    if (!mounted) return;
    showTasksMessage(
      messenger,
      'Task created · $title',
      actions: [('Open', () => openTask(context, ref, task.id))],
    );
  }

  EditableTextState? _editable() {
    EditableTextState? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is EditableTextState) {
        found = e.state as EditableTextState;
        return;
      }
      e.visitChildren(visit);
    }

    _bodyKey.currentContext?.visitChildElements(visit);
    return found;
  }

  Offset? _toStack(RenderEditable ro, Offset local) {
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stack == null || !ro.attached) return null;
    return stack.globalToLocal(ro.localToGlobal(local));
  }

  void _updateOverlays() {
    if (!mounted) return;
    final value = _body.value;
    final focused = _bodyFocus.hasFocus && !_reading;
    var menu = _Menu.none;
    var query = '';
    if (focused && value.selection.isValid && value.selection.isCollapsed) {
      final before = textBeforeCaretOnLine(value);
      final wiki = wikiQueryPattern.firstMatch(before);
      final slash = slashQueryPattern.firstMatch(before);
      if (wiki != null) {
        menu = _Menu.wiki;
        query = wiki.group(1)!;
      } else if (slash != null && slashMatches(slash.group(2)!).isNotEmpty) {
        menu = _Menu.slash;
        query = slash.group(2)!;
      }
    }
    Offset? caretPos;
    Offset? selectionPos;
    final ro = _editable()?.renderEditable;
    if (ro != null && focused && value.selection.isValid) {
      if (menu != _Menu.none) {
        final rect = ro.getLocalRectForCaret(
          TextPosition(offset: value.selection.baseOffset),
        );
        caretPos = _toStack(ro, rect.bottomLeft);
      } else if (!value.selection.isCollapsed) {
        final points = ro.getEndpointsForSelection(value.selection);
        if (points.isNotEmpty) {
          selectionPos = _toStack(
            ro,
            points.first.point - Offset(0, ro.preferredLineHeight + 40),
          );
        }
      }
    }
    setState(() {
      if (menu != _menu || query != _query) _menuIndex = 0;
      _menu = menu;
      _query = query;
      _caretPos = caretPos;
      _selectionPos = selectionPos;
    });
  }

  List<Note> _wikiMatches() {
    final notes = ref.read(notesStateProvider).value ?? const <Note>[];
    final q = _query.trim().toLowerCase();
    return [
      for (final n in notes)
        if (n.id != _note.id &&
            n.title.trim().isNotEmpty &&
            n.title.toLowerCase().contains(q))
          n,
    ].take(6).toList();
  }

  int get _menuLength => switch (_menu) {
    _Menu.slash => slashMatches(_query).length,
    // Last row: link to a new note with the typed title.
    _Menu.wiki => _wikiMatches().length + (_query.trim().isEmpty ? 0 : 1),
    _Menu.none => 0,
  };

  void _pickMenu(int index) {
    switch (_menu) {
      case _Menu.slash:
        final items = slashMatches(_query);
        if (index < items.length) {
          _body.value = applySlashItem(_body.value, items[index]);
        }
      case _Menu.wiki:
        final matches = _wikiMatches();
        final title = index < matches.length
            ? matches[index].title.trim()
            : _query.trim();
        if (title.isNotEmpty) {
          _body.value = applyWikiCompletion(_body.value, title);
        }
      case _Menu.none:
        return;
    }
    _changed();
  }

  KeyEventResult _onBodyKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (_menu != _Menu.none && _menuLength > 0) {
      if (key == LogicalKeyboardKey.arrowDown) {
        setState(() => _menuIndex = (_menuIndex + 1) % _menuLength);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowUp) {
        setState(
          () => _menuIndex = (_menuIndex - 1 + _menuLength) % _menuLength,
        );
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.tab) {
        _pickMenu(_menuIndex);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.escape) {
        setState(() => _menu = _Menu.none);
        return KeyEventResult.handled;
      }
    }
    if (key == LogicalKeyboardKey.enter && _maybeLogExpense()) {
      return KeyEventResult.handled;
    }
    final mod =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    if (mod && !HardwareKeyboard.instance.isShiftPressed) {
      if (key == LogicalKeyboardKey.keyB) {
        _format(() => wrapSelection(_body.value, '**'));
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyI) {
        _format(() => wrapSelection(_body.value, '*'));
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  /// `/expense [amount]` + Enter: removes the command and opens the free
  /// quick entry linked to this note (`modules/finance.md` §5).
  bool _maybeLogExpense() {
    if (!ref.read(enabledModulesProvider).contains(AppModule.finance)) {
      return false;
    }
    final sel = _body.selection;
    if (!sel.isValid || !sel.isCollapsed) return false;
    final before = textBeforeCaretOnLine(_body.value);
    final m = _expenseTrigger.firstMatch(before);
    if (m == null) return false;
    final start = sel.baseOffset - before.length + m.start + m[1]!.length;
    _body.value = TextEditingValue(
      text: _body.text.replaceRange(start, sel.baseOffset, ''),
      selection: TextSelection.collapsed(offset: start),
    );
    _changed();
    final data = ref.read(financeStateProvider).value;
    final currency = data == null
        ? 'USD'
        : defaultCurrency(data, ref.read(currentBudgetOfProvider));
    final amount = m[2] == null ? null : parseMinor(m[2]!, currency);
    logExpense(
      context,
      ref,
      amount: amount == null || amount <= 0 ? null : amount,
      noteId: _note.id,
    );
    return true;
  }

  void _selectWordOnSecondaryClick(PointerDownEvent event) {
    _pendingWord = null;
    if (event.kind != PointerDeviceKind.mouse ||
        event.buttons != kSecondaryMouseButton) {
      return;
    }
    final editable = _editable();
    if (editable == null) return;
    final ro = editable.renderEditable;
    final position = ro.getPositionForPoint(event.position);
    final selection = _body.selection;
    // A selection left over from before the field lost focus does not count:
    // Flutter collapses it on an unfocused right-click.
    final insideSelection =
        _bodyFocus.hasFocus &&
        selection.isValid &&
        !selection.isCollapsed &&
        position.offset >= selection.start &&
        position.offset <= selection.end;
    if (insideSelection) return;
    final word = ro.getWordBoundary(position);
    if (word.isCollapsed ||
        _body.text.substring(word.start, word.end).trim().isEmpty) {
      return;
    }
    // Only when the pointer is on the word itself, not on empty space after
    // the end of the line (which maps to the last word).
    final local = ro.globalToLocal(event.position);
    final onWord = ro
        .getBoxesForSelection(
          TextSelection(baseOffset: word.start, extentOffset: word.end),
        )
        .any((box) => box.toRect().inflate(2).contains(local));
    if (!onWord) return;
    _pendingWord = TextSelection(
      baseOffset: word.start,
      extentOffset: word.end,
    );
    _body.selection = _pendingWord!;
    // Focus now, on press: an unfocused field places the caret on release
    // (Windows/Linux), which would replace the word and close the menu.
    if (!_bodyFocus.hasFocus) _bodyFocus.requestFocus();
  }

  /// Word picked by the last right-click, re-applied after release.
  TextSelection? _pendingWord;

  /// On Windows/Linux, a right-click on an unfocused field places the caret
  /// when the button is released (after this listener), which would replace
  /// the word selected on press. Re-apply it once the gesture has run.
  void _keepWordAfterSecondaryClick(PointerUpEvent event) {
    final word = _pendingWord;
    _pendingWord = null;
    if (word == null) return;
    scheduleMicrotask(() {
      if (!mounted || _body.selection == word) return;
      // Changing the selection from code closes the context menu: reopen it
      // once the new selection is laid out.
      _body.selection = word;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _body.selection == word) _editable()?.showToolbar();
      });
    });
  }

  /// System actions plus the format toolbar's actions on a selection.
  Widget _bodyContextMenu(BuildContext context, EditableTextState state) {
    final hasSelection =
        _body.selection.isValid && !_body.selection.isCollapsed;
    void apply(TextEditingValue Function() edit) {
      state.hideToolbar();
      _format(edit);
    }

    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: state.contextMenuAnchors,
      buttonItems: [
        ...state.contextMenuButtonItems,
        if (hasSelection) ...[
          ContextMenuButtonItem(
            label: 'Bold',
            onPressed: () => apply(() => wrapSelection(_body.value, '**')),
          ),
          ContextMenuButtonItem(
            label: 'Italic',
            onPressed: () => apply(() => wrapSelection(_body.value, '*')),
          ),
          ContextMenuButtonItem(
            label: 'Code',
            onPressed: () => apply(() => wrapSelection(_body.value, '`')),
          ),
          ContextMenuButtonItem(
            label: 'Link',
            onPressed: () => apply(() => insertLink(_body.value)),
          ),
        ],
      ],
    );
  }

  void _format(TextEditingValue Function() edit) {
    _body.value = edit();
    _changed();
    _bodyFocus.requestFocus();
  }

  // ── Actions ───────────────────────────────────────────────────────────

  Future<void> _openWikiLink(String title) async {
    final notes = ref.read(notesStateProvider).value ?? const <Note>[];
    final target = resolveWikiLink(title, notes);
    if (target != null) {
      ref.read(selectedNoteProvider.notifier).select(target.id);
      return;
    }
    // D-030: an unresolved link creates the note.
    final created = await _notes.create(title: title, folderId: _note.folderId);
    ref.read(selectedNoteProvider.notifier).select(created.id);
  }

  Future<void> _attach() async {
    final result = await FilePicker.pickFiles(withData: true);
    final file = result?.files.singleOrNull;
    final bytes = file?.bytes;
    if (file == null || bytes == null) return;
    await ref
        .read(noteAttachmentsProvider(_note.id).notifier)
        .add(bytes: bytes, name: file.name, mimeType: _mimeFor(file.extension));
    if (mounted) {
      showNotesMessage(context, '"${file.name}" attached and encrypted.');
    }
  }

  Future<void> _exportMarkdown() async {
    await _persist();
    final name = '${_sanitize(_note.displayTitle)}.md';
    final bytes = Uint8List.fromList(utf8.encode(_body.text));
    final path = await FilePicker.saveFile(
      dialogTitle: 'Export Markdown',
      fileName: name,
      bytes: bytes,
    );
    if (path != null && mounted) showNotesMessage(context, 'Exported "$name".');
  }

  Future<void> _menuAction(String action) async {
    switch (action) {
      case 'attach':
        await _attach();
      case 'export':
        await _exportMarkdown();
      case 'task':
        // Contextual create (§4): selected text as title, linked back.
        final selected = _body.selection.isValid
            ? _body.selection.textInside(_body.text).trim()
            : '';
        await _persist();
        if (!mounted) return;
        await newTask(
          context,
          ref,
          initialText: selected,
          links: [(type: LinkType.note, id: _note.id)],
        );
      default:
        await _persist();
        if (mounted) await runNoteAction(context, ref, _note, action);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final notes = ref.watch(notesStateProvider).value ?? const <Note>[];
    // Keep folder/tag changes made elsewhere (tree, tag delete) in sync.
    final latest = notes.where((n) => n.id == _note.id).firstOrNull;
    if (latest != null && !_dirty && !_saving) {
      _note = _note.copyWith(
        folderId: () => latest.folderId,
        tagIds: latest.tagIds,
        version: latest.version,
        updatedAt: latest.updatedAt,
      );
    }
    _body.isResolved = (t) => resolveWikiLink(t, notes) != null;

    final folders =
        ref.watch(noteFoldersProvider).value ?? const <NoteFolder>[];
    final path = <String>[];
    var folderId = _note.folderId;
    while (folderId != null) {
      final f = folders.where((f) => f.id == folderId).firstOrNull;
      if (f == null) break;
      path.insert(0, f.name);
      folderId = f.parentId;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (widget.onBack != null)
              IconButton(
                tooltip: 'Back to notes',
                icon: const Icon(Icons.arrow_back, size: 18),
                onPressed: widget.onBack,
              ),
            Expanded(
              child: NxSectionHeader(
                breadcrumb: [
                  'NOTES',
                  ...path,
                  _note.displayTitle,
                ].join('  /  '),
                actions: [
                  Text(
                    _dirty || _saving ? 'Saving…' : 'Saved',
                    style: nxMonoSm().copyWith(color: c.textLow),
                  ),
                  const SizedBox(width: kSpaceMd),
                  NxButton(
                    label: _reading ? 'Edit' : 'Read',
                    variant: NxButtonVariant.ghost,
                    size: NxButtonSize.sm,
                    icon: _reading
                        ? Icons.edit_outlined
                        : Icons.chrome_reader_mode_outlined,
                    onPressed: () async {
                      await _persist();
                      setState(() => _reading = !_reading);
                    },
                  ),
                  const SizedBox(width: kSpaceSm),
                  NxButton(
                    label: 'History',
                    variant: NxButtonVariant.ghost,
                    size: NxButtonSize.sm,
                    icon: Icons.history,
                    onPressed: () async {
                      await _persist();
                      widget.onToggleHistory();
                    },
                  ),
                  const SizedBox(width: kSpaceSm),
                  PopupMenuButton<String>(
                    tooltip: 'Note options',
                    icon: Icon(Icons.more_horiz, size: 18, color: c.textMedium),
                    onSelected: _menuAction,
                    itemBuilder: (_) => [
                      if (ref
                          .read(enabledModulesProvider)
                          .contains(AppModule.tasks))
                        const NxMenuItem(
                          value: 'task',
                          child: Text('Create task'),
                        ),
                      const NxMenuItem(
                        value: 'attach',
                        child: Text('Attach file'),
                      ),
                      const NxMenuItem(
                        value: 'export',
                        child: Text('Export Markdown'),
                      ),
                      const PopupMenuDivider(),
                      const NxMenuItem(
                        value: 'move',
                        child: Text('Move to folder'),
                      ),
                      const NxMenuItem(
                        value: 'duplicate',
                        child: Text('Duplicate'),
                      ),
                      const NxMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: kSpaceLg),
        Expanded(
          child: SingleChildScrollView(
            child: Stack(
              key: _stackKey,
              clipBehavior: Clip.none,
              children: [
                Padding(
                  // Room for the floating menus below the last line.
                  padding: const EdgeInsets.only(bottom: 240),
                  child: _content(c, notes),
                ),
                if (_menu != _Menu.none && _caretPos != null && _menuLength > 0)
                  _positioned(_caretPos!, _menuPanel(c)),
                if (_menu == _Menu.none && _selectionPos != null)
                  _positioned(
                    _selectionPos!,
                    _FormatToolbar(onFormat: _format, value: () => _body.value),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Floating panels count as part of the body field: a press on them is not
  /// a "tap outside", which on desktop would unfocus the body and remove the
  /// panel before the click lands.
  Widget _positioned(Offset at, Widget child) => Positioned(
    left: math.max(0, at.dx),
    top: math.max(0, at.dy + 4),
    child: TextFieldTapRegion(child: child),
  );

  Widget _content(NxColors c, List<Note> notes) {
    final backlinks = ref.watch(noteBacklinksProvider(_note.id));
    final attachments =
        ref.watch(noteAttachmentsProvider(_note.id)).value ??
        const <NoteAttachment>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _title,
          autofocus: _startOnTitle,
          onChanged: (_) => _changed(),
          onSubmitted: (_) => _bodyFocus.requestFocus(),
          style: nxDisplay().copyWith(color: c.textHigh),
          decoration: InputDecoration(
            hintText: 'Untitled',
            hintStyle: nxDisplay().copyWith(color: c.textLow),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            isDense: true,
            contentPadding: EdgeInsets.zero,
          ),
        ),
        const SizedBox(height: kSpaceSm),
        _TagChips(tagIds: _note.tagIds, onChanged: _setTags),
        const SizedBox(height: kSpaceXl),
        if (_reading)
          NoteReadingView(
            content: _body.text,
            onWikiLink: _openWikiLink,
            isResolved: (t) => resolveWikiLink(t, notes) != null,
          )
        else
          Listener(
            // Right-click on a word with no selection selects the word, so
            // the context menu can copy or format it.
            onPointerDown: _selectWordOnSecondaryClick,
            onPointerUp: _keepWordAfterSecondaryClick,
            child: TextField(
              key: _bodyKey,
              controller: _body,
              focusNode: _bodyFocus,
              autofocus: !_startOnTitle,
              contextMenuBuilder: _bodyContextMenu,
              onChanged: (_) => _changed(),
              maxLines: null,
              minLines: 12,
              keyboardType: TextInputType.multiline,
              cursorColor: kColorPrimary,
              style: nxBody().copyWith(color: c.textHigh, height: 1.7),
              decoration: InputDecoration(
                hintText: 'Start writing… type / for blocks, [[ to link a note',
                hintStyle: nxBody().copyWith(color: c.textLow, height: 1.7),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        if (backlinks.isNotEmpty) ...[
          const SizedBox(height: kSpace2xl),
          Text('BACKLINKS', style: nxMonoCap().copyWith(color: c.textLow)),
          const SizedBox(height: kSpaceSm),
          Wrap(
            spacing: kSpaceSm,
            runSpacing: kSpaceSm,
            children: [
              for (final n in backlinks)
                NxBacklinkPill(
                  title: n.displayTitle,
                  onTap: () =>
                      ref.read(selectedNoteProvider.notifier).select(n.id),
                ),
            ],
          ),
        ],
        if (attachments.isNotEmpty) ...[
          const SizedBox(height: kSpace2xl),
          Text('ATTACHMENTS', style: nxMonoCap().copyWith(color: c.textLow)),
          const SizedBox(height: kSpaceSm),
          for (final a in attachments)
            Row(
              children: [
                Icon(Icons.attach_file, size: 14, color: c.textLow),
                const SizedBox(width: kSpaceSm),
                Expanded(
                  child: Text(
                    a.name,
                    overflow: TextOverflow.ellipsis,
                    style: nxSecondary().copyWith(color: c.textMedium),
                  ),
                ),
                Text(
                  _size(a.size),
                  style: nxMonoSm().copyWith(color: c.textLow),
                ),
                IconButton(
                  tooltip: 'Remove attachment',
                  iconSize: 14,
                  icon: Icon(Icons.close, color: c.textLow),
                  onPressed: () => ref
                      .read(noteAttachmentsProvider(_note.id).notifier)
                      .remove(a.id),
                ),
              ],
            ),
        ],
      ],
    );
  }

  Widget _menuPanel(NxColors c) {
    final rows = <(IconData, String, String?)>[];
    if (_menu == _Menu.slash) {
      for (final i in slashMatches(_query)) {
        rows.add((_slashIcon(i.label), i.label, null));
      }
    } else {
      for (final n in _wikiMatches()) {
        rows.add((Icons.description_outlined, n.displayTitle, null));
      }
      if (_query.trim().isNotEmpty) {
        rows.add((Icons.add, _query.trim(), 'new note'));
      }
    }
    return Material(
      color: c.bg2,
      elevation: 6,
      borderRadius: kRadiusDefault,
      child: Container(
        width: 240,
        decoration: BoxDecoration(
          borderRadius: kRadiusDefault,
          border: Border.all(color: c.border),
        ),
        padding: const EdgeInsets.all(kSpaceXs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < rows.length; i++)
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  mouseCursor: kNxClickable,
                  borderRadius: kRadiusDefault,
                  onTap: () => _pickMenu(i),
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: kSpaceSm),
                    decoration: BoxDecoration(
                      color: i == _menuIndex ? kColorPrimaryMuted : null,
                      borderRadius: kRadiusDefault,
                    ),
                    child: Row(
                      children: [
                        Icon(rows[i].$1, size: 14, color: c.textMedium),
                        const SizedBox(width: kSpaceSm),
                        Expanded(
                          child: Text(
                            rows[i].$2,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: nxSecondary().copyWith(
                              color: i == _menuIndex
                                  ? kColorAccentText
                                  : c.textHigh,
                            ),
                          ),
                        ),
                        if (rows[i].$3 case final hint?)
                          Text(
                            hint,
                            style: nxMonoSm().copyWith(color: c.textLow),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

IconData _slashIcon(String label) => switch (label) {
  'Heading 1' || 'Heading 2' || 'Heading 3' => Icons.title,
  'Bullet list' => Icons.format_list_bulleted,
  'Numbered list' => Icons.format_list_numbered,
  'Toggle' => Icons.unfold_more,
  'Callout' => Icons.info_outline,
  'Code block' => Icons.code,
  'Divider' => Icons.horizontal_rule,
  _ => Icons.format_quote,
};

String _size(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String _sanitize(String name) =>
    name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();

String _mimeFor(String? ext) => switch (ext?.toLowerCase()) {
  'png' => 'image/png',
  'jpg' || 'jpeg' => 'image/jpeg',
  'gif' => 'image/gif',
  'pdf' => 'application/pdf',
  'txt' => 'text/plain',
  'md' => 'text/markdown',
  _ => 'application/octet-stream',
};

/// Floating format toolbar shown while text is selected (S3.1).
class _FormatToolbar extends StatelessWidget {
  const _FormatToolbar({required this.onFormat, required this.value});

  final void Function(TextEditingValue Function() edit) onFormat;
  final TextEditingValue Function() value;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    Widget btn(String tooltip, Widget icon, TextEditingValue Function() edit) =>
        SizedBox.square(
          dimension: 30,
          child: IconButton(
            tooltip: tooltip,
            padding: EdgeInsets.zero,
            iconSize: 16,
            icon: icon,
            color: c.textHigh,
            onPressed: () => onFormat(edit),
          ),
        );
    Widget label(String t) => Text(
      t,
      style: nxMonoCap().copyWith(color: c.textHigh, fontWeight: kWeightBold),
    );
    return Material(
      color: c.bg2,
      elevation: 6,
      borderRadius: kRadiusDefault,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: kRadiusDefault,
          border: Border.all(color: c.border),
        ),
        padding: const EdgeInsets.symmetric(horizontal: kSpaceXs),
        // Clicking must not take focus away from the body (it would clear
        // the selection).
        child: ExcludeFocus(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              btn(
                'Bold',
                const Icon(Icons.format_bold),
                () => wrapSelection(value(), '**'),
              ),
              btn(
                'Italic',
                const Icon(Icons.format_italic),
                () => wrapSelection(value(), '*'),
              ),
              btn(
                'Code',
                const Icon(Icons.code),
                () => wrapSelection(value(), '`'),
              ),
              btn('Link', const Icon(Icons.link), () => insertLink(value())),
              btn('Heading 1', label('H1'), () => setHeading(value(), 1)),
              btn('Heading 2', label('H2'), () => setHeading(value(), 2)),
              btn('Heading 3', label('H3'), () => setHeading(value(), 3)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tag chips with inline add / remove (S3.3, D-028).
class _TagChips extends ConsumerWidget {
  const _TagChips({required this.tagIds, required this.onChanged});

  final List<String> tagIds;
  final Future<void> Function(List<String>) onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final tags = ref.watch(noteTagsProvider).value ?? const <NoteTag>[];
    final mine = [
      for (final id in tagIds) ?tags.where((t) => t.id == id).firstOrNull,
    ];
    return Wrap(
      spacing: kSpaceSm,
      runSpacing: kSpaceSm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final t in mine)
          Container(
            padding: const EdgeInsets.only(left: kSpaceSm, right: 2),
            decoration: BoxDecoration(
              color: c.bg2,
              borderRadius: kRadiusDefault,
              border: Border.all(color: c.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                NxTagDot(colorIndex: t.colorIndex),
                const SizedBox(width: 6),
                Text(
                  t.name,
                  style: nxSecondary().copyWith(color: c.textMedium),
                ),
                SizedBox.square(
                  dimension: 22,
                  child: IconButton(
                    tooltip: 'Remove tag ${t.name}',
                    padding: EdgeInsets.zero,
                    iconSize: 12,
                    icon: Icon(Icons.close, color: c.textLow),
                    onPressed: () => onChanged([...tagIds]..remove(t.id)),
                  ),
                ),
              ],
            ),
          ),
        TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: c.textLow,
            padding: const EdgeInsets.symmetric(horizontal: kSpaceSm),
            minimumSize: const Size(0, 26),
          ),
          icon: const Icon(Icons.add, size: 14),
          label: Text('Tag', style: nxSecondary().copyWith(color: c.textLow)),
          onPressed: () async {
            final id = await showDialog<String>(
              context: context,
              builder: (_) => _TagPicker(exclude: tagIds.toSet()),
            );
            if (id != null) await onChanged([...tagIds, id]);
          },
        ),
      ],
    );
  }
}

/// Pick an existing tag or create one by typing its name (D-028).
class _TagPicker extends ConsumerStatefulWidget {
  const _TagPicker({required this.exclude});

  final Set<String> exclude;

  @override
  ConsumerState<_TagPicker> createState() => _TagPickerState();
}

class _TagPickerState extends ConsumerState<_TagPicker> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _create(String name) async {
    final tag = await ref.read(noteTagsProvider.notifier).create(name);
    if (mounted) Navigator.pop(context, tag.id);
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final tags = ref.watch(noteTagsProvider).value ?? const <NoteTag>[];
    final q = _query.text.trim();
    final options = [
      for (final t in tags)
        if (!widget.exclude.contains(t.id) &&
            t.name.toLowerCase().contains(q.toLowerCase()))
          t,
    ];
    final exact = tags.any((t) => t.name.toLowerCase() == q.toLowerCase());
    return AlertDialog(
      title: const Text('Add tag'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _query,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Tag name'),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (options.isNotEmpty) {
                  Navigator.pop(context, options.first.id);
                } else if (q.isNotEmpty && !exact) {
                  _create(q);
                }
              },
            ),
            const SizedBox(height: kSpaceSm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final t in options)
                    ListTile(
                      dense: true,
                      leading: NxTagDot(colorIndex: t.colorIndex),
                      title: Text(t.name),
                      onTap: () => Navigator.pop(context, t.id),
                    ),
                  if (q.isNotEmpty && !exact)
                    ListTile(
                      dense: true,
                      leading: Icon(Icons.add, size: 16, color: c.textMedium),
                      title: Text('Create "$q"'),
                      onTap: () => _create(q),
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
