-- SPDX-License-Identifier: CC-BY-NC-SA-4.0
-- Copyright (c) 2026 SantiYami

-- Phase G (D-045, D-046): the server holds only encrypted records and the
-- Account key material. Pre-v1 server data is not migrated (D-024): the old
-- per-module tables stored a different shape and accounts had no key material.

DROP TABLE IF EXISTS attachments;
DROP TABLE IF EXISTS vault_entries;
DROP TABLE IF EXISTS notes;
DROP TABLE IF EXISTS sync_events;

DELETE FROM refresh_tokens;
DELETE FROM users;

ALTER TABLE users RENAME COLUMN password_hash TO auth_key_hash;
ALTER TABLE users ALTER COLUMN auth_key_hash DROP DEFAULT;
ALTER TABLE users DROP COLUMN IF EXISTS display_name;
ALTER TABLE users
    ADD COLUMN kdf_version     INT   NOT NULL,
    ADD COLUMN kdf_memory_kib  INT   NOT NULL,
    ADD COLUMN kdf_iterations  INT   NOT NULL,
    ADD COLUMN kdf_parallelism INT   NOT NULL,
    ADD COLUMN salt            BYTEA NOT NULL,
    ADD COLUMN wrapped_wk      BYTEA NOT NULL,
    ADD COLUMN verifier        BYTEA NOT NULL,
    ADD COLUMN key_version     INT   NOT NULL DEFAULT 1;

CREATE SEQUENCE IF NOT EXISTS record_seq;

CREATE TABLE IF NOT EXISTS records (
    user_id     UUID        NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    id          UUID        NOT NULL,
    entity_type VARCHAR(64) NOT NULL,
    payload     BYTEA       NOT NULL,
    version     INT         NOT NULL CHECK (version > 0),
    deleted     BOOLEAN     NOT NULL DEFAULT false,
    seq         BIGINT      NOT NULL DEFAULT nextval('record_seq'),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, id)
);

CREATE INDEX IF NOT EXISTS records_user_seq_idx ON records(user_id, seq);
