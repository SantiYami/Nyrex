# Nyrex — Decision Log

> Every product/technical decision, including the contradictions resolved between the original design drafts (now merged into these docs).
> **This file overrides any other document.** New decisions are appended; superseded ones are marked, never deleted.

**Status values:** `Accepted` (binding) · `Superseded by D-xxx`. All entries below were confirmed by the owner on 2026-12-07.

---

## Security & access

### D-001 · "Vault" means only the credentials module · Accepted
**Context:** The drafts use "vault" for (a) the credentials module, (b) the app-wide lock (`Lock Vault ⌘L`, "The Vault Gate", "Reset Vault?", `ACTIVE_VAULTS_SECURE`) and the backend uses `VaultEntry` for (c) note attachments. AI agents implemented all three under `modules/vault/`, which is the root cause of the current vault bugs.
**Decision:** "Vault" = credentials module only. The app lock is the **Workspace Lock**; note files are **Attachments**. See `glossary.md` for the rename map.

### D-002 · The entry screen is a local unlock, not a login · Accepted
**Context:** The base design draft (ES) described a classic login (email + password, SSO buttons, "Create account"). The later dashboard & auth spec replaced it with an **Authentication Gateway**: master password unlock, email optional, "Local Workspace · End-to-End Encrypted".
**Decision:** The later spec wins. The Auth Gateway only unlocks the local Workspace. Account sign-in (email/SSO) moves to **Settings → Sync** and is optional. The email field is removed from the Gateway (it served "key recovery", which does not exist — lost password = lost data).
**Consequence:** Routes `/login` and `/register` disappear; `/unlock` replaces them. The app works 100% without an Account.

### D-003 · The Workspace Key encrypts all modules · Accepted
**Context:** Drafts promise "End-to-End Encrypted" and "Local Encryption Active" for the whole workspace, but only describe encryption for the Vault.
**Decision:** All user content of all modules (notes, tasks, finance, vault entries, attachments) is encrypted with the Workspace Key before it is written to disk or synced. Only technical metadata stays in clear (ids, timestamps, sync state). See `architecture/security.md`.
**Trade-off:** Search and filters run in memory over decrypted data (fine for personal-scale data).

### D-004 · One password, two derived keys · Accepted
**Context:** The backend currently receives the account password in clear (contradicts "backend never sees plaintext passwords"). Users should not manage two passwords.
**Decision:** Master Password → Argon2id → KEK. From the KEK, HKDF derives (a) the key that unwraps the Workspace Key and (b) the **Auth Key** sent to the server for Account sign-in. The server stores an Argon2 hash of the Auth Key. The server can never decrypt data. (Same model as Bitwarden.)

### D-005 · Unlock verifies the password with a Key Verifier · Accepted
**Context:** Current code derives a key from any password and "unlocks" — a wrong password shows an empty workspace and new data gets encrypted with a different key.
**Decision:** At setup, store a Key Verifier (known constant encrypted with the WK). Unlock succeeds only if the wrapped WK unwraps and the verifier decrypts. Any record that fails to decrypt is an error, never silently skipped.

### D-006 · Master password change re-wraps, does not re-encrypt · Accepted
**Context:** Archived `vault.md` said "re-encrypt all entries in a transaction".
**Decision:** Because content is encrypted with the random WK (D-004), changing the password only re-wraps the WK with the new KEK and updates the Auth Key. Fast and atomic.

### D-007 · Lock lifecycle · Accepted
- Auto-lock after inactivity: default **10 min**, configurable in Settings (1, 5, 10, 30 min, never).
- Mobile: also lock when the app goes to background (configurable grace period, default immediate; options in D-026).
- Any user interaction in any module resets the inactivity timer.
- Lock = drop the WK from memory (zeroize), clear decrypted caches, navigate to `/unlock`.
- Clipboard copies of secrets are cleared after **30 s** if unchanged.
- Biometric unlock (mobile/desktop): stores the WK in the OS secure enclave behind biometrics; password is always the fallback. **[POST-V1]** for desktop.

---

## Modules & scope

### D-008 · Backend attachments renamed · Accepted
`VaultEntry`/`VaultStore`/`vault_entries(note_id, file_cipher…)` in Rust → `Attachment`/`AttachmentStore`/`attachments`. A new `vault_entries` table holds opaque encrypted Vault Entry blobs for sync.

