// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

use nyrex_core::error::{CoreError, Result};
use nyrex_core::models::{Attachment, Note};
use nyrex_core::traits::NoteStore;
use sqlx::PgPool;
use uuid::Uuid;

pub mod auth;
pub use auth::PgAuthStore;

pub struct PgNyrexStore {
    pub pool: PgPool,
}

impl PgNyrexStore {
    #[must_use]
    pub const fn new(pool: PgPool) -> Self {
        Self { pool }
    }
}

/// Outcome of an ownership-checked note upsert.
#[derive(Debug, PartialEq, Eq)]
pub enum UpsertOutcome {
    Written,
    /// A note with this id exists but belongs to another user. Nothing was written.
    NotOwned,
}

#[allow(clippy::missing_errors_doc)] // Fails only with `CoreError::Database`.
impl PgNyrexStore {
    /// Fetch a note by id, scoped to its owner (includes soft-deleted notes for sync).
    pub async fn get_note_for_sync(&self, user_id: Uuid, note_id: Uuid) -> Result<Option<Note>> {
        sqlx::query_as::<_, Note>("SELECT * FROM notes WHERE id = $1 AND user_id = $2")
            .bind(note_id)
            .bind(user_id)
            .fetch_optional(&self.pool)
            .await
            .map_err(|e| CoreError::Database(e.to_string()))
    }

    /// Insert or update a note **only if** it is new or already owned by `note.user_id`.
    ///
    /// The `WHERE` on the conflict branch prevents a user from overwriting another
    /// user's note by reusing its id.
    pub async fn upsert_note_owned(&self, note: &Note) -> Result<UpsertOutcome> {
        let result = sqlx::query(
            r"
            INSERT INTO notes (id, user_id, title_cipher, content_cipher, nonce, version, updated_at)
            VALUES ($1, $2, $3, $4, $5, $6, NOW())
            ON CONFLICT (id) DO UPDATE SET
                title_cipher = EXCLUDED.title_cipher,
                content_cipher = EXCLUDED.content_cipher,
                nonce = EXCLUDED.nonce,
                version = EXCLUDED.version,
                updated_at = NOW()
            WHERE notes.user_id = EXCLUDED.user_id
            ",
        )
        .bind(note.id)
        .bind(note.user_id)
        .bind(&note.title_cipher)
        .bind(&note.content_cipher)
        .bind(&note.nonce)
        .bind(note.version)
        .execute(&self.pool)
        .await
        .map_err(|e| CoreError::Database(e.to_string()))?;

        Ok(if result.rows_affected() == 0 {
            UpsertOutcome::NotOwned
        } else {
            UpsertOutcome::Written
        })
    }

    /// Insert an attachment if its note belongs to `attachment.user_id`.
    ///
    /// Returns `false` (nothing written) when the note does not exist or is not owned.
    pub async fn insert_attachment_owned(&self, attachment: &Attachment) -> Result<bool> {
        let result = sqlx::query(
            r"
            INSERT INTO attachments (id, note_id, user_id, file_cipher, nonce, mime_type, file_size)
            SELECT $1, n.id, $3, $4, $5, $6, $7
            FROM notes n
            WHERE n.id = $2 AND n.user_id = $3
            ON CONFLICT (id) DO NOTHING
            ",
        )
        .bind(attachment.id)
        .bind(attachment.note_id)
        .bind(attachment.user_id)
        .bind(&attachment.file_cipher)
        .bind(&attachment.nonce)
        .bind(&attachment.mime_type)
        .bind(attachment.file_size)
        .execute(&self.pool)
        .await
        .map_err(|e| CoreError::Database(e.to_string()))?;
        Ok(result.rows_affected() > 0)
    }
}

impl NoteStore for PgNyrexStore {
    async fn get_note(&self, user_id: Uuid, note_id: Uuid) -> Result<Option<Note>> {
        sqlx::query_as::<_, Note>(
            "SELECT * FROM notes WHERE user_id = $1 AND id = $2 AND deleted_at IS NULL",
        )
        .bind(user_id)
        .bind(note_id)
        .fetch_optional(&self.pool)
        .await
        .map_err(|e| CoreError::Database(e.to_string()))
    }

    async fn list_notes(&self, user_id: Uuid) -> Result<Vec<Note>> {
        sqlx::query_as::<_, Note>(
            "SELECT * FROM notes WHERE user_id = $1 AND deleted_at IS NULL ORDER BY updated_at DESC"
        )
        .bind(user_id)
        .fetch_all(&self.pool)
        .await
        .map_err(|e| CoreError::Database(e.to_string()))
    }

    async fn create_note(&self, note: Note) -> Result<Note> {
        sqlx::query_as::<_, Note>(
            r"
            INSERT INTO notes (id, user_id, title_cipher, content_cipher, nonce, version, format, tags, created_at, updated_at)
            VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
            RETURNING *
            "
        )
        .bind(note.id)
        .bind(note.user_id)
        .bind(note.title_cipher.clone())
        .bind(note.content_cipher.clone())
        .bind(note.nonce.clone())
        .bind(note.version)
        .bind(note.format.clone())
        .bind(note.tags.clone())
        .bind(note.created_at)
        .bind(note.updated_at)
        .fetch_one(&self.pool)
        .await
        .map_err(|e| CoreError::Database(e.to_string()))
    }

    async fn update_note(&self, note: Note) -> Result<Note> {
        sqlx::query_as::<_, Note>(
            r"
            UPDATE notes
            SET title_cipher = $1, content_cipher = $2, nonce = $3, version = $4, format = $5, tags = $6, updated_at = $7
            WHERE id = $8 AND user_id = $9
            RETURNING *
            "
        )
        .bind(note.title_cipher.clone())
        .bind(note.content_cipher.clone())
        .bind(note.nonce.clone())
        .bind(note.version)
        .bind(note.format.clone())
        .bind(note.tags.clone())
        .bind(chrono::Utc::now())
        .bind(note.id)
        .bind(note.user_id)
        .fetch_one(&self.pool)
        .await
        .map_err(|e| CoreError::Database(e.to_string()))
    }

    async fn delete_note(&self, user_id: Uuid, note_id: Uuid) -> Result<()> {
        sqlx::query("UPDATE notes SET deleted_at = NOW() WHERE id = $1 AND user_id = $2")
            .bind(note_id)
            .bind(user_id)
            .execute(&self.pool)
            .await
            .map_err(|e| CoreError::Database(e.to_string()))?;
        Ok(())
    }
}
