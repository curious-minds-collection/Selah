# AGENTS.md — Selah: One Daily Bible Verse

A calm, 30-second, anti-doomscrolling daily verse ritual. Read this before changing anything.

## Non-negotiables
- **Offline-first:** verse text, deterministic daily selection, favorites/history, and OS-scheduled local notifications work 100% offline. No spinners, no error modals for network state.
- **No forced accounts**, no social feeds, no banner/interstitial ads, no audio streaming (MVP), no ad/tracking SDKs.
- **Online extras only** (calm artwork, 1–3 sentence explainers): fetched on demand, cached per day, degrade silently offline.
- **Text:** public-domain World English Bible (primary), KJV optional. Never add licensed translations or a third-party Bible API for core reading.
- **Themes:** Light Paper, Warm Sepia, Charcoal Dark; calm serif type scale. Source of truth: `packages/tokens/tokens.json`.
- **Supporter entitlement** (archive, extra themes, past explainers) via StoreKit 2 / Play Billing only; core reading is never gated.

## Layout
| Path | Purpose |
|---|---|
| `apps/ios/` | Swift, WidgetKit, StoreKit 2 |
| `apps/android/` | Kotlin, Glance widget, Play Billing |
| `packages/verses/` | Seed data, JSON schema, golden picker fixtures |
| `packages/tokens/` | Theme + typography tokens |
| `infra/` | CDN manifest / asset prep scripts (`node infra/scripts/build-extras.mjs`; see `infra/README.md`) |
| `docs/` | Store review notes and screenshots |
| `.github/workflows/` | Path-scoped CI; releases via `ios-v*` / `android-v*` tags |

## Daily-verse selection contract
- Input is the user's **local calendar date** (year, month, day), never a timestamp.
- `index = (proleptic Gregorian ordinal of date) mod (verse count)`; verses ordered by `id`. Ordinal 1 = 0001-01-01 (Python's `date.toordinal()`).
- Immune to DST and timezone offsets by construction. Native ports (Swift/Kotlin) must pass `packages/verses/tests/fixtures/picker_cases.json`.
- Index = date ordinal mod length of `packages/verses/plans/daily-curated.json`; only append to that plan, never reorder. Verse text lives in `packages/verses/text/<translation>/NN-book.json`; art in `packages/backgrounds/`. Changing plan order changes every user's verse: update `tests/fixtures/picker_cases.json` deliberately. Never hand-type verse text: append the verse to the plan, then run `packages/verses/scripts/build-text.mjs` (copies from the official eBible.org USFM) and `build-fixture.mjs`; see `packages/verses/SOURCES.md`. New plan tags need a background carrying that tag (`DataIntegrityTests` enforces it).

## Working rules
- Small, typed, documented diffs; comment only non-obvious code.
- Core logic ships with native tests (XCTest / JUnit) that load the golden fixture.
- Keep CI path-filtered; do not make iOS changes trigger Android jobs.
- Verify files actually exist after creating them; do not report unverified work as done.
