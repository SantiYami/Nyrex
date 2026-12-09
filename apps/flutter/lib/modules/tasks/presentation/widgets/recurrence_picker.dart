// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Recurrence picker (§3.5): preset chips · custom (`Repeat every [n]
/// [unit]`, weekday chips, ends) · `Adjust for weekends` · live preview of
/// the next 3 dates.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/tasks/domain/entities/recurrence_rule.dart';
import 'package:nyrex/modules/tasks/domain/recurrence.dart';
import 'package:nyrex/modules/tasks/domain/task_dates.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

/// Result of the picker: a rule, or `remove` to clear it.
typedef RecurrenceChoice = ({RecurrenceRule? rule});

/// `null` when cancelled.
Future<RecurrenceChoice?> showRecurrencePicker(
  BuildContext context, {
  RecurrenceRule? initial,
  required DateTime start,
}) => showDialog<RecurrenceChoice>(
  context: context,
  builder: (_) => _RecurrencePicker(initial: initial, start: start),
);

class _RecurrencePicker extends ConsumerStatefulWidget {
  const _RecurrencePicker({required this.initial, required this.start});

  final RecurrenceRule? initial;
  final DateTime start;

  @override
  ConsumerState<_RecurrencePicker> createState() => _RecurrencePickerState();
}

class _RecurrencePickerState extends ConsumerState<_RecurrencePicker> {
  late RecurrenceRule _rule =
      widget.initial ??
      RecurrenceRule.weekly.copyWith(byWeekday: {widget.start.weekday});
  late final _interval = TextEditingController(text: '${_rule.interval}');
  late final _count = TextEditingController(text: '${_rule.endCount ?? 10}');

  @override
  void dispose() {
    _interval.dispose();
    _count.dispose();
    super.dispose();
  }

  void _set(RecurrenceRule r) => setState(() => _rule = r);

  void _preset(RecurrenceRule p) {
    _interval.text = '${p.interval}';
    _set(
      _rule.copyWith(
        freq: p.freq,
        interval: p.interval,
        byWeekday: p.freq == RecurrenceFreq.weekly && p.byWeekday.isEmpty
            ? {widget.start.weekday}
            : p.byWeekday,
        anchorDay: () => null,
      ),
    );
  }

