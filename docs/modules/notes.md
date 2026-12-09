# Nyrex — Module: Notes


## Reconciliation with decisions (binding)

| Topic | Change |
|-------|--------|
| Storage | Title, content, tags and folder name are encrypted (`architecture/security.md` §3). The `content` column below becomes part of the encrypted payload. |
| Backlinks / task links | `note_links` stays for `[[wikilinks]]` inside notes; links to other modules use the generic `links` table (D-010). |
| Attachments | Encrypted files attached to notes are **Attachments** (D-008), not vault entries. |
| Writing mode | Editor on `bg-0`, violet cursor, no permanent toolbars; links between notes underlined teal. |
| `/expense`, `@task` | Implemented in Phases E (`@task`) and F (`/expense [amount]` + Enter opens Quick Entry linked to the note). |
| Editor | Markdown source with live styling + reading view; no `appflowy_editor` (D-027). |
| Tags | Separate `note_tags` entities with D-025 colors (D-028). |
| Delete | Soft delete + Undo for notes and folders (D-029). |
| Wikilinks | Title resolution, rename rewrite, unresolved links create notes (D-030). |
| Version history | Right panel with line diff (D-031). |

---



> Markdown editor with live styling, slash commands, folders, tags, and backlinks.

---

## Module Path

`apps/flutter/lib/modules/notes/` (formerly `vault/`, renamed — D-001).

```
modules/notes/
├── data/
│   ├── datasources/
│   │   └── notes_local_datasource.dart
│   ├── models/
│   │   └── note_model.dart
│   └── repositories/
│       └── notes_repository_impl.dart
├── domain/
│   ├── entities/
│   │   ├── note.dart             # Freezed: id, title, content, format, tags, folder_id
│   │   ├── note_folder.dart
│   │   └── note_link.dart        # Backlink reference
│   └── repositories/
│       └── notes_repository.dart
└── presentation/
    ├── providers/
    │   ├── notes_provider.dart
    │   ├── note_editor_provider.dart
    │   └── note_tree_provider.dart    # Folder/note hierarchy
    ├── screens/
    │   ├── note_list_screen.dart
    │   └── note_editor_screen.dart
    └── widgets/
        ├── note_tile.dart
        ├── note_tree_view.dart        # Sidebar folder tree
        ├── note_format_toolbar.dart    # Floating on selection
        ├── note_slash_menu.dart        # / command menu
        ├── note_tag_chips.dart
        └── note_backlinks_panel.dart
```

---

## Storage Strategy

- **Format:** Markdown only (D-027). Callouts `> [!note] Title`, toggles `> [!note]- Title` (foldable callout).
- **Local tables** (generic encrypted records, `architecture/security.md` §3; AAD `{entity_type}:{id}:{schema_version}`):
  - `notes` — payload `{title, content, folder_id, tag_ids}`.
  - `note_folders` — payload `{name, parent_id}`.
  - `note_tags` — payload `{name, color}` (D-028).
  - `note_versions` — `note_id` + payload `{title, content}` (D-031).
  - `note_links` — `source_note_id`, `target_note_id` in clear (ids only), rebuilt on save (D-030).
  - `attachments` — `note_id` + encrypted file + encrypted `{name, mime_type}`.
  - All but `note_links` carry `version`, `sync_status`, `created_at`, `updated_at`, `deleted_at` (D-029).
- **Export:** the stored Markdown.

---

## Dependency

None new. Reading view uses `flutter_markdown_plus` (BSD-3, already present). `appflowy_editor` is rejected (D-027).

---

## User Stories

### S3.1 — Note Editor Canvas

> *As a user, I want a rich editor with floating format toolbar and slash commands.*

- Markdown text field with live styling (D-027), Nyrex tokens; `Edit` / `Read` toggle (reading view renders callouts and toggles).
- **Format toolbar:** appears on text selection. Options: bold, italic, code, link, heading level. Wraps the selection in Markdown syntax.
- **Right-click** (D-053): selects the word under the pointer when clicking outside the selection; the context menu has Cut/Copy/Paste/Select all plus Bold, Italic, Code, Link.
- Live styling of code has no background (the caret must stay visible); tables are styled in the editor and rendered as bordered tables in the reading view (D-053).
- **Slash menu** (`/` at line start or after a space): heading, bullet list, numbered list, toggle, callout, code block, divider, quote. Inserts the Markdown syntax.
- Auto-save to local SQLite (debounced 500ms after last keystroke).
- Markdown round-trip: import from MD, export to MD.

**Acceptance:** Rich editing works. MD round-trips correctly. Auto-save persists.

### S3.2 — Sidebar Folder Tree

> *As a user, I want a hierarchical folder/note tree in the sidebar.*

- Folders can be nested (max 3 levels for UX sanity).
- Notes live inside folders or at root level.
- Drag-and-drop to move notes between folders.
- Context menu: rename, delete (D-029), move to folder, duplicate. On touch, long-press opens it; `Move to folder` replaces drag-and-drop there.
- Sidebar uses `NxNavGroup` molecule for each folder level.

**Acceptance:** Tree state persists across sessions. Drag-and-drop works.

### S3.3 — Tags & Backlinks

> *As a user, I want to tag notes and see which notes link to the current one.*

- **Tags:** chips in editor header area. Add/remove inline; typing a new name creates the tag (D-028). Filter by tag in sidebar.
- **Internal links:** `[[Note Title]]` syntax. Auto-complete on `[[` trigger. Resolution and rename per D-030.
- **Backlinks panel:** below editor content, lists all notes that link to the current note.
- Stored in `note_links` junction table: `source_note_id ↔ target_note_id`.

**Acceptance:** Tags filterable in sidebar. Backlinks update when links added/removed.

### S3.4 — Focus Mode (Editor)

> *As a user, I want focus mode to show only the writing surface.*

- Reuses the global focus mode (`design/navigation.md`).
- Editor-specific: also hides format toolbar until text selection.
- Sidebar collapses, rail dims.

**Acceptance:** Focus mode works seamlessly in editor context.

### S3.5 — Version History

> *As a user, I want to view and restore previous versions of a note.*

- Snapshots stored on significant edits (debounced — max 1 snapshot per 5 minutes).
- Version list: timestamp + line diff against current (D-031).
- Restore: creates new snapshot of current, then replaces content with selected version.
- Max 50 versions per note (FIFO cleanup).

**Acceptance:** Can restore any previous version. Current version preserved as new snapshot.

---

## Cross-Module Integration (Implemented in Other Stages)

| Integration | Stage | How |
|-------------|-------|-----|
| Notes → Tasks | Phase E | `@task "title"` creates a linked task; the text keeps the plain title (D-035). `•••` → `Create task` uses the selection. |
| Notes → Finance | S5.6 | `/expense [amount]` opens Quick Entry |

*Last updated: 2026-12-09 (D-027–D-031, D-053)*
