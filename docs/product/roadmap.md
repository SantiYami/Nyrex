# Nyrex — Roadmap & Real Status

> Replaces `archive/stages_overview.md` and `archive/stage0_tracker.md`.
> Status reflects the **code as of 2026-12-09**, not what earlier trackers claimed.

Legend: ✅ done · 🟡 partial / works with known bugs · 🎭 UI mock only (hardcoded data) · ⬜ not started

---

## Current state (updated 2026-12-09, Phase H)

| Area | Status | Reality |
|------|--------|---------|
| Design system (tokens, atoms, molecules, organisms) | ✅ | Matches `design/`. |
| App shell, rail, sidebar, router | ✅ | Redirects driven by the Workspace Lock (splash → onboarding / `/unlock` → last route); `⌘L` locks; only enabled modules (D-015); focus mode (`⌘⇧F`, Esc, 48 px sidebar strip; desktop only). Mobile: safe areas, bottom tab bar, slide-out drawer with the module sidebar and Settings in its header (D-021). |
| Command palette | ✅ | Real data: modules, quick actions, Notes/Tasks/Vault/Finance results, recent context, `/task <text>`, `/expense [amount]`, `/budget`, `/debt`, `/savings [amount]`. |
| Auth Gateway (unlock) | ✅ | `core/security/presentation/pages/unlock_page.dart`. Wrapped WK + verifier; wrong password rejected; Reset Workspace with real counts. Build version in footer. Biometric unlock on Android/iOS (D-048). |
| First run / setup wizard | ✅ | Theme → Master Password → Modules → First Note; `Start Blank` runs only the password step; `Restore from Account` (D-041). `Import Data` disabled until import exists. |
| Vault module | 🟡 | Rebuilt to spec (Phase B): types, tags, list/detail/form, generator, Login, clipboard clearing, soft delete + undo. Tasks link to entries (Copy from the task panel); a "linked tasks" view inside the Vault is not specified. |
| Notes module | ✅ | Rebuilt to spec (Phase D): Markdown editor with live styling + reading view (D-027), folder tree, tags (D-028), wikilinks + backlinks (D-030), version history (D-031), soft delete + Undo (D-029), Attachments, MD import/export. Generic encrypted payloads with AAD. Synced since Phase G. |
| Tasks module | ✅ | Built to spec (Phase E): NLP quick capture with editable badges, Today/Upcoming/Board/Completed on one `TaskCard`, filter + sort, detail panel, recurrence (picker + calculator), Undo, in-app reminders (D-033), links table (D-010/D-032), `@task` in notes (D-035). Finance links (`[Finance:…]`, `Pay {item}`) done in Phase F. |
| Finance module | ✅ | Built to spec (Phase F): budget wizard, items, quick entry (free + from item), debts (credit card / loan / personal), savings, transactions, encrypted `finance_records` (D-036..D-040). |
| Home dashboard | ✅ | All cards use real data: `Pending Operations`, `Cash Flow` (D-039), `Credentials Store`, `System Health` (Phase G). Sidebar: Search, `+ New Note`, Recent Context, System (D-049). |
| Backend auth | ✅ | Auth Key only (D-004, D-046): prelogin with fake salt for unknown emails, register/login/refresh (single use)/logout, `/auth/key` password change (bumps `key_version`, revokes every session at once). Argon2 off the async runtime. |
| Backend sync | ✅ | One `records` table of opaque AES-GCM blobs with a version per record and a global `seq` (D-045); `/sync/push` (accepted/conflict/rejected), `/sync/pull?after=`. |
| Account & client sync | ✅ | Settings → Sync (Server, Create Account, Sign in, replace, Sync now, conflicts, Sign out); every entity syncs (D-045); `NxConflictModal` per record (D-042); multi-device unlock via the Account's key material. |
| Desktop & release | 🟡 | App ID `com.santiyami.nyrex` everywhere (D-050). Windows and Android release builds verified (Android on an API 36 emulator). macOS/Linux/iOS configured, not built here (D-044). Checklist: `architecture/release.md`. |
| Tooling | ✅ | Rust: `fmt`, `clippy -D warnings`, `test` pass. Flutter (fvm 3.41.9): `analyze` clean, `test` passes (188 unit/widget tests); Windows integration driver (`integration_test/app_flow_test.dart`) runs the real app end to end. |

Full findings: see the code review of 2026-12-07 (summarized in Phase A below).

---

## Phase A — Foundation reset (done 2026-12-08)

Goal: the core is correct before adding features. No new screens.

