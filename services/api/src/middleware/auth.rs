// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

use axum::{
    extract::{Request, State},
    middleware::Next,
    response::Response,
};
use uuid::Uuid;

use crate::error::ApiError;
use crate::jwt;
use crate::AppState;

/// Authenticated user ID extracted from the JWT.
/// Handlers can use `Extension<AuthUser>` to access the authenticated user.
#[derive(Debug, Clone)]
pub struct AuthUser {
    pub user_id: Uuid,
}

/// Axum middleware that validates the `Authorization: Bearer <token>` header
/// and injects an `AuthUser` extension into the request.
pub async fn require_auth(
    State(state): State<AppState>,
    mut request: Request,
    next: Next,
) -> Result<Response, ApiError> {
    let token = request
        .headers()
        .get(axum::http::header::AUTHORIZATION)
        .and_then(|value| value.to_str().ok())
        .and_then(|value| value.strip_prefix("Bearer "))
        .ok_or(ApiError::Unauthorized("missing or malformed bearer token"))?;

    let claims = jwt::decode_token(token, &state.jwt_public_key).map_err(|e| {
        tracing::debug!(error = %e, "rejected access token");
        ApiError::Unauthorized("invalid token")
    })?;

    let user_id =
        Uuid::parse_str(&claims.sub).map_err(|_| ApiError::Unauthorized("invalid token"))?;

    // D-046: a Master Password change (key_version + 1) ends every session
    // issued before it, including access tokens that have not expired yet.
    let current = state.auth_store.get_user(user_id).await?;
    if current.is_none_or(|user| user.key_version != claims.kv) {
        return Err(ApiError::Unauthorized("session ended"));
    }

    request.extensions_mut().insert(AuthUser { user_id });
    Ok(next.run(request).await)
}
