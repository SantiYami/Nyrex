# Nyrex — Backend: Authentication & SSO

> Optional Account for sync. Email + Auth Key in v1; Google/Microsoft SSO **[POST-V1]**.
> SSO only signs into the Account; it never unlocks the Workspace (the Master Password does).

## Auth Flow

```
1. User taps "Sign in with Google/Microsoft"
2. Flutter opens OAuth consent screen (google_sign_in / MSAL)
3. ID token sent to POST /auth/oauth/{provider}
4. Backend verifies token with provider's JWKS endpoint
5. Backend upserts user record (email + sso_sub)
6. Backend issues signed JWT (EdDSA/Ed25519, 15 min) + refresh token
7. Flutter stores JWT in flutter_secure_storage
8. All API calls: Authorization: Bearer <token>
```

## Axum Middleware

```rust
pub async fn require_auth(mut req: Request, next: Next) -> Result<impl IntoResponse, StatusCode> {
    let token = extract_bearer_token(&req).ok_or(StatusCode::UNAUTHORIZED)?;
    let claims = decode::<Claims>(&token, &DECODING_KEY, &Validation::default())
        .map_err(|_| StatusCode::UNAUTHORIZED)?;
    req.extensions_mut().insert(claims.sub);
    Ok(next.run(req).await)
}
```

## Key Rule

SSO authenticates the user to the Nyrex API. The Master Password is completely separate — it derives the encryption key locally and never touches any OAuth provider. If the Master Password is lost, the Workspace cannot be recovered.

## Email + Auth Key (v1 Account)

The Account is **optional** and only enables sync (D-002). It is created from Settings → Sync, never from the Auth Gateway.

- The client derives the **Auth Key** from the Master Password (`security.md` §1, D-004). The password itself is never sent.
- `POST /auth/register` — `{ email, auth_key, wrapped_wk, salt, kdf_params, verifier }`. Server stores `argon2id(auth_key)` plus the opaque key material (so a second device can unlock with the same Master Password).
- `POST /auth/login` — `{ email, auth_key }` → JWT access (15 min, Ed25519) + refresh token. Response includes the key material for new devices.
- `POST /auth/refresh` — single-use refresh token rotation (must be atomic).
- Tokens stored in `flutter_secure_storage`.

> Current code still sends the raw password (`auth_repository_impl.dart`, `routes/auth.rs`) — roadmap Phase A/G.

*Last updated: 2026-12-07*
