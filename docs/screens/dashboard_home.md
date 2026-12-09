# Nyrex — Screen: Home (System Overview)

> Route `/home`. Control plane, not a feed: what needs attention now, across modules.
> Every value comes from module data — example values below are illustrative only.
> Decisions: D-009, D-016, D-017, D-018, D-019.

## Layout

Standard shell. Main area: **3-column grid** on desktop (>1024 px), 2 columns on tablet, stacked on mobile. Cards: `bg-2`, `border`, `r12`; hover → violet border.

Typography: `caption` (11 px) for metadata, `secondary` (13 px) for labels, `body` (14 px) for values. All amounts, counts, percentages and timestamps in `mono` + tabular figures.

## Sidebar (Home)

1. Search (`⌘K`).
2. `+ New Note` (secondary) — `⌘N` on Home creates a Note (D-016).
3. `RECENT CONTEXT` — the 3 most recently changed or used items across Notes, Vault and Tasks (module icon + title + relative time; same rule as the command palette, D-049). Empty: `Nothing yet.`
4. `SYSTEM` — sync indicator + local storage usage.

## Cards

### 1. PENDING OPERATIONS (center, tallest)
Header `PENDING OPERATIONS` + `VIEW ALL →` (opens Tasks › Today).
Mixed list, sorted overdue → due today → due soon:
- **Tasks** due today or overdue: checkbox + title + priority dot (high red, medium yellow, none/low no dot).
- **Finance items** due within 7 days and not yet paid: clock icon + `Pay {item}` + due badge (`Due today` warning, `Due in 3d` neutral, overdue error).

Interactions: checking a task → teal fill + strikethrough (200 ms) and the task completes. Clicking a finance item opens quick entry in from-item mode. Clicking a task opens its detail panel.
Empty: `Queue empty.`

### 2. CASH FLOW (right column, top)
- Hero: available amount of the active budget, `NxMoneyDisplay`, health color (`modules/finance.md` §4.3).
- `Monthly allocation · 62% utilized` + progress bar (semantic fill).
- `Next: Rent · May 15`.
- Primary action `Log Transaction` (= `⌘E`) → quick entry overlay; after save the hero number flashes teal.
- No active budget: `No budget configured.` + `Create Budget`.

### 3. CREDENTIALS STORE (right column)
- `42` entries (large mono) + `CREDENTIALS_STORE · UNLOCKED` (teal). One vault only (D-009).
- Lock icon button top-right = `Lock Workspace` (`⌘L`).

### 4. SYSTEM HEALTH (right column)
- `Sync:` Active (success dot) / Pending (warning) / Offline (error) / `Local only` when there is no Account.
- `Last sync: 2m ago`.
- `Storage: 48 MB` (local database size).
- Action: `Lock Workspace` (ghost).

## Micro-interactions

| Interaction | Behavior |
|-------------|----------|
| Checkbox | teal fill + strikethrough, 200 ms, list updates instantly |
| New transaction | hero number teal flash 300 ms |
| Sync indicator | pulses every 10 s while syncing |
| All state changes | 150 ms crossfade/slide, no bounce |

## Flutter mapping

| Element | Widget |
|---------|--------|
| Grid | `LayoutBuilder` → 3/2/1 columns; `SliverGrid` if lists grow |
| Cards | `Container(BoxDecoration(bg-2, border, r12))` |
| Hero amount | `NxMoneyDisplay` |
| Quick entry | Finance `FinanceQuickEntry` organism (`showDialog` desktop / `showModalBottomSheet` mobile) |

## Acceptance criteria

1. No hardcoded data: every card reads from providers and shows its empty state when there is no data.
2. Completing a task from the dashboard is reflected in Tasks immediately (same provider).
3. Disabled modules (D-015) hide their card and their items in Pending Operations.
4. Pending Operations and Cash Flow read real data since Phase F (D-039); Credentials Store and System Health since Phase G (sync state from `architecture/sync.md` §7).

*Last updated: 2026-12-07*
