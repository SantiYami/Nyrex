// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

//! Sync endpoints (`docs/architecture/sync.md`, D-045). The owner is always
//! the JWT subject; payloads are opaque encrypted bytes.

use axum::{
    extract::{Extension, Query, State},
    Json,
};
use nyrex_core::models::{PullResponse, PushRequest, PushResponse};
use nyrex_sync::MAX_BATCH;
use serde::Deserialize;

use crate::error::{ApiError, ApiResult};
use crate::middleware::auth::AuthUser;
use crate::AppState;

/// POST /sync/push — per-record optimistic concurrency.
pub async fn push(
    State(state): State<AppState>,
    Extension(session): Extension<AuthUser>,
    Json(body): Json<PushRequest>,
) -> ApiResult<Json<PushResponse>> {
    if body.records.len() > MAX_BATCH {
        return Err(ApiError::BadRequest("too many records in one push"));
    }
    let results = state.records.push(session.user_id, &body.records).await?;
    Ok(Json(PushResponse { results }))
}

#[derive(Debug, Deserialize)]
pub struct PullQuery {
    #[serde(default)]
    after: i64,
    limit: Option<i64>,
}

/// GET /sync/pull?after={seq}&limit={n} — records changed after the cursor.
pub async fn pull(
    State(state): State<AppState>,
    Extension(session): Extension<AuthUser>,
    Query(query): Query<PullQuery>,
) -> ApiResult<Json<PullResponse>> {
    let max = i64::try_from(MAX_BATCH).unwrap_or(500);
    let limit = query.limit.unwrap_or(max).clamp(1, max);
    let (records, has_more) =
        state.records.pull(session.user_id, query.after.max(0), limit).await?;
    Ok(Json(PullResponse { records, has_more }))
}
