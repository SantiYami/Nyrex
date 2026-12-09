# Nyrex — Module: Tasks

> "What do I do next?" — capture in ≤2 actions, schedule, recur, link to everything.
> Tasks are about momentum, not management: hide options, reveal on demand.
> Decisions: D-003, D-010, D-014, D-016, D-018, D-027, D-032, D-033, D-034, D-035.

---

## 1. Purpose

The default view answers "what do I do next?", not "here are all your tasks". Every interaction reduces friction: natural-language capture, one-click linking, drag to reschedule.

## 2. Entities & data model

All user fields live in the encrypted payload (`architecture/security.md` §3). Clear columns: `id, created_at, updated_at, deleted_at, version, sync_status`.

### Task

| Field | Type | Notes |
|-------|------|-------|
| `title` | string, required | |
| `description` | Markdown (Notes editor format, D-027) | optional |
| `due_date` | date? | |
| `due_time` | time? | only with `due_date` |
| `priority` | `none \| low \| medium \| high` | default `none` |
| `status` | `open \| done \| archived` | |
| `board_column` | `backlog \| this_week \| today \| done` | Board view position; independent of the due date (D-034) |
| `tag_ids` | UUID[] | task tags (per module) |
| `recurrence` | RecurrenceRule? | |
| `reminder_offset_min` | int? | e.g. 30 = notify 30 min before due |
| `completed_at` | timestamp? | |
| `sort_order` | int | within list/column |
| `urls` | string[] | URL links (D-032) |
| `previous_column` | board column? | restored on Undo / uncheck (D-034) |

### Subtask
`id, task_id, title, is_done, sort_order` — stored inside the task payload (subtasks never exist alone).

### RecurrenceRule

| Field | Values |
|-------|--------|
| `freq` | `daily \| weekly \| monthly \| yearly` |
| `interval` | int ≥1 ("every 2 weeks" = weekly, 2) |
| `by_weekday` | `[mon…sun]` (weekly only) |
| `ends` | `never \| after(count) \| on(date)` |
| `adjust_weekends` | bool — move to next Monday if it falls on a weekend |

Presets: Daily · Weekdays (weekly, mon–fri) · Weekly · Every 2 weeks · Monthly · Yearly.

### Links
Task ↔ Note / Vault Entry / Finance Item through the generic `links` table (D-010, ids only). URLs live in the task payload (D-032). Finance links implemented in Phase F.

### TaskTag
Same shape as Vault tags (`id, name, color`), separate set per module.

## 3. Screens

### 3.1 Sidebar
1. Search (`⌘K`).
2. `+ New Task` (same as `⌘N` here).
3. Views: `Today` · `Upcoming` · `Board` · `Completed` (with counts).
4. Tags group.
5. Sync indicator.

### 3.2 View switcher (top of main area)
Segmented control `Today | Upcoming | Board | Completed`; active = bg `#3D3499`, text `#AFA9EC`. Right side: **Filter** (tags, priority, linked module) and **Sort** (due date, priority, created). Active filters appear as removable chips above the list (e.g. `#work` `High` `Linked: Finance`).

All views render the same `TaskCard` (checkbox, title, due badge, priority dot, tag chips, link icons); only the layout changes.

| View | Content |
|------|---------|
| **Today** (default) | Groups: `Overdue` (red header) → `Morning` (<12h) → `Afternoon` (12–18h) → `Evening` (>18h) → `No time`. Includes tasks due today and overdue. Empty: `Queue empty.` + `Add a task for tomorrow`. |
| **Upcoming** | Next 14 days grouped by day, then `Later` and `No date`. |
| **Board** | Fixed columns `Backlog · This Week · Today · Done`. Drag-and-drop: card lifts (shadow `0 8px 24px rgba(0,0,0,0.4)`, scale 1.02), drop zone violet border. `Add card` at the bottom of each column. Dropping in `Done` completes the task. |
| **Completed** | Newest first: strikethrough title + completed timestamp + `Undo` ghost button. `Clear all completed` (archives, with confirmation). |

### 3.3 Quick capture (single line)
Opens from `+ New Task`, `⌘N` in Tasks, or `/task` in the palette. Parses as the user types (<100 ms) and shows editable badges:

