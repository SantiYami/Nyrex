// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Tag selector (`docs/modules/vault.md` §3.4) and tag pill.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/vault/domain/entities/vault_tag.dart';
import 'package:nyrex/modules/vault/presentation/providers/vault_providers.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';

/// Tag pill: bg-1, border, `text-2`, color dot.
class VaultTagPill extends StatelessWidget {
  const VaultTagPill({super.key, required this.tag});

  final VaultTag tag;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kSpaceSm,
        vertical: kSpaceXs,
      ),
      decoration: BoxDecoration(
        color: c.bg1,
        borderRadius: kRadiusDefault,
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          NxTagDot(colorIndex: tag.colorIndex),
          const SizedBox(width: kSpaceXs),
          Text(tag.name, style: nxCaption().copyWith(color: c.textMedium)),
        ],
      ),
    );
  }
}

/// Opens the selector; returns the new tag ids, or null if dismissed.
Future<List<String>?> showVaultTagSelector(
  BuildContext context, {
  required List<String> selectedIds,
}) => showDialog<List<String>>(
  context: context,
  builder: (_) => _VaultTagSelector(initial: selectedIds),
);

class _VaultTagSelector extends ConsumerStatefulWidget {
  const _VaultTagSelector({required this.initial});

  final List<String> initial;

  @override
  ConsumerState<_VaultTagSelector> createState() => _VaultTagSelectorState();
}

class _VaultTagSelectorState extends ConsumerState<_VaultTagSelector> {
  late final Set<String> _selected = {...widget.initial};
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _input.text.trim();
    if (name.isEmpty) return;
    final tag = await ref.read(vaultTagsProvider.notifier).create(name);
    if (!mounted) return;
    setState(() {
      _selected.add(tag.id);
      _input.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    // Discard when the Workspace locks (vault.md §4).
    ref.listen(workspaceLockStateProvider, (_, key) {
      if (key == null) Navigator.of(context).maybePop();
    });
    final tags = ref.watch(vaultTagsProvider).value ?? const <VaultTag>[];

    return Dialog(
      backgroundColor: c.bg1,
      shape: const RoundedRectangleBorder(borderRadius: kRadiusLg),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320, maxHeight: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(kSpaceLg),
              child: Text('Tags', style: nxH2().copyWith(color: c.textHigh)),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                // Keep rows (and their selection highlight) off the edges.
                padding: const EdgeInsets.symmetric(horizontal: kSpaceMd),
                itemCount: tags.length,
                separatorBuilder: (_, _) => const SizedBox(height: kSpaceXs),
                itemBuilder: (context, i) {
                  final tag = tags[i];
                  final selected = _selected.contains(tag.id);
                  return CheckboxListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: kSpaceSm,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: kRadiusDefault,
                    ),
                    tileColor: c.bg1,
                    selectedTileColor: kColorPrimarySoft,
                    selected: selected,
                    value: selected,
                    onChanged: (on) => setState(() {
                      on == true
                          ? _selected.add(tag.id)
                          : _selected.remove(tag.id);
                    }),
                    secondary: TagColorButton(tag: tag),
                    title: Text(
                      tag.name,
                      style: nxBody().copyWith(color: c.textHigh),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(kSpaceMd),
              child: TextField(
                controller: _input,
                decoration: const InputDecoration(
                  hintText: 'Type to create…',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: kRadiusDefault),
                ),
                onSubmitted: (_) => _create(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kSpaceMd,
                0,
                kSpaceMd,
                kSpaceMd,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: kSpaceSm),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, [
                      for (final t in tags)
                        if (_selected.contains(t.id)) t.id,
                    ]),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Color dot that opens the palette to recolor the tag ("color editable via
/// the dot").
class TagColorButton extends ConsumerWidget {
  const TagColorButton({super.key, required this.tag});

  final VaultTag tag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<int>(
      tooltip: 'Change color',
      onSelected: (i) => ref.read(vaultTagsProvider.notifier).recolor(tag, i),
      itemBuilder: (_) => [
        for (var i = 0; i < kTagPalette.length; i++)
          NxMenuItem(
            value: i,
            child: NxTagDot(colorIndex: i, size: 16),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.all(kSpaceXs),
        child: NxTagDot(colorIndex: tag.colorIndex, size: 12),
      ),
    );
  }
}
