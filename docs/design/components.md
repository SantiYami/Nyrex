# Nyrex — Atomic Design System

> Component inventory and directory layout. Atoms → Molecules → Organisms.
> Visual spec verified against design images (source of truth).

## Directory Layout

```
lib/
├── core/
│   └── theme/
│       ├── tokens/               # See design_tokens.md
│       │   ├── colors.dart
│       │   ├── typography.dart   # Inter + JetBrains Mono
│       │   ├── spacing.dart
│       │   └── radii.dart
│       ├── app_theme.dart        # ThemeData builder (uses tokens/)
│       └── theme_provider.dart   # Riverpod provider
│
├── design_system/
│   ├── atoms/
│   ├── molecules/
│   └── organisms/
│
└── modules/
    ├── auth/
    ├── notes/                    # Renamed from vault/
    ├── vault/                    # New — password manager
    ├── tasks/
    └── finance/
```

---

## 04 · Atoms (`design_system/atoms/`)

### NxButton (`nx_button.dart`)

Height: `32px` (compact/sm) or `36px` (standard/md).

| Variant | Fill | Text | Border | Hover |
|---------|------|------|--------|-------|
| `primary` | `#7C6AF7` | white | none | bg → `#5A4FD6` |
| `secondary` | `bg-2` | `text-1` | `border` 1px | bg lightens |
| `ghost` | transparent | `text-2` | none | bg → `bg-2` |
| `danger` | `#FF5C5C` | white | none | darken 10% |
| `disabled` | transparent | 40% opacity | `border` 1px | none (no pointer) |

- Optional leading icon via `icon` prop.
- `const` constructor. Hover transition 100 ms (`kDurationFast`, D-052).
- Hover gated by platform: `kIsWeb || desktop`.
- Tap through `NxPressable` (click cursor + press feedback, D-052).

### NxPressable (`nx_pressable.dart`)

Shared tap target for custom controls (D-052): `click` cursor while enabled; on pointer down the child scales (default 0.97, `scale` param) and dims to 80%, held ≥100 ms and released in 100 ms. Reduced motion: dimming only. Material `InkWell` rows keep their ripple.

### NxInput (`nx_input.dart`)

Height: `36px`. Padding: `0 12px`. Fill: `bg-0`. Radius: `kRadius8`.

| State | Border | Extra |
|-------|--------|-------|
| `default` | `border` 1px | Placeholder: `text-3` |
| `focus` | `primary` 1px | `0 0 0 2px primary/20` glow ring |
| `error` | `error` 1px | Helper text in `error` color |
| `success` | `success` 1px | Helper text in `success` color |

- Optional `leadingIcon`.
- Filled state: text `text-1`, bg stays `bg-0`.

### NxBadge (`nx_badge.dart`)

Pill shape. Caption size (11px/600). Bg: `bg-2`. Radius: `full` (9999px).

| Variant | Border | Text |
|---------|--------|------|
| `default` | none | `text-2` |
| `selected` | `primary` | `primary` |
| `saved` | `confirmation` | `confirmation` |
| `within` | `success` | `success` |
| `warning` | `warning` | `warning` |
| `over` | `error` | `error` |
| `info` | `info` | `info` |

### NxToggle (`nx_toggle.dart`)

36×20px. Thumb: white. Track off: `border`. Track on: `primary`. Transition: 200ms.

### NxIconButton (`nx_icon_button.dart`)

Ghost icon tap target. Radius: `kRadius8`. Hover: bg `bg-2`. Icon color: `text-2`, hover: `text-1`.

### NxMoneyDisplay (`nx_money_display.dart`)

JetBrains Mono. `FontFeature.tabularFigures()`. Color by state: `text-1` (normal), `success` (positive), `warning` (caution), `error` (deficit).

### NxKbd (`nx_kbd.dart`)

Small pill: bg `bg-2`, border `border`, mono caption text (11px).
Platform-adaptive: `⌘` on macOS, `Ctrl` on Windows/Linux.
Examples shown in images: `⌘K`, `N`, `T`, `↵`, `ESC`.

### NxProgressBar (`nx_progress_bar.dart`)

Track: `bg-1`. Height: 4–6px. Radius: `full`.
Fill color by semantic state:
- Green (`success`): healthy / within budget
- Yellow (`warning`): approaching threshold
- Red (`error`): exceeded / critical

---

## Molecules (`design_system/molecules/`)

| Component | File | Composition | Key Behavior |
|-----------|------|-------------|-------------|
| `NxSearchBar` | `nx_search_bar.dart` | NxInput + NxKbd(⌘K) | Focus opens command palette |
| `NxNavGroup` | `nx_nav_group.dart` | H3 header + list of nav items | Collapsible. Active: bg `primary-muted`, text `#AFA9EC`, left dot `primary` |
| `NxItemCard` | `nx_item_card.dart` | Icon + labels + NxProgressBar + NxToggle + action | bg-2, border, r12. Hover → primary border |
| `NxEmptyState` | `nx_empty_state.dart` | Icon(`text-3`) + body text(`text-2`) + NxButton CTA | Centered composition |
| `NxSyncIndicator` | `nx_sync_indicator.dart` | NxBadge variant | synced=teal, pending=yellow pulse, offline=red |
| `NxWizardStepper` | `nx_wizard_stepper.dart` | Step dots + labels | Active: violet underline. Completed: teal check |
| `NxMenuItem` / `NxMenuHeader` | `menus/nx_menu.dart` | Popup menu row / caption | Use for every `PopupMenuButton` entry (D-053). 36 px rows, inset rounded highlight with 4 px gaps, optional leading check, `destructive` in error color |

