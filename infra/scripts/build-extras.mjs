// Builds the static extras bundle for the CDN: extras/<date>.json, images/<id>.<hash>.<ext>, manifest.json.
//
//   node infra/scripts/build-extras.mjs --env staging [--from 2026-12-20] [--days 90] [--out infra/dist/staging]
//   node infra/scripts/build-extras.mjs --check          # validate inputs only, write nothing
//
// Always exits non-zero on any validation problem (missing explainer, missing/invalid image, bad tag coverage).
import { readFileSync, writeFileSync, mkdirSync, rmSync } from "node:fs";
import { join, dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { buildExtras, validateInputs, validateOutput, ValidationError } from "./lib.mjs";

const infra = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const root = resolve(infra, "..");

function args(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === "--check") out.check = true;
    else if (argv[i].startsWith("--")) out[argv[i].slice(2)] = argv[++i];
    else throw new Error(`unexpected argument ${argv[i]}`);
  }
  return out;
}

const read = (p) => JSON.parse(readFileSync(p, "utf8"));

try {
  const a = args(process.argv.slice(2));
  const plan = read(join(root, "packages/verses/plans/daily-curated.json"));
  const explainers = read(join(infra, "content/explainers.json")).explainers;
  const art = read(join(infra, "content/art.json"));

  if (a.check) {
    const errors = validateInputs({ plan, explainers, art, root });
    if (errors.length) throw new ValidationError(errors);
    console.log(`ok: ${plan.verses.length} verses, ${art.images.length} images`);
    process.exit(0);
  }

  const env = a.env;
  const config = read(join(infra, "config.json")).environments;
  const baseUrl = a["base-url"] ?? config[env]?.baseUrl;
  if (!baseUrl) throw new Error("pass --env staging|production (see infra/config.json) or --base-url https://...");
  const from = a.from ?? new Date().toISOString().slice(0, 10);
  const days = Number(a.days ?? 90);
  const out = resolve(a.out ?? join(infra, "dist", env ?? "custom"));

  const built = buildExtras({ plan, explainers, art, root, baseUrl, from, days });
  const problems = validateOutput(built);
  if (problems.length) throw new ValidationError(problems);

  rmSync(out, { recursive: true, force: true });
  mkdirSync(join(out, "extras"), { recursive: true });
  mkdirSync(join(out, "images"), { recursive: true });
  for (const [date, e] of built.extras) writeFileSync(join(out, "extras", `${date}.json`), JSON.stringify(e, null, 2) + "\n");
  for (const i of built.images) writeFileSync(join(out, i.path), i.bytes);
  writeFileSync(join(out, "manifest.json"), JSON.stringify(built.manifest, null, 2) + "\n");
  console.log(`wrote ${built.extras.size} days and ${built.images.length} images to ${out}`);
} catch (e) {
  console.error(e instanceof ValidationError ? `extras build failed, ${e.message}` : `error: ${e.message}`);
  process.exit(1);
}
