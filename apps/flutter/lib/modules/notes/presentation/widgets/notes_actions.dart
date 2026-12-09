// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Notes actions shared by the tree, the editor, the shell and the palette.
library;

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:nyrex/design_system/organisms/organisms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/domain/entities/note_folder.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';

/// Opens [noteId] in the Notes module.
void openNote(BuildContext context, WidgetRef ref, String noteId) {
  ref.read(selectedNoteProvider.notifier).select(noteId);
  context.go('/notes');
}

/// `⌘N` / `+ New note` (D-016): creates an empty note and opens it.
Future<Note> createNote(
  BuildContext context,
  WidgetRef ref, {
  String title = '',
  String? folderId,
}) async {
  final router = GoRouter.of(context);
  final note = await ref
      .read(notesStateProvider.notifier)
      .create(title: title, folderId: folderId);
  ref.read(selectedNoteProvider.notifier).select(note.id);
  router.go('/notes');
  return note;
}

/// Soft delete + `Undo` toast (D-029).
Future<void> deleteNoteWithUndo(
  BuildContext context,
  WidgetRef ref,
  Note note,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final notes = ref.read(notesStateProvider.notifier);
  final batch = await notes.delete(note.id);
  if (ref.read(selectedNoteProvider) == note.id) {
    ref.read(selectedNoteProvider.notifier).select(null);
  }
  _undoToast(messenger, '"${note.displayTitle}" deleted.', () async {
    await notes.restore(batch);
  });
}

/// Folder delete with its subfolders and notes; confirms when not empty
/// (D-029).
Future<void> deleteFolderWithUndo(
  BuildContext context,
  WidgetRef ref,
  NoteFolder folder,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final folders = ref.read(noteFoldersProvider.notifier);
  final inside = folders.notesIn(folder.id);
  if (inside.isNotEmpty) {
    final n = inside.length;
    final ok = await confirmAction(
      context,
      title: 'Delete "${folder.name}"?',
      message:
          'The folder, its subfolders and $n ${n == 1 ? 'note' : 'notes'} '
          'will be deleted. You can undo right after.',
      confirmLabel: 'Delete',
    );
    if (!ok) return;
  }
  final batch = await folders.delete(folder.id);
  final selected = ref.read(selectedNoteProvider);
  if (selected != null && batch.noteIds.contains(selected)) {
    ref.read(selectedNoteProvider.notifier).select(null);
  }
  _undoToast(messenger, '"${folder.name}" deleted.', () async {
    await ref.read(notesStateProvider.notifier).restore(batch);
  });
}

void _undoToast(
  ScaffoldMessengerState messenger,
  String text,
  Future<void> Function() undo,
) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 30),
        action: SnackBarAction(label: 'Undo', onPressed: undo),
      ),
    );
}

/// Shows a short message as a snackbar.
void showNotesMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: kColorError),
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Asks for a name; `null` when cancelled or blank.
Future<String?> promptForName(
  BuildContext context, {
  required String title,
  String initial = '',
}) => showNxNameDialog(context, title: title, initial: initial);

/// Destination picker for `Move to folder` (also the touch alternative to
/// drag-and-drop). Returns `(folderId)`; `(null)` = root; `null` = cancelled.
/// Folders in [exclude] (and below) are not offered.
Future<({String? folderId})?> pickFolder(
  BuildContext context,
  WidgetRef ref, {
  Set<String> exclude = const {},
}) {
  final folders = ref.read(noteFoldersProvider).value ?? const <NoteFolder>[];
  final rows = <(NoteFolder, int)>[];
  void walk(String? parent, int depth) {
    for (final f in folders.where((f) => f.parentId == parent)) {
      if (exclude.contains(f.id)) continue;
      rows.add((f, depth));
      walk(f.id, depth + 1);
    }
  }

  walk(null, 0);
  return showDialog<({String? folderId})>(
    context: context,
    builder: (context) {
      final c = NxColors.of(context);
      return SimpleDialog(
        title: const Text('Move to folder'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, (folderId: null)),
            child: Text(
              'No folder (root)',
              style: nxBody().copyWith(color: c.textMedium),
            ),
          ),
          for (final (f, depth) in rows)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, (folderId: f.id)),
              child: Padding(
                padding: EdgeInsets.only(left: depth * 16.0),
                child: Row(
                  children: [
                    Icon(Icons.folder_outlined, size: 16, color: c.textMedium),
                    const SizedBox(width: kSpaceSm),
                    Expanded(
                      child: Text(
                        f.name,
                        overflow: TextOverflow.ellipsis,
                        style: nxBody().copyWith(color: c.textHigh),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Runs [action]; a [FolderDepthException] becomes a snackbar.
Future<void> guardFolderDepth(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } on FolderDepthException catch (e) {
    if (context.mounted) showNotesMessage(context, e.toString());
  }
}

/// Imports `.md` files as new notes (S3.1 round-trip). The file name becomes
/// the title.
Future<void> importMarkdown(BuildContext context, WidgetRef ref) async {
  final result = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['md', 'markdown', 'txt'],
    allowMultiple: true,
    withData: true,
  );
  if (result == null) return;
  final notes = ref.read(notesStateProvider.notifier);
  Note? last;
  var count = 0;
  for (final file in result.files) {
    final bytes = file.bytes;
    if (bytes == null) continue;
    final dot = file.name.lastIndexOf('.');
    last = await notes.create(
      title: dot > 0 ? file.name.substring(0, dot) : file.name,
      content: utf8.decode(bytes, allowMalformed: true),
    );
    count++;
  }
  if (last != null) ref.read(selectedNoteProvider.notifier).select(last.id);
  if (context.mounted && count > 0) {
    showNotesMessage(
      context,
      'Imported $count ${count == 1 ? 'note' : 'notes'}.',
    );
  }
}
