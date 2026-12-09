# Nyrex — Sync

> Optional, only with an Account (D-002). The backend is a sync target, never the source of truth.
> Decisions: D-003, D-042 (conflicts), D-045 (protocol), D-046 (Account). Key material: `security.md` §2.

## 1. Model

Every synced row is an **encrypted record**: the same AES-GCM payload stored locally (AAD `{entity_type}:{id}:1`, `security.md` §3) plus clear metadata. The server never parses a payload.

| Field | Server | Local |
|-------|--------|-------|
| `id` | UUID | same |
| `entity_type` | clear text | table / column |
| `payload` | opaque bytes | `payload` column |
| `version` | incremented on every accepted write | `remote_version` = last version agreed with the server |
| `deleted` | bool (record kept, still encrypted) | `deleted_at` |
| `seq` | global, increases on every write; pull cursor | `sync_account.cursor` |

**Synced types:** `note`, `note_folder`, `note_tag`, `attachment`, `vault_entry`, `vault_tag`, `task`, `task_tag`, `link`, `finance_{type}`.
**Local only:** note history (D-031), the backlink index (rebuilt from note content after a pull), per-device settings (theme, enabled modules, auto-lock), Workspace key metadata (travels with the Account, D-046).

- `link`: the `links` row (`source_type, source_id, target_type, target_id`) encrypted as JSON; id = UUID built from SHA-256 of the four columns, so every device derives the same id.
- `attachment`: one record = note id + encrypted `{name, mime_type}` + encrypted file. Max 32 MiB; larger attachments stay local.

## 2. Local sync state

- Each synced row: `sync_status` (`synced` · `pending` · `conflict`) and `remote_version`. Every local write sets `pending`.
- Hard-deleted `links` rows that had reached the server leave a row in `sync_tombstones` until pushed.
- `sync_account` (one row): server URL, email, user id, key version, pull cursor, last successful sync. Tokens: `flutter_secure_storage`.
- `sync_conflicts`: the server copy of each record in conflict.

## 3. Push

`POST /sync/push` with up to 8 MiB of records: `{ id, entity_type, payload, base_version, deleted }`.

Per record the server answers:
- `accepted {id, version, seq}` — `base_version` matched (0 = new record). The client sets `remote_version = version` and `synced`, unless the row changed again during the request (then it stays `pending` with the new base).
- `conflict {record}` — the server has another version. The client stores the server copy in `sync_conflicts` and marks the row `conflict` (D-042).
- `rejected` — invalid record (unknown type, too large). Logged without content; the row stays `pending`.

Records are keyed by `(user_id, id)` on the server, so one account can never read or overwrite another's records.

## 4. Pull

`GET /sync/pull?after={cursor}&limit=500` → records with `seq > after` in `seq` order, plus `has_more`.

For each remote record:

| Local row | Action |
|-----------|--------|
| missing | insert (`synced`) — a deleted remote record is ignored |
| `synced` | overwrite payload and `deleted_at`, `remote_version = version` |
| `pending` / `conflict` with `remote_version < version` | conflict (D-042) |
| `remote_version >= version` | skip (own push echoed back) |

After a pull that changed rows, the module providers reload and the note backlink index is rebuilt.

## 5. Conflicts (D-042)

`NxConflictModal` (`design/components.md`) per record: `Keep local` → `remote_version` = server version, `pending` (the next push overwrites the server). `Use remote` → server copy replaces the local row, `synced`. For notes, the discarded side is saved to the note history first.

## 6. Cycle and cadence

One cycle = push pending → pull until `has_more = false` → purge local rows deleted and synced more than 1 minute ago.

- Runs only while signed in **and** unlocked.
- Triggers: unlock, 2 s after a local change, every 30 s, after the server becomes reachable again, `Sync now`.
- Errors never block local work. `401` after a failed refresh → `Session ended. Sign in again.` (D-046).

## 7. Status

`NxSyncIndicator` / Home `SYSTEM HEALTH`: `Local only` (no Account) · `Synced` · `Syncing` · `Offline` (server unreachable) · `N conflicts`. `Last sync: 2m ago` from `sync_account`.

*Last updated: 2026-12-08*
