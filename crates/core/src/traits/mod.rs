// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

use crate::error::Result;
use crate::models::{Attachment, Note, SyncEvent};
use uuid::Uuid;
pub trait NoteStore: Send + Sync {
    fn get_note(
        &self,
        user_id: Uuid,
        note_id: Uuid,
    ) -> impl std::future::Future<Output = Result<Option<Note>>> + Send;
    fn list_notes(
        &self,
        user_id: Uuid,
    ) -> impl std::future::Future<Output = Result<Vec<Note>>> + Send;
    fn create_note(&self, note: Note) -> impl std::future::Future<Output = Result<Note>> + Send;
    fn update_note(&self, note: Note) -> impl std::future::Future<Output = Result<Note>> + Send;
    fn delete_note(
        &self,
        user_id: Uuid,
        note_id: Uuid,
    ) -> impl std::future::Future<Output = Result<()>> + Send;
}

/// Storage for encrypted note attachments (D-008).
pub trait AttachmentStore: Send + Sync {
    fn get_attachment(
        &self,
        user_id: Uuid,
        attachment_id: Uuid,
    ) -> impl std::future::Future<Output = Result<Option<Attachment>>> + Send;
    fn list_attachments(
        &self,
        user_id: Uuid,
    ) -> impl std::future::Future<Output = Result<Vec<Attachment>>> + Send;
    fn create_attachment(
        &self,
        attachment: Attachment,
    ) -> impl std::future::Future<Output = Result<Attachment>> + Send;
    fn update_attachment(
        &self,
        attachment: Attachment,
    ) -> impl std::future::Future<Output = Result<Attachment>> + Send;
    fn delete_attachment(
        &self,
        user_id: Uuid,
        attachment_id: Uuid,
    ) -> impl std::future::Future<Output = Result<()>> + Send;
}

pub trait SyncEngine: Send + Sync {
    fn get_events_since(
        &self,
        user_id: Uuid,
        client_id: &str,
        since_id: i64,
    ) -> impl std::future::Future<Output = Result<Vec<SyncEvent>>> + Send;
    fn append_events(
        &self,
        events: Vec<SyncEvent>,
    ) -> impl std::future::Future<Output = Result<()>> + Send;
}
