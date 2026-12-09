// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

//! Server-side sync rules (`docs/architecture/sync.md`, D-045).
//!
//! Records are opaque: the server only compares versions and validates the
//! envelope (type, size). Conflict resolution happens on the client (D-042).

use nyrex_core::models::PushRecord;

/// Largest accepted payload: an attachment of 32 MiB plus its envelope.
pub const MAX_PAYLOAD_BYTES: usize = 32 * 1024 * 1024 + 64 * 1024;

/// Smallest valid payload: AES-GCM nonce (12) + tag (16).
pub const MIN_PAYLOAD_BYTES: usize = 28;

/// Most records accepted in one push or returned by one pull.
pub const MAX_BATCH: usize = 500;

/// Entity types a client may sync. Finance uses `finance_{type}` (D-040).
const FIXED_TYPES: &[&str] = &[
    "note",
    "note_folder",
    "note_tag",
    "attachment",
    "vault_entry",
    "vault_tag",
    "task",
    "task_tag",
    "link",
];

/// What the server does with one pushed record, given its current version.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PushDecision {
    /// Store the record with this version.
    Write { version: i32 },
    /// The server holds a version the client has not seen.
    Conflict,
}

/// Optimistic concurrency per record.
///
/// - No server row: accepted. A `base_version > 0` means the client synced it
///   before but the server lost it (e.g. a restored database); it is accepted
///   again so the device can repopulate the server.
/// - Server row: accepted only when the client's base is the server version.
#[must_use]
pub const fn decide(base_version: i32, server_version: Option<i32>) -> PushDecision {
    match server_version {
        None => PushDecision::Write { version: base_version.saturating_add(1) },
        Some(current) if current == base_version => {
            PushDecision::Write { version: current.saturating_add(1) }
        }
        Some(_) => PushDecision::Conflict,
    }
}

/// Envelope validation. Returns the reason sent back as `rejected`.
///
/// # Errors
/// Unknown entity type, negative base version or a payload outside the
/// accepted size range.
pub fn validate(record: &PushRecord) -> Result<(), &'static str> {
    if !is_known_type(&record.entity_type) {
        return Err("unknown entity type");
    }
    if record.base_version < 0 {
        return Err("invalid base version");
    }
    let len = record.payload.len();
    if len < MIN_PAYLOAD_BYTES {
        return Err("payload too small");
    }
    if len > MAX_PAYLOAD_BYTES {
        return Err("payload too large");
    }
    Ok(())
}

#[must_use]
pub fn is_known_type(entity_type: &str) -> bool {
    if FIXED_TYPES.contains(&entity_type) {
        return true;
    }
    entity_type.strip_prefix("finance_").is_some_and(|rest| {
        !rest.is_empty()
            && rest.len() <= 48
            && rest.bytes().all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'_')
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use uuid::Uuid;

    fn record(entity_type: &str, len: usize, base_version: i32) -> PushRecord {
        PushRecord {
            id: Uuid::nil(),
            entity_type: entity_type.to_string(),
            payload: vec![0; len],
            base_version,
            deleted: false,
        }
    }

    #[test]
    fn new_record_starts_at_version_one() {
        assert_eq!(decide(0, None), PushDecision::Write { version: 1 });
    }

    #[test]
    fn matching_base_increments() {
        assert_eq!(decide(3, Some(3)), PushDecision::Write { version: 4 });
    }

    #[test]
    fn stale_or_ahead_base_conflicts() {
        assert_eq!(decide(2, Some(3)), PushDecision::Conflict);
        assert_eq!(decide(4, Some(3)), PushDecision::Conflict);
        assert_eq!(decide(0, Some(1)), PushDecision::Conflict);
    }

    #[test]
    fn lost_server_row_is_accepted_again() {
        assert_eq!(decide(5, None), PushDecision::Write { version: 6 });
    }

    #[test]
    fn entity_types_are_whitelisted() {
        assert!(is_known_type("note"));
        assert!(is_known_type("link"));
        assert!(is_known_type("finance_budget"));
        assert!(is_known_type("finance_item_2"));
        assert!(!is_known_type("finance_"));
        assert!(!is_known_type("finance_Budget"));
        assert!(!is_known_type("users"));
        assert!(!is_known_type("note; drop table"));
    }

    #[test]
    fn payload_size_is_bounded() {
        assert!(validate(&record("note", MIN_PAYLOAD_BYTES, 0)).is_ok());
        assert_eq!(validate(&record("note", 27, 0)), Err("payload too small"));
        assert_eq!(
            validate(&record("attachment", MAX_PAYLOAD_BYTES + 1, 0)),
            Err("payload too large")
        );
        assert_eq!(validate(&record("note", 64, -1)), Err("invalid base version"));
        assert_eq!(validate(&record("secret", 64, 0)), Err("unknown entity type"));
    }
}
