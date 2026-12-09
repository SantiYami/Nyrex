# Nyrex — Screen: Auth Gateway (Workspace unlock)

> Route: `/unlock`. Shown whenever the **Workspace** is locked (cold start, `⌘L`, auto-lock).
> This is NOT a login: it never talks to a server. It unlocks the local encrypted Workspace
> (all modules). Mechanics: `architecture/security.md` §4. Decisions: D-001, D-002, D-005, D-007.
> Account sign-in for sync lives in Settings → Sync, not here.

> Note: the PNG mockups still show the old email field and "Reset Vault?" copy. The text below wins.

---

## Layout

- **Card width**: 400px, centered on canvas (`#0F0F14`)
- **Card background**: `bg-1` (`#1A1A24`), `r16`, `border: #2E2E3E`
- **Transition**: `150ms ease-out` on all state changes

---

## Card Anatomy

```
┌──────────────────────────────┐
│   🛡  NYREX                  │  ← Shield icon (violet) + wordmark
│   LOCAL WORKSPACE ·          │
│   END-TO-END ENCRYPTED       │  ← Subtitle mono text
│                              │
│  MASTER PASSWORD             │
│  [ •••••••••              👁]│  ← Required. ≥8 chars enables Unlock
│                              │
│  [ Use biometric          ]  │  ← Mobile only in v1 (D-007); hidden if unavailable
│                              │
│  [       🔒 Unlock          ]│  ← Primary button (disabled until ≥8 chars)
│                              │
│           Reset local data   │  ← Ghost red link, bottom-right, isolated
└──────────────────────────────┘
   v{build} · OFFLINE READY · ZERO TELEMETRY   ← Footer, version from build (D-019)
```

---

## States

There are **4 interactive states** and **1 destructive flow** (Reset).

### 1. Default

![Default state](auth_gateway_default.png)

- Shield icon: violet, static
- Password field: empty, password-masked, show/hide eye icon
- Unlock button: **disabled** until password ≥ 8 characters
- Biometric button: `Use biometric` (secondary, mobile only, only if enrolled)
- Reset link: `Reset local data` in `kColorError` red
- Footer: `v{build} · OFFLINE READY · ZERO TELEMETRY` in mono

> **Focus lands on password field immediately.** Submit is gated by character count client-side.

---

### 2. Loading

![Loading state](auth_gateway_loading.png)

- All inputs **disabled** (opacity reduced)
- Shield icon: **spinner orbit animation** (ring rotates around shield)
- Unlock button label changes to `Unlocking...` with an inline spinner
- Biometric button remains visible but disabled
- No layout shift — same card dimensions

> **Trigger**: user submits correct password (≥8 chars, passes local AES-GCM decryption attempt).

---

### 3. Error — Invalid Master Key

![Error state](auth_gateway_error.png)

- Password field border: `#FF5C5C` (kColorError)
- Inline label above password field: `INVALID MASTER KEY.` in red mono caps
- Card executes **3-frame shake animation** (420ms, `cubic-bezier(0.36,0.07,0.19,0.97)`)
  - Respects `prefers-reduced-motion`
- After 3 failed attempts, a caption below the input shows `Failed attempts: N` and a `Forgot master password?` link (opens the Reset modal, which explains it is irrecoverable). No lockout timer in v1.
- All other elements unchanged

> **Trigger**: wrapped Workspace Key fails to unwrap or the Key Verifier fails to decrypt (D-005).
> **Recovery**: the field is selected so the user can retype.

---

### 4. Success

![Success state](auth_gateway_success.png)

- Full card **crossfades out** over **150ms**
- Shield icon: `✓` check variant, teal color
- Text below shield: `WORKSPACE UNLOCKED · LOADING DASHBOARD…` (mono, teal)
- No hard navigation cut — smooth opacity fade to the **last visited route** (default `/home`)

> **Trigger**: password ≥ 8 chars AND decryption succeeds.

---

### 5. Reset Local Data Flow

![Reset trigger](auth_gateway_reset.png)

**Trigger**: user clicks `Reset local data` link.

Shows a **danger confirmation modal** (not a full page):

![Reset confirm modal](vault_lock_reset_modal.png)

#### Modal anatomy

- **Header**: `Reset Workspace?` with red `x-circle` icon (D-001, D-018)
- **Body**: `Resetting deletes all local data in every module. It is encrypted with your master password — without it nothing can be recovered. This cannot be undone.`
- **Loss manifest** (mono code block, bg-2): 
  ```
  YOU WILL LOSE
  · {n} notes
  · {n} vault entries
  · {n} tasks
  · {n} finance records
  ```
  Counts come from row counts (clear metadata); nothing is decrypted. Never show hardcoded numbers.
- **Footer actions**:
  - `Cancel` — ghost/secondary button
  - `Yes, reset workspace` — solid red (`kColorError`) destructive button
- **Modal border**: `kColorError` (`#FF5C5C`)
- Card stays on `bg-1` — **do not tint the whole surface red**

> **After confirm**: local database and secure-storage entries deleted, app transitions to first run (`/onboarding`). Server data, if an Account exists, is untouched.

---

## Trust Signals

These are deliberate, always-visible elements that communicate security posture:

| Element | Text | Purpose |
|---------|------|---------|
| Subtitle | `LOCAL WORKSPACE · END-TO-END ENCRYPTED` | Clarifies no cloud dependency |
| Footer | `v1.0 · OFFLINE READY · ZERO TELEMETRY` | Reassures privacy-conscious users |
| Reset position | Bottom-right corner, isolated from Unlock | Prevents accidental tap |
| Biometric | Secondary, never primary | User always has the password fallback |

---

## Animations Summary

| Interaction | Duration | Easing | Notes |
|-------------|----------|--------|-------|
| State transitions | 150ms | ease-out | All field/button changes |
| Loading spinner | continuous | linear | Shield orbit |
| Error shake | 420ms | `cubic-bezier(0.36,0.07,0.19,0.97)` | 3 frames, respects reduced-motion |
| Success crossfade | 150ms | ease-out | Card fades, not hard cut |

---

## Flutter Mapping

| Element | Widget | Notes |
|---------|--------|-------|
| Card | `Container` + `BoxDecoration` | `bg-1`, `r16`, `border` |
| Shield icon | `Icon(Icons.shield)` / custom SVG | Violet, animated in Loading |
| Password | `NxInput(obscureText: true)` | Eye toggle suffix |
| Unlock | `NxButton(variant: primary)` | Disabled until `password.length >= 8` |
| Biometric | `NxButton(variant: secondary)` | Shown only when `Unlock with biometrics` is on (D-048). `local_auth` prompt, then the WK from biometric secure storage; a dismissed prompt changes nothing; an invalidated key shows `Biometrics changed. Unlock with your master password.` and turns the option off |
| Reset link | `TextButton` in `kColorError` | Opens `showDialog` modal |
| Error border | `NxInput(inputState: NxInputState.error)` | Already implemented |
| Shake | `AnimationController` + `Tween<Offset>` | `SlideTransition` on card |
| Success fade | `AnimatedOpacity` → go to last route | After fade completes; router must not redirect mid-animation |

---

## Also See

- `empty_onboarding.md` — the `/onboarding` screen that follows a successful Reset
- `architecture/security.md` — unlock/lock/reset mechanics
- There is no separate Vault lock screen: auto-lock reuses this screen (D-001)

*Last updated: 2026-12-07*
