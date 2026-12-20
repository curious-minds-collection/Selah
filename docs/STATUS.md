# Selah: Implementation Status

Last updated: 2026-12-20. Working document; update as work lands.

## Implemented

### Repo and guardrails
- Monorepo skeleton: `apps/ios`, `apps/android`, `packages/{verses,tokens,backgrounds}`, `infra`, `docs`, `.github`.
- `AGENTS.md` with offline-first, no-login, no-ads invariants and the daily-pick contract.
- `.gitignore` (build output, generated `Selah.xcodeproj`).
- Path-filtered CI: `.github/workflows/ios.yml` (tags `ios-v*`, runs `swift test` on macOS) and `android.yml` (tags `android-v*`, placeholder only).
- `docs/AppReviewNotes.md` (store review notes and privacy summary draft).
- `docs/screenshots/` design mockups.

### Data (`packages/`)
- `verses/text/{web,kjv}/NN-book.json`: 5 books, 7 curated verses (Psalms, Isaiah, Matthew, John, Philippians).
- `verses/plans/daily-curated.json`: curated daily order with tags (append-only).
- `verses/book.schema.json` and golden fixture `verses/tests/fixtures/picker_cases.json`.
- `backgrounds/manifest.json` + 2 placeholder images (cropped from mockups).
- `tokens/tokens.json`: Light Paper, Warm Sepia, Charcoal Dark, serif type scale, `free` flag.

### Swift core (`apps/ios/SelahCore`, 22 passing tests)
- `VerseLibrary` loader and validation (WEB required, KJV optional).
- `VersePicker`: date ordinal mod plan length; DST and timezone safe.
- `ReadingMode`: `.curated` and `.inOrder(startDay:)`.
- `FavoritesStore`, `HistoryStore` (local JSON, corrupt files fall back to empty).
- `ExtrasService` (per-day cache, silent offline; no base URL set yet).
- Background picker by tags; design tokens loader.

### iOS app (`apps/ios/Selah`, XcodeGen `project.yml`)
- Builds and runs on iPhone 18 Pro simulator.
- Today view (matches mockup), Saved view, Archive view (last 30 days), tab bar.
- Theme switcher, reading-mode and translation settings, share, save.
- WidgetKit extension `SelahWidget`: small/medium Home widgets and Lock Screen rectangular/inline; bundles verse data, computes the day's verse offline, 7-day midnight timeline, shares reading mode and translation via App Group.
- Payments switch: `Monetization.paymentsEnabled` in `apps/ios/Selah/Monetization.swift`, currently `false` (everything unlocked, no StoreKit calls, no paywall or locks). Set `true` to enable Supporter gating, `PaywallView` (purchase and Restore Purchases), and the `Selah.storekit` local test config. Android needs the same switch when Play Billing is added.
- Local morning notifications (`Notifications.swift`): opt-in toggle and time in Reading settings, schedules the next 14 days ("Morning Verse"), rebuilt on launch, day change, and mode/translation change. Builds and launches; delivery not yet verified.

## Not implemented / pending

### iOS
- [x] Local morning notifications done (see Implemented). Still to check on a device: permission prompt and delivery at the set time.
- [x] Widgets built (see Implemented). Still to check by adding them on a simulator/device Home and Lock Screen; App Group `group.app.selah.shared` must be registered in the Apple Developer portal for device builds.
- [x] StoreKit 2 gating built behind a switch (see Implemented). Pending: create the IAP in App Store Connect with product ID `app.selah.supporter`, test in sandbox, and gate past explainers.
- [ ] Visual check of Saved, Archive, Warm Sepia and Charcoal Dark screens.
- [ ] App icon, launch screen polish, accessibility and Dynamic Type pass.
- [ ] UI tests and app-level unit tests.
- [ ] Fastlane / signing / TestFlight wiring in `ios.yml`.

### Android
- [x] Gradle project, Kotlin core (picker, reading modes, tokens, backgrounds, stores) with 16 passing tests incl. the shared golden fixture. Compose app: Today, Saved, Archive, themes, share, settings pills; verified on the emulator. Payments switch `Monetization.PAYMENTS_ENABLED` (false).
- [x] `android.yml` runs `:core:test` and `:app:assembleDebug`.
- [ ] Glance widget, AlarmManager morning notifications (POST_NOTIFICATIONS), Play Billing, release signing, app icon.
- [ ] Android UI tests; visual check of Saved/Archive and Sepia/Charcoal themes.
- Toolchain installed on this machine (2026-12-20): OpenJDK 17, Gradle 9.9.4, Android SDK at `/opt/homebrew/share/android-commandlinetools` (platform 35, build-tools 35.0.0, emulator, arm64 image), AVD `selah_pixel`. Env vars are in `~/.zshrc`. Boot check: `emulator -avd selah_pixel -no-window -no-audio` then `adb devices`. Run tests: `cd apps/android && ./gradlew :core:test`; build: `./gradlew :app:assembleDebug`; install: `adb install -r app/build/outputs/apk/debug/app-debug.apk`.