  Future<void> _pickEndDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _rule.endDate ?? widget.start.add(const Duration(days: 30)),
      firstDate: widget.start,
      lastDate: DateTime(widget.start.year + 20),
    );
    if (d != null) {
      _set(_rule.copyWith(endKind: RecurrenceEndKind.on, endDate: () => d));
    }
  }

  @override
  Widget build(BuildContext context) {
    // Nothing decrypted stays open after a lock (security.md §4).
    ref.listen(workspaceLockStateProvider, (_, key) {
      if (key == null) Navigator.of(context).maybePop();
    });
    final c = NxColors.of(context);
    final preset = _rule.presetLabel;
    final preview = previewOccurrences(_rule, widget.start);
    final now = DateTime.now();

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: kSpaceLg, bottom: kSpaceSm),
      child: Text(text, style: nxMonoCap().copyWith(color: c.textLow)),
    );

    return AlertDialog(
      title: const Text('Repeat'),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: kSpaceSm,
                runSpacing: kSpaceSm,
                children: [
                  for (final e in RecurrenceRule.presets.entries)
                    ChoiceChip(
                      label: Text(e.key),
                      selected: preset == e.key,
                      onSelected: (_) => _preset(e.value),
                    ),
                ],
              ),
              label('CUSTOM'),
              Row(
                children: [
                  Text(
                    'Repeat every',
                    style: nxBody().copyWith(color: c.textMedium),
                  ),
                  const SizedBox(width: kSpaceSm),
                  SizedBox(
                    width: 52,
                    child: TextField(
                      key: const Key('recurrence-interval'),
                      controller: _interval,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(isDense: true),
                      onChanged: (v) {
                        final n = int.tryParse(v);
                        if (n != null && n >= 1 && n <= 999) {
                          _set(_rule.copyWith(interval: n));
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: kSpaceSm),
                  DropdownButton<RecurrenceFreq>(
                    mouseCursor: kNxClickable,
                    dropdownMenuItemMouseCursor: kNxClickable,
                    value: _rule.freq,
                    isDense: true,
                    items: [
                      for (final f in RecurrenceFreq.values)
                        DropdownMenuItem(
                          value: f,
                          child: Text(switch (f) {
                            RecurrenceFreq.daily => 'days',
                            RecurrenceFreq.weekly => 'weeks',
                            RecurrenceFreq.monthly => 'months',
                            RecurrenceFreq.yearly => 'years',
                          }),
                        ),
                    ],
                    onChanged: (f) => _set(
                      _rule.copyWith(
                        freq: f,
                        byWeekday: f == RecurrenceFreq.weekly
                            ? {widget.start.weekday}
                            : const {},
                        anchorDay: () => null,
                      ),
                    ),
                  ),
                ],
              ),
              if (_rule.freq == RecurrenceFreq.weekly) ...[
                const SizedBox(height: kSpaceMd),
                Wrap(
                  spacing: kSpaceXs,
                  children: [
                    for (var d = 1; d <= 7; d++)
                      FilterChip(
                        label: Text(weekdayShort(d)),
                        selected: _rule.byWeekday.contains(d),
                        showCheckmark: false,
                        onSelected: (on) {
                          final days = {..._rule.byWeekday};
                          on ? days.add(d) : days.remove(d);
                          if (days.isNotEmpty) {
                            _set(_rule.copyWith(byWeekday: days));
                          }
                        },
                      ),
                  ],
                ),
              ],
              label('ENDS'),
              RadioGroup<RecurrenceEndKind>(
                groupValue: _rule.endKind,
                onChanged: (k) {
                  if (k == null) return;
                  if (k == RecurrenceEndKind.on) {
                    _pickEndDate();
                    return;
                  }
                  _set(
                    _rule.copyWith(
                      endKind: k,
                      endCount: () => k == RecurrenceEndKind.after
                          ? int.tryParse(_count.text) ?? 10
                          : null,
                    ),
                  );
                },
                child: Column(
                  children: [
                    const RadioListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: RecurrenceEndKind.never,
                      title: Text('Never'),
                    ),
                    RadioListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: RecurrenceEndKind.after,
                      title: Row(
                        children: [
                          const Text('After'),
                          const SizedBox(width: kSpaceSm),
                          SizedBox(
                            width: 52,
                            child: TextField(
                              controller: _count,
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              decoration: const InputDecoration(isDense: true),
                              onChanged: (v) {
                                final n = int.tryParse(v);
                                if (n != null && n >= 1) {
                                  _set(
                                    _rule.copyWith(
                                      endKind: RecurrenceEndKind.after,
                                      endCount: () => n,
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: kSpaceSm),
                          const Text('times'),
                        ],
                      ),
                    ),
                    RadioListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: RecurrenceEndKind.on,
                      title: Text(
                        _rule.endDate == null
                            ? 'On a date…'
                            : 'On ${formatShortDate(_rule.endDate!, now)}',
                      ),
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('Adjust for weekends'),
                subtitle: const Text(
                  'Move to Monday when it falls on a weekend',
                ),
                value: _rule.adjustWeekends,
                onChanged: (v) => _set(_rule.copyWith(adjustWeekends: v)),
              ),
              const SizedBox(height: kSpaceSm),
              Text(
                preview.isEmpty
                    ? 'No more occurrences'
                    : 'Next ${preview.length}: '
                          '${preview.map((d) => formatShortDate(d, widget.start)).join(' · ')}',
                key: const Key('recurrence-preview'),
                style: nxSecondary().copyWith(color: kColorConfirmation),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.initial != null)
          NxButton(
            label: 'Remove',
            variant: NxButtonVariant.ghost,
            size: NxButtonSize.sm,
            onPressed: () => Navigator.pop(context, (rule: null)),
          ),
        NxButton(
          label: 'Cancel',
          variant: NxButtonVariant.ghost,
          size: NxButtonSize.sm,
          onPressed: () => Navigator.pop(context),
        ),
        NxButton(
          label: 'Save',
          size: NxButtonSize.sm,
          onPressed: () => Navigator.pop(context, (rule: _rule)),
        ),
      ],
    );
  }
}
