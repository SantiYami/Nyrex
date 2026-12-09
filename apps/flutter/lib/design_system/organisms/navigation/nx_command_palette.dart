// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxCommandPalette — the global ⌘K overlay (`screens/command_palette.md`).
///
/// - Desktop: centered modal; mobile (< 600 px): 90 % height bottom sheet.
/// - Results come from [NxCommandPalette.search], re-run on every keystroke;
///   they must arrive ordered by group (groups render in first-seen order).
/// - Keyboard: ↑↓ move, ↵ select, ESC close. Matches highlight teal.
/// - Selected row: primary-muted bg, accent text.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nyrex/design_system/atoms/atoms.dart';
import 'package:nyrex/design_system/molecules/molecules.dart';
import 'package:nyrex/design_system/tokens/tokens.dart';
import 'package:nyrex/l10n/generated/app_localizations.dart';
import 'package:nyrex/design_system/theme/app_theme.dart';

class NxCommandResult {
  const NxCommandResult({
    required this.title,
    required this.icon,
    required this.onSelected,
    this.subtitle,
    this.group,
    this.shortcut,
  });

  final String title;
  final String? subtitle;
  final IconData icon;

  /// Runs after the palette closes.
  final VoidCallback onSelected;
  final String? group;
  final String? shortcut;
}

typedef NxCommandSearch = List<NxCommandResult> Function(String query);

class NxCommandPalette extends StatefulWidget {
  const NxCommandPalette({
    super.key,
    required this.search,
    this.footerLabel = 'NYREX',
    this.maxWidth = 540,
  });

  final NxCommandSearch search;

  /// Right side of the footer, e.g. `NYREX · v0.1.0`.
  final String footerLabel;
  final double maxWidth;

  /// Shows [builder]'s palette as a modal (desktop) or bottom sheet (mobile).
  static Future<void> show(
    BuildContext context, {
    required WidgetBuilder builder,
  }) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    if (narrow) {
      return showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) =>
            FractionallySizedBox(heightFactor: 0.9, child: builder(context)),
      );
    }
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withAlpha(128),
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        alignment: Alignment.topCenter,
        insetPadding: const EdgeInsets.only(top: 100),
        child: builder(context),
      ),
    );
  }

  @override
  State<NxCommandPalette> createState() => _NxCommandPaletteState();
}

