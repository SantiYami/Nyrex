# Nyrex — Database Schema

> PostgreSQL is only a sync target for encrypted records (D-003, D-045). SQLite (drift) on each device is the source of truth.
> Source of truth for the server schema: `crates/store/migrations/`. Local schema: `apps/flutter/lib/core/database/app_database.dart`.

## 1. PostgreSQL (server)

```sql
CREATE TABLE users (
  id               UUID PRIMARY KEY,
  email            VARCHAR(255) UNIQUE NOT NULL,   -- lower-cased
  auth_key_hash    TEXT NOT NULL,                  -- argon2id(Auth Key), PHC string (D-046)
  kdf_version      INT NOT NULL,                   -- key material: opaque to the server (security.md §2)
  kdf_memory_kib   INT NOT NULL,
  kdf_iterations   INT NOT NULL,
  kdf_parallelism  INT NOT NULL,
  salt             BYTEA NOT NULL,
  wrapped_wk       BYTEA NOT NULL,
  verifier         BYTEA NOT NULL,
  key_version      INT NOT NULL DEFAULT 1,         -- +1 on every Master Password change
  sso_provider     VARCHAR(50),                    -- [POST-V1]
  sso_sub          VARCHAR(255),                   -- [POST-V1]
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE refresh_tokens (
  id          UUID PRIMARY KEY,
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash  TEXT NOT NULL UNIQUE,               -- BLAKE3 of the raw token
  expires_at  TIMESTAMPTZ NOT NULL,
  revoked     BOOLEAN NOT NULL DEFAULT false,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE SEQUENCE record_seq;

-- One row per synced entity (sync.md §1). Nothing here is readable without the Workspace Key.
CREATE TABLE records (
  user_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  id           UUID NOT NULL,
  entity_type  VARCHAR(64) NOT NULL,
  payload      BYTEA NOT NULL,                     -- AES-256-GCM blob, AAD {entity_type}:{id}:1
  version      INT NOT NULL,
  deleted      BOOLEAN NOT NULL DEFAULT false,
  seq          BIGINT NOT NULL DEFAULT nextval('record_seq'),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (user_id, id)
);
CREATE INDEX records_user_seq_idx ON records(user_id, seq);
```

The key is `(user_id, id)`: a record id reused by another account never touches this account's rows.

## 2. SQLite (device)

One table per entity (`notes`, `note_folders`, `note_tags`, `attachments`, `vault_entries`, `vault_tags`, `tasks`, `task_tags`, `finance_records`, `links`), each with `payload` (encrypted) and the clear columns `id, created_at, updated_at, deleted_at, version, sync_status, remote_version`. Local only: `note_versions`, `note_links` (backlink index), `workspace_key_metadata`, `sync_account`, `sync_conflicts`, `sync_tombstones`.

*Last updated: 2026-12-08*
