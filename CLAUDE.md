# CLAUDE.md — Nyrex

@AGENTS.md

## Working agreement (Claude-specific)

- **Talk to the owner in Spanish.** Code, identifiers, UI strings, commit messages and everything under `docs/` stay in **English**.
- **Docs are the target, code is the current state.** Read `docs/README.md` → `docs/product/glossary.md` → `docs/product/decisions.md` → the relevant spec before changing a module. If the spec is silent, ask — do not invent behavior. Do not build anything marked `[POST-V1]`.
- **Glossary is binding.** "Vault" = credentials module only. App-wide lock = **Workspace Lock** (`/unlock`). Note files = **Attachments**. When touching code that uses old names, apply the rename map in `glossary.md`.
- **Work phase by phase** (`docs/product/roadmap.md`). Current phase: **post-v1 / hardening** (A–F closed 2026-12-08, G and H closed 2026-12-09). Check the roadmap before starting new work. Update the roadmap status table when a phase item is done.
- **New decisions go to `docs/product/decisions.md` first** (next free `D-###`), then update the affected specs.
- Give a recommendation instead of a list of options; the owner prefers to confirm a proposal.

## Verification before saying "done"

| Area | Command (from repo root unless noted) |
|------|---------------------------------------|
| Rust lint | `cargo clippy --all-targets --all-features -- -D warnings` |
| Rust format | `cargo fmt --check` |
| Rust tests | `cargo test` |
| Flutter (in `apps/flutter/`) | `fvm dart run build_runner build`, `fvm flutter analyze`, `fvm flutter test`, `fvm dart format .` |

If a check cannot run in this environment (e.g. Flutter SDK not on PATH for the agent shell), say so explicitly instead of claiming success; VS Code diagnostics are a partial fallback only.

## Environment notes

- Windows 11; shells: PowerShell and Git Bash. Use `py -I` for Python one-offs.
- Flutter is managed by **fvm** (installed via Chocolatey). The app pins **Flutter 3.41.9** in `apps/flutter/.fvmrc` (the version `pubspec.lock` resolves with; newer stable breaks `drift_flutter 0.2.x`). Always prefix with `fvm` (`fvm flutter ...`, `fvm dart ...`). SDKs live in `%USERPROFILE%\fvm\versions`.
- Windows desktop builds need the Visual Studio component **C++ ATL** (`Microsoft.VisualStudio.Component.VC.ATL`), required by `flutter_secure_storage_windows` (`atlstr.h`).
- The agent shell may start with a stale PATH; reload it with `$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')` before calling `fvm`.
- Postgres via `infra/docker/docker-compose.yml`. SQLx migrations are in `crates/store/migrations/`.

## Security guardrails

- Never read, print or commit `.env`, keys (`*.pem`, `*.key`, JWT key material) or local databases. `.gitignore` covers them; don't override it.
- No plaintext user data may reach the backend or logs (see `docs/architecture/security.md`).
- Crypto only through `cryptography` (Dart) and `aes-gcm` / `argon2` / `zeroize` (Rust). No custom crypto.
- Don't commit or push unless the owner asks.