---

## Organisms (`design_system/organisms/`)

| Component | File | Description |
|-----------|------|-------------|
| `NxAppShell` | `nx_app_shell.dart` | Three-layer shell: rail + sidebar + content. See `navigation.md` |
| `NxIconRail` | `nx_icon_rail.dart` | 52px fixed global nav. See `navigation.md` |
| `NxSidebar` | `nx_sidebar.dart` | 200–280px collapsible module nav |
| `NxCommandPalette` | `nx_command_palette.dart` | ⌘K modal. See `screens/command_palette.md` |

## Layouts (`design_system/layouts/`)

| Component | File | Description |
|-----------|------|-------------|
| `NxAuthLayout` | `nx_auth_layout.dart` | Centered auth card |
| `NxDashboardLayout` | `nx_dashboard_layout.dart` | Columns side by side ≥900 px, stacked below |
| `NxPageLayout` | `nx_page_layout.dart` | Single-column page: centered, max 760 px, scrolls (Settings). D-053 |

---

## To build (specified, not implemented yet)

Build each one when its module phase starts (`product/roadmap.md`). Same token rules as above.

### Atoms

| Component | Spec |
|-----------|------|
| `NxCheckbox` | 16×16, border `border`, checked: fill + border `primary`, white check. Task variant: 24 px, check draw + teal fill on complete (200 ms). |
| `NxAvatar` | Circle with initials. Sizes sm 24 / md 32 / lg 40. Colors: purple `#3D3499`/`#AFA9EC`, teal `#085041`/`#5DCAA5`. |
| `NxStatusDot` | 8 px circle: success / warning / error / `text-3` (offline). |
| `NxDebtKindBadge` | Chip with icon + label for `credit_card` / `bank_loan` / `personal_loan`. bg-2, border. |
| `NxSuggestionIndicator` | Star icon 12 px, `confirmation` at 60 % opacity, tooltip `Suggested by usage`. |
| Button `danger-ghost` | No fill, red text — for isolated destructive links (`Reset local data`). The filled `danger` is for the confirm button inside destructive modals. |
| Button `icon` | 32×32, bg-2, border — icon-only actions with a tooltip. |

### Molecules

| Component | Spec |
|-----------|------|
| `NxTagGroup` | Row of tag pills (bg-1, border, `text-2`, color dot) + trailing `+` to add. |
| `NxTagSelector` | Popover: tag list with color dots (click toggles) + bottom input `Type to create…`. |
| `NxCreditLimitBar` | Bar on bg-1; fill by % used: <30 % success, 30–70 % warning, >70 % error; label `$3,240 of $10,000 used (32%)`. |
| `NxCopyButton` | Small secondary button; on press border + text turn teal, label `Copied`, reverts after 2 s. |
| `VaultEntryCard` | bg-2, border, r12. Square r8 avatar with domain initial, title (H3), masked credentials, `NxCopyButton` / `Login`. See `modules/vault.md`. |
| `TaskCard` | Checkbox + title + due badge + priority dot + tag chips + link icons. One component for every Tasks view. |
| `TemplateCard` | Like `NxItemCard` with footer: items summary, top 3 categories, `•••` menu. |

### Organisms

| Component | Spec |
|-----------|------|
| `FinanceQuickEntry` | Overlay, free (3 steps) / from-item (1 action) modes. `modules/finance.md` §3.4. |
| `FinanceBudgetWizard` | 5-step modal with `NxWizardStepper`. `modules/finance.md` §3.3. |
| `TaskQuickCapture` | Single-line input with live NLP badges. `modules/tasks.md` §3.3. |
| `NxConflictModal` | Sync conflict (D-042): `There's a change on another device. What do you want to keep?`, module + record title, `This device · 10:42` / `Other device · 10:45` (`Deleted` for a deletion) — `Keep local` / `Use remote`; checkbox `Apply to the remaining N` when more are pending. |

### Global states

- **Offline banner:** subtle header strip, `text-3`, cloud-off icon. Changes keep saving locally; sync indicator shows `pending`.
- **Empty states:** icon `text-3` + text `text-2` + CTA. Tone warm and operational, no emojis.

---

## Component Rules Summary

- **No shadows on flat elements.** Only floating/modals get `0 4px 12px rgba(0,0,0,0.2)`.
- **Row height in lists:** 32–40px (compact density).
- **Separators:** `divider` color, 1px.
- **Right-aligned actions:** use `mono` for shortcuts.
- **Cards:** bg-1 or bg-2, border, r16 for structural, r12 for data.
- **All animations ≤200ms.** `Curves.easeOut` or `Curves.easeInOut`.
- **No spring/bounce.** Respect reduced motion (`MediaQuery.disableAnimations`): replace slides/shakes with instant changes.
- **Focus rings:** 2 px `primary`, 2 px offset, on every interactive element; full keyboard navigation.
- **Contrast:** text ≥4.5:1 in all three themes.
- **Hover** only on web/desktop; mobile uses `InkWell` ripple with r8.
- **Clickable = pointer cursor + press feedback** on every interactive element (D-052).
- **Safe areas:** respect insets on mobile; Android edge-to-edge set explicitly.
- **Icons:** Lucide-style stroke 1.5 px, 16 or 20 px. No emojis (D-018).
- **`const` constructors** wherever possible.

*Last updated: 2026-12-07*