### D-009 · One Vault per workspace in v1 · Accepted
**Context:** Dashboard draft shows `Vault 3/3` / `ACTIVE_VAULTS_SECURE`, implying several vaults; nothing else in the drafts supports multiple vaults.
**Decision:** One Vault. The dashboard card shows lock state + entry count (`CREDENTIALS_STORE · 42 entries · LOCKED/UNLOCKED`). Multiple vaults **[POST-V1]**.

### D-010 · Cross-module links use one generic table · Accepted
All "linked to" relations (task→note, task→vault entry, task→budget item, finance→note, finance→vault entry, note→task via `@task`) are rows in a single `links` table: `source_type, source_id, target_type, target_id, created_at`. No module stores foreign ids of another module in its own columns.

### D-011 · Vault organization = type + tags, no fixed categories · Accepted
**Context:** Three different category lists exist (Personal/Work/Finance · Social/Finance/Work/Email/Dev/Other · "beyond Personal/Work" via tags).
**Decision:** Entries have a **type** (standard / sso / email) and **user tags with color**. First run seeds tags `Personal`, `Work`, `Finance` (editable/deletable). Sidebar filters: All · by type · by tag.

### D-012 · Vault "Email" type stores email only · Accepted
The vault deep dive (Email/Account Only: service name + email) supersedes the archived `vault.md` (email + password + IMAP/SMTP). An email account with password is a `standard` entry.

### D-013 · No network favicons · Accepted
"Zero Telemetry" + offline-first: favicons are **not** fetched from the internet. The entry avatar is a square r8 with the first letter of the domain (as in the base design draft). The URL is still parsed to extract the domain.

### D-014 · Out of v1 scope · Accepted
Marked **[POST-V1]** in the specs: Tasks Timeline view, smart scheduling suggestions ("you usually…", calendar overlaps — there is no calendar), skip holidays, energy level filter, task templates; Finance starter packs, "auto-suggest reductions", split transactions, PDF amortization export, statements; Vault TOTP code generation; multiple vaults; SSO; S3 backups; biometric on desktop.

### D-015 · Progressive module enablement · Accepted
**Context:** The base design draft said only Notes + Vault are visible at first, others enabled in Settings. Navigation drafts say the rail never changes.
**Decision:** The rail shows **enabled** modules in fixed order (Home, Notes, Vault, Tasks, Finance, —, Settings). Enabling/disabling happens only in Settings, never contextually. Default after setup: all four enabled; the setup wizard lets the user turn modules off.

---

## Navigation & UI

### D-016 · `⌘N` is contextual · Accepted
`⌘N` creates the primary item of the current module (Note, Vault Entry, Task, Transaction). On Home it creates a Note. The command palette lists it as `New <Item>`. Source: unified navigation spec, "Creating new content" pattern.

### D-017 · Shortcut names · Accepted
`⌘K` palette · `⌘N` new (contextual) · `⌘E` log expense (**with** modifier; bare `E` from the dashboard & auth spec is rejected) · `⌘L` **Lock Workspace** · `⌘⇧F` focus mode · `Esc` close/exit. Windows/Linux use `Ctrl`.

### D-018 · No emojis in the UI · Accepted
The master design prompt and the dashboard evolution draft forbid emojis; the finance and tasks deep dives used them in examples. Rule: Lucide-style stroke icons (1.5 px, 16/20 px). Emojis in drafts are placeholders for icons. Also no confetti/"🎉 All caught up!" — use neutral copy (`Queue empty`).

### D-019 · Copy & version strings · Accepted
- App version comes from the build (`package_info`), never hardcoded. `v2.0.4-STABLE` in the dashboard evolution draft is a mockup value.
- First-run title: `Workspace Initialized`. Import button: `Import Data` (JSON/CSV) **[POST-V1 for import itself]**.

### D-020 · Color fixes · Accepted
- Completed wizard step = **teal `#00D4AA`** (confirmation). The finance deep dive wrote "teal" with the success hex `#3DDC84` by mistake.
- `mono` text has no fixed color. Teal mono only for keys/tokens/codes; financial amounts use semantic state colors (`01` said mono is always teal, which conflicts with semantic amounts).

