# Nyrex — Documentation Index

> Start here. This file says **which document wins** when two of them disagree.

## Precedence (highest first)

1. [`product/decisions.md`](product/decisions.md) — every resolved conflict and product decision. If a decision contradicts any other doc, the decision wins.
2. [`product/glossary.md`](product/glossary.md) — the only allowed meaning of each term ("Vault", "Workspace Lock", "Account"…). Code, UI copy and docs must use these names.
3. Module and screen specs — [`modules/`](modules/), [`screens/`](screens/).
4. Design system — [`design/`](design/).
5. Architecture — [`architecture/`](architecture/).
6. [`archive/`](archive/) — superseded documents. Never implement from here.

When code and docs disagree, the docs describe the **target**; the code is the current state. [`product/roadmap.md`](product/roadmap.md) tracks the gap.

## Markers used in specs

| Marker | Meaning |
|--------|---------|
| **[TO VALIDATE]** | Open question waiting for the owner. Do not build on it until resolved (then remove the marker and log it in `decisions.md`). Currently none. |
| **[POST-V1]** | Explicitly out of v1.0 scope. Do not implement. |
| `D-###` | Reference to an entry in `decisions.md`. |

## Map

```
docs/
├── README.md                ← you are here
├── product/
│   ├── vision.md            ← what Nyrex is, principles (non-negotiable)
│   ├── glossary.md          ← canonical terms + code naming map
│   ├── decisions.md         ← decision log (D-001…)
│   └── roadmap.md           ← phases + REAL implementation status
├── design/
│   ├── tokens.md            ← colors, type, spacing, radii (matches code)
│   ├── components.md        ← atoms / molecules / organisms inventory
│   └── navigation.md        ← shell, rail, sidebar, mobile, shortcuts
├── screens/                 ← cross-module screens
│   ├── auth_gateway.md      ← unlock screen (Workspace Lock)
│   ├── dashboard_home.md
│   ├── command_palette.md
│   └── empty_onboarding.md  ← first run + setup wizard
├── modules/                 ← one spec per module
│   ├── vault.md
│   ├── notes.md
│   ├── tasks.md
│   └── finance.md
├── architecture/
│   ├── security.md          ← key hierarchy, what is encrypted, lock lifecycle
│   ├── sync.md
│   ├── auth_sso.md          ← optional Account for sync
│   ├── database_schema.md   ← target Postgres schema
│   ├── search.md
│   ├── monorepo_crates.md
│   └── release.md           ← release build checklist (signing, identity)
└── archive/                 ← superseded docs
```

## Writing rules for these docs

- Language: **English** (matches code, UI strings and the original drafts).
- One topic, one file. If you need to say the same thing twice, link instead.
- Every module spec has the same sections: Purpose · Entities & data model · Screens · Flows & states · Acceptance criteria · Open questions.
- A new decision goes to `decisions.md` first, then the affected specs are updated.

*Last updated: 2026-12-07*
