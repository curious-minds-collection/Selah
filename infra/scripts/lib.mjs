// Pure functions behind build-extras.mjs. No I/O except readFileSync for image bytes, so tests can inject data.
import { createHash } from "node:crypto";
import { readFileSync, statSync, existsSync } from "node:fs";
import { extname, join } from "node:path";

export const MAX_EXPLAINER_CHARS = 400;
export const MAX_IMAGE_BYTES = 600 * 1024;
const MAGIC = {
  ".jpg": (b) => b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff,
  ".jpeg": (b) => b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff,
  ".png": (b) => b.subarray(0, 4).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47])),
  ".webp": (b) => b.subarray(0, 4).toString("latin1") === "RIFF" && b.subarray(8, 12).toString("latin1") === "WEBP",
};

/** Proleptic Gregorian ordinal, 0001-01-01 = 1. Same contract as AGENTS.md and both native pickers. */
export function ordinal(date) {
  const [y, m, d] = date.split("-").map(Number);
  return Date.UTC(y, m - 1, d) / 86_400_000 + 719_163;
}

const mod = (n, m) => ((n % m) + m) % m;

export function isDate(s) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s)) return false;
  return new Date(`${s}T00:00:00Z`).toISOString().slice(0, 10) === s;
}

export function addDays(date, n) {
  return new Date(Date.parse(`${date}T00:00:00Z`) + n * 86_400_000).toISOString().slice(0, 10);
}

export function sentenceCount(text) {
  return (text.match(/[.!?]["”’)]?(\s|$)/g) || []).length;
}

/** Mirrors BackgroundManifest.pick in the apps: prefer images sharing a tag, rotate by day. */
export function pickImage(images, verse, ord) {
  const tagged = images.filter((i) => i.tags.some((t) => verse.tags.includes(t)));
  const pool = tagged.length ? tagged : images;
  return pool[mod(ord, pool.length)];
}

/** Returns a list of human-readable problems; empty means valid. `root` resolves image paths. */
export function validateInputs({ plan, explainers, art, root }) {
  const errors = [];
  const ids = plan.verses.map((v) => v.id);
  if (new Set(ids).size !== ids.length) errors.push("plan has duplicate verse ids");

  for (const id of ids) {
    const text = explainers[id];
    if (typeof text !== "string" || !text.trim()) { errors.push(`missing explainer for ${id}`); continue; }
    const n = sentenceCount(text);
    if (n < 1 || n > 3) errors.push(`explainer for ${id} must be 1-3 sentences (found ${n})`);
    if (text.length > MAX_EXPLAINER_CHARS) errors.push(`explainer for ${id} is over ${MAX_EXPLAINER_CHARS} characters`);
    if (/[<>]/.test(text)) errors.push(`explainer for ${id} must be plain text (no markup)`);
  }
  for (const id of Object.keys(explainers)) if (!ids.includes(id)) errors.push(`explainer for unknown verse ${id}`);

  const artIds = art.images.map((i) => i.id);
  if (new Set(artIds).size !== artIds.length) errors.push("duplicate image ids in art.json");
  if (!art.images.length) errors.push("art.json lists no images");
  for (const img of art.images) {
    const ext = extname(img.file).toLowerCase();
    const path = join(root, img.file);
    if (!img.tags?.length) errors.push(`image ${img.id} has no tags`);
    if (!MAGIC[ext]) { errors.push(`image ${img.id}: unsupported extension ${ext}`); continue; }
    if (!existsSync(path)) { errors.push(`image ${img.id}: file not found (${img.file})`); continue; }
    const bytes = readFileSync(path);
    if (bytes.length > MAX_IMAGE_BYTES) errors.push(`image ${img.id} is ${bytes.length} bytes (max ${MAX_IMAGE_BYTES})`);
    if (!MAGIC[ext](bytes)) errors.push(`image ${img.id}: contents do not match ${ext}`);
  }
  const artTags = new Set(art.images.flatMap((i) => i.tags || []));
  for (const v of plan.verses) if (!v.tags?.some((t) => artTags.has(t))) errors.push(`no image tag matches verse ${v.id} (${(v.tags || []).join(",")})`);
  return errors;
}

export function validateBaseUrl(url) {
  if (!/^https:\/\/[^/\s]+(\/[^\s]*[^/\s])?$/.test(url)) return [`baseUrl must be https with no trailing slash: ${url}`];
  return [];
}

/** Builds the in-memory output: day JSON files and hashed image files. Throws on invalid input. */
export function buildExtras({ plan, explainers, art, root, baseUrl, from, days }) {
  const errors = [...validateInputs({ plan, explainers, art, root }), ...validateBaseUrl(baseUrl)];
  if (!isDate(from)) errors.push(`bad --from date: ${from}`);
  if (!Number.isInteger(days) || days < 1 || days > 3660) errors.push(`--days must be 1-3660: ${days}`);
  if (errors.length) throw new ValidationError(errors);

  const images = new Map();
  for (const img of art.images) {
    const bytes = readFileSync(join(root, img.file));
    const sha256 = createHash("sha256").update(bytes).digest("hex");
    images.set(img.id, { bytes, sha256, path: `images/${img.id}.${sha256.slice(0, 8)}${extname(img.file).toLowerCase()}` });
  }

  const extras = new Map();
  for (let i = 0; i < days; i++) {
    const date = addDays(from, i);
    const verse = plan.verses[mod(ordinal(date), plan.verses.length)];
    const img = pickImage(art.images, verse, ordinal(date));
    const out = images.get(img.id);
    extras.set(date, {
      schema: 1,
      date,
      verseId: verse.id,
      explainer: explainers[verse.id],
      imageURL: `${baseUrl}/${out.path}`,
      imagePath: out.path,
      imageSha256: out.sha256,
    });
  }
  const manifest = {
    schema: 1,
    baseUrl,
    from,
    days,
    extras: [...extras.keys()],
    images: [...images.values()].map((i) => ({ path: i.path, sha256: i.sha256, bytes: i.bytes.length })),
  };
  return { extras, images: [...images.values()], manifest };
}

/** Checks a built output set is self-consistent: every referenced image exists with the right hash. */
export function validateOutput({ extras, images }) {
  const errors = [];
  const byPath = new Map(images.map((i) => [i.path, i]));
  for (const [date, e] of extras) {
    const img = byPath.get(e.imagePath);
    if (!img) errors.push(`${date}: image ${e.imagePath} missing from output`);
    else if (img.sha256 !== e.imageSha256) errors.push(`${date}: hash mismatch for ${e.imagePath}`);
    if (!e.imageURL.endsWith(`/${e.imagePath}`)) errors.push(`${date}: imageURL does not point at imagePath`);
  }
  return errors;
}

export class ValidationError extends Error {
  constructor(errors) {
    super(`${errors.length} problem(s):\n - ${errors.join("\n - ")}`);
    this.errors = errors;
  }
}