### D-021 · Mobile tab bar · Accepted
Max 5 tabs: Home, Notes, Vault, Tasks, Finance. Settings lives in the drawer header. Disabled modules (D-015) leave the tab bar.

### D-022 · `DESIGN.yaml` (Material 3 mapping) archived · Accepted
It contained a different palette (`primary #c7bfff`). `design/tokens.md` + `core/theme/tokens/` are the source of truth.

---

## Process

### D-023 · Specs before code · Accepted
No feature is implemented without a spec. Flow: idea → spec in `modules/` or `screens/` (with acceptance criteria) → decision logged here if it changes something → code. If a spec is silent, ask; never invent behavior. AI agents must read `README.md`, `glossary.md` and this file before touching a module.

### D-024 · Pre-v1 local data is not migrated · Accepted
The local database moves from schema 1 to schema 2 when the Workspace Lock (`security.md`) lands. Schema-1 data was encrypted directly with the Argon2 output, with no verifier, so it cannot be checked or re-wrapped safely. The 1→2 migration drops all schema-1 tables (notes, attachments, credentials, old key metadata) and recreates them; the app starts at `/onboarding`. Only development data existed. Until v1, any schema bump may likewise drop the tables whose shape changes (e.g. 2→3 recreates the Vault tables for the Phase B model); notes and key material are kept when their shape is unchanged. From v1 on, every schema change ships a data-preserving migration.

### D-025 · Tag palette · Accepted
`modules/vault.md` refers to "the tag palette" without defining it. Tags use six existing color tokens, assigned in this order when a tag is created: primary `#7C6AF7`, confirmation `#00D4AA`, info `#4DA6FF`, warning `#FFC947`, error `#FF5C5C`, success `#3DDC84`. Seeded Vault tags: `Personal` = primary, `Work` = info, `Finance` = confirmation. Stored as the palette index, so a theme can remap colors later.

### D-026 · Background lock grace period · Accepted
D-007 makes the mobile background grace period configurable without listing options. Options: **Immediately** (default), **30 s**, **1 min**, **5 min**, set in Settings → Security (mobile only). Leaving the app starts the countdown; coming back before it ends cancels it. Reason: system pickers (Attachments, photos) send the app to background, and an immediate lock would interrupt them for users who choose a grace period.

### D-027 · Notes editor stores Markdown (Obsidian model) · Accepted
**Context:** `modules/notes.md` required `appflowy_editor`, which is dual-licensed AGPL-3.0 / MPL-2.0 — outside the allowed licenses — and unmaintained (last release 2025, pana 60/160). Block editors (AppFlowy, Quill, Lexical in Proton Docs) store their own JSON; Obsidian keeps Markdown as the source of truth and edits it with live styling (CodeMirror "Live Preview").
**Decision:** Notes content is **Markdown**, encrypted as one string in the note payload. No block-editor dependency.
- **Edit view:** a plain multi-line text field whose controller styles the Markdown live (headings, bold/italic, inline code, lists, quotes, `[[wikilinks]]` underlined teal). The syntax stays visible (hiding it off the cursor line is a later improvement).
- **Reading view:** full render with `flutter_markdown_plus` (BSD-3, already a dependency), including callout boxes and foldable toggles.
- **Rich blocks are Markdown syntax:** callout `> [!note] Title`, toggle = foldable callout `> [!note]- Title`, code block, divider `---`, quote.
- **Slash menu (`/`) and selection format toolbar** insert or wrap that syntax.
- The `format` field and the AppFlowy JSON storage in `modules/notes.md` are dropped. Markdown export is the stored content.
**Trade-off:** Editing is not WYSIWYG for callouts and toggles; the reading view shows them rendered.

### D-028 · Note tags are entities · Accepted
`modules/notes.md` does not define the tag model. Note tags work like Vault tags (D-011, D-025) but are a **separate set**: a `note_tags` table (encrypted name + palette index, colors assigned in D-025 order); a note's payload holds tag ids. Renaming a tag changes it on every note; deleting it removes it from every note (confirmation shows the count). Tags are created inline from the editor's tag chips; the sidebar `TAGS` group filters the list. No seeded note tags.

### D-029 · Notes and folders: soft delete with Undo · Accepted
Deleting a note soft-deletes it with a `"<title>" deleted · Undo` toast (as in the Vault). Deleting a folder soft-deletes the folder, its subfolders and their notes in one action with one Undo; a confirmation shows the note count when the folder is not empty. Soft-deleted rows are hidden everywhere (tree, palette, links, backlinks).

