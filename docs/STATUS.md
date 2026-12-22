# Selah: Implementation Status

Last updated: 2026-12-20 (HEAD `0e04e3c`, local; push pending for `9f4549d`, `0bbc7b1`, `0e04e3c` and anything earlier).

**Snapshot:** both apps build, launch and show the same daily verse. Offline core, notifications, widgets, billing code and the extras pipeline are built. Payments are OFF (`Monetization.paymentsEnabled` / `PAYMENTS_ENABLED = false`) and online extras are OFF (base URLs blank). Tests: Swift 24, Kotlin core 26, infra Node 13, all passing.

Legend: ✅ built and verified, 🟡 built, partly verified, ⬜ not started, 🔒 intentionally off.

## Feature status

| Feature | iOS | Android | Notes |
|---|---|---|---|
| Deterministic daily verse (ordinal mod plan length) | ✅ | ✅ | Shared golden fixture; DST/timezone tests on both |
| Curated + Sequential reading modes | ✅ | ✅ | Sequential day 0 = Exodus 14:14 (canonical[0]) |
| WEB (primary) / KJV (optional) | ✅ | ✅ | eBible.org text, 278 verses; human proofread pending |
| Today view | ✅ | ✅ | Simulator and emulator checked |
| Saved / favorites + history (local, offline) | ✅ | ✅ | Corrupt files fall back to empty |
| Archive (last 30 days) | ✅ | ✅ | Unlocked while payments are off |
| Themes: Light Paper, Warm Sepia, Charcoal Dark | ✅ | ✅ | iOS Sepia not seen directly; Charcoal checked |
| Share | 🟡 | 🟡 | Built; not exercised in automation |
| Morning notification | 🟡 | ✅ | iOS: 14-day schedule built, cancel/add race fixed; delivery and permission prompt not verified. Android: delivered on emulator, inexact alarm |
| Reschedule on mode/translation/time change | 🟡 | ✅ | iOS rebuild untested on simulator |
| Reboot / timezone resilience | ⬜ | ✅ | Android verified on emulator; iOS needs signed device |
| Home Screen widget | 🟡 | ✅ | iOS WidgetKit built, not added on simulator yet; Android Glance verified |
| Lock Screen widget | 🟡 | n/a | iOS rectangular/inline built, unverified |
| Optional sign-in (user icon on Today) | 🟡 | 🟡 | iOS: Sign in with Apple; sheet verified, and tapping the button reaches Apple's system prompt (simulator has no Apple Account, so it stops at "Sign in to your Apple Account"). Completed sign-in, name/email save and sign-out still need a simulator or device signed into an Apple Account. Android: Google via Credential Manager, hidden until `selahGoogleClientId` is set; dialog verified, sign-in not. Identity on-device only, no server, nothing gated |
| Online extras (art + 1-3 sentence explainer) | 🔒 | 🔒 | Client code and tests done; base URL blank; offline/404 silent |
| Extras pipeline (`infra/`) | ✅ | ✅ | Generator, validator, `publish.sh` (untested vs real bucket), CI |
| Supporter gating (archive, themes, past explainers) | 🔒 | 🔒 | StoreKit 2 / Play Billing built behind flags; product `app.selah.supporter` not created |
| Path-filtered CI | ✅ | ✅ | `ios.yml`, `android.yml`, `infra.yml`; no signing/release steps |
| App icon, launch polish | ⬜ | ⬜ | Android shows default robot icon |
| Accessibility / Dynamic Type pass | ⬜ | ⬜ | |
| UI tests | ⬜ | ⬜ | |
| Release signing, Fastlane, TestFlight/Play | ⬜ | ⬜ | |

## Verification log

### Android emulator (`selah_pixel`, API 35, 2026-12-20)
- Widget matches app (Psalm 121:2 WEB), updates on WEB/KJV and Curated/Sequential, survives reboot.
- POST_NOTIFICATIONS: deny leaves toggle off, no modal; grant enables.
- "Morning Verse" posted about 2 min after the 3:37 PM target (inexact); next day re-armed.
- Timezone change moved the alarm to 15:37 local; reboot re-armed it without opening the app.
- Force-stop cancels the alarm (OS behaviour); re-armed on next launch.
- Screenshots: `docs/screenshots/android-*.png`.
- Gaps: real-device Doze behaviour; widget picker preview placeholder; status bar stays light on Charcoal.

### iOS simulator (iPhone 18 Pro, iOS 27.3)
- Today, Saved, Archive and theme switching render correctly. `swift test` and `xcodebuild` pass.
- Audit: App Group (`group.com.sankar.selah.shared`) keys `mode`, `translation`, `theme`, `notifOn`, `notifMinutes` are consistent between app and widget; timelines reload on every change; widget has one entry per local midnight for 7 days.
- Fixed: `NotificationScheduler.reschedule` cancelled asynchronously and added immediately, so the cancel could delete the new schedule. Adds now run after removal completes.
- Not verified: widget add, Lock Screen widget, permission prompt, 14-day rebuild (`simctl privacy grant` blocked; automation cannot long-press or scroll). Do by hand per `docs/MANUAL_CHECKS.md`.
- Known gaps: widget ignores the selected theme (always Light Paper); Sequential label says "starting today" though day 0 is Exodus 14:14.
- Xcode GUI may show "Missing package product 'SelahCore'" after `xcodegen generate` while open; quit/reopen Xcode and reset package caches. Xcode 27.3 has no standalone Simulator.app (use DeviceHub).

