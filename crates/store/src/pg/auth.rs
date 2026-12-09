// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

use nyrex_core::error::{CoreError, Result};
use nyrex_core::models::{RefreshToken, User};
use sqlx::PgPool;
use uuid::Uuid;

/// Postgres `unique_violation` SQLSTATE.
const UNIQUE_VIOLATION: &str = "23505";

pub struct PgAuthStore {
    pub pool: PgPool,
}

#[allow(clippy::missing_errors_doc)] // Every method fails only with `CoreError::Database` unless noted.
impl PgAuthStore {
    #[must_use]
    pub const fn new(pool: PgPool) -> Self {
        Self { pool }
    }

    /// Create a new user with a pre-hashed credential.
    ///
    /// Returns `CoreError::Conflict` if the email is already registered.
    pub async fn create_user(
        &self,
        id: Uuid,
        email: &str,
        password_hash: &str,
        display_name: Option<&str>,
    ) -> Result<User> {
        sqlx::query_as::<_, User>(
            r"
            INSERT INTO users (id, email, password_hash, display_name, created_at, updated_at)
            VALUES ($1, $2, $3, $4, NOW(), NOW())
            RETURNING *
            ",
        )
        .bind(id)
        .bind(email)
        .bind(password_hash)
        .bind(display_name)
        .fetch_one(&self.pool)
        .await
        .map_err(|e| match &e {
            sqlx::Error::Database(db) if db.code().as_deref() == Some(UNIQUE_VIOLATION) => {
                CoreError::Conflict("email already registered".to_string())
            }
            _ => CoreError::Database(e.to_string()),
        })
    }

    /// Find a user by email address.
    pub async fn get_user_by_email(&self, email: &str) -> Result<Option<User>> {
        sqlx::query_as::<_, User>("SELECT * FROM users WHERE email = $1")
            .bind(email)
            .fetch_optional(&self.pool)
            .await
            .map_err(|e| CoreError::Database(e.to_string()))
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
        .map_err(|e| CoreError::Database(e.to_string()))?;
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
        .map_err(|e| CoreError::Database(e.to_string()))
    }

    /// Revoke all refresh tokens for a user (logout everywhere).
    pub async fn revoke_all_user_tokens(&self, user_id: Uuid) -> Result<()> {
        sqlx::query("UPDATE refresh_tokens SET revoked = true WHERE user_id = $1")
            .bind(user_id)
            .execute(&self.pool)
            .await
            .map_err(|e| CoreError::Database(e.to_string()))?;
        Ok(())
    }
}
