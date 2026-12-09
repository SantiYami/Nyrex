// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Folder / note tree (S3.2). Folders first (by name), then notes (by title).
///
/// Context menu: right-click or long-press. Drag-and-drop with a mouse;
/// on touch, `Move to folder` in the menu replaces it.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/domain/entities/note_folder.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_actions.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';

/// What is being dragged: a note or a folder id.
typedef _Drag = ({String id, bool isFolder});

bool get _dragEnabled => switch (defaultTargetPlatform) {
  TargetPlatform.windows ||
  TargetPlatform.macOS ||
  TargetPlatform.linux => true,
  _ => kIsWeb,
};

class NotesTree extends ConsumerWidget {
  const NotesTree({super.key, this.onOpened});

  /// Called after a note is opened (e.g. to leave the mobile tree).
  final VoidCallback? onOpened;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final allNotes = ref.watch(notesStateProvider).value ?? const <Note>[];
    final folders =
        ref.watch(noteFoldersProvider).value ?? const <NoteFolder>[];
    final tagId = ref.watch(notesTagFilterProvider);
    final expanded = ref.watch(expandedNoteFoldersProvider);
    final selected = ref.watch(selectedNoteProvider);

    final notes = tagId == null
        ? allNotes
        : [
            for (final n in allNotes)
              if (n.tagIds.contains(tagId)) n,
          ];
    final folderIds = {for (final f in folders) f.id};
    // A note whose folder is gone (deleted elsewhere) shows at the root.
    String? parentOf(Note n) =>
        folderIds.contains(n.folderId) ? n.folderId : null;

    // Folders that contain a visible note somewhere below (tag filter).
    final withNotes = <String>{};
    for (final n in notes) {
      var id = parentOf(n);
      while (id != null && withNotes.add(id)) {
        id = folders.where((f) => f.id == id).firstOrNull?.parentId;
      }
    }

    final rows = <Widget>[];
    void walk(String? parent, int depth) {
      final subfolders =
          folders
              .where((f) => f.parentId == parent)
              .where((f) => tagId == null || withNotes.contains(f.id))
              .toList()
            ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );
      for (final f in subfolders) {
        // The tag filter shows matching folders open.
        final open = tagId != null || expanded.contains(f.id);
        rows.add(
          _FolderRow(
            folder: f,
            depth: depth,
            expanded: open,
            count: notes.where((n) => parentOf(n) == f.id).length,
          ),
        );
        if (open) walk(f.id, depth + 1);
      }
      final here = notes.where((n) => parentOf(n) == parent).toList()
        ..sort(
          (a, b) => a.displayTitle.toLowerCase().compareTo(
            b.displayTitle.toLowerCase(),
          ),
        );
      for (final n in here) {
        rows.add(
          _NoteRow(
            note: n,
            depth: depth,
            selected: n.id == selected,
            onOpened: onOpened,
          ),
        );
      }
    }

    walk(null, 0);

    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(kSpaceLg),
        child: Text(
          tagId == null ? 'No notes yet.' : 'No notes with this tag.',
          style: nxSecondary().copyWith(color: c.textLow),
        ),
      );
    }

    // Dropping on empty space moves to the root.
    return DragTarget<_Drag>(
      onWillAcceptWithDetails: (_) => _dragEnabled,
      onAcceptWithDetails: (d) => _moveTo(context, ref, d.data, null),
      builder: (context, candidates, _) => Container(
        color: candidates.isNotEmpty ? kColorPrimarySoft : null,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: kSpaceSm),
          children: rows,
        ),
      ),
    );
  }
}

Future<void> _moveTo(
  BuildContext context,
  WidgetRef ref,
  _Drag drag,
  String? folderId,
) async {
  if (drag.isFolder) {
    if (drag.id == folderId) return;
    final folder = (ref.read(noteFoldersProvider).value ?? const <NoteFolder>[])
        .where((f) => f.id == drag.id)
        .firstOrNull;
    if (folder == null) return;
    await guardFolderDepth(
      context,
      () => ref.read(noteFoldersProvider.notifier).move(folder, folderId),
    );
    if (folderId != null) {
      ref.read(expandedNoteFoldersProvider.notifier).expandAll([folderId]);
    }
  } else {
    await ref.read(notesStateProvider.notifier).moveToFolder(drag.id, folderId);
    if (folderId != null) {
      ref.read(expandedNoteFoldersProvider.notifier).expandAll([folderId]);
    }
  }
}

