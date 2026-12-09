# Nyrex — App Shell & Navigation

> Three-layer immutable shell. Navigation never changes per module — only content adapts.

## Shell Architecture

```
┌────────────────────────────────────────────────────────────┐
│  [Icon Rail 52px]  [Sidebar 200-280px]  [Main Content 1fr] │
│  #0F0F14           #1A1A24               #0F0F14     │
└────────────────────────────────────────────────────────────┘
```

## Layer 1: Icon Rail (`NxIconRail`)

- Width: `52px` | Bg: `#0F0F14` | Right border: `#252535`
- Fixed order, max 7 items, never hides (dims to 20% in focus mode).

| Position | Item       | Icon                              |
| -------- | ---------- | --------------------------------- |
| 1        | Home       | `home_outlined`                   |
| 2        | Notes      | `edit_note_outlined`              |
| 3        | Vault      | `lock_outlined`                   |
| 4        | Tasks      | `check_circle_outline`            |
| 5        | Finance    | `account_balance_wallet_outlined` |
| —        | _(spacer)_ | —                                 |
| 7        | Settings   | `settings_outlined`               |

**States:**

- Default: icon `#555568`
- Hover: bg `#22222F`, icon `#E8E8F0`
- Active: bg `#3D3499`, icon `#7C6AF7`, 3×20px violet bar on left edge

## Layer 2: Sidebar (`NxSidebar`)

- Width: `200px` (collapse to `48px`, expand to `280px`) | Bg: `#1A1A24`
- Structure (always): `[SearchBar ⌘K]` → `[+ New X]` → `[NavGroup list/tree]`
- Nav items: padding 7×10, r8, active bg `#3D3499`, text `#AFA9EC`, left dot `#7C6AF7`
- Mobile: slide-out drawer via hamburger or swipe.

## Layer 3: Main Content

- Bg: `#0F0F14` | Min padding: `24px`
- No navigation chrome inside.
- Overlays (Command Palette, Quick Entry, Modals) sit on top, dim background 20%.

## Responsive Breakpoints

| Breakpoint            | Rail                | Sidebar          | Content    |
| --------------------- | ------------------- | ---------------- | ---------- |
| `< 600px` (mobile)    | Hidden → bottom nav | Slide-out drawer | Full width |
| `600–1024px` (tablet) | Compact 48px        | Collapsible      | Remaining  |
| `> 1024px` (desktop)  | Fixed 52px          | 200px default    | 1fr        |

**Flutter:** `LayoutBuilder` + `MediaQuery` for breakpoints. `AnimatedContainer` for sidebar collapse.

## Router Integration

```dart
GoRouter(
  initialLocation: '/unlock',
  // redirect: no workspace → /onboarding · locked → /unlock · unlocked on /unlock → last route
  // While the workspace state is loading, show a splash — never render shell routes.
  routes: [
    // Outside shell (no navigation chrome)
    GoRoute(path: '/onboarding', ...),   // first run
    GoRoute(path: '/wizard', ...),       // setup wizard
    GoRoute(path: '/unlock', ...),       // Auth Gateway (D-002) — replaces /login and /register

    // Shell — wraps all module content
    ShellRoute(
      builder: (ctx, state, child) => NxAppShell(child: child),
      routes: [
        GoRoute(path: '/home', ...),
        GoRoute(path: '/notes', ...),
        GoRoute(path: '/vault', ...),
        GoRoute(path: '/tasks', ...),
        GoRoute(path: '/finance', ...),
        GoRoute(path: '/settings', ...),
      ],
    ),
  ],
)
```

## Mobile (< 600px)

- Rail → bottom tab bar, max 5 tabs: Home, Notes, Vault, Tasks, Finance (D-021). Settings in the drawer header.
- Sidebar → slide-out drawer (hamburger or swipe), full height, `bg-1`, closes on backdrop tap.
- Command palette → 90vh bottom sheet, swipe down to dismiss.

## Module enablement (D-015)

The rail and tab bar show only **enabled** modules, always in the fixed order. Modules are enabled/disabled only in Settings, never contextually.

## Universal patterns

- **Module switch:** rail state updates, sidebar crossfades 150 ms, main area opens the module's last visited screen, URL updates on web. The rail itself never animates or shows spinners.
- **Create:** `+ New X` (always secondary style) or `⌘N` (contextual, D-016). Save → teal confirmation chip + sync pulse.
- **Quick Entry:** always an overlay (modal / bottom sheet), never navigates away; rail and sidebar dim 20%.
- **Sync indicator:** single component, bottom-left corner of the sidebar in every module.

## Focus Mode

- Trigger: `Ctrl+Shift+F` or header button.
- Rail dims 20%, sidebar collapses to 48px, toolbars hide.
- Content expands. Exit: `ESC` or button.
- State in Riverpod provider (not persisted across sessions).

_Last updated: 2026-12-07_
