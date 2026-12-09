# Nyrex — Account & Authentication

> Optional Account, only for sync and multi-device (D-002). Email + Auth Key in v1 (D-004, D-046).
> Google/Microsoft SSO is **[POST-V1]**; SSO would only sign into the Account, never unlock the Workspace.

## 1. Key rule

The Master Password never leaves the device. The client derives the **Auth Key** (`security.md` §1) and sends only that. The server stores `argon2id(auth_key)` and the key material as opaque bytes; it can never decrypt data. If the Master Password is lost, nothing can be recovered.

## 2. Endpoints

| Endpoint | Body → Response |
|----------|-----------------|
| `POST /auth/prelogin` | `{email}` → `{kdf_version, kdf_memory_kib, kdf_iterations, kdf_parallelism, salt}`. Unknown email → stable fake salt (D-046). |
| `POST /auth/register` | `{email, auth_key, key: KeyMaterial}` → `AuthResponse` (201). `409` if the email exists. |
| `POST /auth/login` | `{email, auth_key}` → `AuthResponse`. One message for any failure: `invalid email or auth key`. |
| `POST /auth/refresh` | `{refresh_token}` → `AuthResponse`. Single-use, atomic rotation. |
| `POST /auth/key` (auth) | `{current_auth_key, new_auth_key, key: KeyMaterial}` → `AuthResponse`. Master Password change: one transaction, `key_version + 1`, other sessions revoked. |
| `POST /auth/logout` (auth) | `{refresh_token}` → 204. Revokes that session. |

`KeyMaterial` = `{kdf_version, kdf_memory_kib, kdf_iterations, kdf_parallelism, salt, wrapped_wk, verifier}` (bytes as Base64).
`AuthResponse` = `{access_token, refresh_token, token_type, expires_in, user_id, key_version, key: KeyMaterial}`.

Access token: JWT EdDSA (Ed25519), 15 min, `sub` = user id, `kv` = `key_version` at issue time; the auth middleware rejects a token whose `kv` no longer matches, so a Master Password change ends every other session at once. Refresh token: 30 days, only its BLAKE3 hash is stored. Tokens live in `flutter_secure_storage`.

## 3. Client flows

**Settings → Sync (no Account):** `Server` (D-043), `Create Account` and `Sign in`. Both ask for email + Master Password.
- *Create Account:* checks the password against the local Workspace (unlock), derives the Auth Key, registers with the local key material, then a full push.
- *Sign in:* prelogin → derive the Auth Key with the Account's salt/params → login. The Account's verifier decrypts with the local WK → link and adopt the Account's key material (it may be re-wrapped, D-046). Otherwise `Replace this device's data?` (D-041).

**Settings → Sync (signed in):** email, status, `Last sync`, `Sync now`, `Resolve N conflicts` when any, `Sign out`.

**Onboarding → Restore from Account (D-041):** server, email, Master Password → prelogin → login → store the key material as this device's Workspace → unlock → full pull → Home. Wrong email or password: `Invalid email or master password.`

**Change Master Password (Settings → Security):** with an Account, the new key material and Auth Key are sent with `POST /auth/key` before the local change is committed. Offline → refused with `Connect to the server to change your password while an Account is linked.`

**Session ended:** a `401` after a failed refresh signs the device out of sync (local data stays) and shows `Session ended. Sign in again.`

*Last updated: 2026-12-09*
