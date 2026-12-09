// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

/// `[[wikilinks]]` in note Markdown (S3.3, D-030).
///
/// Syntax: `[[Title]]` or `[[Title|alias]]`. Titles match case-insensitively.
library;

import 'entities/note.dart';

/// Group 1 = target title, group 2 = optional alias.
final RegExp wikiLinkPattern = RegExp(
  r'\[\[([^\[\]\|\n]+?)(?:\|([^\[\]\n]*))?\]\]',
);

String _key(String title) => title.trim().toLowerCase();

/// Distinct link targets in [content], as typed (first spelling wins).
List<String> extractLinkTitles(String content) {
  final seen = <String>{};
  final out = <String>[];
  for (final m in wikiLinkPattern.allMatches(content)) {
    final title = m.group(1)!.trim();
    if (title.isNotEmpty && seen.add(_key(title))) out.add(title);
  }
  return out;
}

/// The note [title] points to: same title (case-insensitive), most recently
/// updated on duplicates (D-030). `null` = unresolved.
Note? resolveWikiLink(String title, Iterable<Note> notes) {
  final key = _key(title);
  Note? best;
  for (final n in notes) {
    if (_key(n.title) != key) continue;
    if (best == null || n.updatedAt.isAfter(best.updatedAt)) best = n;
  }
  return best;
}

/// Rewrites `[[oldTitle]]` (and `[[oldTitle|alias]]`) to [newTitle] (D-030).
/// Returns [content] unchanged when nothing matches.
String renameWikiLinks(String content, String oldTitle, String newTitle) {
  final key = _key(oldTitle);
  return content.replaceAllMapped(wikiLinkPattern, (m) {
    if (_key(m.group(1)!) != key) return m.group(0)!;
    final alias = m.group(2);
    return alias == null ? '[[$newTitle]]' : '[[$newTitle|$alias]]';
  });
}
