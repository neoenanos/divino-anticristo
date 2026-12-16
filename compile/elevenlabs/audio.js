#!/usr/bin/env node
// Reads the book aloud with ElevenLabs. Needs only node and pandoc, nothing to install.
//   make audio-text   free: writes elevenlabs/text/*.txt, so the text can be checked first
//   make audio        spends credits: writes elevenlabs/audio/*.mp3, skipping the ones already done
const { readFileSync, writeFileSync, existsSync, mkdirSync, readdirSync, rmSync } = require("fs");
const { join } = require("path");
const { execFileSync } = require("child_process");

const VOICE_ID = process.env.VOICE_ID || "mBrSC05W3bF5MPTogCbG"; // same voice as cadaveres and trufas
const MODEL_ID = "eleven_multilingual_v2";
const MAX = 9500; // the model takes 10000 characters at a time
const TEXT = join(__dirname, "text");
const AUDIO = join(__dirname, "audio");

// Cuts between paragraphs; a longer paragraph is cut between lines, sentences or, at worst, words
function chunks(text, max = MAX) {
  const out = [];
  let current = "";
  const add = (piece, seps) => {
    if ((current + piece).length <= max) current += piece;
    else if (piece.length <= max) { out.push(current); current = piece; }
    else if (!seps.length) for (let i = 0; i < piece.length; i += max) add(piece.slice(i, i + max), []);
    else for (const p of piece.split(seps[0])) add(p, seps.slice(1));
  };
  add(text, [/(?<=\n\n)/, /(?<=\n)/, /(?<=[.!?…] )/, /(?<= )/]);
  out.push(current);
  return out.filter((c) => c.trim());
}

function split() {
  const args = ["-f", "markdown", "-t", "plain", "--wrap=none"];
  const doc = JSON.parse(execFileSync("pandoc", ["-f", "markdown-native_spans", "-t", "json"], { input: readFileSync(0), maxBuffer: 1 << 30 }));
  const parts = [[]];
  for (const b of doc.blocks) {
    if (b.t === "Header" && b.c[0] === 1 && parts.at(-1).length) parts.push([]);
    parts.at(-1).push(b);
  }
  // Footnotes and pictures are not read
  const clean = (x) => Array.isArray(x) ? x.filter((y) => !(y && (y.t === "Note" || y.t === "Image"))).map(clean)
    : x && typeof x === "object" ? Object.fromEntries(Object.entries(x).map(([k, v]) => [k, clean(v)])) : x;
  rmSync(TEXT, { recursive: true, force: true });
  mkdirSync(TEXT, { recursive: true });
  args[1] = "json";
  let total = 0, files = 0;
  parts.forEach((blocks, i) => {
    const input = JSON.stringify({ ...doc, blocks: clean(blocks) });
    const text = execFileSync("pandoc", args, { input, maxBuffer: 1 << 30 }).toString();
    chunks(text).forEach((c, j) => {
      writeFileSync(join(TEXT, `${String(i + 1).padStart(3, "0")}-${String(j + 1).padStart(2, "0")}.txt`), c);
      total += c.length; files++;
    });
  });
  console.log(`${files} texts, ${total} characters (about that many credits) in elevenlabs/text`);
}

function apiKey() {
  const env = join(__dirname, ".env.local");
  const line = existsSync(env) && readFileSync(env, "utf-8").match(/^\s*ELEVENLABS_API_KEY\s*=\s*["']?([^"'\s]+)/m);
  return process.env.ELEVENLABS_API_KEY || (line && line[1]);
}

async function speak() {
  const key = apiKey();
  if (!key) throw new Error("Put ELEVENLABS_API_KEY='…' in elevenlabs/.env.local, or export it");
  mkdirSync(AUDIO, { recursive: true });
  const files = readdirSync(TEXT).filter((f) => f.endsWith(".txt")).sort();
  const texts = files.map((f) => readFileSync(join(TEXT, f), "utf-8"));
  for (let i = 0; i < files.length; i++) {
    const out = join(AUDIO, files[i].replace(".txt", ".mp3"));
    if (existsSync(out)) { console.log(`${files[i]}: already done`); continue; }
    const res = await fetch(`https://api.elevenlabs.io/v1/text-to-speech/${VOICE_ID}?output_format=mp3_44100_128`, {
      method: "POST",
      headers: { "xi-api-key": key, "content-type": "application/json" },
      body: JSON.stringify({
        text: texts[i],
        model_id: MODEL_ID,
        voice_settings: { similarity_boost: 0.8, stability: 0.8 },
        previous_text: texts[i - 1]?.slice(-200),
        next_text: texts[i + 1]?.slice(0, 200),
      }),
    });
    // Stop at the first error, so a bad key or an empty account does not go through the whole book
    if (!res.ok) throw new Error(`${files[i]}: ${res.status} ${await res.text()}`);
    writeFileSync(out, Buffer.from(await res.arrayBuffer()));
    console.log(`${files[i]}: ${out}`);
  }
}

module.exports = { chunks };
if (require.main === module) {
  const run = { split, speak }[process.argv[2]];
  if (!run) { console.error("Use: make audio-text, make audio"); process.exit(1); }
  Promise.resolve().then(run).catch((e) => { console.error(e.message); process.exit(1); });
}
