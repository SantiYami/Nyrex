// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NotesSidebar — header, search (palette), `+ New note`, folder/note tree
/// (S3.2) and the TAGS filter (S3.3, D-028).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/domain/entities/note_tag.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_actions.dart';
import 'package:nyrex/modules/notes/presentation/widgets/notes_tree.dart';

class NotesSidebar extends ConsumerWidget {
  const NotesSidebar({super.key, this.onSearchTap, this.onNewNoteTap});

  final VoidCallback? onSearchTap;
  final VoidCallback? onNewNoteTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    final l10n = AppLocalizations.of(context);
    final notes = ref.watch(notesStateProvider).value ?? const <Note>[];
    final tags = ref.watch(noteTagsProvider).value ?? const <NoteTag>[];
    final tagFilter = ref.watch(notesTagFilterProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'NOTES',
                    style: nxSecondary().copyWith(
                      color: c.textHigh,
                      fontWeight: kWeightSemiBold,
                    ),
                  ),
                  const SizedBox(width: kSpaceSm),
                  Text(
                    notes.length.toString().padLeft(2, '0'),
                    style: nxMonoCap().copyWith(color: c.textLow),
                  ),
                  const Spacer(),
                  SizedBox.square(
                    dimension: 24,
                    child: IconButton(
                      tooltip: 'Import Markdown',
                      padding: EdgeInsets.zero,
                      iconSize: 16,
                      icon: Icon(
                        Icons.file_upload_outlined,
                        color: c.textMedium,
                      ),
                      onPressed: () => importMarkdown(context, ref),
                    ),
                  ),
                  SizedBox.square(
                    dimension: 24,
                    child: IconButton(
                      tooltip: 'New folder',
                      padding: EdgeInsets.zero,
                      iconSize: 16,
                      icon: Icon(
                        Icons.create_new_folder_outlined,
                        color: c.textMedium,
                      ),
                      onPressed: () => _newFolder(context, ref),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: kSpaceLg),
              NxSearchBar(onTap: onSearchTap),
              const SizedBox(height: kSpaceMd),
              NxButton(
                label: l10n.actionNewNote,
                variant: NxButtonVariant.secondary,
                onPressed: onNewNoteTap,
              ),
            ],
          ),
        ),
        const Expanded(child: NotesTree()),
        Divider(height: 1, color: c.divider),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(
              horizontal: kSpaceSm,
              vertical: kSpaceSm,
            ),
            children: [
              NxNavGroup(
                title: l10n.navTags,
                items: [
                  for (final tag in tags)
                    NxNavItem(
                      label: tag.name,
                      leading: NxTagDot(colorIndex: tag.colorIndex),
                      isActive: tagFilter == tag.id,
                      onTap: () => ref
                          .read(notesTagFilterProvider.notifier)
                          .set(tagFilter == tag.id ? null : tag.id),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${notes.where((n) => n.tagIds.contains(tag.id)).length}',
                            style: nxMonoCap().copyWith(color: c.textLow),
                          ),
                          _TagMenu(tag: tag),
                        ],
                      ),
                    ),
                ],
              ),
              if (tags.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kSpaceSm,
                    vertical: kSpaceXs,
                  ),
                  child: Text(
                    'Add tags from a note.',
                    style: nxSecondary().copyWith(color: c.textLow),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _newFolder(BuildContext context, WidgetRef ref) async {
    final name = await promptForName(context, title: 'New folder');
    if (name == null) return;
    await ref.read(noteFoldersProvider.notifier).create(name);
  }
}

enum _TagAction { rename, recolor, delete }

/// Tag management (D-028): rename, next color, delete with confirmation.
class _TagMenu extends ConsumerWidget {
  const _TagMenu({required this.tag});

  final NoteTag tag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = NxColors.of(context);
    return PopupMenuButton<_TagAction>(
      tooltip: 'Tag options',
      iconSize: 14,
      icon: Icon(Icons.more_vert, size: 14, color: c.textLow),
      onSelected: (action) async {
        final tags = ref.read(noteTagsProvider.notifier);
        switch (action) {
          case _TagAction.rename:
            final name = await promptForName(
              context,
              title: 'Rename tag',
              initial: tag.name,
            );
            if (name != null) await tags.rename(tag, name);
          case _TagAction.recolor:
            await tags.recolor(tag, (tag.colorIndex + 1) % kTagPalette.length);
          case _TagAction.delete:
            final n = (ref.read(notesStateProvider).value ?? const <Note>[])
                .where((note) => note.tagIds.contains(tag.id))
                .length;
            final ok = await confirmAction(
              context,
              title: 'Delete tag "${tag.name}"?',
              message: n == 0
                  ? 'No note uses this tag.'
                  : 'It will be removed from $n ${n == 1 ? 'note' : 'notes'}.',
              confirmLabel: 'Delete',
            );
            if (!ok) return;
            await tags.delete(tag.id);
            if (ref.read(notesTagFilterProvider) == tag.id) {
              ref.read(notesTagFilterProvider.notifier).set(null);
            }
        }
      },
      itemBuilder: (_) => const [
        NxMenuItem(value: _TagAction.rename, child: Text('Rename')),
        NxMenuItem(value: _TagAction.recolor, child: Text('Next color')),
        NxMenuItem(
          value: _TagAction.delete,
          destructive: true,
          child: Text('Delete'),
        ),
      ],
    );
  }
}