### D-030 · Wikilink resolution and rename · Accepted
`[[Title]]` resolves to the active note with that title, case-insensitive; with duplicates, the most recently updated one wins. Renaming a note rewrites `[[Old]]` → `[[New]]` in every note that links to it. Unresolved links render dimmed; activating one creates a note with that title. `note_links` (`source_note_id`, `target_note_id`) is rebuilt from the text on every save.

### D-031 · Version history UI · Accepted
`History` in the note's `⋯` menu opens a right-side panel: snapshot list (relative time); selecting one shows a line diff against the current content (added lines teal, removed red). `Restore` first snapshots the current content, then replaces it (S3.5). Snapshots are encrypted rows in `note_versions` (title + content), max 1 per 5 min while editing, 50 per note (oldest dropped).

### D-032 · URL links live in the encrypted payload · Accepted
D-010 put URLs in the generic `links` table (`target_type = url`), whose columns are in clear — the URL would be plaintext on disk, against D-003. URLs attached to a task (and later other entities) are stored **inside the entity's encrypted payload** (`urls: [...]`). The `links` table only holds entity ↔ entity rows (`source_type, source_id, target_type, target_id, created_at`), ids only. Amends D-010.

### D-033 · Task reminders: in-app first, OS notifications in Phase G · Accepted
`modules/tasks.md` §4 asks for local notifications. Phase E stores `reminder_offset_min` and shows an in-app toast (`Due in 30 min · <title>` + `Open`) when it fires while Nyrex is open and unlocked, on every platform. OS notifications (mobile/desktop) move to Phase G; their text is generic (`1 task due at 17:00`) so no task title appears on a lock screen.

### D-034 · Board column vs. due date and completion · Accepted
`board_column` is independent of `due_date`: moving a card to `Today` or `This Week` does not change its date. New tasks start in `Today` when due today, otherwise `Backlog`. Completing a task anywhere moves it to `Done`; Undo or unchecking returns it to the column it had before (kept in the payload as `previous_column`). Dropping a card on `Done` completes it.

### D-035 · `@task "title"` in a note is a one-shot trigger · Accepted
`modules/notes.md` / `modules/tasks.md` §5 say `@task "title"` creates a linked task but not what stays in the note. Typing the closing `"` creates the task (title only, defaults of quick capture: `Backlog`, no date) with a `links` row task → note, replaces the trigger with the plain title, and shows `Task created` + `Open`. The note keeps readable text and no syntax that could fire twice. Contextual create from the note editor (`•••` → `Create task`) opens quick capture with the selected text and the same link.

### D-036 · Overlapping budgets: the new one closes the old · Accepted
`modules/finance.md` allows at most one `active` budget per overlapping period and says `Create Budget` makes the new one active, but not what happens to the other. Creating (or activating) a budget whose period overlaps an `active` budget sets the older one to `closed`. Closed budgets stay readable from the budget selector with their transactions; they are not editable except to reopen (which closes the overlapping active one). Non-overlapping budgets may be active at the same time; the dashboard shows the active budget whose period contains today, else the most recent active one, unless the user picked another in the selector.

### D-037 · Credit card balance = opening balance + charges − payments · Accepted
The spec gives credit cards no balance field and says the balance comes from payments and charges entered as transactions with `debt_id`. A credit card stores `opening_balance` (balance when it was added). A transaction linked to a card has `debt_effect: charge | payment`: a charge raises the card balance, a payment lowers it. Both are expenses for the budget (they count toward `spent` and toward a linked item). Bank and personal loans only take payments (`debt_effect: payment`); a bank loan payment carries `capital_part` / `interest_part` and only the capital lowers the balance.

### D-038 · Item frequency: amount per occurrence · Accepted
`planned_amount` is the amount of **one** occurrence. Its planned total in a budget period is: `weekly` = amount × ⌈period days / 7⌉; `monthly` = amount × number of months whose `due_day` (clamped to the month length) falls inside the period, or × 1 without `due_day`; `one_time` = amount × 1. Item cards show the period total and the rule (`Weekly · $50`). Total planned, health (§4.3) and the wizard footer use period totals.