/// Indented, hoverable row with a context menu.
class _TreeRow extends StatelessWidget {
  const _TreeRow({
    required this.depth,
    required this.leading,
    required this.label,
    required this.onTap,
    required this.onMenu,
    this.trailing,
    this.selected = false,
    this.highlighted = false,
  });

  final int depth;
  final Widget leading;
  final String label;
  final VoidCallback onTap;
  final void Function(Offset globalPosition) onMenu;
  final Widget? trailing;
  final bool selected;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return GestureDetector(
      onSecondaryTapDown: (d) => onMenu(d.globalPosition),
      onLongPressStart: (d) => onMenu(d.globalPosition),
      child: Material(
        color: selected
            ? kColorPrimaryMuted
            : highlighted
            ? kColorPrimarySoft
            : Colors.transparent,
        borderRadius: kRadiusDefault,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            mouseCursor: kNxClickable,
            borderRadius: kRadiusDefault,
            onTap: onTap,
            child: SizedBox(
              height: 30,
              child: Padding(
                padding: EdgeInsets.only(left: 4 + depth * 12.0, right: 4),
                child: Row(
                  children: [
                    leading,
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: nxSecondary().copyWith(
                          color: selected ? kColorAccentText : c.textMedium,
                        ),
                      ),
                    ),
                    ?trailing,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _FolderAction { newNote, newFolder, rename, move, delete }

class _FolderRow extends ConsumerWidget {
  const _FolderRow({
    required this.folder,
    required this.depth,
    required this.expanded,
    required this.count,
  });

  final NoteFolder folder;
  final int depth;
  final bool expanded;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    Widget row(bool highlighted) => _TreeRow(
      depth: depth,
      highlighted: highlighted,
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            expanded ? Icons.expand_more : Icons.chevron_right,
            size: 14,
            color: c.textLow,
          ),
          Icon(
            expanded ? Icons.folder_open_outlined : Icons.folder_outlined,
            size: 15,
            color: c.textMedium,
          ),
        ],
      ),
      label: folder.name,
      trailing: count == 0
          ? null
          : Text('$count', style: nxMonoCap().copyWith(color: c.textLow)),
      onTap: () =>
          ref.read(expandedNoteFoldersProvider.notifier).toggle(folder.id),
      onMenu: (pos) => _menu(context, ref, pos),
    );

    final target = DragTarget<_Drag>(
      onWillAcceptWithDetails: (d) => d.data.id != folder.id,
      onAcceptWithDetails: (d) => _moveTo(context, ref, d.data, folder.id),
      builder: (context, candidates, _) => row(candidates.isNotEmpty),
    );
    if (!_dragEnabled) return target;
    return Draggable<_Drag>(
      data: (id: folder.id, isFolder: true),
      feedback: _DragFeedback(label: folder.name, icon: Icons.folder_outlined),
      childWhenDragging: Opacity(opacity: 0.4, child: row(false)),
      child: target,
    );
  }

  Future<void> _menu(BuildContext context, WidgetRef ref, Offset pos) async {
    final action = await showMenu<_FolderAction>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
      items: [
        const NxMenuItem(
          value: _FolderAction.newNote,
          child: Text('New note here'),
        ),
        if (ref.read(noteFoldersProvider.notifier).depthOf(folder.id) <
            NoteFolder.maxDepth)
          const NxMenuItem(
            value: _FolderAction.newFolder,
            child: Text('New subfolder'),
          ),
        const NxMenuItem(value: _FolderAction.rename, child: Text('Rename')),
        const NxMenuItem(
          value: _FolderAction.move,
          child: Text('Move to folder'),
        ),
        const NxMenuItem(
          value: _FolderAction.delete,
          destructive: true,
          child: Text('Delete'),
        ),
      ],
    );
    if (action == null || !context.mounted) return;
    final folders = ref.read(noteFoldersProvider.notifier);
    switch (action) {
      case _FolderAction.newNote:
        ref.read(expandedNoteFoldersProvider.notifier).expandAll([folder.id]);
        await createNote(context, ref, folderId: folder.id);
      case _FolderAction.newFolder:
        final name = await promptForName(context, title: 'New folder');
        if (name == null || !context.mounted) return;
        await guardFolderDepth(
          context,
          () => folders.create(name, parentId: folder.id),
        );
        ref.read(expandedNoteFoldersProvider.notifier).expandAll([folder.id]);
      case _FolderAction.rename:
        final name = await promptForName(
          context,
          title: 'Rename folder',
          initial: folder.name,
        );
        if (name != null) await folders.rename(folder, name);
      case _FolderAction.move:
        final dest = await pickFolder(
          context,
          ref,
          exclude: folders.subtree(folder.id),
        );
        if (dest == null || !context.mounted) return;
        await guardFolderDepth(
          context,
          () => folders.move(folder, dest.folderId),
        );
      case _FolderAction.delete:
        await deleteFolderWithUndo(context, ref, folder);
    }
  }
}

