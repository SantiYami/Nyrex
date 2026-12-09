// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// Small shared pieces of the Finance UI: icons, semantic colors, the flash
/// on save, overlay shells and pickers.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nyrex/core/security/presentation/providers/workspace_lock_provider.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/modules/finance/domain/entities/finance_entities.dart';
import 'package:nyrex/modules/finance/domain/finance_calc.dart';
import 'package:nyrex/modules/finance/domain/money.dart';
import 'package:nyrex/modules/finance/presentation/providers/finance_providers.dart';
import 'package:nyrex/modules/tasks/domain/task_dates.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

/// Stroke icons for category keys (D-018: no emojis).
IconData categoryIcon(String key) => switch (key) {
  'home' => Icons.home_outlined,
  'food' => Icons.restaurant_outlined,
  'transport' => Icons.directions_car_outlined,
  'saas' => Icons.cloud_outlined,
  'entertainment' => Icons.movie_outlined,
  'health' => Icons.favorite_border,
  'salary' => Icons.payments_outlined,
  'debt' => Icons.credit_card_outlined,
  'savings' => Icons.savings_outlined,
  _ => Icons.category_outlined,
};

IconData debtIcon(DebtKind k) => switch (k) {
  DebtKind.creditCard => Icons.credit_card_outlined,
  DebtKind.bankLoan => Icons.account_balance_outlined,
  DebtKind.personalLoan => Icons.handshake_outlined,
};

Color levelColor(ProgressLevel l) => switch (l) {
  ProgressLevel.ok => kColorSuccess,
  ProgressLevel.warning => kColorWarning,
  ProgressLevel.over => kColorError,
};

Color healthColor(BudgetHealth h) => switch (h) {
  BudgetHealth.healthy => kColorSuccess,
  BudgetHealth.tight => kColorWarning,
  BudgetHealth.deficit => kColorError,
};

/// `value / total` as a 0..1 progress fraction for bars (UI only).
double fraction(int value, int total) =>
    total <= 0 ? (value > 0 ? 1 : 0) : (value / total).clamp(0.0, 1.0);

String money(int minor, String currency, {bool signed = false}) =>
    formatMinor(minor, currency, signed: signed);

/// `May 7` (`May 7, 2025` outside the current year).
String shortDate(DateTime d, DateTime now) => formatShortDate(d, now);

/// Period label: `May 1 – May 31`.
String periodLabel(Budget b, DateTime now) =>
    '${shortDate(b.startDate, now)} – ${shortDate(b.endDate, now)}';

/// `Housing · Monthly` / `Food · Weekly · $50` (D-038).
String itemRule(ItemSpec spec, String currency, String? categoryName) {
  final parts = [
    ?categoryName,
    spec.frequency.label,
    if (spec.frequency == ItemFrequency.weekly)
      formatMinor(spec.plannedAmount, currency, compact: true),
    if (spec.dueDay != null) 'day ${spec.dueDay}',
  ];
  return parts.join(' · ');
}

/// Background flash in teal for 300 ms when one of [ids] was just saved
/// (§3.4 feedback).
class FinanceFlashBox extends ConsumerStatefulWidget {
  const FinanceFlashBox({super.key, required this.ids, required this.child});

  final Set<String> ids;
  final Widget child;

  @override
  ConsumerState<FinanceFlashBox> createState() => _FinanceFlashBoxState();
}

class _FinanceFlashBoxState extends ConsumerState<FinanceFlashBox> {
  bool _on = false;

  @override
  Widget build(BuildContext context) {
    ref.listen(financeFlashProvider, (_, next) {
      if (!next.ids.any(widget.ids.contains)) return;
      setState(() => _on = true);
      Future<void>.delayed(const Duration(milliseconds: 300), () {
        if (mounted) setState(() => _on = false);
      });
    });
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: _on
            ? kColorConfirmation.withValues(alpha: 0.18)
            : Colors.transparent,
        borderRadius: kRadiusSm,
      ),
      child: widget.child,
    );
  }
}

