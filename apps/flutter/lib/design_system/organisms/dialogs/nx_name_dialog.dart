// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// NxNameDialog — asks for a short name (tags, folders).
///
/// The dialog owns its controller: disposing it right after `showDialog`
/// returns would break the closing animation, which still builds the field.
library;

import 'package:flutter/material.dart';

/// Returns the trimmed name, or `null` when cancelled or blank.
Future<String?> showNxNameDialog(
  BuildContext context, {
  required String title,
  String initial = '',
}) async {
  final name = await showDialog<String>(
    context: context,
    builder: (_) => _NxNameDialog(title: title, initial: initial),
  );
  final trimmed = name?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}

class _NxNameDialog extends StatefulWidget {
  const _NxNameDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_NxNameDialog> createState() => _NxNameDialogState();
}

class _NxNameDialogState extends State<_NxNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Save'),
      ),
    ],
  );
}
