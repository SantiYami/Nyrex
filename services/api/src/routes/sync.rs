// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

//! Interim sync endpoints. The full protocol (generic encrypted records for every
//! entity) is redesigned in roadmap Phase G; these handlers only guarantee that a
//! user can never read or write another user's data.

use axum::{
    extract::{Extension, State},
    http::StatusCode,
    Json,
};
use nyrex_core::models::{Attachment, Note};
use nyrex_sync::{SyncEngine, SyncResult};
use store::pg::UpsertOutcome;
use uuid::Uuid;

use crate::error::{ApiError, ApiResult};
use crate::middleware::auth::AuthUser;
use crate::AppState;

/// POST /sync/notes — push a batch of encrypted notes with optimistic locking.
///
/// The owner is always taken from the JWT; any `user_id` in the body is ignored.
pub async fn sync_notes(
    State(state): State<AppState>,
    Extension(session): Extension<AuthUser>,
    Json(client_notes): Json<Vec<Note>>,
) -> ApiResult<Json<Vec<SyncResult<Note>>>> {
    let mut results = Vec::with_capacity(client_notes.len());

    for mut client_note in client_notes {
        client_note.user_id = session.user_id;

        let server_note = state.db.get_note_for_sync(session.user_id, client_note.id).await?;

        let result = match SyncEngine::reconcile_note(client_note, server_note) {
            SyncResult::Success(updated) => match state.db.upsert_note_owned(&updated).await? {
                UpsertOutcome::Written => SyncResult::Success(updated),
                // The id exists under another account: refuse without revealing anything.
                UpsertOutcome::NotOwned => SyncResult::Error("forbidden".to_string()),
            },
            other => other,
        };
        results.push(result);
    }

    Ok(Json(results))
}

/// POST /sync/attachments — upload an encrypted attachment for a note the caller owns.
pub async fn upload_attachment(
    State(state): State<AppState>,
    Extension(session): Extension<AuthUser>,
    Json(mut attachment): Json<Attachment>,
) -> ApiResult<(StatusCode, Json<Uuid>)> {
    attachment.user_id = session.user_id;

    if state.db.insert_attachment_owned(&attachment).await? {
        Ok((StatusCode::CREATED, Json(attachment.id)))
    } else {
        Err(ApiError::NotFound("note not found"))
    }
}
