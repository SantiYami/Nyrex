// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Version history panel (S3.5, D-031): snapshot list, line diff against the
/// current content, Restore.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/notes/domain/entities/note.dart';
import 'package:nyrex/modules/notes/domain/entities/note_version.dart';
import 'package:nyrex/modules/notes/domain/line_diff.dart';
import 'package:nyrex/modules/notes/presentation/providers/notes_provider.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

/// "just now", "5m ago", "3h ago", "2d ago", then the date.
String relativeTime(DateTime t, {DateTime? now}) {
  final d = (now ?? DateTime.now()).difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes}m ago';
  if (d.inDays < 1) return '${d.inHours}h ago';
  if (d.inDays < 7) return '${d.inDays}d ago';
  final local = t.toLocal();
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}

class NoteHistoryPanel extends ConsumerStatefulWidget {
  const NoteHistoryPanel({
    super.key,
    required this.note,
    required this.onRestored,
    required this.onClose,
  });

  final Note note;

  /// The editor reloads its fields from the restored note.
  final ValueChanged<Note> onRestored;
  final VoidCallback onClose;

  static const double width = 340;

  @override
  ConsumerState<NoteHistoryPanel> createState() => _NoteHistoryPanelState();
}

class _NoteHistoryPanelState extends ConsumerState<NoteHistoryPanel> {
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final versions = ref.watch(noteVersionsProvider(widget.note.id));
    final list = versions.value ?? const <NoteVersion>[];
    final selected = list.where((v) => v.id == _selectedId).firstOrNull;

    return Container(
      width: NoteHistoryPanel.width,
      decoration: BoxDecoration(
        color: c.bg1,
        border: Border(left: BorderSide(color: c.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kSpaceLg,
              kSpaceMd,
              kSpaceSm,
              kSpaceMd,
            ),
            child: Row(
              children: [
                Text(
                  'HISTORY',
                  style: nxMonoCap().copyWith(
                    color: c.textLow,
                    fontWeight: kWeightSemiBold,
                  ),
                ),
                const SizedBox(width: kSpaceSm),
                Text(
                  '${list.length}',
                  style: nxMonoCap().copyWith(color: c.textLow),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Close history',
                  iconSize: 16,
                  icon: Icon(Icons.close, color: c.textMedium),
                  onPressed: widget.onClose,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: c.divider),
          if (versions.isLoading && list.isEmpty)
            const Padding(
              padding: EdgeInsets.all(kSpaceLg),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.all(kSpaceLg),
              child: Text(
                'No snapshots yet. One is kept at most every 5 minutes while you edit.',
                style: nxSecondary().copyWith(color: c.textLow),
              ),
            )
          else ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(kSpaceSm),
                children: [
                  for (final v in list)
                    Material(
                      color: v.id == _selectedId
                          ? kColorPrimaryMuted
                          : Colors.transparent,
                      borderRadius: kRadiusDefault,
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          mouseCursor: kNxClickable,
                          borderRadius: kRadiusDefault,
                          onTap: () => setState(() => _selectedId = v.id),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: kSpaceMd,
                              vertical: kSpaceSm,
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.history, size: 14, color: c.textLow),
                                const SizedBox(width: kSpaceSm),
                                Expanded(
                                  child: Text(
                                    v.title.trim().isEmpty
                                        ? 'Untitled'
                                        : v.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: nxSecondary().copyWith(
                                      color: v.id == _selectedId
                                          ? kColorAccentText
                                          : c.textMedium,
                                    ),
                                  ),
                                ),
                                Text(
                                  relativeTime(v.createdAt),
                                  style: nxMonoSm().copyWith(color: c.textLow),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Divider(height: 1, color: c.divider),
            Expanded(
              child: selected == null
                  ? Padding(
                      padding: const EdgeInsets.all(kSpaceLg),
                      child: Text(
                        'Select a snapshot to compare it with the current note.',
                        style: nxSecondary().copyWith(color: c.textLow),
                      ),
                    )
                  : _DiffView(version: selected, current: widget.note),
            ),
            if (selected != null)
              Padding(
                padding: const EdgeInsets.all(kSpaceMd),
                child: NxButton(
                  label: 'Restore this version',
                  icon: Icons.restore,
                  onPressed: () => _restore(selected),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _restore(NoteVersion version) async {
    final restored = await ref
        .read(notesStateProvider.notifier)
        .restoreVersion(widget.note, version);
    ref.invalidate(noteVersionsProvider(widget.note.id));
    if (!mounted) return;
    setState(() => _selectedId = null);
    widget.onRestored(restored);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Restored the version from ${relativeTime(version.createdAt)}.',
          ),
        ),
      );
  }
}

/// Snapshot → current: added lines teal, removed red (D-031).
class _DiffView extends StatelessWidget {
  const _DiffView({required this.version, required this.current});

  final NoteVersion version;
  final Note current;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final before = '# ${version.title}\n${version.content}';
    final after = '# ${current.title}\n${current.content}';
    final lines = diffLines(before, after);
    final changed = lines.any((l) => l.kind != DiffKind.same);
    if (!changed) {
      return Padding(
        padding: const EdgeInsets.all(kSpaceLg),
        child: Text(
          'Same as the current note.',
          style: nxSecondary().copyWith(color: c.textLow),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(kSpaceMd),
      children: [
        for (final l in lines)
          Container(
            color: switch (l.kind) {
              DiffKind.added => kColorConfirmation.withValues(alpha: 0.10),
              DiffKind.removed => kColorError.withValues(alpha: 0.10),
              DiffKind.same => null,
            },
            padding: const EdgeInsets.symmetric(
              horizontal: kSpaceXs,
              vertical: 1,
            ),
            child: Text(
              '${switch (l.kind) {
                DiffKind.added => '+',
                DiffKind.removed => '-',
                DiffKind.same => ' ',
              }} ${l.text}',
              style: nxMono().copyWith(
                color: switch (l.kind) {
                  DiffKind.added => kColorConfirmation,
                  DiffKind.removed => kColorError,
                  DiffKind.same => c.textLow,
                },
              ),
            ),
          ),
      ],
    );
  }
}
