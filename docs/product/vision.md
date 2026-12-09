# Nyrex — Vision & Principles

> If something here conflicts with `decisions.md`, the decision wins.

## What Nyrex is

A **personal, daily-use workspace**. Not a team tool: no collaboration, no social feeds, no sharing. It's yours.

It grows with you: start with what you need today, add tools later without clutter. Analogy: **a digital Swiss Army knife** — each tool is there when you need it and tucked away when you don't.

**Local-first and private.** Data lives on the device, encrypted. The backend is only an optional sync target and never sees plaintext. Zero telemetry. Works fully offline.

## Modules (v1.0)

| Module | Question it answers | Spec |
|--------|---------------------|------|
| **Home** | "What needs my attention now?" — system overview | `screens/dashboard_home.md` |
| **Notes** | "Where did I write that?" — rich editor, links, hierarchy | `modules/notes.md` |
| **Vault** | "How do I log into X?" — credentials store | `modules/vault.md` |
| **Tasks** | "What do I do next?" — capture, schedule, recurrence | `modules/tasks.md` |
| **Finance** | "Where is my money going / what do I owe?" — budget, debts, savings | `modules/finance.md` |

Future modules (post-v1): Bookmarks, Journal, Time Tracker, Code Snippets, Flashcards, Knowledge Graph, Reading List, Health, AI Assistant, Integrations, Self-host dashboard.

## Personality

- **Dense but ordered.** A well-organized studio, not an empty room. Data density > whitespace.
- **Developer / ops aesthetic.** Precise labels, system-status metaphors (`Pending Operations`, `Cash Flow`, `Credentials Store`). Think Linear + Raycast + Home Assistant, more personal and less corporate.
- **No consumer fluff.** No emojis, no gamification, no decorative gradients, no celebratory animations.
- **Dark mode is canonical.** Light and AMOLED are adaptations of the same system.

## Non-negotiable principles

1. **Speed is a feature.** All transitions ≤200 ms; no spring/bounce.
2. **Fixed color roles.** Violet `#7C6AF7` = power/selection. Teal `#00D4AA` = confirmation. Semantic colors = status only, never decoration.
3. **Navigation is immutable.** Same rail, same sidebar structure in every module; only content changes.
4. **One module at a time.** One question per screen.
5. **The data model dictates the UI.** If an entity changes, the screen adapts.
6. **Pre-filled shortcuts are first-class.** Creating from context pre-fills and links back.
7. **No judgment** (Finance): report and project, never label the user.
8. **Accessibility baseline:** 2 px violet focus rings, contrast ≥4.5:1, full keyboard navigation, reduced-motion respected.
9. **Privacy by construction:** nothing leaves the device unencrypted; no network calls except explicit sync.

*Last updated: 2026-12-07*