### Content
- [ ] Expand seed to ~30+ verses, then a full ordered library; add matching KJV for each.
- [ ] Verify all WEB/KJV text against an official public-domain source (current text was written from memory).
- [ ] Replace placeholder background art with licensed/original images; extend the manifest tags.
- [ ] Confirm the "ordered reader vs random swipe" interpretation (`ReadingMode.inOrder`).

### Infra
- [x] Extras generator + validator in `infra/` (`extras/<date>.json`, hashed images, manifest), 13 `node --test` tests, path-filtered `infra.yml` CI. See `infra/README.md`.
- [x] 46 draft explainers (`infra/content/explainers.json`); placeholder art reused from `packages/backgrounds`.
- [x] `publish.sh` (S3-compatible, cache headers). Untested against a real bucket.
- [x] Staging/production base URL wiring: iOS `SELAH_EXTRAS_BASE_URL` per configuration, Android `selahExtrasStagingUrl`/`selahExtrasProductionUrl`. Both blank, so extras stay off.
- [ ] Pick the domain, create buckets/CDN, fill `infra/config.json` and the two app settings.
- [ ] Licensed/original art and editorial review of explainers.
- [ ] Scheduled publish + signing/Fastlane/Play release steps in CI.

### Manual (owner) tasks
- [ ] App Store Connect and Play Console: bundle IDs (currently `app.selah.ios`), Supporter IAP product IDs.
- [ ] Hosted privacy policy URL and contact email; fill into `AppReviewNotes.md`.
- [ ] Audit dependencies before filling App Privacy / Data Safety.
- [ ] Decide whether to remove `.idea/`.

## Suggested next order
1. iOS notifications, then widgets.
2. StoreKit 2 gating.
3. Content expansion and text verification.
4. Android core, then UI, widget, billing.
5. Infra extras pipeline, CI release wiring.


## Android update
- Done: morning reminder (AlarmManager, Settings toggle + time picker, POST_NOTIFICATIONS prompt, reboot/timezone reschedule) and Glance home widget. Builds and launches on emulator; alarm delivery and widget rendering not yet visually verified.

- Done: Play Billing (`Billing.kt`, product `app.selah.supporter`, one-time INAPP) behind `Monetization.PAYMENTS_ENABLED` (currently false). Paywall dialog + Archive unlock button verified with the switch on; entitlement cached for offline. Real purchase/restore NOT tested: needs the product in Play Console and an internal-testing build.

- Done: content gate `DataIntegrityTests` (schema, WEB/KJV parity, plan coverage, tags vs backgrounds). It runs in Android CI on any `packages/**` change.
- Done: Android online extras (`ExtrasService`, cached per day, offline-safe) with `ExtrasConfig.BASE_URL = null` until infra publishes. Unit-tested only.
- Done: reading mode is labelled "Sequential" (Bible order from the start day) vs "Curated" on both platforms.
- Manual verification steps: see `docs/MANUAL_CHECKS.md`.

- Done: library expanded to 46 curated verses (22 books) with WEB and KJV extracted verbatim from eBible.org USFM (`packages/verses/scripts/build-text.mjs`, provenance in `packages/verses/SOURCES.md`). The earlier memory-written text is gone. Golden fixture is regenerated by an independent Node implementation (`build-fixture.mjs`).
- Done: background manifest covers all 16 tags used by the plan. **Art is still two placeholder images** shared across tags; replace with licensed/original art.
- Note: growing the plan changed which verse each date maps to (expected pre-release; after launch only append).
- Pending: human proofread of the verses and a check of the WEB naming/trademark guidance; privacy docs updated for the Android INTERNET permission (see AppReviewNotes).

### Infra extras pipeline
- Done: generator/validator, config wiring, CI. Clients now send/accept `verseId` (extras for a different verse, e.g. Sequential mode, are ignored) and iOS only accepts HTTP 200. 404/offline/garbage stay silent on both platforms. New unit tests on both. Monetization flags untouched (both still off).
- Manual: nothing end-to-end tested against a live CDN; see `infra/README.md` "Not done yet".
