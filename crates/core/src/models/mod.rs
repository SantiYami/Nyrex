// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

//! API and storage models. The server only ever handles opaque encrypted
//! bytes (D-003, D-045) and a hash of the Auth Key (D-046).

use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use sqlx::FromRow;
use uuid::Uuid;

/// Serde helper: `Vec<u8>` as standard Base64 in JSON.
pub mod b64 {
    use base64::{engine::general_purpose::STANDARD, Engine as _};
    use serde::{Deserialize, Deserializer, Serializer};

    /// # Errors
    /// Never fails for a string serializer.
    pub fn serialize<S: Serializer>(bytes: &[u8], s: S) -> Result<S::Ok, S::Error> {
        s.serialize_str(&STANDARD.encode(bytes))
    }

    /// # Errors
    /// Fails when the value is not a string or not valid Base64.
    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Vec<u8>, D::Error> {
        let raw = String::deserialize(d)?;
        STANDARD.decode(raw).map_err(serde::de::Error::custom)
    }
}

// ── Accounts ────────────────────────────────────────────────────────────

#[derive(Debug, Clone, PartialEq, Eq, FromRow)]
pub struct User {
    pub id: Uuid,
    pub email: String,
    /// Argon2id PHC hash of the Auth Key. Never leaves the server.
    pub auth_key_hash: String,
    pub kdf_version: i32,
    pub kdf_memory_kib: i32,
    pub kdf_iterations: i32,
    pub kdf_parallelism: i32,
    pub salt: Vec<u8>,
    pub wrapped_wk: Vec<u8>,
    pub verifier: Vec<u8>,
    pub key_version: i32,
    pub sso_provider: Option<String>,
    pub sso_sub: Option<String>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
}

impl User {
    #[must_use]
    pub fn key_material(&self) -> KeyMaterial {
        KeyMaterial {
            kdf_version: self.kdf_version,
            kdf_memory_kib: self.kdf_memory_kib,
            kdf_iterations: self.kdf_iterations,
            kdf_parallelism: self.kdf_parallelism,
            salt: self.salt.clone(),
            wrapped_wk: self.wrapped_wk.clone(),
            verifier: self.verifier.clone(),
        }
    }
}

/// Workspace key metadata of an Account (`security.md` §2). Opaque to the
/// server: the wrapped WK and the verifier can only be opened with the
/// Master Password.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct KeyMaterial {
    pub kdf_version: i32,
    pub kdf_memory_kib: i32,
    pub kdf_iterations: i32,
    pub kdf_parallelism: i32,
    #[serde(with = "b64")]
    pub salt: Vec<u8>,
    #[serde(with = "b64")]
    pub wrapped_wk: Vec<u8>,
    #[serde(with = "b64")]
    pub verifier: Vec<u8>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq, FromRow)]
pub struct RefreshToken {
    pub id: Uuid,
    pub user_id: Uuid,
    pub token_hash: String,
    pub expires_at: DateTime<Utc>,
    pub revoked: bool,
    pub created_at: DateTime<Utc>,
}

/// `POST /auth/prelogin`
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PreloginRequest {
    pub email: String,
}

/// KDF parameters and salt the client needs to derive the Auth Key.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct PreloginResponse {
    pub kdf_version: i32,
    pub kdf_memory_kib: i32,
    pub kdf_iterations: i32,
    pub kdf_parallelism: i32,
    #[serde(with = "b64")]
    pub salt: Vec<u8>,
}

/// `POST /auth/register`
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RegisterRequest {
    pub email: String,
    #[serde(with = "b64")]
    pub auth_key: Vec<u8>,
    pub key: KeyMaterial,
}

/// `POST /auth/login`
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct LoginRequest {
    pub email: String,
    #[serde(with = "b64")]
    pub auth_key: Vec<u8>,
}

/// `POST /auth/refresh` and `POST /auth/logout`
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RefreshRequest {
    pub refresh_token: String,
}

/// `POST /auth/key` — Master Password change (D-046).
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ChangeKeyRequest {
    #[serde(with = "b64")]
    pub current_auth_key: Vec<u8>,
    #[serde(with = "b64")]
    pub new_auth_key: Vec<u8>,
    pub key: KeyMaterial,
}

/// Response body for successful auth operations.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AuthResponse {
    pub access_token: String,
    pub refresh_token: String,
    pub token_type: String,
    pub expires_in: i64,
    pub user_id: Uuid,
    pub key_version: i32,
    pub key: KeyMaterial,
}

/// JWT payload claims
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TokenClaims {
    /// Subject (user ID)
    pub sub: String,
    /// Issued at (unix timestamp, seconds)
    pub iat: i64,
    /// Expiration (unix timestamp, seconds)
    pub exp: i64,
    /// `users.key_version` when issued: a Master Password change ends every
    /// other session at once, not only at refresh (D-046).
    pub kv: i32,
}

// ── Sync (D-045) ────────────────────────────────────────────────────────

/// A stored encrypted record.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq, FromRow)]
pub struct SyncRecord {
    pub id: Uuid,
    pub entity_type: String,
    #[serde(with = "b64")]
    pub payload: Vec<u8>,
    pub version: i32,
    pub deleted: bool,
    pub seq: i64,
    pub updated_at: DateTime<Utc>,
}

/// One record in `POST /sync/push`.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct PushRecord {
    pub id: Uuid,
    pub entity_type: String,
    #[serde(with = "b64")]
    pub payload: Vec<u8>,
    /// Last version the client agreed with the server; 0 = new record.
    pub base_version: i32,
    pub deleted: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PushRequest {
    pub records: Vec<PushRecord>,
}

/// Per-record outcome of a push.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(tag = "status", rename_all = "snake_case")]
pub enum PushOutcome {
    Accepted { id: Uuid, version: i32, seq: i64 },
    Conflict { id: Uuid, record: SyncRecord },
    Rejected { id: Uuid, reason: String },
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PushResponse {
    pub results: Vec<PushOutcome>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PullResponse {
    pub records: Vec<SyncRecord>,
    pub has_more: bool,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bytes_travel_as_base64() {
        let record = PushRecord {
            id: Uuid::nil(),
            entity_type: "note".to_string(),
            payload: vec![0, 1, 2, 255],
            base_version: 0,
            deleted: false,
        };
        let json = serde_json::to_value(&record).expect("serialize");
        assert_eq!(json["payload"], "AAEC/w==");
        let back: PushRecord = serde_json::from_value(json).expect("deserialize");
        assert_eq!(back, record);
    }

    #[test]
    fn push_outcome_is_tagged() {
        let outcome = PushOutcome::Accepted { id: Uuid::nil(), version: 2, seq: 7 };
        let json = serde_json::to_value(&outcome).expect("serialize");
        assert_eq!(json["status"], "accepted");
        assert_eq!(json["version"], 2);
    }
}
