/**
 * Can every floor of Tied be climbed? For each floor, this tries jumps from every ledge with the game's own
 * arithmetic (src/games/tied.ts): running or standing, holding left, right or neither, letting go after a while,
 * or walking off the edge, and follows where each one lands. One climber, no thread. It says whether the door
 * can be reached with the gates open, and (on floors with plates) that it can't while they're shut but a plate can.
 *
 *   npx tsx scripts/tied-check.ts        every floor
 *   npx tsx scripts/tied-check.ts 4      just the fifth
 */
import { CH, COLS, CW, FLOORS, RUN, TILE, floorAt, stepClimber, tileAt, type Climber, type Floor } from '../src/games/tied';

interface Seg {
  r: number;
  c0: number;
  c1: number;
}

function solidUnder(t: string, open: boolean) {
  return t === '#' || t === '=' || (t === 'G' && !open);
}
function passable(t: string, open: boolean) {
  return t !== '#' && !(t === 'G' && !open);
}

/** the stretches of floor you can stand on: air (and room for your head) over something solid */
function segments(f: Floor, open: boolean): Seg[] {
  const out: Seg[] = [];
  for (let r = 1; r < f.height; r++) {
    let start = -1;
    for (let c = 0; c <= COLS; c++) {
      const ok = c < COLS && tileAt(f, c, r) !== 'S' && passable(tileAt(f, c, r), open) && passable(tileAt(f, c, r - 1), open) && solidUnder(tileAt(f, c, r + 1), open) && tileAt(f, c, r) !== '^';
      if (ok && start < 0) start = c;
      if (!ok && start >= 0) {
        out.push({ r, c0: start, c1: c - 1 });
        start = -1;
      }
    }
  }
  return out;
}

function segOf(segs: Seg[], c: Climber): number {
  const feetRow = Math.round((c.y + CH) / TILE) - 1;
  const mid = (c.x + CW / 2) / TILE;
  return segs.findIndex((s) => s.r === feetRow && mid >= s.c0 - 0.5 && mid < s.c1 + 1.5);
}

interface Out {
  seg: number;
  door: boolean;
}

/** a jump (or a walk off the edge) from x on a stretch of floor */
function fly(f: Floor, segs: Seg[], s: Seg, x: number, dir: number, jump: boolean, run: boolean, letGo: number, open: boolean): Out | null {
  let c: Climber = { x, y: (s.r + 1) * TILE - CH, vx: run ? dir * RUN : 0, vy: 0, g: true, f: 1, coy: 0, buf: 0, reel: 0 };
  let door = false;
  for (let i = 0; i < 480; i++) {
    const d = letGo > 0 && i >= letGo ? 0 : dir;
    const o = stepClimber(f, c, { dir: d, jump: jump && i === 0 }, null, open);
    c = o.c;
    if (o.door) door = true;
    if (o.hurt) return door ? { seg: -1, door } : null;
    if (i > 2 && c.g) return { seg: segOf(segs, c), door };
  }
  return { seg: -1, door };
}

function solve(f: Floor, open: boolean) {
  const segs = segments(f, open);
  const startSeg = segs.findIndex((s) => s.r === Math.round((f.spawn.a.y + CH) / TILE) - 1 && f.spawn.a.x / TILE >= s.c0 - 1 && f.spawn.a.x / TILE <= s.c1 + 1);
  const seen = new Set<number>([startSeg]);
  const queue = [startSeg];
  let door = false;
  while (queue.length) {
    const i = queue.shift()!;
    const s = segs[i];
    // standing in the doorway
    for (let x = s.c0 * TILE - CW + 1; x <= (s.c1 + 1) * TILE - 1; x++) {
      const mx = x + CW / 2;
      const my = (s.r + 1) * TILE - CH / 2;
      if (mx >= f.door.x0 && mx < f.door.x1 && my >= f.door.y0 && my < f.door.y1) door = true;
    }
    for (let x = s.c0 * TILE - CW + 1; x <= (s.c1 + 1) * TILE - 1; x += 2) {
      for (const dir of [-1, 0, 1]) {
        for (const jump of [true, false]) {
          if (!jump && dir === 0) continue;
          for (const run of dir === 0 ? [false] : [false, true]) {
            for (const letGo of dir === 0 ? [0] : [0, 6, 12, 18, 26, 36]) {
              const o = fly(f, segs, s, x, dir, jump, run, letGo, open);
              if (!o) continue;
              if (o.door) door = true;
              if (o.seg >= 0 && !seen.has(o.seg)) {
                seen.add(o.seg);
                queue.push(o.seg);
              }
            }
          }
        }
      }
    }
  }
  const plates = f.plates.filter((p) => [...seen].some((i) => segs[i].r === p.r && p.c >= segs[i].c0 && p.c <= segs[i].c1)).length;
  const missed = segs.filter((_, i) => !seen.has(i)).map((s) => `row ${s.r} cols ${s.c0}-${s.c1}`);
  return { door, plates, missed, startSeg };
}

const only = process.argv[2] !== undefined ? Number(process.argv[2]) : null;
let bad = 0;
for (let i = 0; i < FLOORS.length; i++) {
  if (only !== null && i !== only) continue;
  const f = floorAt(i);
  for (const r of f.rows) if (r.length !== COLS) throw new Error(`floor ${i + 1}: a row isn't ${COLS} wide: "${r}"`);
  const open = solve(f, true);
  let line = `${i + 1}. ${f.name}: door ${open.door ? 'reachable' : 'NOT REACHABLE'}`;
  if (!open.door || open.startSeg < 0) bad++;
  if (f.plates.length) {
    const shut = solve(f, false);
    line += `; gates shut: door ${shut.door ? 'REACHABLE (the plates do nothing)' : 'not reachable'}, plates reached ${shut.plates}/${f.plates.length}`;
    if (shut.door || shut.plates === 0) bad++;
  }
  console.log(line);
  if (open.missed.length) console.log(`   never stood on: ${open.missed.join('; ')}`);
}
process.exit(bad ? 1 : 0);
