# Nyrex — Glossary

> Canonical meaning of every domain term. **Code, UI copy and docs must use these names.**
> The single biggest source of bugs so far was one word ("vault") meaning three things. See D-001.

---

## Security & access

| Term | Meaning | Is NOT |
|------|---------|--------|
| **Workspace** | Everything the user has on one device: the local SQLite database with all modules' data. One workspace per installation. | A server account. |
| **Master Password** | The single secret the user types to unlock the Workspace. Never stored, never sent anywhere. Lost = data irrecoverable (by design). | The Account password (there is none, see D-004). |
| **KEK** (Key Encryption Key) | 256-bit key derived from the Master Password with Argon2id + salt. Only used to wrap/unwrap the Workspace Key. | Used to encrypt content directly. |
| **Workspace Key** (WK) | Random 256-bit key generated once at setup. Encrypts the content of **all** modules (D-003). Stored only wrapped by the KEK. | Derived from the password. |
| **Key Verifier** | A known constant encrypted with the WK, stored locally. Decrypting it is how unlock proves the password is right (D-005). | — |
| **Workspace Lock** | The app-wide lock. While locked, the WK is not in memory and no module content can be read. Triggered by `Lock Workspace` / `⌘L` / auto-lock. | "Vault lock". The Vault module has no lock of its own. |
| **Auth Gateway** | The unlock screen shown while the Workspace is locked (route `/unlock`). | A login screen. It does not talk to any server. |
| **Auto-lock** | Locking after inactivity timeout or when the app goes to background (mobile). | — |
| **Reset Local Data** | Destroys the local Workspace (all modules) after confirmation. Returns to first-run. | "Reset Vault". |

## Account & sync (optional)

| Term | Meaning |
|------|---------|
| **Account** | Optional server identity used **only** for sync and multi-device. Configured in Settings → Sync, never on the Auth Gateway (D-002). |
| **Auth Key** | Value derived from the KEK and sent to the server instead of the password (D-004). The server stores only an Argon2 hash of it. |
| **Sync** | Pushing/pulling encrypted records between devices through the backend. The backend is a sync target, never the source of truth. |
| **SSO** | Signing into the Account with Google/Microsoft. Never unlocks the Workspace. **[POST-V1]** |

## Modules

| Term | Meaning | Is NOT |
|------|---------|--------|
| **Vault** | The credentials-store module (passwords, SSO logins, emails). UI metaphor: "Credentials Store". | The app lock. Note attachments. |
| **Vault Entry** | One record in the Vault. Has a **type**: `standard`, `sso` or `email`. | A file. |
| **Note** | Document in the Notes module. | — |
| **Attachment** | Encrypted file attached to a Note. (Currently misnamed `VaultEntry` in the Rust backend — D-008.) | A Vault Entry. |
| **Task** | Item in the Tasks module. | — |
| **Budget / Item / Debt / Savings Account / Transaction** | Finance entities, see `modules/finance.md`. | — |
| **Tag** | User-created label with a color. Tags are per module (Vault tags ≠ Note tags). | A category. |
| **Link** | Reference from one entity to another across modules (task → note, task → vault entry…). See D-010. | A URL. |

## UI vocabulary (technical metaphors)

Allowed labels from the drafts. Use them in UI copy; never use them as code identifiers.

| Concept | UI label |
|---------|----------|
| Dashboard | `System Overview` |
| Tasks due | `Pending Operations` |
| Budget status | `Cash Flow` / `Resource Allocation` |
| Transactions | `Transaction Logs` |
| Vault | `Credentials Store` |

---

## Code naming map (current → target)

Names found in the code as of 2026-12-07 that violate this glossary. Phase A applied every row except the `VaultCredential` entity (Phase B).

| Layer | Current name | Target name | Why |
|-------|--------------|-------------|-----|
| Flutter | `vault_auth_provider.dart` / `VaultAuthState` | `workspace_lock_provider.dart` / `WorkspaceLockState` | It is the app-wide lock, not the Vault module. |
| Flutter | `isVaultInitializedProvider` | `isWorkspaceInitializedProvider` | Same. |
| Flutter | `unlock_vault.dart` / `UnlockVaultUseCase` | `core/security/data/workspace_key_repository.dart` / `WorkspaceKeyRepository` | Same. Belongs in `core/security/`, not `modules/vault/`. |
| Flutter | `VaultMetadata` table | `WorkspaceKeyMetadata` (salt, wrapped WK, verifier, KDF params) | Same. |
| Flutter | `modules/auth/presentation/pages/login_page.dart` | `core/security/presentation/unlock_page.dart` | It is the Auth Gateway, not a login. |
| Flutter | `vault_credential.dart` / `VaultCredentialEntries` | `vault_entry.dart` / `VaultEntries` | Align with the term "Vault Entry". Table renamed in Phase A; entity rename in Phase B. |
| Flutter | `VaultEntries` drift table (note files), `VaultCryptoService` | `Attachments`, `WorkspaceCrypto` | Note files are Attachments; crypto is workspace-wide. |
| Rust | `nyrex_core::models::VaultEntry` | `Attachment` | It is a note attachment. |
| Rust | `VaultStore` trait | `AttachmentStore` | Same. A new `VaultStore` will hold encrypted Vault Entries. |
| Postgres | `vault_entries` (migration 003, with `note_id`) | `attachments` | Same. `vault_entries` is reserved for encrypted Vault Entry blobs. |
| UI copy | `Reset Vault?`, `Lock Vault`, `ACTIVE_VAULTS_SECURE` | `Reset Workspace?`, `Lock Workspace`, `CREDENTIALS_STORE · LOCKED/UNLOCKED` | D-001. |

*Last updated: 2026-12-07*
