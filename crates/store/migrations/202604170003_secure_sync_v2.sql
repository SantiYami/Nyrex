-- SPDX-License-Identifier: CC-BY-NC-SA-4.0
-- Copyright (c) 2026 SantiYami

-- Upgrade notes to support encrypted blobs and optimistic locking (versioning)
ALTER TABLE notes 
    DROP COLUMN IF EXISTS title,
    DROP COLUMN IF EXISTS content,
    ADD COLUMN title_cipher BYTEA NOT NULL,
    ADD COLUMN content_cipher BYTEA NOT NULL,
    ADD COLUMN nonce BYTEA NOT NULL,
    ADD COLUMN version INT NOT NULL DEFAULT 1;

-- The attachments table that used to be created here could never be created:
-- migration 001 already defines `vault_entries` without `note_id`, so the
-- index below it failed and no database got past this migration.
-- Attachments are created by 202612070001 (D-008) and replaced by encrypted
-- records in 202612080001 (D-045).