**A1. Tooling**
- [x] `rustfmt.toml`: `edition = "2021"` (or 2024).
- [x] `Cargo.toml`: `nursery`/`pedantic` with `priority = -1`; add `[lints] workspace = true` to every crate.
- [x] Replace default `test/widget_test.dart` with a real smoke test.

**A2. Workspace Lock (security.md)**
- [x] Rename per `glossary.md` code map (`vault_auth` → `workspace_lock`, `/login` → `/unlock`, move to `core/security/`).
- [x] `WorkspaceKeyMetadata`: salt (`Random.secure`), wrapped WK, verifier; drift migration (bump `schemaVersion`, `MigrationStrategy`; schema-1 data dropped, D-024).
- [x] Unlock verifies; decrypt errors propagate.
- [x] Lock zeroizes and invalidates providers; auto-lock timer reset by all modules (global pointer/key listener); clipboard cleared.
- [x] Argon2 in an isolate (`compute`, also works on web).
- [x] Router: splash while loading, invalidate `isWorkspaceInitialized` after setup, remove `/register`.

**A3. Backend correctness**
- [x] Notes upsert checks ownership (`ON CONFLICT … WHERE notes.user_id = EXCLUDED.user_id`).
- [x] Rename attachments (D-008); fix migration 003; run migrations at startup (`sqlx::migrate!`).
- [x] Don't leak DB errors; proper HTTP status codes; atomic refresh rotation; `UNIQUE(token_hash)`.
- [x] `tracing` instead of `println!`; CORS for web.

**A4. Client hygiene**
- [x] HTTP logging debug-only without bodies; JWT → `flutter_secure_storage`.
- [x] drift `update().write()` instead of `replace()`.
- [x] `mounted` / `ref.mounted` checks after awaits.

**Exit criteria:** wrong password is rejected; restart keeps data; lock clears memory; `cargo clippy -D warnings`, `cargo fmt --check`, `flutter analyze` all pass.

## Phase B — Vault (spec: `modules/vault.md`) (done 2026-12-08)
Rebuild the module against the spec: data model (types, tags), list/detail/create, generator, clipboard clearing, acceptance criteria §6.

- [x] Data model: UUID ids, `standard`/`sso`/`email` field matrix, encrypted payload with AAD, soft delete (schema 3, D-024).
- [x] Tags: seeded on first run, unique names, palette colors (D-025), create/rename/recolor/delete.
- [x] Sidebar: in-memory search, type and tag filters with counts, real auto-lock value.
- [x] List (`VaultEntryCard` + `NxCopyButton`), detail (Login, Copy URL, reveal re-masks after 30 s, tags, meta, Duplicate/Delete), undo toast 30 s.
- [x] Create/edit form: type segments, URL parsing → domain + title prefill, generator (CSPRNG), validation; bottom sheet on narrow screens.
- [x] Acceptance §6.1–6.6 covered by tests; §6.7 by design (no network except `Login`, which opens the browser).
- [x] Command palette: search entries, `Copy password`, `Open login` (with Phase C palette wiring).
- [x] Links from Tasks / Finance (D-010): tasks link entries (Phase E); debts link credentials (Phase F).
- [x] Manual check by the owner (2026-12-08).

Notes: the tag selector and the generator are a dialog and an inline panel rather than anchored popovers.

## Phase C — Global flows (done 2026-12-08)
Setup wizard (`screens/empty_onboarding.md`), command palette actions, focus mode, settings (auto-lock, modules enablement D-015, change master password D-006).

- [x] Onboarding: `Start Blank` runs only the master password step; `Import Data` disabled (`Coming later`); footer version from the build (D-019), also on the Auth Gateway.
- [x] Setup wizard: Theme → Master Password (≥8 chars, strength meter, irrecoverable copy; creates the Workspace and seeds Vault tags) → Modules → First Note (only if Notes is on). No way back once the Workspace exists.
- [x] Module enablement (D-015): rail, digit shortcuts and router show only enabled modules; Reset Workspace restores the default.
- [x] Settings page (`/settings`): theme; auto-lock 1/5/10/30 min/never (D-007); lock on background on mobile with grace period (D-026); change master password (D-006, re-wrap only); module toggles (D-015); build version. Server Auth Key rotation on password change waits for Accounts (Phase G); Settings → Sync too.
- [x] Command palette with real data: enabled modules, quick actions (contextual New, Log Expense, Lock, Focus, Settings), Notes/Vault results with match highlight, Vault `Copy password` / `Open login`, recent context (3 latest notes/entries). Bottom sheet below 600 px. Tasks/Finance results arrive with those phases.
- [x] Focus mode (`design/navigation.md`): `⌘⇧F`, palette action or the Notes header button; rail dims to 20%, sidebar collapses to a 48 px strip with an exit button, `NxSectionHeader` actions hide; Esc exits; not persisted (resets on lock). Desktop layout only — the mobile shell has no sidebar or Esc, so the palette hides the action below 600 px.

