// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

pub mod pg;

pub use pg::PgAuthStore;
pub use pg::PgRecordStore;

/// Embedded SQL migrations (`crates/store/migrations`). Run at API startup.
pub static MIGRATOR: sqlx::migrate::Migrator = sqlx::migrate!("./migrations");
