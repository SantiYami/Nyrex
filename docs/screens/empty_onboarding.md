# Nyrex — Screen: Empty State & Onboarding 

> Route `/onboarding`. Shown when no Workspace exists (first launch or after Reset Local Data).
> A Workspace cannot exist without a Master Password (`architecture/security.md`), so every path out of this screen sets one.

## Layout

Full-screen `#0F0F14`. Centered content. No navigation chrome (no rail, no sidebar).

## Content

### Visual
- Icon: minimal shield + terminal cursor `>_` — color `#555568`
- Title: `Workspace Initialized`
- Subtitle: `No operations pending. Configure your environment to begin.`

### Actions
| Action | Style |
|--------|-------|
| `Run Setup Wizard` | Primary `NxButton` |
| `Restore from Account` | Secondary `NxButton` — sign in to an existing Account on this device (D-041), see below |
| `Import Data` | Secondary `NxButton` — **[POST-V1]**, shown disabled with tooltip `Coming later` |
| `Start Blank` | Ghost `NxButton` — runs only the master password step, then Home |

### Footer
`v{build} · Local Encryption Active · Offline Ready` (version from build, D-019)

## Setup Wizard Flow (Optional)

| Step | Content |
|------|---------|
| 1 | Choose theme: Dark / Light / AMOLED |
| 2 | Set **Master Password** + confirmation (≥8 chars, strength meter). Copy must state: `If you forget it, your data cannot be recovered.` Creates the Workspace (salt, Workspace Key, verifier) |
| 3 | Enable modules (Notes, Vault, Tasks, Finance — all on by default, D-015) |
| 4 | Create first note (optional, skip available) |
| 5 | Complete → Workspace is unlocked → crossfade to Home |

Back on step 1 returns to `/onboarding` (never `pop()` — there is no previous route). After step 2 succeeds the router state `isWorkspaceInitialized` must be refreshed, otherwise the redirect sends the user back here (current bug).

Uses `NxWizardStepper` molecule.

## Restore from Account (D-041)

Full-screen card like the Auth Gateway (`NxAuthLayout`): title `Restore from Account`, fields `Server` (prefilled with the default, D-043), `Email`, `Master Password`, primary `Restore`, ghost `Back` (→ `/onboarding`).

| State | Behavior |
|-------|----------|
| Working | Button shows a spinner and `Restoring…`; fields disabled (Argon2 + download). |
| Wrong email or password | `Invalid email or master password.` (one message, never which one). |
| Server unreachable | `Can't reach the server.` |
| Success | The Account's key material becomes this device's Workspace, the Workspace unlocks, a full pull runs, then Home. |

## Per-Module Empty States

Each module provides its own `NxEmptyState` content:

| Module | Icon | Message | CTA |
|--------|------|---------|-----|
| Notes | `edit_note` | `No notes yet. Start writing.` | `+ New Note` |
| Vault | `lock` | `Vault is empty. Add your first credential.` | `+ Add Entry` |
| Tasks | `check_circle` | `Nothing pending. Capture a task.` | `+ New Task` |
| Finance | `wallet` | `No budget configured. Set up your finances.` | `Start Budget Wizard` |

*Last updated: 2026-12-07*