## Phase D — Notes (spec: `modules/notes.md`) (done 2026-12-08)
Rich editor, folders, tags, backlinks, version history; migrate storage to the generic encrypted payload model.

- [x] Decisions: D-027 (Markdown storage, no `appflowy_editor` — license), D-028 (note tags), D-029 (soft delete + Undo), D-030 (wikilinks), D-031 (history UI).
- [x] Storage (schema 5, D-024 drops pre-v1 notes): `notes`, `note_folders`, `note_tags`, `note_versions`, `note_links`, `attachments`; payloads AES-GCM with record AAD; soft delete.
- [x] S3.1 Editor: live Markdown styling, `Edit` / `Read` toggle (callouts, foldable toggles), slash menu, format toolbar on selection (+ `⌘B` / `⌘I`), auto-save 500 ms, Markdown import (sidebar) / export (`⋯`).
- [x] S3.2 Folder tree: nested to 3 levels, context menu (new note/subfolder, rename, move, duplicate, delete), drag-and-drop with a mouse, `Move to folder` on touch.
- [x] S3.3 Tags (inline add/create, sidebar filter and management) and `[[wikilinks]]` (autocomplete, rename rewrite, unresolved links dimmed / create the note, backlinks panel).
- [x] S3.4 Focus mode: global focus mode hides the editor header; the format toolbar only appears on selection.
- [x] S3.5 Version history panel with line diff and Restore.
- [x] Attachments: attach from `⋯`, encrypted name/type and bytes, list + remove (opening a file is not specified).
- Not verified on a device: mobile layout (tree ↔ editor) and the native file dialogs (import/export/attach). The old client sync service was removed; Notes sync is rebuilt in Phase G.

## Phase E — Tasks (spec: `modules/tasks.md`) (done 2026-12-08)
Quick capture NLP, detail panel, recurrence, Today/Upcoming/Board/Completed, links (D-010).

- [x] Decisions: D-032 (URLs in the encrypted payload; `links` holds ids only), D-033 (in-app reminders now, OS notifications in Phase G), D-034 (board column independent of the due date; Done ↔ completion), D-035 (`@task` trigger in notes).
- [x] Storage (schema 6): `tasks` (subtasks, URLs, recurrence, reminder, order inside the payload), `task_tags`, generic `links` (`source_type, source_id, target_type, target_id`); AES-GCM with record AAD; soft delete; Reset Workspace counts tasks.
- [x] Pure Dart with unit tests: NLP parser (dates, times, `!priority`, `#tag`, `[Module:Name]`, recurrence; <100 ms) and recurrence calculator (presets, interval, weekdays, ends, adjust weekends without drift).
- [x] Views: Today (Overdue/Morning/Afternoon/Evening/No time), Upcoming (14 days, Later, No date), Board (drag-and-drop with lift + violet drop zone, `Add card`, Done completes), Completed (Undo, `Clear all completed` archives). Filter (tags, priority, linked module) and sort apply to every view, with removable chips.
- [x] Quick capture (`+ New Task`, `⌘N` in Tasks, `/task` in the palette): badges change / keep as text / remove; `+ Subtask`, `+ Reminder`, `+ Repeat`, `More options` (panel in create mode).
- [x] Detail panel (slide-over; full screen below 600 px): inline title, priority, due badge (overdue pulse), Markdown description (read until `Edit`), subtasks with progress, tags, `Linked to` (note → open, Vault entry → Copy, URL → open), recurrence summary, reminder toggle, Duplicate / Archive / Delete. Locking closes it.
- [x] Complete with 5 s Undo; recurring completion creates the next instance in one transaction (`Done. Next: …` + Snooze / Skip / Undo); delete + Undo restores subtasks, tags and links.
- [x] Notes: `@task "title"` creates a linked task (D-035); `••• → Create task` opens quick capture with the selection.
- Not verified on a device: touch drag on the board (long-press on phones) and the reminder toast in a real session (the timer logic is unit-tested). Finance links (`[Finance:…]`, `Pay {item}`) arrive with Phase F.

