// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

use axum::{extract::State, http::StatusCode, Json};
use chrono::{Duration, Utc};
use nyrex_core::error::CoreError;
use nyrex_core::models::{
    AuthResponse, LoginRequest, RefreshRequest, RefreshToken, RegisterRequest, TokenClaims,
};
use uuid::Uuid;

use crate::auth_utils::{hash_password, hash_token, verify_password};
use crate::error::{ApiError, ApiResult};
use crate::jwt;
use crate::AppState;

const ACCESS_TOKEN_TTL_SECS: i64 = 900; // 15 minutes
const REFRESH_TOKEN_TTL_DAYS: i64 = 30;
const MIN_SECRET_LEN: usize = 8;
const MAX_SECRET_LEN: usize = 1024;

/// POST /auth/register
pub async fn register(
    State(state): State<AppState>,
    Json(body): Json<RegisterRequest>,
) -> ApiResult<(StatusCode, Json<AuthResponse>)> {
    let email = normalize_email(&body.email)?;
    validate_secret(&body.password)?;

    let password = body.password;
    let password_hash = tokio::task::spawn_blocking(move || hash_password(&password))
        .await
        .map_err(|e| ApiError::Internal(e.to_string()))?
        .map_err(|e| ApiError::Internal(e.to_string()))?;

    let user = state
        .auth_store
        .create_user(Uuid::new_v4(), &email, &password_hash, body.display_name.as_deref())
        .await
        .map_err(|e| match e {
            CoreError::Conflict(_) => ApiError::Conflict("email already registered"),
            other => other.into(),
        })?;

    let auth_response = generate_token_pair(&state, user.id).await?;
    Ok((StatusCode::CREATED, Json(auth_response)))
}

/// POST /auth/login
pub async fn login(
    State(state): State<AppState>,
    Json(body): Json<LoginRequest>,
) -> ApiResult<Json<AuthResponse>> {
    const INVALID: ApiError = ApiError::Unauthorized("invalid email or password");

    let email = normalize_email(&body.email).map_err(|_| INVALID)?;
    let user = state.auth_store.get_user_by_email(&email).await?.ok_or(INVALID)?;

    let password = body.password;
    let stored_hash = user.password_hash.clone();
    let valid = tokio::task::spawn_blocking(move || verify_password(&password, &stored_hash))
        .await
        .map_err(|e| ApiError::Internal(e.to_string()))?
        .map_err(|e| ApiError::Internal(e.to_string()))?;

    if !valid {
        return Err(INVALID);
    }

    Ok(Json(generate_token_pair(&state, user.id).await?))
}

/// POST /auth/refresh — single-use rotation: the presented token is consumed atomically.
pub async fn refresh(
    State(state): State<AppState>,
    Json(body): Json<RefreshRequest>,
) -> ApiResult<Json<AuthResponse>> {
    let consumed = state
        .auth_store
        .consume_refresh_token(&hash_token(&body.refresh_token))
        .await?
        .ok_or(ApiError::Unauthorized("invalid or expired refresh token"))?;

    Ok(Json(generate_token_pair(&state, consumed.user_id).await?))
}

fn normalize_email(raw: &str) -> ApiResult<String> {
    let email = raw.trim().to_lowercase();
    let valid = email.len() <= 255
        && email
            .split_once('@')
            .is_some_and(|(local, domain)| !local.is_empty() && domain.contains('.'));
    if valid {
        Ok(email)
    } else {
        Err(ApiError::BadRequest("invalid email"))
    }
}

fn validate_secret(secret: &str) -> ApiResult<()> {
    let len = secret.chars().count();
    if (MIN_SECRET_LEN..=MAX_SECRET_LEN).contains(&len) {
        Ok(())
    } else {
        Err(ApiError::BadRequest("password must be 8-1024 characters"))
    }
}

/// Generates an access token + refresh token pair and stores the refresh token hash.
async fn generate_token_pair(state: &AppState, user_id: Uuid) -> ApiResult<AuthResponse> {
    let now = Utc::now();
    let claims = TokenClaims {
        sub: user_id.to_string(),
        iat: now.timestamp(),
        exp: (now + Duration::seconds(ACCESS_TOKEN_TTL_SECS)).timestamp(),
    };

    let access_token = jwt::encode_token(&claims, &state.jwt_private_key)
        .map_err(|e| ApiError::Internal(e.to_string()))?;

    // Two v4 UUIDs = 244 bits of OS randomness; only the BLAKE3 hash is stored.
    let raw_refresh_token = format!("{}{}", Uuid::new_v4().simple(), Uuid::new_v4().simple());
    let refresh_record = RefreshToken {
        id: Uuid::new_v4(),
        user_id,
        token_hash: hash_token(&raw_refresh_token),
        expires_at: now + Duration::days(REFRESH_TOKEN_TTL_DAYS),
        revoked: false,
        created_at: now,
    };
    state.auth_store.store_refresh_token(&refresh_record).await?;

    Ok(AuthResponse {
        access_token,
        refresh_token: raw_refresh_token,
        token_type: "Bearer".to_string(),
        expires_in: ACCESS_TOKEN_TTL_SECS,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn email_is_normalized_and_validated() {
        assert_eq!(normalize_email("  Foo@Example.COM ").ok().as_deref(), Some("foo@example.com"));
        assert!(normalize_email("no-at-sign").is_err());
        assert!(normalize_email("@example.com").is_err());
        assert!(normalize_email("a@localhost").is_err());
    }

    #[test]
    fn secret_length_is_bounded() {
        assert!(validate_secret("1234567").is_err());
        assert!(validate_secret("12345678").is_ok());
        assert!(validate_secret(&"x".repeat(1025)).is_err());
    }
}
