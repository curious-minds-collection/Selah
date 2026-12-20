// Regenerates tests/fixtures/picker_cases.json, the golden file both the Swift and Kotlin tests assert against.
// This is deliberately a third, independent implementation of the pick contract (AGENTS.md):
//   index = (days since 0001-01-01, with that day = 1, computed from the local calendar date) mod plan length.
// Run after changing the plan or the text:  node packages/verses/scripts/build-fixture.mjs
import { readFileSync, writeFileSync, readdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const fixturePath = join(root, "tests/fixtures/picker_cases.json");
const plan = JSON.parse(readFileSync(join(root, "plans/daily-curated.json"), "utf8"));
const dates = JSON.parse(readFileSync(fixturePath, "utf8")).cases.map((c) => c.date);

const ordinal = (date) => {
  const [y, m, d] = date.split("-").map(Number);
  return Date.UTC(y, m - 1, d) / 86_400_000 + 719_163;
};

const cases = dates.map((date) => {
  const index = ((ordinal(date) % plan.verses.length) + plan.verses.length) % plan.verses.length;
  return { date, index, id: plan.verses[index].id };
});

const canonical = [];
for (const f of readdirSync(join(root, "text/web"))) {
  const b = JSON.parse(readFileSync(join(root, "text/web", f), "utf8"));
  for (const v of b.verses) canonical.push({ id: `${b.code}-${v.chapter}-${v.verse}`, n: b.bookNumber, c: v.chapter, v: v.verse });
}
canonical.sort((a, b) => a.n - b.n || a.c - b.c || a.v - b.v);

const lines = cases.map((c) => `    ${JSON.stringify(c).replace(/"date":/, '"date": ').replace(/,"index":/, ', "index": ').replace(/,"id":/, ', "id": ').replace("{", "{ ").replace(/}$/, " }")}`);
const out = `{\n  "planVersion": ${plan.planVersion},\n  "verseCount": ${plan.verses.length},\n  "cases": [\n${lines.join(",\n")}\n  ],\n  "canonicalOrder": ${JSON.stringify(canonical.map((x) => x.id))}\n}\n`;
writeFileSync(fixturePath, out);
console.log(`fixture: ${plan.verses.length} verses, ${cases.length} cases`);
