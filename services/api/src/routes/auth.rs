// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

//! Account endpoints (`docs/architecture/auth_sso.md`, D-046). The server
//! receives only the Auth Key derived on the device, never the Master
//! Password, and stores the key material as opaque bytes.

use std::sync::OnceLock;

use axum::{extract::State, http::StatusCode, Extension, Json};
use chrono::{Duration, Utc};
use nyrex_core::error::CoreError;
use nyrex_core::models::{
    AuthResponse, ChangeKeyRequest, KeyMaterial, LoginRequest, PreloginRequest, PreloginResponse,
    RefreshRequest, RefreshToken, RegisterRequest, TokenClaims, User,
};
use uuid::Uuid;

use crate::auth_utils::{fake_salt, hash_secret, hash_token, verify_secret};
use crate::error::{ApiError, ApiResult};
use crate::jwt;
use crate::middleware::auth::AuthUser;
use crate::AppState;

const ACCESS_TOKEN_TTL_SECS: i64 = 900; // 15 minutes
const REFRESH_TOKEN_TTL_DAYS: i64 = 30;
/// HKDF-SHA256 output (`security.md` §1).
const AUTH_KEY_LEN: usize = 32;
const SALT_LEN: usize = 16;
/// AES-GCM nonce (12) + tag (16) + 32-byte Workspace Key.
const WRAPPED_WK_LEN: usize = 60;

/// Default Argon2id parameters (`security.md` §1), returned for unknown emails.
const DEFAULT_KDF: (i32, i32, i32, i32) = (1, 19_456, 2, 1);

/// POST /auth/prelogin — KDF parameters and salt for deriving the Auth Key.
pub async fn prelogin(
    State(state): State<AppState>,
    Json(body): Json<PreloginRequest>,
) -> ApiResult<Json<PreloginResponse>> {
    let email = normalize_email(&body.email)?;
    let response = match state.auth_store.get_user_by_email(&email).await? {
        Some(user) => PreloginResponse {
            kdf_version: user.kdf_version,
            kdf_memory_kib: user.kdf_memory_kib,
            kdf_iterations: user.kdf_iterations,
            kdf_parallelism: user.kdf_parallelism,
            salt: user.salt,
        },
        None => PreloginResponse {
            kdf_version: DEFAULT_KDF.0,
            kdf_memory_kib: DEFAULT_KDF.1,
            kdf_iterations: DEFAULT_KDF.2,
            kdf_parallelism: DEFAULT_KDF.3,
            salt: fake_salt(&state.prelogin_secret, &email),
        },
    };
    Ok(Json(response))
}

/// POST /auth/register
pub async fn register(
    State(state): State<AppState>,
    Json(body): Json<RegisterRequest>,
) -> ApiResult<(StatusCode, Json<AuthResponse>)> {
    let email = normalize_email(&body.email)?;
    validate_auth_key(&body.auth_key)?;
    validate_key_material(&body.key)?;

    let auth_key_hash = hash_off_runtime(body.auth_key).await?;
    let user = state
        .auth_store
        .create_user(Uuid::new_v4(), &email, &auth_key_hash, &body.key)
        .await
        .map_err(|e| match e {
            CoreError::Conflict(_) => ApiError::Conflict("email already registered"),
            other => other.into(),
        })?;

    Ok((StatusCode::CREATED, Json(generate_token_pair(&state, &user).await?)))
}

/// POST /auth/login
pub async fn login(
    State(state): State<AppState>,
    Json(body): Json<LoginRequest>,
) -> ApiResult<Json<AuthResponse>> {
    const INVALID: ApiError = ApiError::Unauthorized("invalid email or auth key");

    let email = normalize_email(&body.email).map_err(|_| INVALID)?;
    let user = state.auth_store.get_user_by_email(&email).await?;

    // Unknown emails still pay for one Argon2 verification, so the response
    // time does not reveal whether the Account exists.
    let stored_hash =
        user.as_ref().map_or_else(|| dummy_hash().to_string(), |u| u.auth_key_hash.clone());
    let valid = verify_off_runtime(body.auth_key, stored_hash).await?;

    match user {
        Some(user) if valid => Ok(Json(generate_token_pair(&state, &user).await?)),
        _ => Err(INVALID),
    }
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

    let user = state
        .auth_store
        .get_user(consumed.user_id)
        .await?
        .ok_or(ApiError::Unauthorized("invalid or expired refresh token"))?;
    Ok(Json(generate_token_pair(&state, &user).await?))
}

/// POST /auth/key — Master Password change (D-046). Requires the current
/// Auth Key; revokes every other session.
pub async fn change_key(
    State(state): State<AppState>,
    Extension(session): Extension<AuthUser>,
    Json(body): Json<ChangeKeyRequest>,
) -> ApiResult<Json<AuthResponse>> {
    const INVALID: ApiError = ApiError::Unauthorized("invalid auth key");

    validate_auth_key(&body.new_auth_key)?;
    validate_key_material(&body.key)?;
    let user = state.auth_store.get_user(session.user_id).await?.ok_or(INVALID)?;
    if !verify_off_runtime(body.current_auth_key, user.auth_key_hash.clone()).await? {
        return Err(INVALID);
    }

    let new_hash = hash_off_runtime(body.new_auth_key).await?;
    let updated = state
        .auth_store
        .replace_key(user.id, user.key_version, &new_hash, &body.key)
        .await
        .map_err(|e| match e {
            CoreError::Conflict(_) => ApiError::Conflict("key changed on another device"),
            other => other.into(),
        })?;
    Ok(Json(generate_token_pair(&state, &updated).await?))
}

