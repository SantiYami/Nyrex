# Nyrex — Security Model

> Key hierarchy, what is encrypted, and the lifecycle of the Workspace Lock.
> Decisions: D-001…D-007. Terms: `product/glossary.md`.

---

## 1. Key hierarchy

```
Master Password (typed, never stored)
        │  Argon2id(salt, m=19 MiB, t=2, p=1)      ← params stored, upgradable
        ▼
       KEK (256-bit, memory only)
        │
        ├── HKDF(info="nyrex/wrap/v1") ──► Wrap Key ──► unwraps ──► Workspace Key (WK)
        │                                                          random 256-bit, generated once
        │                                                          encrypts ALL content (D-003)
        │
        └── HKDF(info="nyrex/auth/v1") ──► Auth Key ──► sent to server for Account sign-in (D-004)
                                                        server stores Argon2(Auth Key) only
```

- The **WK never changes** for the life of the Workspace. Changing the password only re-wraps it (D-006).
- The **server never receives** the Master Password, the KEK, the Wrap Key or the WK.
- Argon2id runs off the UI thread (`Isolate.run`) — it takes ~0.5–1 s by design.

## 2. Stored locally (`WorkspaceKeyMetadata`, one row)

| Field | Content | Secret? |
|-------|---------|---------|
| `kdf_version`, `kdf_params` | Argon2id m/t/p | No |
| `salt` | 16 random bytes (`Random.secure()`) | No |
| `wrapped_wk` | AES-256-GCM(Wrap Key, WK) + nonce | Encrypted |
| `verifier` | AES-256-GCM(WK, `"nyrex-verifier-v1"`) + nonce | Encrypted |
| `lock_timeout_s` | Auto-lock setting | No |
| `created_at` | — | No |

The same row (minus `lock_timeout_s`) is uploaded to the server when an Account exists, so a second device can unlock with the same Master Password (`Restore from Account`, D-041). The server stores it as opaque bytes next to `argon2id(Auth Key)` (D-046).

## 3. Record encryption

- Algorithm: **AES-256-GCM**, 12-byte random nonce per write (never reused).
- Plaintext: JSON of the entity's user fields (title, body, amounts, usernames, passwords…).
- **AAD** = `"{entity_type}:{id}:{schema_version}"` — a ciphertext copied onto another record fails to decrypt.
- Stored in clear (needed for sync/ordering, no user content): `id`, `entity_type`, `created_at`, `updated_at`, `deleted_at`, `version`, `sync_status`.
- Search, filters and sorting by content happen **in memory** after decryption.
- Libraries: Dart `cryptography` (+ `cryptography_flutter` for native speed). Rust `aes-gcm`, `argon2`, `zeroize`. **No custom crypto.**

## 4. Lifecycle

### Setup (first run, setup wizard)
1. User sets Master Password + confirmation (≥ 8 chars; strength meter).
2. Generate salt, WK; derive KEK → Wrap Key; store `wrapped_wk` + `verifier`.
3. Workspace is unlocked; go to Home.

### Unlock (`/unlock`, Auth Gateway)
1. Derive KEK from typed password + stored salt/params.
2. Unwrap WK **and** decrypt verifier. Either fails → `Invalid master key.` (D-005). No data is touched.
3. Success → WK in memory, start inactivity timer, go to the last route (default `/home`).

### Biometric unlock (Android/iOS, opt-in, D-048)
- A copy of the WK lives in OS secure storage that requires strong biometrics: Android Keystore key bound to biometric authentication (own storage namespace), iOS Keychain item with `biometryCurrentSet`, accessible only with a device passcode and never migrated to another device.
- `Use biometric` shows the system prompt (`local_auth`) every time, then reads the WK and checks it against the verifier before unlocking. Platform caching of the Keystore cipher can therefore never unlock without a fresh prompt. Known limitation (Android): the first biometric read in a process (and turning the option on) shows a second, Keystore prompt; later unlocks in the same process show one.
- The copy is deleted when the option is turned off, on Reset Local Data, when the WK changes (Restore / Replace from an Account) and when the OS invalidates it (biometrics re-enrolled). A Master Password change keeps it (same WK).

### Lock (manual `⌘L` / `Lock Workspace`, auto-lock D-007)
1. Zeroize WK and KEK-derived material in memory.
2. Invalidate every provider holding decrypted data.
3. Clear clipboard if it holds a secret copied by Nyrex.
4. Navigate to `/unlock`.

### Change Master Password (Settings → Security)
Verify old password → derive new KEK → re-wrap the same WK → update `wrapped_wk`, salt, Auth Key (server). One local transaction. Content is not re-encrypted. With an Account the server is updated first (`POST /auth/key`, D-046); offline the change is refused.

### Reset Local Data (Auth Gateway, destructive)
Confirmation modal → delete the biometric WK copy, the local database and secure-storage entries, and cancel scheduled reminder notifications → `/onboarding`. Server data (if any) is untouched; the user can restore it only with the same Master Password.

### Forgotten password
Irrecoverable by design. The UI must say so at setup and in the reset modal.

## 5. Rules

- Keys and decrypted secrets are zeroized after use (Rust `Zeroize`; Dart: `SecretKeyData.destroy()`, overwrite `Uint8List`s, clear `TextEditingController`s).
- Never log request/response bodies, keys, passwords or decrypted content. HTTP logging only in debug builds, headers only.
- Session tokens (JWT, refresh) live in `flutter_secure_storage`, never `SharedPreferences`.
- No hardcoded secrets; the backend fails fast on missing env vars.
- Transport: HTTPS only outside local development.

## 6. Gaps in current code (2026-12-07)

Phase A closed the client-side gaps (wrapped WK + verifier, `Random.secure()` salt, decrypt errors propagate, zeroize on lock, Argon2 off the UI thread, debug-only header-free HTTP logs, session in `flutter_secure_storage`). Still open:

| Gap | Where | Fix |
|-----|-------|-----|
| Account password sent in clear | `auth_repository_impl.dart`, `services/api/src/routes/auth.rs` | Fixed in Phase G: Auth Key only (D-046) |
| Record AAD (`{entity_type}:{id}:{schema_version}`) | applied in Vault (Phase B), Notes (Phase D) and Tasks (Phase E: `task`, `task_tag`), Finance (Phase F: `finance_{type}`, e.g. `finance_budget`) | — |
| Rust `kdf.rs` derives directly from the password | `crates/crypto` | Not used by the server: it never derives keys, it only hashes the Auth Key (D-046). Kept unused. |

*Last updated: 2026-12-09*