## Phase F — Finance (spec: `modules/finance.md`) (done 2026-12-08)
Budget wizard, items, quick entry (both modes), debts (3 variants), savings, dashboard card.

- [x] Decisions: D-036 (an overlapping new budget closes the older one; reopen from the selector), D-037 (credit card balance = opening + charges − payments), D-038 (planned amount per occurrence), D-039 (Home Pending Operations + Cash Flow with real data), D-040 (forms, single `finance_records` table, AAD, basis points, budget spent = all expenses in the period).
- [x] Storage (schema 7): `finance_records` (categories, budgets, items, transactions, debts, savings, payment methods, templates) as AES-GCM payloads with AAD `finance_{type}:{id}:1`; money in integer minor units; soft delete; Reset Workspace counts transactions. Card numbers keep only the last 4 digits.
- [x] Pure Dart with unit tests: periods, occurrences, planned/spent totals, health thresholds (90 % / 100 %), item progress, card balance and utilization, French amortization (integer), savings estimate, pending items, wizard helpers.
- [x] Budget wizard (Period → Source → Items → Debts → Review): duplicate previous (±%), template, blank; recurring/linked badges; debt installments and savings as items; allocation by category; `Save as template`; closing warning (D-036).
- [x] Dashboard (hero by health, items with `Record`, debts and savings summaries), Items, Debts (3 detail variants with schedule/amortization/payment plan and log), Savings, Transactions (edit, delete + Undo with links).
- [x] Quick entry: free mode (amount → category → confirm, `⌘E` everywhere, `⌘N` in Finance) and from item (`Confirm $X` / `Edit Details`); debt payments/charges and savings contributions; bottom sheet below 600 px; closes on lock.
- [x] Cross-module: tasks `[Finance:Item]` links with spent/planned, `Pay {item}` task from an item, note links, Vault credentials on debts, `/expense` in notes and the palette, Home cards.
- Not verified on a device: touch on mobile; `/expense` inside a note is unit-level only (the driver does not type it). `⌘L` does not reach the shell while a dialog is open (pre-existing, all dialogs).

## Phase G — Sync & platform (done 2026-12-09)
Account in Settings (Auth Key, D-004), generic encrypted push/pull for all entities, conflict modal, multi-device unlock, desktop builds.

- [x] Decisions: D-041 (Restore from Account; Sign in replaces a different Workspace after confirmation), D-042 (conflict modal for every entity), D-043 (editable server URL), D-044 (desktop release + metadata), D-045 (sync protocol), D-046 (Auth Key sign-in, password change through the server), D-047 (OS notifications).
- [x] Backend: migration `202612080001_encrypted_records` (drops the per-module tables and the event log; users keep only the Auth Key hash and opaque key material); `crates/sync` push rules with tests; access tokens carry `key_version`, so a password change ends other sessions immediately.
- [x] Client storage (schema 8): `remote_version` + `sync_status` on every synced row, link tombstones, `sync_account`, `sync_conflicts`.
- [x] Sync engine: batched push (≤ 8 MiB / 500), paged pull, attachments wait for their note, purge of synced deletes; push 2 s after a change, poll every 30 s, only while signed in and unlocked.
- [x] Settings → Sync, Create Account / Sign in dialog with `Replace this device's data?`, `Session ended. Sign in again.`; Master Password change goes through the server while linked (refused offline).
- [x] `NxConflictModal` (shell opens it after a sync with new conflicts; `Apply to the remaining N`); the discarded side of a note goes to its history.
- [x] Onboarding `Restore from Account` (`/restore`).
- [x] Home `Credentials Store` and `System Health` with real data (sync state, last sync, database size).
- [x] Task reminder OS notifications (D-047): generic text; desktop shows them while Nyrex runs (locked or not), Android/iOS schedule them with the OS; cancelled by Reset Local Data.
- [x] Desktop: app name `Nyrex`, new icon (`apps/flutter/branding/app_icon_1024.png`), version from `pubspec.yaml`, minimum window 400 × 600; macOS/Linux runners added (macOS gets the network-client entitlement).
- [x] Tests: engine against an in-memory server (two devices, secrets never on the wire, conflicts, deletes, links, attachments), controller flows (create, restore, replace, link, password change online/offline), reminder grouping, conflict modal; a one-off live run against the real API + Postgres passed (create → restore → password change → other session ended).
- Not verified here: macOS/Linux builds, Android/iOS notifications and scheduling on a device, Android notification permission prompt, and a Windows toast observed by hand (the plugin is wired; no reminder fired during the driver run).