class _NxCommandPaletteState extends State<NxCommandPalette> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _rowKeys = <int, GlobalKey>{};
  int _selectedIndex = 0;
  List<NxCommandResult> _results = const [];

  @override
  void initState() {
    super.initState();
    _results = widget.search('');
  }

  @override
  void didUpdateWidget(NxCommandPalette oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Data arrived (e.g. entries decrypted): re-run the current query.
    _results = widget.search(_searchController.text.trim());
    _clampSelection();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    setState(() {
      _results = widget.search(query.trim());
      _selectedIndex = 0;
    });
  }

  void _clampSelection() {
    if (_selectedIndex >= _results.length) {
      _selectedIndex = _results.isEmpty ? 0 : _results.length - 1;
    }
  }

  void _select(NxCommandResult result) {
    Navigator.of(context).pop();
    result.onSelected();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (_results.isEmpty) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      final delta = key == LogicalKeyboardKey.arrowDown ? 1 : -1;
      setState(() {
        _selectedIndex =
            (_selectedIndex + delta + _results.length) % _results.length;
      });
      _revealSelected();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _select(_results[_selectedIndex]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _revealSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _rowKeys[_selectedIndex]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: kDurationFast,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
        Scrollable.ensureVisible(
          ctx,
          duration: kDurationFast,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final c = NxColors.of(context);
    final query = _searchController.text.trim();

    // Group in first-seen order; flat indexes follow display order.
    final groups = <String, List<(int, NxCommandResult)>>{};
    for (var i = 0; i < _results.length; i++) {
      final group = _results[i].group ?? l10n.commandPaletteGroupOther;
      groups.putIfAbsent(group, () => []).add((i, _results[i]));
    }

    return Focus(
      onKeyEvent: _onKey,
      child: Container(
        width: widget.maxWidth,
        constraints: const BoxConstraints(maxHeight: 480),
        decoration: BoxDecoration(
          color: c.bg1,
          borderRadius: kRadiusLg,
          border: Border.all(color: kColorPrimary.withAlpha(46)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(128),
              blurRadius: 60,
              offset: const Offset(0, 20),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: kSpaceLg,
                vertical: 14,
              ),
              child: Row(
                children: [
                  Icon(Icons.search, size: 15, color: c.textLow),
                  const SizedBox(width: kSpaceMd),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      style: nxBody().copyWith(color: c.textHigh, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: l10n.hintCommandPalette,
                        hintStyle: nxBody().copyWith(
                          color: c.textLow,
                          fontSize: 14,
                        ),
                        // Override the app input theme: no box, no fill.
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                      onChanged: _onQueryChanged,
                    ),
                  ),
                  const SizedBox(width: kSpaceMd),
                  const NxKbd(label: 'ESC'),
                ],
              ),
            ),
            Divider(height: 1, color: c.divider),
            if (_results.isEmpty)
              Padding(
                padding: const EdgeInsets.all(kSpace3xl),
                child: NxEmptyState(
                  icon: Icons.search_off,
                  title: l10n.emptySearchTitle,
                  description: l10n.emptySearchDescription,
                ),
              )
            else
              Flexible(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(kSpaceSm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final MapEntry(key: name, value: items)
                          in groups.entries) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: kSpaceMd,
                            vertical: kSpaceSm,
                          ),
                          child: Text(
                            name,
                            style: nxMonoSm().copyWith(
                              color: c.textLow,
                              fontWeight: kWeightSemiBold,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        for (final (index, result) in items)
                          _ResultRow(
                            key: _rowKeys.putIfAbsent(index, GlobalKey.new),
                            result: result,
                            query: query,
                            selected: index == _selectedIndex,
                            onTap: () => _select(result),
                            onHover: () =>
                                setState(() => _selectedIndex = index),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: kSpaceLg,
                vertical: kSpaceSm,
              ),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.divider)),
              ),
              child: Row(
                children: [
                  Text(
                    l10n.commandPaletteNavigate,
                    style: nxMonoSm().copyWith(color: c.textLow),
                  ),
                  const SizedBox(width: kSpaceLg),
                  Text(
                    l10n.commandPaletteSelect,
                    style: nxMonoSm().copyWith(color: c.textLow),
                  ),
                  const Spacer(),
                  Text(
                    widget.footerLabel,
                    style: nxMonoSm().copyWith(
                      color: c.textLow,
                      fontWeight: kWeightSemiBold,
                    ),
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

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    super.key,
    required this.result,
    required this.query,
    required this.selected,
    required this.onTap,
    required this.onHover,
  });

  final NxCommandResult result;
  final String query;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onHover;

  @override
  Widget build(BuildContext context) {
    final c = NxColors.of(context);
    final titleStyle = nxSecondary().copyWith(
      fontSize: 13.5,
      fontWeight: kWeightMedium,
      color: selected ? kColorAccentText : c.textHigh,
    );
    return MouseRegion(
      onEnter: (_) => onHover(),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          mouseCursor: kNxClickable,
          onTap: onTap,
          borderRadius: kRadiusDefault,
          child: AnimatedContainer(
            duration: kDurationFast,
            padding: const EdgeInsets.symmetric(
              horizontal: kSpaceSm,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: selected ? kColorPrimaryMuted : Colors.transparent,
              borderRadius: kRadiusDefault,
            ),
            child: Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: c.bg2,
                    borderRadius: kRadiusSm,
                  ),
                  child: Icon(
                    result.icon,
                    size: 13,
                    color: selected ? kColorAccentText : c.textMedium,
                  ),
                ),
                const SizedBox(width: kSpaceMd),
                Expanded(
                  child: Text.rich(
                    _highlight(result.title, query, titleStyle),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (result.subtitle != null) ...[
                  const SizedBox(width: kSpaceMd),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 180),
                    child: Text(
                      result.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: nxMonoSm().copyWith(
                        color: selected ? kColorAccentText : c.textLow,
                      ),
                    ),
                  ),
                ],
                if (result.shortcut != null) ...[
                  const SizedBox(width: kSpaceMd),
                  NxKbd(label: result.shortcut!),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Case-insensitive match of [query] in [text], highlighted teal.
  static TextSpan _highlight(String text, String query, TextStyle style) {
    final at = query.isEmpty
        ? -1
        : text.toLowerCase().indexOf(query.toLowerCase());
    if (at < 0) return TextSpan(text: text, style: style);
    return TextSpan(
      style: style,
      children: [
        TextSpan(text: text.substring(0, at)),
        TextSpan(
          text: text.substring(at, at + query.length),
          style: const TextStyle(color: kColorConfirmation),
        ),
        TextSpan(text: text.substring(at + query.length)),
      ],
    );
  }
}
