# Release runbook (UNTESTED until the store accounts exist)

Tags trigger releases: `ios-v1.0.0` -> TestFlight, `android-v1.0.0` -> Play internal track. Both run tests first. Payments stay off for v1.0.

## iOS secrets (GitHub repo secrets)
| Secret | Value |
|---|---|
| `APPLE_TEAM_ID` | 10-character Team ID |
| `ASC_KEY_ID`, `ASC_ISSUER_ID` | App Store Connect API key IDs |
| `ASC_KEY_CONTENT` | base64 of the `.p8` key |

Also create the App ID `com.sankar.selah` (+ widget `com.sankar.selah.widget`) with the App Group `group.com.sankar.selah.shared` and Sign in with Apple. Local run: `cd apps/ios && bundle install && bundle exec fastlane beta` with the same values as env vars.

## Android secrets
| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | Upload keystore (`keytool -genkeypair -v -keystore selah-release.jks -alias selah -keyalg RSA -keysize 2048 -validity 10000`) |
| `PLAY_JSON_KEY` | Play service-account JSON |

Without `SELAH_KEYSTORE_PATH` the release build is unsigned. The first upload to Play must be done by hand in the console. Back up the keystore; never commit it.