| Token | Example | Result |
|-------|---------|--------|
| Date | `tomorrow`, `next monday`, `jan 15`, `in 3 days` | Due date (teal badge) |
| Time | `at 5pm`, `17:00` | Due time |
| Priority | `!high`, `!medium`, `!low` | Priority dot |
| Tag | `#personal` | Tag chip (created if new) |
| Link | `[Finance:Groceries]`, `[Note:Project Brief]`, `[Vault:AWS]` | Link (teal underline) |
| Recurrence | `every day`, `every other tuesday`, `weekdays` | RecurrenceRule |

Parsed tokens are removed from the title and stay editable (click a badge to change or remove it). When text exists, actions appear: `+ Subtask`, `+ Reminder`, `+ Repeat`, `More options`, `Save` (primary) / `Cancel` (ghost). `Enter` saves.

### 3.4 Detail panel (slide-over on web, modal on mobile)
- **Header:** 24 px checkbox · inline-editable title · priority dot + label · due badge (relative, absolute on hover; overdue: red 10 % pulse background).
- **Body:** description (rich text, read-only until `Edit`) · subtasks checklist with progress (`3/5 done`) and hover `+` input.
- **Meta column:** tags (`+ Add`) · `Linked to` list (note → open, vault entry → Copy, finance item → view + spent/planned bar, URL → open) · recurrence summary (`Repeats weekly on Mon · Next: May 15 · Edit`) · reminder (`Notify 30 min before` + toggle) · created/updated (caption).
- **Footer:** `Complete` (primary) · `Edit` (secondary) · `•••` → Duplicate, Archive, Delete.

The detailed creation modal ("More options") is this same panel in create mode.

### 3.5 Recurrence picker (popover)
Preset chips · custom (`Repeat every [n] [unit]`, weekday chips, ends never/after/on) · `Adjust for weekends` toggle · live preview `Next 3: May 8, May 15, May 22` (teal).

## 4. Flows & states

| Flow | Behavior |
|------|----------|
| Complete | Checkbox: teal fill + check draw + strikethrough (200 ms). Undo snackbar for **5 s**. |
| Complete recurring | In one transaction: mark current `done`, create the next instance with the next due date. Toast `Done. Next: May 15` + `Snooze 1h · 1d · Skip`. No flicker or duplicate. |
| Delete | Soft delete + undo snackbar 5 s. Links are removed, linked entities stay. |
| Reminder | Phase E: in-app toast at `due − offset` while Nyrex is open and unlocked, every platform. OS notifications with generic text in Phase G (D-033, D-047). |
| Contextual create | From a note: title = selected text, link back to the note. From a finance item: `Pay {item}`, due = item due date, link to the item (D-010). |
| Workspace locks | Panel closes; nothing decrypted stays in memory. |

## 5. Cross-module

- Note editor: `@task "title"` creates a linked task; the trigger becomes the plain title (D-035).
- Finance: budget item action `Create task` → recurring task linked to the item.
- Dashboard `Pending Operations`: today + overdue tasks mixed with finance items due (`screens/dashboard_home.md`).

## 6. Suggested code layout

```
modules/tasks/
├── data/       (drift table, repository impl, NLP parser)
├── domain/     (Task, Subtask, RecurrenceRule entities; repository interface; next-occurrence logic)
└── presentation/ (providers per view, pages, TaskCard, QuickCapture, DetailPanel, RecurrencePicker)
```
The NLP parser and the recurrence calculator are pure Dart with unit tests.

## 7. Acceptance criteria

1. Typing `Buy groceries tomorrow at 5pm #personal !high` produces due date+time, tag and priority badges in <100 ms, all editable before saving.
2. Completing a recurring task creates exactly one next instance with the correct date (unit-tested for each preset, interval, weekday and end condition).
3. All four views use the same `TaskCard`; filters and sort apply to every view.
4. Board drag-and-drop persists column and order across restarts.
5. Undo restores a completed/deleted task with subtasks, tags and links.
6. No task content is readable in the SQLite file or sync payloads.

## 8. Out of scope (v1)
Timeline (weekly calendar) view · smart scheduling suggestions · skip holidays · energy level · task templates · customizable board columns (D-014).

*Last updated: 2026-12-08 (D-032–D-035)*
