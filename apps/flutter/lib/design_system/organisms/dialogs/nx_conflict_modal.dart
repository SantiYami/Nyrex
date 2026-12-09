// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxConflictModal — one sync conflict (D-042, `design/components.md`).
///
/// Presentational only: the caller applies the choice.
library;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';

/// One side of a conflict as shown in the modal.
@immutable
class NxConflictVersion {
  const NxConflictVersion({required this.updatedAt, required this.deleted});

  final DateTime updatedAt;
  final bool deleted;
}

/// The user's answer. `applyToRest` is only true when [remaining] > 0.
typedef NxConflictChoice = ({bool keepLocal, bool applyToRest});

/// Returns `null` when the modal is closed without choosing (postponed).
Future<NxConflictChoice?> showNxConflictModal(
  BuildContext context, {
  required String module,
  required String title,
  required NxConflictVersion local,
  required NxConflictVersion remote,
  int remaining = 0,
}) => showDialog<NxConflictChoice>(
  context: context,
  builder: (_) => NxConflictModal(
    module: module,
    title: title,
    local: local,
    remote: remote,
    remaining: remaining,
  ),
);

class NxConflictModal extends StatefulWidget {
  const NxConflictModal({
    super.key,
    required this.module,
    required this.title,
    required this.local,
    required this.remote,
    this.remaining = 0,
  });

  final String module;
  final String title;
  final NxConflictVersion local;
  final NxConflictVersion remote;

  /// Conflicts still pending after this one.
  final int remaining;

  @override
  State<NxConflictModal> createState() => _NxConflictModalState();
}

class _NxConflictModalState extends State<NxConflictModal> {
  bool _applyToRest = false;

  void _choose(bool keepLocal) => Navigator.of(
    context,
  ).pop<NxConflictChoice>((keepLocal: keepLocal, applyToRest: _applyToRest));

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(kSpaceXl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.sync_problem, color: kColorWarning),
                  const SizedBox(width: kSpaceMd),
                  Expanded(
                    child: Text(
                      "There's a change on another device. "
                      'What do you want to keep?',
                      style: nxH2().copyWith(color: c.textHigh),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: kSpaceLg),
              Text(
                widget.module.toUpperCase(),
                style: nxMonoCap().copyWith(color: c.textLow),
              ),
              const SizedBox(height: kSpaceXs),
              Text(
                widget.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: nxBody().copyWith(color: c.textHigh),
              ),
              const SizedBox(height: kSpaceLg),
              _VersionLine(label: 'This device', version: widget.local),
              const SizedBox(height: kSpaceSm),
              _VersionLine(label: 'Other device', version: widget.remote),
              if (widget.remaining > 0) ...[
                const SizedBox(height: kSpaceLg),
                CheckboxListTile(
                  value: _applyToRest,
                  onChanged: (v) => setState(() => _applyToRest = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    'Apply to the remaining ${widget.remaining}',
                    style: nxSecondary().copyWith(color: c.textMedium),
                  ),
                ),
              ],
              const SizedBox(height: kSpaceXl),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: kSpaceMd,
                runSpacing: kSpaceSm,
                children: [
                  NxButton(
                    label: 'Keep local',
                    variant: NxButtonVariant.secondary,
                    onPressed: () => _choose(true),
                  ),
                  NxButton(
                    label: 'Use remote',
                    onPressed: () => _choose(false),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VersionLine extends StatelessWidget {
  const _VersionLine({required this.label, required this.version});

  final String label;
  final NxConflictVersion version;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final text = version.deleted ? 'Deleted' : _time(version.updatedAt);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kSpaceMd,
        vertical: kSpaceSm,
      ),
      decoration: BoxDecoration(
        color: c.bg2,
        borderRadius: kRadiusDefault,
        border: Border.all(color: c.divider),
      ),
      child: Text(
        '$label · $text',
        style: nxMonoSm().copyWith(
          color: version.deleted ? kColorError : c.textMedium,
        ),
      ),
    );
  }

  static String _time(DateTime t) {
    final local = t.toLocal();
    final now = DateTime.now();
    final sameDay =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    return sameDay
        ? DateFormat('HH:mm').format(local)
        : DateFormat('MMM d, HH:mm').format(local);
  }
}
