// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

use nyrex_core::error::{CoreError, Result};
use nyrex_core::models::{PushOutcome, PushRecord, SyncRecord};
use nyrex_sync::{decide, validate, PushDecision};
use sqlx::{PgPool, Postgres, Transaction};
use uuid::Uuid;

pub mod auth;
pub use auth::PgAuthStore;

#[allow(clippy::needless_pass_by_value)] // Used as `map_err(db)`.
fn db(e: sqlx::Error) -> CoreError {
    CoreError::Database(e.to_string())
}

/// Encrypted records of every Account (`docs/architecture/sync.md`, D-045).
/// Every query is scoped by `user_id`; the primary key is `(user_id, id)`.
pub struct PgRecordStore {
    pub pool: PgPool,
}

impl PgRecordStore {
    #[must_use]
    pub const fn new(pool: PgPool) -> Self {
        Self { pool }
    }

    /// Applies a batch of pushed records in one transaction.
    ///
    /// # Errors
    /// `CoreError::Database` on a database failure (nothing is written).
    pub async fn push(&self, user_id: Uuid, records: &[PushRecord]) -> Result<Vec<PushOutcome>> {
        let mut tx = self.pool.begin().await.map_err(db)?;
        let mut outcomes = Vec::with_capacity(records.len());
        for record in records {
            outcomes.push(Self::push_one(&mut tx, user_id, record).await?);
        }
        tx.commit().await.map_err(db)?;
        Ok(outcomes)
    }

    async fn push_one(
        tx: &mut Transaction<'_, Postgres>,
        user_id: Uuid,
        record: &PushRecord,
    ) -> Result<PushOutcome> {
        if let Err(reason) = validate(record) {
            return Ok(PushOutcome::Rejected { id: record.id, reason: reason.to_string() });
        }

        // Row lock: concurrent pushes of the same record are serialized.
        let current: Option<(i32, String)> = sqlx::query_as(
            "SELECT version, entity_type FROM records WHERE user_id = $1 AND id = $2 FOR UPDATE",
        )
        .bind(user_id)
        .bind(record.id)
        .fetch_optional(&mut **tx)
        .await
        .map_err(db)?;

        if let Some((_, entity_type)) = &current {
            if *entity_type != record.entity_type {
                return Ok(PushOutcome::Rejected {
                    id: record.id,
                    reason: "entity type mismatch".to_string(),
                });
            }
        }

        let PushDecision::Write { version } =
            decide(record.base_version, current.as_ref().map(|(v, _)| *v))
        else {
            return Self::conflict(tx, user_id, record.id).await;
        };

        let written: Option<(i32, i64)> = if current.is_some() {
            sqlx::query_as(
                r"
                UPDATE records
                SET payload = $3, version = $4, deleted = $5,
                    seq = nextval('record_seq'), updated_at = NOW()
                WHERE user_id = $1 AND id = $2
                RETURNING version, seq
                ",
            )
            .bind(user_id)
            .bind(record.id)
            .bind(&record.payload)
            .bind(version)
            .bind(record.deleted)
            .fetch_optional(&mut **tx)
            .await
            .map_err(db)?
        } else {
            // Two devices creating the same id at once: the loser gets a conflict.
            sqlx::query_as(
                r"
                INSERT INTO records (user_id, id, entity_type, payload, version, deleted)
                VALUES ($1, $2, $3, $4, $5, $6)
                ON CONFLICT (user_id, id) DO NOTHING
                RETURNING version, seq
                ",
            )
            .bind(user_id)
            .bind(record.id)
            .bind(&record.entity_type)
            .bind(&record.payload)
            .bind(version)
            .bind(record.deleted)
            .fetch_optional(&mut **tx)
            .await
            .map_err(db)?
        };

        match written {
            Some((version, seq)) => Ok(PushOutcome::Accepted { id: record.id, version, seq }),
            None => Self::conflict(tx, user_id, record.id).await,
        }
    }

    async fn conflict(
        tx: &mut Transaction<'_, Postgres>,
        user_id: Uuid,
        id: Uuid,
    ) -> Result<PushOutcome> {
        let record = sqlx::query_as::<_, SyncRecord>(
            r"
            SELECT id, entity_type, payload, version, deleted, seq, updated_at
            FROM records WHERE user_id = $1 AND id = $2
            ",
        )
        .bind(user_id)
        .bind(id)
        .fetch_one(&mut **tx)
        .await
        .map_err(db)?;
        Ok(PushOutcome::Conflict { id, record })
    }

    /// Records changed after `after` (exclusive), oldest first. Returns at
    /// most `limit` records and whether more are waiting.
    ///
    /// # Errors
    /// `CoreError::Database` on a database failure.
    pub async fn pull(
        &self,
        user_id: Uuid,
        after: i64,
        limit: i64,
    ) -> Result<(Vec<SyncRecord>, bool)> {
        let mut records = sqlx::query_as::<_, SyncRecord>(
            r"
            SELECT id, entity_type, payload, version, deleted, seq, updated_at
            FROM records
            WHERE user_id = $1 AND seq > $2
            ORDER BY seq
            LIMIT $3
            ",
        )
        .bind(user_id)
        .bind(after)
        .bind(limit + 1)
        .fetch_all(&self.pool)
        .await
        .map_err(db)?;

        let has_more = records.len() > usize::try_from(limit).unwrap_or(usize::MAX);
        if has_more {
            records.pop();
        }
        Ok((records, has_more))
    }
}