---

## Phase H — Home sidebar, biometrics, release readiness (done 2026-12-09)

- [x] Decisions: D-048 (biometric unlock on mobile), D-049 (Home sidebar contents), D-050 (release identity and Android signing).
- [x] Home sidebar with real data: Recent Context shares one rule with the command palette (`core/recent/recent_context.dart`); System shows sync state and storage. Sample data (`NxSampleData`, `mock_data.dart`) and unused strings removed.
- [x] Biometric unlock: opt-in toggle in Settings → Security (only when biometrics are enrolled), `Use biometric` on the Gateway, WK copy in biometric secure storage checked against the verifier; removed on turn-off, Reset, Restore/Replace and OS invalidation (`Biometrics changed. Unlock with your master password.`).
- [x] App ID `com.santiyami.nyrex` on Android/iOS/macOS/Linux; Android `minSdk 28`, `FlutterFragmentActivity`, release signing from git-ignored `key.properties` (debug-key fallback is for testing only); `NSFaceIDUsageDescription`.
- [x] Release checklist: `architecture/release.md`.
- [x] Fixes found by running the Android release build on an emulator:
  - Workspace setup failed on Android: HKDF used an empty salt, which the native Android HMAC (`cryptography_flutter`) rejects. It now passes the RFC 5869 default (32 zero bytes), so the output is unchanged and existing Workspaces still open (regression test added).
  - Release manifest lacked `INTERNET`, so sync (and font loading) failed in release builds.
  - Mobile shell: no safe areas (header under the status bar) and no way to reach Settings. Built the drawer from `design/navigation.md`. The theme control stacks under its label on phones, and the `⌘K` pill is hidden on touch platforms.
  - `local_auth_windows` failed to compile with MSVC 14.5x; fixed with a define in `windows/CMakeLists.txt`.
- [x] Tests: biometric flows with a fake store (enable/unlock, cancel, invalidated key, foreign key, disable), recent-context ordering, HKDF compatibility. 178 tests; Windows driver passes with 0 collected errors.
- Verified on the Android emulator (release APK): Start Blank, Home, drawer → Settings, enable biometrics, lock, `Use biometric` unlock, unlock after reinstall.
- Known limitation: on Android the first biometric unlock in a process (and turning the option on) asks for the fingerprint twice (`local_auth` prompt + Keystore prompt).
- Not verified here: iOS/Face ID, macOS/Linux builds, a signed (non-debug-key) Android build, OS invalidation after re-enrolling a fingerprint on a device.

## Hardening — UX polish (2026-12-09)

- [x] D-051: Inter and JetBrains Mono bundled as assets (OFL licenses in the app's license page); `google_fonts` removed, no font request at runtime.
- [x] D-052: `NxPressable` gives every custom control the click cursor and an immediate press state (scale + dim, ≤100 ms, visible even on a quick click; dimming only with reduced motion). Used by buttons, icon buttons, toggles, chips, cards, rows, rail, view toggle, search bar, quick capture, the setup theme cards and the `Reset local data` link. Hover transitions 200 → 100 ms.
- [x] Material controls get the click cursor from the theme (Flutter 3.41 keeps the arrow on desktop by default); every `InkWell` (sidebar rows, notes tree, Vault filters, palette, cards) and dropdown sets it, and paints hover/press on its own transparent `Material` so the feedback is visible over the sidebar background.
- [x] Tests: `nx_pressable_test.dart` (tap, minimum press time, cursor, disabled), `clickable_cursor_test.dart` (sidebar item, icon button, popup menu, text button, list tile, checkbox, disabled). 188 tests; Windows driver passes.
- [x] D-053: route changes are instant (no overlapping transition); Settings is centered with `NxPageLayout`; every popup menu uses `NxMenuItem`/`NxMenuHeader` (inset highlight, spacing, checks, destructive Delete); note editor right-click selects the word and offers format actions; code no longer hides the caret; tables styled in the editor and rendered in the reading view.
- [x] Tests: `nx_menu_test.dart`, `markdown_controller_test.dart`, `integration_test/note_editor_toolbar_test.dart` (format toolbar with a real mouse sequence on Windows).

Post-v1 items (SSO, S3 backup, search service) follow.

---

## Rules for working through phases

1. Read `docs/README.md`, `product/glossary.md`, `product/decisions.md` first.
2. A phase starts only when its spec is complete for the parts being built (no open questions).
3. Update this file's status table at the end of each phase.

*Last updated: 2026-12-09 (Phase H done)*
