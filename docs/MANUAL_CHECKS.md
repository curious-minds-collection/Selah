# Manual device checks (runbook)

Run in order. Tick each in `docs/STATUS.md` when done. Payments stay OFF (`Monetization.paymentsEnabled` on iOS, `Monetization.PAYMENTS_ENABLED` on Android, keep both equal) except in the billing sections, and must be set back to `false` after.

Shell setup (Android):
```
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools JAVA_HOME=/opt/homebrew/opt/openjdk@17
export PATH=$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH
```

## 0. Automated gate (before anything else)
- `cd apps/android && ./gradlew :core:test` and `cd apps/ios/SelahCore && swift test` must both pass. `DataIntegrityTests` fails on schema errors, WEB/KJV mismatch, plan IDs missing text, untagged verses, or tags with no background.

## 1. iOS (simulator `iPhone 18 Pro`)
Build/run: `cd apps/ios && xcodegen generate`, open `Selah.xcodeproj`, run scheme **Selah**.

1. **Themes:** Today > palette button. Light Paper, Warm Sepia, Charcoal Dark. Look for unreadable text, the nav bar, and the Saved/Archive tabs in each theme.
2. **Saved:** tap the heart on Today, open Saved: the verse is listed, and survives an app relaunch.
3. **Archive:** 30 past days show verses; today's verse matches Today.
4. **Sequential mode:** Settings > Daily verse > Sequential. Today shows the first verse in Bible order (Exodus 14:14) on the start day, then advances one verse per day. Back to Curated restores the plan verse.
5. **Notifications:** Settings > Morning reminder on > Allow. Set the time 2 minutes ahead, background the app (Cmd+Shift+H), wait. Banner reads "Morning Verse". Deny case: turn it on, choose Don't Allow: no error modal and the toggle just stays off. Rescheduling: change translation, check the next banner uses the new text.
6. **Widgets (simulator):** long-press Home > + > Selah: small, medium. Lock Screen widgets need a device or the Lock Screen editor. The verse matches the app, and updates after changing mode/translation.
7. **Offline:** enable Airplane mode (device) and relaunch: Today, Saved, Archive, widget and reminder all work with no spinner or alert.

### iOS device build (App Group)
1. developer.apple.com > Identifiers > App Groups: register `group.com.sankar.selah.shared`.
2. Identifiers: register `com.sankar.selah` and `com.sankar.selah.widget`; enable App Groups on both and select the group.
3. In `apps/ios/project.yml` set `DEVELOPMENT_TEAM`, regenerate, run on a physical iPhone. Confirm that changing the mode in the app changes the widget (that is the App Group in use).

### iOS purchase (sandbox)
1. App Store Connect > the app > Monetization > In-App Purchases: create a Non-Consumable with product ID `app.selah.supporter`, add price, localization, review screenshot.
2. Set `Monetization.paymentsEnabled = true`.
3. Local test first: Xcode scheme already points to `Selah.storekit`. Run: Sepia, Charcoal and Archive are locked, the paywall shows the price, Buy completes, everything unlocks, relaunch stays unlocked. Debug > StoreKit > Manage Transactions: refund, then it re-locks.
4. Sandbox: App Store Connect > Users and Access > Sandbox > create a tester. On a device: Settings > Developer > Sandbox Apple Account. Remove `Selah.storekit` from the scheme run options, buy, delete the app, reinstall, tap Restore Purchases.
5. Set the flag back to `false` unless shipping paid.

## 2. Android (AVD `selah_pixel`)
```
emulator -avd selah_pixel &        # or start from Android Studio
cd apps/android && ./gradlew :app:assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb shell am start -n app.selah.android/app.selah.MainActivity
adb exec-out screencap -p > /tmp/shot.png
```

1. **Themes:** Today > palette icon: check Light Paper, Warm Sepia, Charcoal Dark on Today, Saved, Archive.
2. **Saved/Archive/Sequential:** as iOS items 2 to 4 (Settings row pills: Curated / Sequential).
3. **Glance widget:** long-press the home screen > Widgets > Selah. Resize it small/large. Verse matches the app; tapping it opens the app. Change mode or WEB/KJV in the app and check the widget updates.
4. **Reminder delivery:** Today > Morning reminder: on > Allow. Set time to about 2 minutes ahead.
   - `adb shell dumpsys alarm | grep -B1 -A4 app.selah.android` shows a pending alarm.
   - Wait: a "Morning Verse" notification appears (the alarm is inexact, so allow a few extra minutes; Doze can delay it).
   - Deny the permission prompt: no crash, toggle stays off.
   - Emulator tips: the settings pills and reminder are on the Saved tab. `adb shell pm grant app.selah.android android.permission.POST_NOTIFICATIONS` skips the prompt. Add the widget with `adb shell input draganddrop <x> <y> <x2> <y2> 1500` from the picker preview. `adb shell service call alarm 3 s16 Asia/Kolkata` changes the timezone.
5. **Reboot:** `adb reboot`, wait for boot, then rerun the `dumpsys alarm` line: the alarm is back without opening the app.
6. **Timezone:** Settings > System > Date & time: turn off automatic time zone, pick a different zone, run the `dumpsys alarm` line: the trigger moved to the new local time.
7. **Offline:** `adb shell cmd connectivity airplane-mode enable`, relaunch: everything works. Disable afterward.

### Android extras (after `ExtrasConfig.BASE_URL` is set)
1. Build and publish extras per `infra/README.md` (`extras/<YYYY-MM-DD>.json` with `verseId`, `explainer`, `imageURL`). Set `ExtrasConfig.BASE_URL` (Android) and `ExtrasConfig.baseURL` (iOS) to the root over HTTPS.
2. Launch online: explainer and art appear. Then airplane mode and relaunch the same day: they still show (cached). Next day offline: verse only, no spinner or error.

### Android purchase (Play internal testing)
1. Create a release keystore and signing config (not set up yet). Build a signed AAB: `./gradlew :app:bundleRelease`.
2. Play Console: create the app `app.selah.android`, upload the AAB to an Internal testing track, add yourself under Testers.
3. Monetize > In-app products: create `app.selah.supporter` (one-time), activate.
4. Setup > License testing: add your Google account.
5. Set `PAYMENTS_ENABLED = true`, bump `versionCode`, rebuild and upload. Install from the internal-testing opt-in link (billing does not work from `adb install`).
6. Verify: locked items, the price shows in the paywall, buy (test card), unlock, uninstall/reinstall, Restore, and refund in Play Console re-locks.
7. Set the flag back to `false` unless shipping paid.
