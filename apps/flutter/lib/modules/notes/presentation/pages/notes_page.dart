// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NotesPage — the open note's editor, with the version history panel on the
/// right (D-031). On mobile (no sidebar) it shows the tree until a note is
/// opened.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';
import 'package:nyrex/modules/notes/presentation/widgets/note_editor.dart';
import 'package:nyrex/modules/notes/presentation/widgets/note_history_panel.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_actions.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_tree.dart';

class NotesPage extends ConsumerStatefulWidget {
  const NotesPage({super.key});

  @override
  ConsumerState<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends ConsumerState<NotesPage> {
  /// A key per note: switching notes builds a new editor, and the previous
  /// one flushes its pending auto-save in `dispose`.
  final _editorKeys = <String, GlobalKey<NoteEditorState>>{};
  bool _history = false;

  @override
  Widget build(BuildContext context) {
    final notes = ref.watch(notesStateProvider);
    final selectedId = ref.watch(selectedNoteProvider);
    ref.listen(selectedNoteProvider, (_, _) {
      if (_history) setState(() => _history = false);
    });
    final mobile = MediaQuery.sizeOf(context).width < 600;

    return notes.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Text(
          'Could not decrypt your notes.',
          style: nxBody().copyWith(color: kColorError),
        ),
      ),
      data: (list) {
        final note = list.where((n) => n.id == selectedId).firstOrNull;
        if (note == null) {
          return mobile
              ? const _MobileTree()
              : _Empty(hasNotes: list.isNotEmpty);
        }
        final key = _editorKeys.putIfAbsent(note.id, GlobalKey.new);
        final editor = NoteEditor(
          key: key,
          note: note,
          onToggleHistory: () => setState(() => _history = !_history),
          onBack: mobile
              ? () => ref.read(selectedNoteProvider.notifier).select(null)
              : null,
        );
        if (!_history) return editor;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: editor),
            const SizedBox(width: kSpaceLg),
            NoteHistoryPanel(
              note: note,
              onRestored: (n) => key.currentState?.reload(n),
              onClose: () => setState(() => _history = false),
            ),
          ],
        );
      },
    );
  }
}

class _Empty extends ConsumerWidget {
  const _Empty({required this.hasNotes});

  final bool hasNotes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return NxEmptyState(
      icon: Icons.description_outlined,
      title: hasNotes ? 'Pick a note from the sidebar.' : 'No notes yet.',
      description: hasNotes
          ? 'Or start a new one.'
          : 'Notes are Markdown, encrypted on this device.',
      actionLabel: l10n.actionNewNote,
      onAction: () => createNote(context, ref),
    );
  }
}

class _MobileTree extends ConsumerWidget {
  const _MobileTree();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final l10n = AppLocalizations.of(context);
    final count =
        (ref.watch(notesStateProvider).value ?? const <Note>[]).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('NOTES', style: nxH3().copyWith(color: c.textHigh)),
            const SizedBox(width: kSpaceSm),
            Text('$count', style: nxMonoCap().copyWith(color: c.textLow)),
          ],
        ),
        const SizedBox(height: kSpaceMd),
        NxButton(
          label: l10n.actionNewNote,
          variant: NxButtonVariant.secondary,
          onPressed: () => createNote(context, ref),
        ),
        const SizedBox(height: kSpaceMd),
        const Expanded(child: NotesTree()),
      ],
    );
  }
}