/// Dialog on wide screens, 90vh bottom sheet below 600 px (§3.4). Closes
/// itself when the workspace locks.
Future<T?> showFinanceOverlay<T>(
  BuildContext context, {
  required Widget Function(BuildContext) builder,
  double maxWidth = 480,
}) {
  final width = MediaQuery.sizeOf(context).width;
  Widget wrap(BuildContext ctx) => _LockClose(child: builder(ctx));
  if (width < kBreakpointCompact) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: NxColors.of(context).bg1,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.9,
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: wrap(ctx),
        ),
      ),
    );
  }
  return showDialog<T>(
    context: context,
    barrierColor: Colors.black54,
    builder: (ctx) => Dialog(
      backgroundColor: NxColors.of(ctx).bg1,
      insetPadding: const EdgeInsets.all(kSpaceXl),
      shape: RoundedRectangleBorder(
        borderRadius: kRadiusMd,
        side: BorderSide(color: NxColors.of(ctx).border),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.9,
        ),
        child: wrap(ctx),
      ),
    ),
  );
}

class _LockClose extends ConsumerWidget {
  const _LockClose({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(workspaceLockStateProvider, (_, key) {
      if (key == null) Navigator.of(context).maybePop();
    });
    return child;
  }
}

/// Overlay header: title + close button.
class FinanceOverlayHeader extends StatelessWidget {
  const FinanceOverlayHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(kSpaceXl, kSpaceLg, kSpaceSm, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: nxH3().copyWith(color: c.textHigh),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ?trailing,
          IconButton(
            tooltip: 'Close',
            icon: Icon(Icons.close, size: 18, color: c.textMedium),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}

/// Uppercase mono caption used as a field label.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: kSpaceXs),
    child: Text(
      text.toUpperCase(),
      style: nxMonoCap().copyWith(color: NxColors.of(context).textLow),
    ),
  );
}

/// Compact bordered text field used by the Finance forms.
class FinanceField extends StatelessWidget {
  const FinanceField({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.prefix,
    this.suffix,
    this.numeric = false,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.maxLines = 1,
    this.fieldKey,
    this.errorText,
  });

  final TextEditingController controller;
  final String? label;
  final String? hint;
  final String? prefix;
  final String? suffix;
  final bool numeric;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final int maxLines;
  final Key? fieldKey;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) FieldLabel(label!),
        TextField(
          key: fieldKey,
          controller: controller,
          autofocus: autofocus,
          maxLines: maxLines,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          keyboardType: numeric
              ? const TextInputType.numberWithOptions(decimal: true)
              : null,
          style: (numeric ? nxMono() : nxBody()).copyWith(
            color: c.textHigh,
            fontSize: 13,
          ),
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            errorText: errorText,
            prefixText: prefix,
            suffixText: suffix,
            hintStyle: nxBody().copyWith(color: c.textLow),
            filled: true,
            fillColor: c.bg0,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: kSpaceMd,
              vertical: kSpaceMd,
            ),
            border: OutlineInputBorder(
              borderRadius: kRadiusDefault,
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: kRadiusDefault,
              borderSide: BorderSide(color: c.border),
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: kRadiusDefault,
              borderSide: BorderSide(color: kColorPrimary),
            ),
          ),
        ),
      ],
    );
  }
}

