# App Review Notes (App Store Connect & Google Play Console)

## Reviewer Summary
Selah is an offline-first, ad-free daily Bible verse app that requires no account or login. Core Scripture text (public-domain World English Bible, with optional KJV metadata), deterministic daily-verse selection, favorites/history, and local morning notifications all run on-device.

## How to Test Core Flows
- **Offline Verse Delivery:** Enable Airplane Mode and open the app. Confirm today's verse, local history/favorites, and theme switching (Light Paper, Warm Sepia, Charcoal Dark) load immediately without spinners or blocking error modals.
- **Online Extras & Caching:** Re-enable network access and open Today's view to verify optional daily artwork and the short reflection note load and cache locally.
- **Local Notifications & Widgets:** Check Notification/Widget settings to confirm local scheduling and Home/Lock Screen widget rendering without a remote push backend.
- **Supporter Entitlements (Sandbox / Test Track):** Open Archive or extra themes to verify StoreKit 2 / Google Play Billing purchase and Restore Purchases flows. No demo credentials are needed because accounts are not required.

## Licensing & Policy Notes
- **Public-Domain Text:** Bundled Scripture uses public-domain translations (e.g., World English Bible / KJV); no third-party licensed Bible API is required for core reading.
- **No Ads / No Tracking SDKs:** Confirm in your final build that ad networks, cross-app tracking SDKs, and behavioral analytics are omitted.

## Privacy Summary (Store Labels & User-Facing Draft)

### Quick Store-Label Mapping
| Area | Expected Selah Posture | Notes for Final Declaration |
|---|---|---|
| Account / Identity Data | None collected | No sign-up or login required. |
| User Content (Favorites / History) | On-device only | Stored locally; not uploaded to a Selah account database. |
| Diagnostics / Crash Data | Minimal or none (opt-in / OS-level) | Match strictly to whatever crash/SDK tools you actually ship. |
| Purchases / Receipts | Handled via Apple / Google | StoreKit 2 / Play Billing entitlements; keep server logs minimal if using receipt validation. |
| Network Requests | Optional daily extras only | Fetching cached daily images/explainers may reveal IP/CDN request metadata to your CDN provider. Android declares `android.permission.INTERNET` solely for this fetch (and Play Billing); it is inert while `ExtrasConfig.BASE_URL` is null. Google Play Data Safety: data shared = none; IP address is processed only by the CDN, in transit, not linked to identity; no data collected by the app. |

### User-Facing Privacy Summary Draft
Selah is built to be private by default. You do not need an account to use the app. Your daily verse schedule, saved favorites, reading history, and theme preferences stay on your device.

When you are online, Selah may request optional daily artwork and short reflection text from a content delivery network (CDN) and cache them locally. Subscriptions or supporter unlocks are processed through Apple App Store or Google Play billing—we do not sell your data or run advertising trackers.

## Before You Submit
- Android manifest permissions to keep in sync with store disclosures: `INTERNET` (optional extras, Play Billing), `POST_NOTIFICATIONS` (morning reminder), `RECEIVE_BOOT_COMPLETED` (re-arm the reminder). No ad, analytics or location permissions.
- Bible text attribution: see `packages/verses/SOURCES.md` (WEB and KJV are public domain; "World English Bible" is an eBible.org trademark, so confirm the naming guidance before release).
- Audit every dependency in `apps/ios` and `apps/android` (including billing wrappers and crash reporters) so your App Privacy (iOS) and Data Safety (Google Play) answers match the exact binary uploaded.
- Add your contact email and hosted privacy-policy URL once live.
