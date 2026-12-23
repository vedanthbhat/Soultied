// Gets the games' music (src/music/games.json) ready for the site, before a build. Every track is a loop its composer
// gave to the public domain (CC0). Each is downloaded from the Internet Archive, its volume evened out, and saved as an
// AAC file in public/audio/games/ with a quarter of a second of the loop's end before it and of its start after it: the
// app plays a stretch exactly one loop long from inside that, so there's never a gap or a click where it goes round.
// The iPhone app downloads them from soultied.app and keeps them (GameMusic.swift).
//
// Some have an `intense` version, the same music played harder, lined up to the sample: the app fades between the two.
//
// Needs ffmpeg. A track that can't be made is only a warning (that game is quiet until the next build makes it), so a
// slow day at the Archive never holds up the site. Tracks already made are skipped.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFile } from 'node:child_process';
import { promisify } from 'node:util';

const run = promisify(execFile);
const games = JSON.parse(fs.readFileSync(new URL('../src/music/games.json', import.meta.url)));
const folder = new URL('../public/audio/games/', import.meta.url).pathname;
// bump this when the way a track's made changes, so they're all made again
const RECIPE = 1;
const PAD = 0.25;

fs.mkdirSync(folder, { recursive: true });
const all = games.flatMap((g) => [
  { slug: g.slug, title: g.title, secs: g.secs, from: g.from, loud: -20 },
  ...(g.intense ? [{ slug: `${g.slug}-intense`, title: `${g.title} (intense)`, secs: g.secs, from: g.intense, loud: -19 }] : []),
]);

const keep = new Set(all.flatMap((t) => [`${t.slug}.m4a`, `${t.slug}.json`]));
for (const name of fs.readdirSync(folder)) if (!keep.has(name)) fs.rmSync(path.join(folder, name), { force: true });

const stamp = (t) => JSON.stringify({ from: t.from, secs: t.secs, loud: t.loud, recipe: RECIPE });
const made = (t) => {
  try {
    return fs.existsSync(path.join(folder, `${t.slug}.m4a`)) && fs.readFileSync(path.join(folder, `${t.slug}.json`), 'utf8') === stamp(t);
  } catch {
    return false;
  }
};
const todo = all.filter((t) => !made(t));
const warn = (m) => console.warn(process.env.GITHUB_ACTIONS ? `::warning title=Game music::${m}` : `game-audio: ${m}`);

let ready = true;
if (todo.length) {
  try {
    await run('ffmpeg', ['-version']);
  } catch {
    warn('ffmpeg isn\u2019t installed, so the games\u2019 music can\u2019t be made');
    ready = false;
  }
}

const scratch = fs.mkdtempSync(path.join(os.tmpdir(), 'soultied-games-'));
let offline = false;
async function make(t) {
  const src = path.join(scratch, `${t.slug}.mp3`);
  let last;
  for (let i = 0; i < (process.env.CI ? 4 : 1); i++) {
    try {
      if (offline) throw new Error('skipped: an earlier track couldn\u2019t be downloaded');
      const res = await fetch(t.from, { headers: { 'user-agent': 'Soultied site build (https://soultied.app)' }, signal: AbortSignal.timeout(process.env.CI ? 90_000 : 25_000) });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      fs.writeFileSync(src, Buffer.from(await res.arrayBuffer()));
      last = null;
      break;
    } catch (e) {
      last = e;
      await new Promise((r) => setTimeout(r, 2500 * (i + 1)));
    }
  }
  if (last) {
    if (!process.env.CI) offline = true;
    throw last;
  }
  const probe = await run('ffmpeg', ['-hide_banner', '-nostats', '-i', src, '-af', `loudnorm=I=${t.loud}:TP=-2:LRA=11:print_format=json`, '-f', 'null', '-']);
  const m = JSON.parse(probe.stderr.slice(probe.stderr.lastIndexOf('{')));
  // (a plain change of volume, never more than its loudest moment allows)
  const gain = Math.min(t.loud - Number(m.input_i), -1.5 - Number(m.input_tp));
  const graph = [
    `[0:a]aresample=44100,volume=${gain.toFixed(2)}dB,apad=whole_dur=${t.secs},atrim=0:${t.secs},asetpts=PTS-STARTPTS,asplit=3[a][b][c]`,
    `[a]atrim=start=${(t.secs - PAD).toFixed(4)},asetpts=PTS-STARTPTS[x]`,
    `[c]atrim=0:${PAD},asetpts=PTS-STARTPTS[z]`,
    '[x][b][z]concat=n=3:v=0:a=1[out]',
  ].join(';');
  const tmp = path.join(scratch, `${t.slug}.m4a`);
  await run('ffmpeg', ['-hide_banner', '-nostats', '-y', '-i', src, '-filter_complex', graph, '-map', '[out]', '-map_metadata', '-1', '-ac', '2', '-c:a', 'aac', '-b:a', '96k', '-movflags', '+faststart', tmp]);
  const got = Number((await run('ffprobe', ['-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', tmp])).stdout.trim());
  if (!(Math.abs(got - (t.secs + PAD * 2)) < 0.1)) throw new Error(`it came out ${got.toFixed(2)} s long, not ${(t.secs + PAD * 2).toFixed(2)} s`);
  fs.copyFileSync(tmp, path.join(folder, `${t.slug}.m4a`));
  fs.writeFileSync(path.join(folder, `${t.slug}.json`), stamp(t));
  console.log(`game-audio: ${t.slug}.m4a (${t.secs} s, ${(fs.statSync(tmp).size / 1e6).toFixed(1)} MB, ${gain.toFixed(1)} dB)`);
}

let ok = 0;
let failed = 0;
try {
  const queue = ready ? [...todo] : [];
  await Promise.all(
    Array.from({ length: Math.min(4, os.cpus().length || 1) }, async () => {
      for (let t = queue.shift(); t; t = queue.shift()) {
        try {
          await make(t);
          ok++;
        } catch (e) {
          failed++;
          warn(`${t.title}: ${e.message}`);
        }
      }
    }),
  );
} finally {
  fs.rmSync(scratch, { recursive: true, force: true });
}
console.log(`game-audio: ${ok} made, ${all.length - todo.length} already there, ${failed} failed`);
