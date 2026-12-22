// Builds packages/verses/text/{web,kjv}/NN-book.json from the official eBible.org USFM
// downloads, for exactly the verses listed in plans/daily-curated.json.
//
//   curl -LO https://ebible.org/Scriptures/eng-web_usfm.zip && unzip eng-web_usfm.zip -d /tmp/web
//   curl -LO https://ebible.org/Scriptures/eng-kjv_usfm.zip && unzip eng-kjv_usfm.zip -d /tmp/kjv
//   node packages/verses/scripts/build-text.mjs /tmp/web /tmp/kjv
//
// To add a verse: append { "id", "tags" } to the END of the plan, then re-run this script.
// Text is copied verbatim from the source. Only markup is stripped (Strong's tags, footnotes, italic
// markers, paragraph signs), and an unmatched curly double quote at the very start or end of a verse is
// dropped because the verse is shown on its own, outside the surrounding quotation.
import { readFileSync, writeFileSync, readdirSync, mkdirSync, rmSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const [webDir, kjvDir] = process.argv.slice(2);
if (!webDir || !kjvDir) { console.error("usage: build-text.mjs <web-usfm-dir> <kjv-usfm-dir>"); process.exit(1); }

// code (lowercased USFM id) -> [bookNumber, display name, file slug]
const BOOKS = {
  "gen": [1, "Genesis", "genesis"],
  "exo": [2, "Exodus", "exodus"],
  "lev": [3, "Leviticus", "leviticus"],
  "num": [4, "Numbers", "numbers"],
  "deu": [5, "Deuteronomy", "deuteronomy"],
  "jos": [6, "Joshua", "joshua"],
  "jdg": [7, "Judges", "judges"],
  "rut": [8, "Ruth", "ruth"],
  "1sa": [9, "1 Samuel", "1-samuel"],
  "2sa": [10, "2 Samuel", "2-samuel"],
  "1ki": [11, "1 Kings", "1-kings"],
  "2ki": [12, "2 Kings", "2-kings"],
  "1ch": [13, "1 Chronicles", "1-chronicles"],
  "2ch": [14, "2 Chronicles", "2-chronicles"],
  "ezr": [15, "Ezra", "ezra"],
  "neh": [16, "Nehemiah", "nehemiah"],
  "est": [17, "Esther", "esther"],
  "job": [18, "Job", "job"],
  "psa": [19, "Psalm", "psalms"],
  "pro": [20, "Proverbs", "proverbs"],
  "ecc": [21, "Ecclesiastes", "ecclesiastes"],
  "sng": [22, "Song of Solomon", "song-of-solomon"],
  "isa": [23, "Isaiah", "isaiah"],
  "jer": [24, "Jeremiah", "jeremiah"],
  "lam": [25, "Lamentations", "lamentations"],
  "ezk": [26, "Ezekiel", "ezekiel"],
  "dan": [27, "Daniel", "daniel"],
  "hos": [28, "Hosea", "hosea"],
  "jol": [29, "Joel", "joel"],
  "amo": [30, "Amos", "amos"],
  "oba": [31, "Obadiah", "obadiah"],
  "jon": [32, "Jonah", "jonah"],
  "mic": [33, "Micah", "micah"],
  "nam": [34, "Nahum", "nahum"],
  "hab": [35, "Habakkuk", "habakkuk"],
  "zep": [36, "Zephaniah", "zephaniah"],
  "hag": [37, "Haggai", "haggai"],
  "zec": [38, "Zechariah", "zechariah"],
  "mal": [39, "Malachi", "malachi"],
  "mat": [40, "Matthew", "matthew"],
  "mrk": [41, "Mark", "mark"],
  "luk": [42, "Luke", "luke"],
  "jhn": [43, "John", "john"],
  "act": [44, "Acts", "acts"],
  "rom": [45, "Romans", "romans"],
  "1co": [46, "1 Corinthians", "1-corinthians"],
  "2co": [47, "2 Corinthians", "2-corinthians"],
  "gal": [48, "Galatians", "galatians"],
  "eph": [49, "Ephesians", "ephesians"],
  "php": [50, "Philippians", "philippians"],
  "col": [51, "Colossians", "colossians"],
  "1th": [52, "1 Thessalonians", "1-thessalonians"],
  "2th": [53, "2 Thessalonians", "2-thessalonians"],
  "1ti": [54, "1 Timothy", "1-timothy"],
  "2ti": [55, "2 Timothy", "2-timothy"],
  "tit": [56, "Titus", "titus"],
  "phm": [57, "Philemon", "philemon"],
  "heb": [58, "Hebrews", "hebrews"],
  "jas": [59, "James", "james"],
  "1pe": [60, "1 Peter", "1-peter"],
  "2pe": [61, "2 Peter", "2-peter"],
  "1jn": [62, "1 John", "1-john"],
  "2jn": [63, "2 John", "2-john"],
  "3jn": [64, "3 John", "3-john"],
  "jud": [65, "Jude", "jude"],
  "rev": [66, "Revelation", "revelation"],
};

function usfmFile(dir, code) {
  const f = readdirSync(dir).find((n) => n.toUpperCase().includes(`-${code.toUpperCase()}ENG`) || n.toUpperCase().includes(`${code.toUpperCase()}ENG-`));
  if (!f) throw new Error(`no USFM file for ${code} in ${dir}`);
  return readFileSync(join(dir, f), "utf8");
}

const SKIP = /^\\(id|ide|h|toc\d|mt\d?|s\d?|ms\d?|mr|r|d|sp|rem|cl|cp|ca|b|is\d?)(\s|$)/;

function clean(t) {
  return t
    .replace(/\\f\s.*?\\f\*/gs, "")
    .replace(/\\x\s.*?\\x\*/gs, "")
    .replace(/\\\+?w\s+([^|\\]*)\|[^\\]*\\\+?w\*/g, "$1")
    .replace(/\\\+?[a-z]+\d?\*?/g, "")
    .replace(/¶/g, "")
    .replace(/\s+/g, " ")
    .trim();
}

function trimStrayQuotes(t) {
  const open = (t.match(/“/g) || []).length, close = (t.match(/”/g) || []).length;
  if (close > open && t.endsWith("”")) return t.slice(0, -1);
  if (open > close && t.startsWith("“")) return t.slice(1);
  return t;
}

function extract(usfm, chapter, verse) {
  let c = 0, v = 0, out = null;
  const text = usfm.replace(/\\f\s.*?\\f\*/gs, (m) => m.replace(/\n/g, " "));
  for (const line of text.split("\n")) {
    const cm = line.match(/^\\c\s+(\d+)/);
    if (cm) { c = +cm[1]; v = 0; continue; }
    if (SKIP.test(line)) continue;
    const vm = line.match(/^(?:\\[a-z]+\d?\s*)?\\v\s+(\d+)(?:-\d+)?\s*(.*)$/);
    if (vm) { v = +vm[1]; if (c === chapter && v === verse) out = vm[2]; else if (out !== null) break; continue; }
    if (c === chapter && v === verse && out !== null) out += " " + line;
  }
  if (out === null) throw new Error(`verse not found ${chapter}:${verse}`);
  return trimStrayQuotes(clean(out));
}

const plan = JSON.parse(readFileSync(join(root, "plans/daily-curated.json"), "utf8"));
const wanted = plan.verses.map((e) => {
  const m = e.id.match(/^([0-9a-z]{3})-(\d+)-(\d+)$/);
  if (!m || !BOOKS[m[1]]) throw new Error(`bad or unknown id ${e.id}`);
  return { code: m[1], chapter: +m[2], verse: +m[3] };
});

for (const [translation, dir] of [["web", webDir], ["kjv", kjvDir]]) {
  const target = join(root, "text", translation);
  rmSync(target, { recursive: true, force: true });
  mkdirSync(target, { recursive: true });
  const byBook = new Map();
  for (const w of wanted) {
    const text = extract(usfmFile(dir, w.code), w.chapter, w.verse);
    if (!byBook.has(w.code)) byBook.set(w.code, []);
    byBook.get(w.code).push({ chapter: w.chapter, verse: w.verse, text });
  }
  for (const [code, verses] of byBook) {
    const [bookNumber, book, slug] = BOOKS[code];
    verses.sort((a, b) => a.chapter - b.chapter || a.verse - b.verse);
    const body = verses.map((x) => `    ${JSON.stringify(x)}`).join(",\n");
    const head = `{\n  "translation": "${translation}",\n  "code": "${code}",\n  "book": ${JSON.stringify(book)},\n  "bookNumber": ${bookNumber},\n  "verses": [\n`;
    writeFileSync(join(target, `${String(bookNumber).padStart(2, "0")}-${slug}.json`), `${head}${body}\n  ]\n}\n`);
  }
  console.log(`${translation}: ${wanted.length} verses, ${byBook.size} books`);
}
