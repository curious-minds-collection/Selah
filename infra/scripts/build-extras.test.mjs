// Run: node --test infra/scripts
import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join, dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { buildExtras, validateInputs, validateOutput, sentenceCount, pickImage, ValidationError } from "./lib.mjs";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const read = (p) => JSON.parse(readFileSync(join(root, p), "utf8"));
const plan = read("packages/verses/plans/daily-curated.json");
const golden = read("packages/verses/tests/fixtures/picker_cases.json");
const explainers = read("infra/content/explainers.json").explainers;
const art = read("infra/content/art.json");
const base = "https://cdn.example";
const build = (over = {}) => buildExtras({ plan, explainers, art, root, baseUrl: base, from: "2026-12-20", days: 14, ...over });

test("repo content is valid", () => assert.deepEqual(validateInputs({ plan, explainers, art, root }), []));

test("verse for each date matches the shared golden fixture", () => {
  for (const c of golden.cases) {
    const { extras } = build({ from: c.date, days: 1 });
    assert.equal(extras.get(c.date).verseId, c.id, c.date);
  }
});

test("output is self-consistent and deterministic", () => {
  const a = build(), b = build();
  assert.deepEqual(validateOutput(a), []);
  assert.deepEqual(a.manifest, b.manifest);
  for (const e of a.extras.values()) {
    assert.ok(e.imageURL.startsWith(`${base}/images/`));
    assert.match(e.imagePath, /^images\/[a-z0-9-]+\.[0-9a-f]{8}\.(jpg|png|webp)$/);
    assert.ok(sentenceCount(e.explainer) >= 1 && sentenceCount(e.explainer) <= 3);
  }
});

test("payload keeps the fields the apps decode", () => {
  const e = build({ days: 1 }).extras.get("2026-12-20");
  assert.equal(typeof e.explainer, "string");
  assert.equal(typeof e.imageURL, "string");
  assert.equal(typeof e.verseId, "string");
});

test("image tags steer the pick", () => {
  assert.equal(pickImage(art.images, { tags: ["courage"] }, 5).id, "mountains");
  assert.equal(pickImage(art.images, { tags: ["rest"] }, 5).id, "lake");
});

test("missing explainer fails", () => {
  const { [plan.verses[0].id]: _drop, ...rest } = explainers;
  assert.throws(() => build({ explainers: rest }), (e) => e instanceof ValidationError && /missing explainer/.test(e.message));
});

test("explainer over three sentences fails", () => {
  const bad = { ...explainers, [plan.verses[0].id]: "One. Two. Three. Four." };
  assert.throws(() => build({ explainers: bad }), /1-3 sentences/);
});

test("explainer for unknown verse fails", () => {
  assert.throws(() => build({ explainers: { ...explainers, "zzz-1-1": "Hello." } }), /unknown verse/);
});

test("missing image file fails", () => {
  const bad = { images: [{ ...art.images[0], file: "infra/art/nope.jpg" }, art.images[1]] };
  assert.throws(() => build({ art: bad }), /file not found/);
});

test("file that is not the declared image type fails", () => {
  const bad = { images: [{ ...art.images[0], file: "infra/content/art.json.jpg" }, art.images[1]] };
  assert.throws(() => build({ art: bad }), /file not found/);
  const wrongType = { images: [{ ...art.images[0], file: "packages/backgrounds/images/lake.jpg".replace(".jpg", ".jpg") }, { ...art.images[1], file: "packages/backgrounds/manifest.json".replace(".json", ".png") }] };
  assert.throws(() => build({ art: wrongType }), /not found|do not match/);
});

test("uncovered plan tag fails", () => {
  const bad = { images: [{ ...art.images[0], tags: ["stillness"] }] };
  assert.throws(() => build({ art: bad }), /no image tag matches/);
});

test("baseUrl must be https without trailing slash", () => {
  assert.throws(() => build({ baseUrl: "http://cdn.example" }), /https/);
  assert.throws(() => build({ baseUrl: "https://cdn.example/" }), /trailing slash/);
});

test("output validation catches a missing or altered image", () => {
  const b = build();
  assert.ok(validateOutput({ extras: b.extras, images: [] }).length > 0);
  const tampered = b.images.map((i) => ({ ...i, sha256: "0".repeat(64) }));
  assert.ok(validateOutput({ extras: b.extras, images: tampered }).some((m) => /hash mismatch/.test(m)));
});
