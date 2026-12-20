# infra/: online extras pipeline

Selah works fully offline. The only online content is an optional **calm image + 1–3 sentence explainer** per day, fetched on demand and cached per day. This folder builds that content as static files for a bucket + CDN. There is no server and no account.

```
infra/
  content/explainers.json   verseId -> plain-language explainer (DRAFT copy, needs editorial review)
  content/art.json          images + tags (currently PLACEHOLDERS reusing packages/backgrounds)
  art/                      put licensed/original images here
  config.json               staging / production base URLs (placeholders)
  scripts/build-extras.mjs  generator + validator
  scripts/lib.mjs           pure logic (pick, validation)
  scripts/publish.sh        S3-compatible upload with cache headers
  dist/                     build output (gitignored)
```

## Build

```sh
node --test infra/scripts/build-extras.test.mjs      # tests (also run in CI)
node infra/scripts/build-extras.mjs --check          # validate inputs only
node infra/scripts/build-extras.mjs --env staging --from 2026-07-01 --days 90
```

Output in `infra/dist/<env>/`:

| Path | Content |
|---|---|
| `extras/<YYYY-MM-DD>.json` | `{schema, date, verseId, explainer, imageURL, imagePath, imageSha256}` |
| `images/<id>.<sha8>.<ext>` | content-hashed image, so it can be cached forever |
| `manifest.json` | the days and images in this build, with sizes and hashes |

The generator reads `packages/verses/plans/daily-curated.json` and applies the same date-to-verse rule as the apps (proleptic Gregorian ordinal mod plan length; verified against `picker_cases.json`). The image is chosen like the in-app backgrounds: prefer images sharing a tag with the verse, rotate by day.

It **fails with a non-zero exit** if: a plan verse has no explainer, an explainer is not 1–3 sentences or over 400 chars, an explainer targets an unknown verse, an image file is missing / the wrong type / over 600 KB, a plan tag has no matching image, or the base URL is not `https` without a trailing slash. Every `imagePath` is also checked against the built output and its hash.

Build a window ahead of today (e.g. 90 days) and re-run on a schedule. Days with no file just return 404, which the apps treat as "no extras".

### Adding a verse or art
1. Append to the plan in `packages/verses` (see its docs), then add an entry in `content/explainers.json`.
2. Add images to `infra/art/` and list them in `content/art.json` with tags. Only use art you own or that is licensed for this use; record the source.
3. `node infra/scripts/build-extras.mjs --check`.

## Bucket and CDN

Any S3-compatible bucket behind a CDN works (S3 + CloudFront, Cloudflare R2, ...). Use two of each:

| Env | Bucket | Host |
|---|---|---|
| staging | `selah-extras-staging` | e.g. `extras-staging.<your-domain>` |
| production | `selah-extras` | e.g. `extras.<your-domain>` |

Put the real hosts in `config.json` (the `.invalid` values make an accidental publish fail loudly), keep the bucket private to the CDN, and serve HTTPS only (Android blocks cleartext; iOS ATS requires HTTPS).

### Upload

```sh
node infra/scripts/build-extras.mjs --env staging --days 90
DRY_RUN=1 BUCKET=selah-extras-staging ./infra/scripts/publish.sh staging   # preview
BUCKET=selah-extras-staging ./infra/scripts/publish.sh staging
```
For R2 or other providers set `AWS_ENDPOINT_URL`; for CloudFront set `CF_DISTRIBUTION_ID` to also invalidate `/extras/*`. The script uploads images first, then day JSON, then the manifest, so a day never points at a missing image. Not yet exercised against a real bucket.

### Cache headers

| Path | `Cache-Control` | Why |
|---|---|---|
| `images/*` | `public, max-age=31536000, immutable` | name contains the content hash, never changes |
| `extras/*.json` | `public, max-age=3600` | allows a correction within an hour |
| `manifest.json` | `public, max-age=300` | ops only; apps do not read it |

Set `Content-Type: application/json` for JSON. Enable CORS only if you add a web client. Apps cache each day on disk, so CDN traffic is about one JSON plus one image per user per day.

## App configuration (staging vs production)

Both apps read the CDN root at build time. **Blank keeps extras off** and is the current state of both.

- **iOS**: `apps/ios/project.yml` -> `SELAH_EXTRAS_BASE_URL` under `settings.configs` (`Debug` = staging, `Release` = production). It is written to the `SelahExtrasBaseURL` Info.plist key and read by `ExtrasConfig.baseURL`. Run `xcodegen generate` after editing.
- **Android**: Gradle properties `selahExtrasStagingUrl` (debug) and `selahExtrasProductionUrl` (release) in `apps/android/gradle.properties` or `~/.gradle/gradle.properties`, exposed as `BuildConfig.EXTRAS_BASE_URL` and read by `ExtrasConfig.BASE_URL`.

Use the same value as `baseUrl` in `config.json`, with no trailing slash, e.g. `https://extras-staging.example.com`.

## Offline and failure behavior (both apps)

- No base URL, offline, timeout, HTTP 404/5xx, invalid JSON: no spinner, no error UI. The Today view shows the verse with bundled art and no explainer.
- Only HTTP 200 is accepted; an error page is never cached.
- A day is cached after the first success and then served with no network.
- Extras carry `verseId`. If the reader is in Sequential mode and sees a different verse than the curated one for that date, the extras are ignored, so an explainer never sits under the wrong verse. Payloads without `verseId` are accepted for any verse.
- An image that fails to download or decode falls back to bundled art.

## Not done yet
- Real domain, buckets, CDN, and the `config.json` hosts.
- Licensed/original art (current images are placeholders) and editorial review of explainer copy.
- Scheduled publishing in CI (needs bucket credentials stored as repository secrets); CI currently tests and builds only.
