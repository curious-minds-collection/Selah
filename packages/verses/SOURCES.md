# Verse text sources

| Translation | Source | Licence |
|---|---|---|
| WEB (World English Bible, classic edition with the full book set, "Yahweh") | https://ebible.org/Scriptures/eng-web_usfm.zip | Public domain. "World English Bible" is a trademark of eBible.org. |
| KJV (King James Version, 1769 text) | https://ebible.org/Scriptures/eng-kjv_usfm.zip | Public domain in the US. |

Both files were downloaded from eBible.org on 2026-12-20. `scripts/build-text.mjs` extracts exactly the verses listed in `plans/daily-curated.json` and writes `text/<translation>/NN-book.json`. It copies the text verbatim, and only strips markup (Strong's numbers, footnotes, italics, paragraph signs). It also drops an unmatched leading or trailing curly double quote, because a verse is shown on its own outside its surrounding quotation. KJV italics (supplied words) are shown as plain text.

## Adding verses
1. Append `{ "id": "<usfm-code>-<chapter>-<verse>", "tags": [...] }` to the END of the plan. If the book is new, add it to the `BOOKS` table in `build-text.mjs`.
2. Re-run `node scripts/build-text.mjs <web-usfm-dir> <kjv-usfm-dir>` and `node scripts/build-fixture.mjs`.
3. Every tag must appear on at least one background in `packages/backgrounds/manifest.json`.
4. Run `./gradlew :core:test` (data integrity) and `swift test`.

Prefer verses that read as whole sentences on their own. Avoid ones that begin or end mid-sentence.