## Content and infra
- 278 curated verses, 44 books, 16 plan tags; plan is append-only after launch. `DataIntegrityTests` gates `packages/**` changes in Android CI.
- Backgrounds: 2 placeholder images cover all tags; replace with licensed/original art.
- 278 draft explainers in `infra/content/explainers.json`; editorial review pending.
- Open: human proofread of WEB/KJV; confirm eBible.org naming guidance for "World English Bible".

## Remaining manual (owner) tasks
- Sign-in: enable the Sign in with Apple capability on App ID `com.sankar.selah`. For Google, create an OAuth web client ID plus an Android client (package `app.selah.android`, SHA-1) in Google Cloud and set `selahGoogleClientId` in `~/.gradle/gradle.properties`. Update App Privacy / Data Safety (name and email/ID are read but kept on device) and add Google Play services to the dependency audit. Note: Apple requires Sign in with Apple whenever another third-party login is offered, which holds here.
- Signed iOS device: register App Group and IDs `com.sankar.selah` / `com.sankar.selah.widget`, set `DEVELOPMENT_TEAM`; check delivery, reboot, DST/timezone, Lock Screen widget.
- App Store Connect / Play Console: apps, Supporter IAP `app.selah.supporter`.
- Hosted privacy policy URL and contact email in `docs/AppReviewNotes.md`; audit dependencies before filling App Privacy / Data Safety (Android INTERNET permission already noted).
- Pick domain, create bucket/CDN, fill `infra/config.json` and the two base-URL settings; run extras end to end.
- Confirm nothing under `.idea/` is tracked (it is gitignored).
- Do not flip payment flags until sandbox/internal-test purchases pass.

## Suggested next order
1. `git push` local commits.
2. iOS simulator widget and reminder walk-through by hand, then signed-device checks.
3. Real art, proofread, explainer review.
4. Domain + bucket + CDN, set base URLs, end-to-end extras test.
5. Store products, signing/Fastlane/TestFlight/Play, then flip the payments flags.
6. Polish: icons, widget theme, Dynamic Type, UI tests.

Manual verification steps: `docs/MANUAL_CHECKS.md`. Extras details: `infra/README.md`.

## Update: polish and release prep
- iOS: Dynamic Type, theme-aware widget, launch background color, 5 XCUITests passing.
- Android: widget refreshes on theme change, widget picker preview, status-bar style by theme, paper splash background. Built; not re-checked on the emulator. Compose UI tests not written yet.
- Release scaffolding (UNTESTED, needs accounts): Fastlane + tag-triggered CI jobs + optional Android signing. See `docs/RELEASE.md`.
- CI branch filters now include `master`.

## Update: monthly free-verse progress bar
- Today shows a progress bar and "N of 30 free verses this month" (N = today's day of the month, 31st counts as 30). Swipe up/down (or tap the small chevrons beside the counter) moves the bar and the verse within 1..30; the header date never changes. Resets to today on a new day. The explainer and online art show only on today's verse.
- iOS: 6 XCUITests pass. Android: verified on emulator (21 -> 22). Screenshots in `docs/screenshots/*-progress-bar.png`.
- Open product question: swiping back to day 1 of the month shows past verses free, which overlaps the Supporter "archive" promise. Decide before enabling payments.

## Sharing
Share opens the system share sheet with a 1080x1350 verse card (current theme, chosen translation, today's art when present) plus a text caption: the verse, its reference and "Shared from Selah: One Daily Bible Verse". Cards are rendered on-device, so sharing works offline and uses no accounts. `ShareInfo.appLink` (iOS `ShareCard.swift`, Android `ShareCard.kt`) is empty on purpose; set it to the store URL once the app is live and it is appended to the caption.

## Paged swipe and avatar (iOS + Android)
Verses page like a short-video feed: the verse follows the finger, slides off and the next slides in from the opposite edge; a short drag springs back, and the ends resist. Chevron buttons use the same animation. Signed-in users see an initial in a filled circle on Today and in the account screen (Apple and Google provide no usable profile photo). On Android the initial needs a Google display name, and Google sign-in is still hidden until `selahGoogleClientId` is set, so the avatar is compile-checked only.

## Background art
71 calm watercolor images in `packages/backgrounds/images/` (about 5 MB total), all tagged in `manifest.json`. Format for new art: landscape 3:2 (about 960x640, or 1200x800 if the source is sharp enough), JPEG quality about 72, progressive; aim for under 100 KB each. Portrait sources were center-cropped to 3:2.