### D-039 · Home Pending Operations and Cash Flow are real in Phase F · Accepted
Phase F also makes Home `PENDING OPERATIONS` and `CASH FLOW` (`screens/dashboard_home.md`) use real data. An item occurrence is **due** on its `due_day` in the active budget period; it is **paid** when the item's transactions in the period cover the planned amount of every occurrence up to that date. Pending Operations lists tasks due today/overdue and unpaid item occurrences due within 7 days or overdue inside the period. The rest of Home stays as it is until assigned to a phase.

### D-040 · Finance details not covered by the spec · Accepted
- **Forms:** `+ New Debt` (kind first, then the §2 fields of that kind) and `+ New Savings Account` (name, goal, goal date, monthly contribution); both also edit. Categories: seeded set + `Create "{name}"` from the `More` search in quick entry. Payment methods: chosen in quick entry, `+ Add` inline (label with last 4 digits only).
- **Storage:** all Finance entities share one encrypted table `finance_records` (`id`, `entity_type`, payload, sync columns); AAD `finance_{type}:{id}:1`. Rates are stored as basis points (`1250` = 12.50 %), amounts as minor units.
- **Debt and savings items in the wizard:** step 3 pre-loads savings accounts with `monthly_contribution` as `Linked` items; step 4 adds credit cards (minimum payment, due day in period) and bank loans (installment, remaining installments > 0). Personal loans are informal and never pre-loaded. Debt items use category `Other`.
- **Budget spent** (hero, utilization) = sum of expense transactions dated inside the period in the budget currency, linked to an item or not. Income transactions are listed but do not change `expected_income`.

### D-041 · A new device joins an Account with `Restore from Account` · Accepted
The onboarding (`screens/empty_onboarding.md`) gets `Restore from Account`: server, email and Master Password → the client fetches the Account's key material (D-046), stores it as this device's Workspace key metadata, unlocks and pulls everything. There is no merge of two workspaces. In Settings → Sync, `Sign in` on a device that already has its own Workspace links directly when the Account's Workspace Key is the local one (the Account's verifier decrypts with the local WK). Otherwise it asks `Replace this device's data?` (local counts, as in Reset Local Data): local content is deleted, the Account's key material replaces the local one and a full pull follows.

### D-042 · Sync conflicts: the user decides, for every entity · Accepted
A record is in conflict when it changed locally and on the server since the last version both sides agreed on (`architecture/sync.md`). The local copy stays as it is with status `conflict`, the server copy is kept aside, and the record is not pushed until resolved. After a sync with conflicts (and while unlocked) `NxConflictModal` opens once per record: `There's a change on another device. What do you want to keep?`, the module and title of the record and the time of each version (`This device · 10:42` / `Other device · 10:45`); a deletion shows as `Deleted`. Actions `Keep local` / `Use remote`; with more than one pending, a checkbox `Apply to the remaining N`. Closing the modal postpones the choice: Settings → Sync shows `Resolve N conflicts`. For a note, the version not kept is saved to its history (D-031) so a wrong choice can be undone.

### D-043 · Sync server address is editable in Settings · Accepted
Settings → Sync shows `Server` (URL). Default: the build-time `--dart-define=API_URL` value (`ApiConstants.baseUrl`). It can be changed only while no Account is signed in, and `Restore from Account` shows the same field. HTTPS is required except for `localhost`, `127.0.0.1` and `10.0.2.2` (development, `security.md` §5).

### D-044 · Desktop builds: release + app metadata · Accepted
Phase G sets the app name (`Nyrex`), icon, version (from `pubspec.yaml`) and a minimum window size (400 × 600) for Windows, macOS and Linux, and verifies the Windows release build. macOS/Linux builds are configured but verified only on those platforms. Installers (MSIX, DMG, AppImage) and code signing are **[POST-V1]**.