enum _NoteAction { move, duplicate, delete }

class _NoteRow extends ConsumerWidget {
  const _NoteRow({
    required this.note,
    required this.depth,
    required this.selected,
    this.onOpened,
  });

  final Note note;
  final int depth;
  final bool selected;
  final VoidCallback? onOpened;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final row = _TreeRow(
      // Notes sit under the folder chevron column.
      depth: depth + 1,
      selected: selected,
      leading: Icon(
        Icons.description_outlined,
        size: 15,
        color: selected ? kColorAccentText : c.textLow,
      ),
      label: note.displayTitle,
      onTap: () {
        ref.read(selectedNoteProvider.notifier).select(note.id);
        onOpened?.call();
      },
      onMenu: (pos) => _menu(context, ref, pos),
    );
    if (!_dragEnabled) return row;
    return Draggable<_Drag>(
      data: (id: note.id, isFolder: false),
      feedback: _DragFeedback(
        label: note.displayTitle,
        icon: Icons.description_outlined,
      ),
      childWhenDragging: Opacity(opacity: 0.4, child: row),
      child: row,
    );
  }

  Future<void> _menu(BuildContext context, WidgetRef ref, Offset pos) async {
    final action = await showMenu<_NoteAction>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
      items: const [
        NxMenuItem(value: _NoteAction.move, child: Text('Move to folder')),
        NxMenuItem(value: _NoteAction.duplicate, child: Text('Duplicate')),
        NxMenuItem(
          value: _NoteAction.delete,
          destructive: true,
          child: Text('Delete'),
        ),
      ],
    );
    if (action == null || !context.mounted) return;
    await runNoteAction(context, ref, note, action.name);
  }
}

/// Note actions shared by the tree menu and the editor `⋯` menu:
/// `move`, `duplicate`, `delete`.
Future<void> runNoteAction(
  BuildContext context,
  WidgetRef ref,
  Note note,
  String action,
) async {
  final notes = ref.read(notesStateProvider.notifier);
  switch (action) {
    case 'move':
      final dest = await pickFolder(context, ref);
      if (dest == null) return;
      await notes.moveToFolder(note.id, dest.folderId);
      if (dest.folderId case final f?) {
        ref.read(expandedNoteFoldersProvider.notifier).expandAll([f]);
      }
    case 'duplicate':
      final copy = await notes.duplicate(note.id);
      ref.read(selectedNoteProvider.notifier).select(copy.id);
    case 'delete':
      await deleteNoteWithUndo(context, ref, note);
  }
}

class _DragFeedback extends StatelessWidget {
  const _DragFeedback({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Material(
      color: c.bg2,
      borderRadius: kRadiusDefault,
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kSpaceMd, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: c.textMedium),
            const SizedBox(width: 6),
            Text(label, style: nxSecondary().copyWith(color: c.textHigh)),
          ],
        ),
      ),
    );
  }
}
