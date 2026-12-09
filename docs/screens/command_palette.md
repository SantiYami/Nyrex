# Nyrex — Screen: Command Palette 

> Global navigation + quick actions. Keyboard-first. `⌘K` / `Ctrl+K`.

## Layout

- **Desktop:** Centered modal `480px` wide, bg `#1A1A24`, r16, border `#2E2E3E`.
- **Mobile:** `90vh` bottom sheet.
- Rail/sidebar dimmed 20% while open.

## Content

### Input
`Search or execute command...` placeholder + `ESC` NxKbd pill right-aligned.
Auto-focuses on open.

### Result Groups

| Group | Items |
|-------|-------|
| `MODULES` | Notes · Vault · Tasks · Finance (with module icons) |
| `QUICK ACTIONS` | New {Item} `⌘N` (contextual, D-016) · Log Expense `⌘E` · Lock Workspace `⌘L` · Focus `⌘⇧F` |
| `RESULTS` (when typing) | Matches from every enabled module, grouped by module: note titles, vault entry titles/domains (actions: Copy password, Open login), tasks, finance items |
| `RECENT CONTEXT` | 3 recent items with module icon + timestamp |

### Interaction

| Action | Behavior |
|--------|----------|
| Arrow keys | Navigate between results |
| Enter | Select highlighted item |
| Mouse click | Select item |
| `ESC` / backdrop click | Close palette |
| Typing | Filters results. Match text highlights teal (`#00D4AA`) |

**Selected row:** bg `#3D3499`, text `#AFA9EC`.

## Keyboard Shortcuts

Implemented via `Shortcuts` + `Actions` + `CallbackShortcuts` at `NxAppShell` level.

| Shortcut | Action |
|----------|--------|
| `⌘K` / `Ctrl+K` | Open palette |
| `⌘N` / `Ctrl+N` | New item of the current module (Note on Home) — D-016 |
| `⌘E` / `Ctrl+E` | Log Expense (Finance quick entry, free mode) |
| `⌘L` / `Ctrl+L` | Lock Workspace (never "Lock Vault", D-001) |
| `⌘+Shift+F` / `Ctrl+Shift+F` | Toggle focus mode |
| `ESC` | Close palette / exit focus mode |

Platform detection via `Platform.isMacOS` for ⌘ vs Ctrl labels.

*Last updated: 2026-12-07*
