// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

use nyrex_core::error::{CoreError, Result};
use nyrex_core::models::{KeyMaterial, RefreshToken, User};
use sqlx::PgPool;
use uuid::Uuid;

/// Postgres `unique_violation` SQLSTATE.
const UNIQUE_VIOLATION: &str = "23505";

pub struct PgAuthStore {
    pub pool: PgPool,
}

#[allow(clippy::needless_pass_by_value)] // Used as `map_err(db)`.
fn db(e: sqlx::Error) -> CoreError {
    CoreError::Database(e.to_string())
}

#[allow(clippy::missing_errors_doc)] // Every method fails only with `CoreError::Database` unless noted.
impl PgAuthStore {
    #[must_use]
    pub const fn new(pool: PgPool) -> Self {
        Self { pool }
    }

    /// Create an Account with the hash of its Auth Key and its key material.
    ///
    /// Returns `CoreError::Conflict` if the email is already registered.
    pub async fn create_user(
        &self,
        id: Uuid,
        email: &str,
        auth_key_hash: &str,
        key: &KeyMaterial,
    ) -> Result<User> {
        sqlx::query_as::<_, User>(
            r"
            INSERT INTO users (id, email, auth_key_hash, kdf_version, kdf_memory_kib,
                               kdf_iterations, kdf_parallelism, salt, wrapped_wk, verifier)
            VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
            RETURNING *
            ",
        )
        .bind(id)
        .bind(email)
        .bind(auth_key_hash)
        .bind(key.kdf_version)
        .bind(key.kdf_memory_kib)
        .bind(key.kdf_iterations)
        .bind(key.kdf_parallelism)
        .bind(&key.salt)
        .bind(&key.wrapped_wk)
        .bind(&key.verifier)
        .fetch_one(&self.pool)
        .await
        .map_err(|e| match &e {
            sqlx::Error::Database(d) if d.code().as_deref() == Some(UNIQUE_VIOLATION) => {
                CoreError::Conflict("email already registered".to_string())
            }
            _ => db(e),
        })
    }

    pub async fn get_user_by_email(&self, email: &str) -> Result<Option<User>> {
        sqlx::query_as::<_, User>("SELECT * FROM users WHERE email = $1")
            .bind(email)
            .fetch_optional(&self.pool)
            .await
            .map_err(db)
    }

    pub async fn get_user(&self, id: Uuid) -> Result<Option<User>> {
        sqlx::query_as::<_, User>("SELECT * FROM users WHERE id = $1")
            .bind(id)
            .fetch_optional(&self.pool)
            .await
            .map_err(db)
    }

    /// Master Password change (D-046): new Auth Key hash and key material,
    /// `key_version + 1` and every refresh token revoked, in one transaction.
    /// `expected_key_version` makes two concurrent changes fail instead of
    /// silently overwriting each other (`CoreError::Conflict`).
    pub async fn replace_key(
        &self,
        user_id: Uuid,
        expected_key_version: i32,
        auth_key_hash: &str,
        key: &KeyMaterial,
    ) -> Result<User> {
        let mut tx = self.pool.begin().await.map_err(db)?;
        let user = sqlx::query_as::<_, User>(
            r"
            UPDATE users
            SET auth_key_hash = $3, kdf_version = $4, kdf_memory_kib = $5,
                kdf_iterations = $6, kdf_parallelism = $7, salt = $8,
                wrapped_wk = $9, verifier = $10,
                key_version = key_version + 1, updated_at = NOW()
            WHERE id = $1 AND key_version = $2
            RETURNING *
            ",
        )
        .bind(user_id)
        .bind(expected_key_version)
        .bind(auth_key_hash)
        .bind(key.kdf_version)
        .bind(key.kdf_memory_kib)
        .bind(key.kdf_iterations)
        .bind(key.kdf_parallelism)
        .bind(&key.salt)
        .bind(&key.wrapped_wk)
        .bind(&key.verifier)
        .fetch_optional(&mut *tx)
        .await
        .map_err(db)?
        .ok_or_else(|| CoreError::Conflict("key changed concurrently".to_string()))?;

        sqlx::query("UPDATE refresh_tokens SET revoked = true WHERE user_id = $1")
            .bind(user_id)
            .execute(&mut *tx)
            .await
            .map_err(db)?;
        tx.commit().await.map_err(db)?;
        Ok(user)
    }

    /// Store a new refresh token (only its hash).
    pub async fn store_refresh_token(&self, token: &RefreshToken) -> Result<()> {
        sqlx::query(
            r"
            INSERT INTO refresh_tokens (id, user_id, token_hash, expires_at, revoked, created_at)
            VALUES ($1, $2, $3, $4, $5, $6)
            ",
        )
        .bind(token.id)
        .bind(token.user_id)
        .bind(&token.token_hash)
        .bind(token.expires_at)
        .bind(token.revoked)
        .bind(token.created_at)
        .execute(&self.pool)
        .await
        .map_err(db)?;
        Ok(())
    }

    /// Atomically revoke a valid (non-revoked, non-expired) refresh token and return it.
    ///
    /// A single `UPDATE ... RETURNING` guarantees that two concurrent requests with the
    /// same token cannot both succeed: only one of them sees the row as not revoked.
    pub async fn consume_refresh_token(&self, token_hash: &str) -> Result<Option<RefreshToken>> {
        sqlx::query_as::<_, RefreshToken>(
            r"
            UPDATE refresh_tokens
            SET revoked = true
            WHERE token_hash = $1 AND revoked = false AND expires_at > NOW()
            RETURNING *
            ",
        )
        .bind(token_hash)
        .fetch_optional(&self.pool)
        .await
        .map_err(db)
    }

    /// Revoke one session of `user_id` (sign out). Unknown tokens are ignored.
    pub async fn revoke_refresh_token(&self, user_id: Uuid, token_hash: &str) -> Result<()> {
        sqlx::query(
            "UPDATE refresh_tokens SET revoked = true WHERE user_id = $1 AND token_hash = $2",
        )
        .bind(user_id)
        .bind(token_hash)
        .execute(&self.pool)
        .await
        .map_err(db)?;
        Ok(())
    }
}