### D-045 · Sync protocol: encrypted records with a version per record · Accepted
- The server stores one generic table of records: `user_id, id, entity_type, payload, version, deleted, seq, updated_at`. The payload is the same AES-GCM blob stored locally; the server never parses it. Replaces the per-module tables and the event log of the original draft.
- Synced types: `note`, `note_folder`, `note_tag`, `attachment`, `vault_entry`, `vault_tag`, `task`, `task_tag`, `link`, `finance_{type}`. Not synced: note history (D-031, per device), the backlink index (rebuilt from content), per-device settings (theme, modules, lock), and the key metadata (travels with the Account, D-046).
- Every local row keeps `remote_version`, the last version agreed with the server. `POST /sync/push` sends each changed record with `base_version`; the server accepts it when `base_version` equals its version (0 = new), stores `version + 1` and a new `seq`, otherwise returns its copy and the record becomes a conflict (D-042). `GET /sync/pull?after={seq}` returns records in `seq` order; the client keeps the cursor. Records the client already has at that version are skipped.
- Deletes are pushed as `deleted = true` (the server keeps the encrypted record). Local rows deleted and synced more than 1 minute ago are purged at the end of a sync (`modules/vault.md` "purged at next sync"). Server-side purge is **[POST-V1]**.
- `links` rows become encrypted records (`link`, AAD `link:{id}:1`); the id is derived from the four columns so two devices produce the same id for the same link. Attachments travel as one record (note id + encrypted metadata + encrypted file), max 32 MiB each.
- Cadence (`architecture/sync.md`): push 2 s after a local change, on unlock and on reconnect; pull every 30 s while signed in, online and unlocked; `Sync now` in Settings. Sync runs only while the Workspace is unlocked.

### D-046 · Account sign-in with the Auth Key · Accepted
- `POST /auth/prelogin {email}` returns the KDF parameters and salt of the Account. For an unknown email it returns a stable fake salt (keyed hash of the email), so the endpoint does not reveal which emails exist.
- Auth Key = HKDF(KEK, `nyrex/auth/v1`) (`security.md` §1). `POST /auth/register` sends email, Auth Key and the key material (`kdf_version`, KDF params, `salt`, `wrapped_wk`, `verifier`); the server stores Argon2id(Auth Key) and the key material as opaque bytes. `POST /auth/login` returns the tokens and the key material.
- `Create Account` and `Sign in` ask for the Master Password again: the KEK is never kept in memory.
- Changing the Master Password while signed in needs the server: it checks the current Auth Key and, in one transaction, stores the new Auth Key and key material, increments `key_version` and revokes the other sessions. Offline it is refused (`Connect to the server to change your password while an Account is linked.`). Other devices then see `Session ended. Sign in again.`; signing in with the new password re-wraps their local key metadata (same WK), so their Master Password changes too.
- `Sign out` deletes the tokens and stops sync; local data and sync state stay, so signing in again resumes. Account deletion is **[POST-V1]**. The account link (server, email, cursor, last sync) lives in the local database and is erased by Reset Local Data, like the tokens.

### D-047 · Task reminder OS notifications · Accepted
Implements D-033 with `flutter_local_notifications`. Title `Nyrex`, generic body (`1 task due at 17:00`, `3 tasks due at 17:00`), never a task title. Desktop (Windows/macOS/Linux): shown when the reminder fires while Nyrex is running (with the in-app toast when unlocked). Android/iOS: scheduled with the OS while unlocked so they fire with the app closed; rescheduled whenever tasks change; cancelled by Reset Local Data. Tapping one opens Tasks (behind the Workspace Lock).

### D-048 · Biometric unlock on mobile · Accepted
Implements the mobile part of D-007 (Phase H).
- Opt-in: Settings → Security → `Unlock with biometrics` (Android/iOS only, shown only when the device has biometrics enrolled; `local_auth` answers that). Turning it on stores the current Workspace Key in the OS secure storage behind biometrics: Android Keystore key that requires strong biometric authentication (`flutter_secure_storage` biometric options), iOS Keychain item with `biometryCurrentSet` (this device only). Turning it off deletes it.
- Auth Gateway: `Use biometric` (secondary) appears only while enabled. The OS prompt unlocks without the Master Password; cancelling leaves the password field. The password always works.
- The stored key is deleted, and the option turned off, when the Workspace Key changes (`Restore from Account`, `Replace this device's data?`), on Reset Local Data, and when the OS invalidates it (biometrics re-enrolled): the next attempt shows `Biometrics changed. Unlock with your master password.` A Master Password change keeps it (the WK does not change).
- Android minimum SDK becomes 28 (Android 9), required by the biometric Keystore storage.