/// POST /auth/logout — revokes the given session of the caller.
pub async fn logout(
    State(state): State<AppState>,
    Extension(session): Extension<AuthUser>,
    Json(body): Json<RefreshRequest>,
) -> ApiResult<StatusCode> {
    state
        .auth_store
        .revoke_refresh_token(session.user_id, &hash_token(&body.refresh_token))
        .await?;
    Ok(StatusCode::NO_CONTENT)
}

fn dummy_hash() -> &'static str {
    static HASH: OnceLock<String> = OnceLock::new();
    HASH.get_or_init(|| hash_secret(&[0u8; AUTH_KEY_LEN]).expect("argon2 hashing of a constant"))
}

async fn hash_off_runtime(secret: Vec<u8>) -> ApiResult<String> {
    tokio::task::spawn_blocking(move || hash_secret(&secret))
        .await
        .map_err(|e| ApiError::Internal(e.to_string()))?
        .map_err(|e| ApiError::Internal(e.to_string()))
}

async fn verify_off_runtime(secret: Vec<u8>, hash: String) -> ApiResult<bool> {
    tokio::task::spawn_blocking(move || verify_secret(&secret, &hash))
        .await
        .map_err(|e| ApiError::Internal(e.to_string()))?
        .map_err(|e| ApiError::Internal(e.to_string()))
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

const fn validate_auth_key(auth_key: &[u8]) -> ApiResult<()> {
    if auth_key.len() == AUTH_KEY_LEN {
        Ok(())
    } else {
        Err(ApiError::BadRequest("auth key must be 32 bytes"))
    }
}

/// Sanity limits only: the server cannot check the material itself.
fn validate_key_material(key: &KeyMaterial) -> ApiResult<()> {
    let valid = key.kdf_version == 1
        && (8_192..=1_048_576).contains(&key.kdf_memory_kib)
        && (1..=10).contains(&key.kdf_iterations)
        && (1..=8).contains(&key.kdf_parallelism)
        && key.salt.len() == SALT_LEN
        && key.wrapped_wk.len() == WRAPPED_WK_LEN
        && (28..=256).contains(&key.verifier.len());
    if valid {
        Ok(())
    } else {
        Err(ApiError::BadRequest("invalid key material"))
    }
}

/// Generates an access token + refresh token pair and stores the refresh token hash.
async fn generate_token_pair(state: &AppState, user: &User) -> ApiResult<AuthResponse> {
    let now = Utc::now();
    let claims = TokenClaims {
        sub: user.id.to_string(),
        iat: now.timestamp(),
        exp: (now + Duration::seconds(ACCESS_TOKEN_TTL_SECS)).timestamp(),
        kv: user.key_version,
    };

    let access_token = jwt::encode_token(&claims, &state.jwt_private_key)
        .map_err(|e| ApiError::Internal(e.to_string()))?;

    // Two v4 UUIDs = 244 bits of OS randomness; only the BLAKE3 hash is stored.
    let raw_refresh_token = format!("{}{}", Uuid::new_v4().simple(), Uuid::new_v4().simple());
    let refresh_record = RefreshToken {
        id: Uuid::new_v4(),
        user_id: user.id,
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
        user_id: user.id,
        key_version: user.key_version,
        key: user.key_material(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn material() -> KeyMaterial {
        KeyMaterial {
            kdf_version: 1,
            kdf_memory_kib: 19_456,
            kdf_iterations: 2,
            kdf_parallelism: 1,
            salt: vec![1; SALT_LEN],
            wrapped_wk: vec![2; WRAPPED_WK_LEN],
            verifier: vec![3; 45],
        }
    }

    #[test]
    fn email_is_normalized_and_validated() {
        assert_eq!(normalize_email("  Foo@Example.COM ").ok().as_deref(), Some("foo@example.com"));
        assert!(normalize_email("no-at-sign").is_err());
        assert!(normalize_email("@example.com").is_err());
        assert!(normalize_email("a@localhost").is_err());
    }

    #[test]
    fn auth_key_must_be_32_bytes() {
        assert!(validate_auth_key(&[0; 32]).is_ok());
        assert!(validate_auth_key(&[0; 31]).is_err());
        assert!(validate_auth_key(b"a plain password").is_err());
    }

    #[test]
    fn key_material_is_sanity_checked() {
        assert!(validate_key_material(&material()).is_ok());
        assert!(validate_key_material(&KeyMaterial { salt: vec![1; 8], ..material() }).is_err());
        assert!(validate_key_material(&KeyMaterial { kdf_iterations: 0, ..material() }).is_err());
        assert!(validate_key_material(&KeyMaterial { kdf_version: 2, ..material() }).is_err());
        assert!(
            validate_key_material(&KeyMaterial { wrapped_wk: vec![0; 32], ..material() }).is_err()
        );
    }
}
