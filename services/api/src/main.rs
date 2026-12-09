// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Copyright (c) 2026 SantiYami

mod auth_utils;
mod error;
mod jwt;
mod middleware;
mod routes;

use axum::{
    extract::DefaultBodyLimit,
    http::{header, HeaderValue, Method},
    middleware as axum_mw,
    routing::{get, post},
    Extension, Json, Router,
};
use base64::{engine::general_purpose, Engine as _};
use sqlx::postgres::PgPoolOptions;
use std::sync::Arc;
use store::{PgAuthStore, PgRecordStore};
use tokio::net::TcpListener;
use tower_http::cors::{AllowOrigin, CorsLayer};
use tracing_subscriber::EnvFilter;

#[derive(Clone)]
pub struct AppState {
    pub records: Arc<PgRecordStore>,
    pub auth_store: Arc<PgAuthStore>,
    pub jwt_private_key: Arc<Vec<u8>>,
    pub jwt_public_key: Arc<Vec<u8>>,
    /// Key for the fake prelogin salts (D-046), derived from the JWT key so
    /// no extra secret has to be configured.
    pub prelogin_secret: [u8; 32],
}

/// A push can carry one 32 MiB attachment; Base64 adds a third.
const PUSH_BODY_LIMIT: usize = 48 * 1024 * 1024;

fn required_env(name: &str) -> String {
    std::env::var(name).unwrap_or_else(|_| panic!("{name} environment variable must be set"))
}

fn decode_key(name: &str) -> Vec<u8> {
    general_purpose::STANDARD
        .decode(required_env(name))
        .unwrap_or_else(|_| panic!("{name} must be valid Base64"))
}

/// CORS for the Flutter web build. Origins come from `CORS_ALLOWED_ORIGINS`
/// (comma-separated). When unset, no cross-origin requests are allowed.
fn cors_layer() -> CorsLayer {
    let origins: Vec<HeaderValue> = std::env::var("CORS_ALLOWED_ORIGINS")
        .unwrap_or_default()
        .split(',')
        .map(str::trim)
        .filter(|o| !o.is_empty())
        .map(|o| {
            HeaderValue::from_str(o)
                .unwrap_or_else(|_| panic!("invalid origin in CORS_ALLOWED_ORIGINS: {o}"))
        })
        .collect();

    CorsLayer::new()
        .allow_origin(AllowOrigin::list(origins))
        .allow_methods([Method::GET, Method::POST])
        .allow_headers([header::AUTHORIZATION, header::CONTENT_TYPE])
}

#[tokio::main]
async fn main() {
    dotenvy::dotenv().ok();
    tracing_subscriber::fmt()
        .with_env_filter(
            EnvFilter::try_from_default_env().unwrap_or_else(|_| EnvFilter::new("info")),
        )
        .init();

    let database_url = required_env("DATABASE_URL");
    let jwt_private_key = decode_key("JWT_PRIVATE_KEY");
    let jwt_public_key = decode_key("JWT_PUBLIC_KEY");
    let port: u16 = std::env::var("PORT")
        .ok()
        .map_or(3000, |p| p.parse().expect("PORT must be a valid port number"));

    tracing::info!("connecting to database");
    let pool = PgPoolOptions::new()
        .max_connections(5)
        .connect(&database_url)
        .await
        .expect("failed to connect to Postgres; is Docker running?");

    store::MIGRATOR.run(&pool).await.expect("failed to run database migrations");

    let prelogin_secret = blake3::derive_key("nyrex 2026-12 prelogin fake salt", &jwt_private_key);
    let state = AppState {
        records: Arc::new(PgRecordStore::new(pool.clone())),
        auth_store: Arc::new(PgAuthStore::new(pool)),
        jwt_private_key: Arc::new(jwt_private_key),
        jwt_public_key: Arc::new(jwt_public_key),
        prelogin_secret,
    };

    let public_routes = Router::new()
        .route("/health", get(health_check))
        .route("/auth/prelogin", post(routes::auth::prelogin))
        .route("/auth/register", post(routes::auth::register))
        .route("/auth/login", post(routes::auth::login))
        .route("/auth/refresh", post(routes::auth::refresh));

    let protected_routes = Router::new()
        .route("/me", get(me))
        .route("/auth/key", post(routes::auth::change_key))
        .route("/auth/logout", post(routes::auth::logout))
        .route("/sync/push", post(routes::sync::push).layer(DefaultBodyLimit::max(PUSH_BODY_LIMIT)))
        .route("/sync/pull", get(routes::sync::pull))
        .layer(axum_mw::from_fn_with_state(state.clone(), middleware::auth::require_auth));

    let app = Router::new()
        .merge(public_routes)
        .merge(protected_routes)
        .layer(cors_layer())
        .with_state(state);

    let addr = format!("0.0.0.0:{port}");
    let listener =
        TcpListener::bind(&addr).await.unwrap_or_else(|e| panic!("failed to bind {addr}: {e}"));
    tracing::info!(%addr, "server listening");

    axum::serve(listener, app).await.expect("server error");
}

async fn health_check() -> &'static str {
    "Ok"
}

/// A simple protected endpoint to verify the middleware works.
async fn me(
    Extension(auth_user): Extension<middleware::auth::AuthUser>,
) -> Json<serde_json::Value> {
    Json(serde_json::json!({ "user_id": auth_user.user_id.to_string() }))
}