### D-049 · Home sidebar with real data · Accepted
`screens/dashboard_home.md` sidebar: Search, `+ New Note`, `RECENT CONTEXT`, `SYSTEM`. "Recent" uses the same rule as the command palette: the 3 most recently changed or used items across Notes (updated), Vault (last used or updated) and Tasks (updated), only from enabled modules; there is no separate open history. `SYSTEM` = sync indicator + local storage. The sample `TODAY` / `PINNED` / `MODULES` groups and the user footer are removed.

### D-050 · Release identity and signing · Accepted
- Application ID / bundle ID `com.santiyami.nyrex` on Android, iOS, macOS and Linux (replaces `com.example.nyrex`). Display name `Nyrex` everywhere.
- Android release signing reads `android/key.properties` (git-ignored, with the keystore outside the repo); without it the release build is signed with the debug key and must not be published.
- Store listings, MSIX/DMG/AppImage installers and code signing for desktop stay **[POST-V1]** (D-044).

### D-051 · Bundled fonts · Accepted
Inter (UI) and JetBrains Mono (mono) ship as app assets (`apps/flutter/assets/fonts/`, static TTFs: Inter 400/400 italic/500/600/700, JetBrains Mono 400/500/600/700). `google_fonts` is removed: the app makes no network request for fonts (local-first, works offline, no request to Google). Both fonts are SIL OFL 1.1, a permissive font license that allows bundling; their license texts are included and registered in the app's license page. This is the only exception to the dependency license list in `AGENTS.md`, and it covers fonts only.

### D-052 · Pointer cursor and press feedback · Accepted
- Every clickable element shows the `click` cursor on pointer devices; disabled ones do not.
- Every tap gets immediate feedback, with no long animation: custom controls (buttons, icon buttons, chips, toggles, rail, rows, cards) scale to 0.97 (cards and rows 0.98–0.99) and dim to 80% on pointer down, back within 100 ms (`kDurationFast`), held at least 100 ms so a quick click is visible. Reduced motion keeps only the dimming. Material rows with `InkWell` keep their ripple.
- Hover transitions use 100 ms (was 200 ms).
- Implemented once in `NxPressable` (`design_system/atoms/buttons/nx_pressable.dart`).
- Material controls: Flutter's default cursor (`adaptiveClickable`) keeps the arrow on native desktop, so the theme sets `kNxClickable` (`WidgetStateMouseCursor.clickable`) on buttons, icon buttons, popup menus, menus, segmented buttons, list tiles, checkboxes and switches. `InkWell`s and dropdowns set it explicitly, and each `InkWell` sits on its own transparent `Material` so hover and press paint above opaque sidebar/card backgrounds. Ripple: `InkRipple` plus an immediate primary-tinted press highlight.

### D-053 · Instant navigation, centered pages, menus, editor context menu · Accepted
- **Navigation:** route changes are instant (`NoTransitionPage` for every route). The default Material desktop transition (zoom + fade, ~300 ms) showed the old and new screens at once.
- **Single-column pages** (Settings and any later form-like page) use `NxPageLayout` (`design_system/layouts/`): content centered, max 760 px, padding 24 (16 below 600 px), scrolls vertically.
- **Popup menus** use `NxMenuItem` / `NxMenuHeader` (`design_system/molecules/menus/`) instead of `PopupMenuItem` / `CheckedPopupMenuItem` / disabled caption items. Rows are 36 px; the hover/press highlight is inset 4 px from the menu edge, rounded (`r4`) and separated by 4 px; checked rows show a leading check and accent text; `destructive` rows (Delete) use the error color. The menu has 4 px vertical padding.
- **Note editor right-click:** a secondary click on a word outside the current selection selects that word and focuses the editor on press (an unfocused field would otherwise move the caret on release and close the menu); a click on empty space only places the caret; the context menu shows the platform items (Cut, Copy, Paste, Select all) plus Bold, Italic, Code and Link when there is a selection (same actions as the format toolbar).
- **Floating panels** in the note editor (format toolbar, `/` and `[[` menus) are part of the body field's tap region: pressing them does not unfocus the body. Bold and italic combine (`***x***`) and toggle independently.
- **Live Markdown styling:** inline and fenced code are mono + accent color with no background (on Windows/Linux/Android the caret is painted under the text, so a background hid it). Table rows (`| a | b |`) are mono with dimmed pipes and separator row. Reading view renders GFM tables with borders, a `bg-2` header and cell padding.

*Last updated: 2026-12-09*