/// Bordered dropdown matching [FinanceField].
class FinanceDropdown<T> extends StatelessWidget {
  const FinanceDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.label,
  });

  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) FieldLabel(label!),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: kSpaceMd),
          decoration: BoxDecoration(
            color: c.bg0,
            borderRadius: kRadiusDefault,
            border: Border.all(color: c.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              mouseCursor: kNxClickable,
              dropdownMenuItemMouseCursor: kNxClickable,
              value: value,
              isExpanded: true,
              isDense: true,
              dropdownColor: c.bg1,
              padding: const EdgeInsets.symmetric(vertical: kSpaceMd),
              style: nxBody().copyWith(color: c.textHigh, fontSize: 13),
              items: [
                for (final (v, label) in items)
                  DropdownMenuItem(
                    value: v,
                    child: Text(label, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) {
                if (v is T) onChanged(v);
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Date field opening the platform date picker.
class FinanceDateField extends StatelessWidget {
  const FinanceDateField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.now,
  });

  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final String? label;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) FieldLabel(label!),
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            mouseCursor: kNxClickable,
            borderRadius: kRadiusDefault,
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: value,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) onChanged(picked);
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(kSpaceMd),
              decoration: BoxDecoration(
                color: c.bg0,
                borderRadius: kRadiusDefault,
                border: Border.all(color: c.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.event_outlined, size: 14, color: c.textMedium),
                  const SizedBox(width: kSpaceSm),
                  Expanded(
                    child: Text(
                      formatAbsolute(value, null),
                      style: nxBody().copyWith(color: c.textHigh, fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Selectable chip (§3.4 category chips: selected bg `#3D3499`, teal
/// border).
class FinanceChip extends StatelessWidget {
  const FinanceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.mono = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        mouseCursor: kNxClickable,
        borderRadius: kRadiusFull,
        onTap: onTap,
        child: AnimatedContainer(
          duration: kDurationFast,
          padding: const EdgeInsets.symmetric(
            horizontal: kSpaceMd,
            vertical: kSpaceSm,
          ),
          decoration: BoxDecoration(
            color: selected ? kColorPrimaryMuted : c.bg2,
            borderRadius: kRadiusFull,
            border: Border.all(color: selected ? kColorConfirmation : c.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? kColorAccentText : c.textMedium,
                ),
                const SizedBox(width: kSpaceXs),
              ],
              Text(
                label,
                style: (mono ? nxMonoSm() : nxSecondary()).copyWith(
                  color: selected ? kColorAccentText : c.textHigh,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Collapsible card section (dashboard Debts / Savings, wizard rows).
class FinanceCollapsible extends StatefulWidget {
  const FinanceCollapsible({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.initiallyOpen = true,
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final bool initiallyOpen;

  @override
  State<FinanceCollapsible> createState() => _FinanceCollapsibleState();
}

class _FinanceCollapsibleState extends State<FinanceCollapsible> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Container(
      padding: const EdgeInsets.all(kCardPadding),
      decoration: BoxDecoration(
        color: c.bg1,
        borderRadius: kRadiusMd,
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              mouseCursor: kNxClickable,
              onTap: () => setState(() => _open = !_open),
              child: Row(
                children: [
                  Icon(
                    _open ? Icons.expand_more : Icons.chevron_right,
                    size: 16,
                    color: c.textLow,
                  ),
                  const SizedBox(width: kSpaceXs),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: nxMonoSm().copyWith(
                        color: c.textLow,
                        fontWeight: kWeightSemiBold,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  ?widget.trailing,
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: kDurationFast,
            alignment: Alignment.topCenter,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.only(top: kSpaceLg),
                    child: widget.child,
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Label + value row used by the debt detail cards.
class FinanceKv extends StatelessWidget {
  const FinanceKv(this.label, this.value, {super.key, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: nxSecondary().copyWith(color: c.textMedium),
            ),
          ),
          const SizedBox(width: kSpaceMd),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: nxMonoSm().copyWith(color: color ?? c.textHigh),
            ),
          ),
        ],
      ),
    );
  }
}

/// Progress bar with a semantic level.
class LevelBar extends StatelessWidget {
  const LevelBar({
    super.key,
    required this.value,
    required this.total,
    required this.color,
    this.height = 4,
  });

  final int value;
  final int total;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => NxProgressBar(
    value: fraction(value, total),
    color: color,
    height: height,
  );
}
