-- SPDX-License-Identifier: CC-BY-NC-SA-4.0
-- Copyright (c) 2026 SantiYami

-- D-008: note file attachments get their own table.
-- Migration 001 created `vault_entries` with a different shape, so the
-- `CREATE TABLE IF NOT EXISTS vault_entries` in 003 was silently skipped and
-- no attachment could ever be inserted. The table therefore holds no usable data.
DROP TABLE IF EXISTS vault_entries;

CREATE TABLE IF NOT EXISTS attachments (
    id          UUID PRIMARY KEY,
    note_id     UUID NOT NULL REFERENCES notes(id) ON DELETE CASCADE,
    user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    file_cipher BYTEA NOT NULL,
    nonce       BYTEA NOT NULL,
    mime_type   VARCHAR(100),
    file_size   INT NOT NULL CHECK (file_size >= 0),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_attachments_note_id ON attachments(note_id);
CREATE INDEX IF NOT EXISTS idx_attachments_user_id ON attachments(user_id);

-- Refresh tokens: a token hash must identify exactly one row.
DROP INDEX IF EXISTS idx_refresh_tokens_token_hash;
CREATE UNIQUE INDEX IF NOT EXISTS uq_refresh_tokens_token_hash ON refresh_tokens(token_hash);

-- Notes are always read by (user_id, id).
CREATE INDEX IF NOT EXISTS idx_notes_user_id ON notes(user_id);
