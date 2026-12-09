# Nyrex — Module: Vault (Credentials Store)

> Stores how you log into things: passwords, SSO logins and plain emails.
> Decisions: D-001, D-009, D-011, D-012, D-013, D-014.

**The Vault has no lock of its own.** It is readable whenever the Workspace is unlocked (see `architecture/security.md` and `screens/auth_gateway.md`). Unlock screens, reset and master-password flows are **not** part of this module.

---

## 1. Purpose

Answer "How do I log into X?" in ≤2 actions: find the entry, copy the secret or open the login URL.

## 2. Entities & data model

### VaultEntry

| Field | Type | standard | sso | email | Notes |
|-------|------|:--------:|:---:|:-----:|-------|
| `id` | UUID v4 | ✓ | ✓ | ✓ | clear |
| `type` | `standard \| sso \| email` | ✓ | ✓ | ✓ | encrypted |
| `title` | string | **req** | **req** | **req** | "Website Name" / "App Name" / "Service Name" |
| `login_url` | URL | opt | **req** | — | domain parsed for avatar (D-013) |
| `username` | string | opt | — | — | |
| `password` | string | **req** | **never** | — | SSO entries MUST NOT have a password |
| `sso_provider` | `google \| microsoft \| apple \| github \| other` | — | **req** | — | |
| `account_email` | string | — | **req** | **req** | "Associated Email" (sso) / "Email Address" (email) |
| `totp_secret` | string | opt | — | — | stored only; code generation **[POST-V1]** |
| `notes` | text | opt | opt | opt | e.g. "Use personal Gmail, not work" |
| `tag_ids` | UUID[] | opt | opt | opt | |
| `last_used_at` | timestamp | ✓ | ✓ | ✓ | set on copy-secret / Login / Copy Email |
| `created_at`, `updated_at` | timestamp | ✓ | ✓ | ✓ | clear |
| `deleted_at` | timestamp? | ✓ | ✓ | ✓ | soft delete, clear |

**Storage:** one row per entry: clear columns `id, created_at, updated_at, deleted_at, version, sync_status` + `payload` (AES-GCM of all other fields as JSON, AAD per `security.md` §3). Type is inside the payload so the server cannot count entries per type.

### VaultTag

`id`, `name` (unique, case-insensitive), `color` (one of the tag palette), `created_at`. Encrypted payload like entries. Seeded on first run: `Personal`, `Work`, `Finance` (D-011).

### Links
Entries can be targets of links from Tasks and Finance (D-010). Deleting an entry removes its links, never the other side.

## 3. Screens

### 3.1 Vault home (sidebar + list)

**Sidebar** (standard structure, `design/navigation.md`):
1. `NxSearchBar` — filters by title, username, email, URL, tags (in memory).
2. `+ New Entry` (secondary) — same as `⌘N` in this module.
3. Filters group: `All` · `Standard` · `SSO` · `Email`.
4. Tags group: one nav item per tag (color dot + count). `+ New tag` at the end.
5. Sync indicator at the bottom corner.

**Main area:** list of `VaultEntryCard` (bg-2, border, r12):
- Avatar: square r8, first letter of the domain (or title).
- Title (H3) + secondary line (username / account email).
- Masked secret `••••••••` for `standard`.
- Primary inline action by type: `Copy` password (standard) · `Login` (sso) · `Copy` email (email).
- Copy feedback: button border + text turn teal, label `Copied`, reverts after 2 s.

**Empty states:**
- No entries: icon `lock` + `Credentials store is empty.` + `+ New Entry`.
- Filter with no results: `No entries match.` + `Clear filters`.

### 3.2 Entry detail (main area, slide-over on wide screens)

- **Header:** avatar + title + primary action:
  - `Login` (teal `#00D4AA`) when `login_url` exists. Tooltip: `Opens the site. Username is copied, password is next.` Behavior: open `login_url` in the system browser and copy the username (standard) or account email (sso); the password Copy stays one click away.
  - `Copy URL` ghost button next to it.
- **Fields:** each sensitive field has a visible Copy icon; password has Reveal toggle (masked by default, re-masks after 30 s).
- **Tags** row with `+ Add` (tag selector, §3.4).
- **Meta (caption):** `Last used 2h ago` · `Updated May 02, 2026`.
- **Actions:** `Edit` (secondary), `•••` → Duplicate, Delete.
- **Delete:** soft delete + undo toast for **30 s**, then purged at next sync.

### 3.3 Create / edit entry (modal on web, bottom sheet on mobile)

Segmented control at the top: `Standard` · `SSO` · `Email`. Switching type keeps compatible fields (title, url, notes, tags).

| Type | Fields (order) | Primary action |
|------|----------------|----------------|
| Standard | Website name · Login URL · Username · Password (+ `Generate`) · 2FA secret (opt) · Notes · Tags | `Save` |
| SSO | App name · Login URL · Provider · Associated email · Notes · Tags | `Save` |
| Email | Service name · Email address · Notes · Tags | `Save` |

- **URL parsing:** on paste/blur, extract the domain, show it under the field (`→ github.com`) and pre-fill the title if empty.
- **Password generator** (popover): length 8–64 (default 20), toggles: uppercase, digits, symbols, avoid ambiguous. Uses a CSPRNG. `Use` fills the field.
- Saving and copying are separate actions (no combined "Copy & Go").
- Validation: required fields per the table; invalid URL → error state on the input.

### 3.4 Tag selector (popover)

List of tags with color dots, click toggles. Bottom input `Type to create…` → creates the tag with the next color of the palette; color editable via the dot. Tag management (rename, recolor, delete) also from the sidebar context menu.

## 4. States & behavior

| Situation | Behavior |
|-----------|----------|
| Workspace locks while a detail/modal is open | Unsaved form is discarded; nothing decrypted stays on screen. |
| Copy secret | Clipboard cleared after 30 s if unchanged (D-007). Updates `last_used_at`. |
| Decrypt failure on a row | Show an error row `Entry cannot be decrypted` — never hide it silently. |
| Sync conflict on an entry | Conflict modal: `Keep local` / `Use remote` (`architecture/sync.md`). |

## 5. Cross-module

- **Tasks → Vault:** a task can link an entry; task detail shows it with a Copy button.
- **Finance → Vault:** debts can link entries ("card numbers, contracts"). The Vault selector is a reusable picker (search + list).
- **Command palette:** searches entry titles/domains; actions `Copy password`, `Open login`.

## 6. Acceptance criteria

1. An SSO entry cannot be saved with a password; a standard entry cannot be saved without one.
2. Nothing of an entry except clear metadata is readable in the SQLite file or in sync payloads.
3. Copy shows `Copied` feedback for 2 s and the clipboard is cleared after 30 s.
4. Filtering by type and by tag updates the list reactively; search runs on decrypted data only in memory.
5. Deleting shows an undo toast for 30 s; undo restores the entry with its tags and links.
6. Locking the Workspace removes all Vault data from memory and screen.
7. No network request is made by the Vault except sync.

## 7. Notes & future

- Tags are per module (Vault tags are separate from Notes/Tasks tags).
- Import from other password managers (Bitwarden/1Password CSV) — **[POST-V1]**.

*Last updated: 2026-12-07*
