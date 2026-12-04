/**
 * Can every floor of Tied be climbed before the water? For each floor this plays one climber with the game's own
 * arithmetic (src/games/tied.ts and platform.ts), trying every input (run left, right or neither, with or without
 * a jump) a fifteenth of a second at a time and keeping the most promising few hundred climbers each time (the
 * highest, spread across the floor). The water rises, the ledges move and crumble and the critters walk as they do
 * in the game (a climber can squash them); the gates are taken as open (your person on a plate). It says how soon
 * one climber can reach the door, how long the water gives you (two of you on a thread are slower), and whether
 * each star can be reached. A star you need a boost for is tried with your person standing still where the floor
 * says, and checked to be out of reach without them. On floors with gates it checks the door can't be reached with
 * them shut.
 *
 *   npx tsx scripts/tied-check.ts          every floor
 *   npx tsx scripts/tied-check.ts 4        just the fifth
 *   npx tsx scripts/tied-check.ts --solo   prints each floor's best time as JSON, with the water held back
 */
import { CH, CW, STEP, TILE, crumbled, itemAt, spawnBody, tileAt, type Body, type Other } from '../src/games/platform';
import { FLOORS, floorAt, stepClimber, tideAt, type Floor } from '../src/games/tied';

interface Node {
  c: Body;
  t: number;
  touched: Map<number, number>;
  stomped: number[];
}

const MACRO = 8;
const ACTIONS: Array<[number, boolean]> = [
  [-1, false], [0, false], [1, false],
  [-1, true], [0, true], [1, true],
];

const soloMode = process.argv.includes('--solo');

/** plays one input for a fifteenth of a second; null if the climber was hurt */
function play(f: Floor, n: Node, dir: number, jump: boolean, open: boolean, other: Other | null, goal: (c: Body) => boolean): { n: Node; won: boolean } | null {
  let c = n.c;
  let t = n.t;
  let touched = n.touched;
  let stomped = n.stomped;
  for (let i = 0; i < MACRO; i++) {
    t += STEP;
    const bottom = soloMode ? Infinity : tideAt(f, t);
    const o = stepClimber(f, c, { dir, jump: jump && i === 0 }, other, open, { t, gone: crumbled(touched, t), stomped, over: null, bottom });
    if (o.hurt) return null;
    c = o.c;
    if (o.stomp >= 0) stomped = [...stomped, o.stomp];
    for (const k of o.stand) {
      const at = touched.get(k);
      if (at === undefined || t - at > 3.6) {
        if (touched === n.touched) touched = new Map(touched);
        touched.set(k, t);
      }
    }
    if (goal(c)) return { n: { c, t, touched, stomped }, won: true };
  }
  return { n: { c, t, touched, stomped }, won: false };
}

/** the soonest a lone climber can do `goal`, in seconds, or null within `limit` */
function search(f: Floor, goal: (c: Body) => boolean, aim: { x: number; y: number } | null, open: boolean, other: Other | null = null, limit = 120, width = 700): number | null {
  // for the door, higher is better; for a star, nearer (height counting most)
  const far = (c: Body) => (aim ? Math.abs(c.y + CH / 2 - aim.y) + 0.35 * Math.abs(c.x + CW / 2 - aim.x) : c.y);
  let beam: Node[] = [{ c: spawnBody(f, 'a'), t: 0, touched: new Map(), stomped: [] }];
  const iters = Math.ceil(limit / (MACRO * STEP));
  for (let it = 0; it < iters && beam.length; it++) {
    const next = new Map<string, Node>();
    for (const n of beam) {
      for (const [d, j] of ACTIONS) {
        if (j && !n.c.g && n.c.coy <= 0) continue;
        const r = play(f, n, d, j, open, other, goal);
        if (!r) continue;
        if (r.won) return r.n.t;
        const c = r.n.c;
        const key = `${Math.round(c.x / 3)},${Math.round(c.y / 3)},${c.g ? 1 : 0},${c.on},${Math.round(c.vy / 40)}`;
        const old = next.get(key);
        if (!old || far(old.c) > far(c)) next.set(key, r.n);
      }
    }
    const bands = new Map<number, Node[]>();
    for (const n of next.values()) {
      const band = Math.floor((n.c.x + CW / 2) / (TILE * 2));
      if (!bands.has(band)) bands.set(band, []);
      bands.get(band)!.push(n);
    }
    for (const list of bands.values()) list.sort((a, b) => far(a.c) - far(b.c));
    // the nearest, but shared out across the floor: each column band in turn gives its next best
    const keep: Node[] = [];
    const lists = [...bands.values()];
    for (let rank = 0; keep.length < width && lists.some((l) => l.length > rank); rank++) {
      for (const l of lists) if (rank < l.length && keep.length < width) keep.push(l[rank]);
    }
    beam = keep;
  }
  return null;
}

function inDoor(f: Floor, c: Body): boolean {
  const mx = c.x + CW / 2;
  const my = c.y + CH / 2;
  return mx >= f.door.x0 && mx < f.door.x1 && my >= f.door.y0 && my < f.door.y1;
}

/** the boost spots: (star column, star row, where the partner stands) from the floor drawings */
// (none now: you pass through each other, so every star is for one of you on your own)
const BOOSTS: Array<Array<{ c: number; r: number; pc: number; pr: number }>> = [[], [], [], [], [], [], [], [], []];

/** sanity: every critter has ground to walk, nothing sits inside a wall */
function lint(f: Floor): string[] {
  const out: string[] = [];
  for (const k of f.critters) if (k.x1 <= k.x0) out.push(`critter at ${k.c},${k.r} can't walk`);
  for (const p of f.plates) if (!'#XQ?P=~'.includes(tileAt(f, p.c, p.r + 1))) out.push(`plate at ${p.c},${p.r} floats`);
  return out;
}

const only = process.argv[2] !== undefined && !soloMode ? Number(process.argv[2]) : null;
let bad = 0;
const solos: Array<number | null> = [];
for (let i = 0; i < FLOORS.length; i++) {
  if (only !== null && i !== only) continue;
  const f = floorAt(i);
  const t0 = Date.now();
  const solo = search(f, (c) => inDoor(f, c), null, true);
  if (soloMode) {
    solos.push(solo);
    console.error(`${i + 1}. ${f.name}: ${solo === null ? 'NO WAY' : solo.toFixed(1) + 's'}`);
    continue;
  }
  // the water reaches the door's ledge at
  const doorTide = f.tide.speed > 0 ? f.tide.wait + (f.height * TILE + 12 - (f.door.y1 + 4)) / f.tide.speed : Infinity;
  const boosts = BOOSTS[i] ?? [];
  const stars = f.stars.map((s, k) => {
    // a star in a block comes out when you bump it: get under the block
    const goal = s.block >= 0
      ? (c: Body) => Math.abs(c.y - (s.r + 2) * TILE) < 0.01 && c.vy === 0 && !c.g && c.x + CW > s.c * TILE && c.x < (s.c + 1) * TILE
      : (c: Body) => itemAt(f.stars, c.x, c.y) === k;
    const aim = { x: s.c * TILE + TILE / 2, y: s.r * TILE + TILE / 2 };
    const b = boosts.find((x) => x.c === s.c && x.r === s.r);
    if (b) {
      const partner: Other = { x: b.pc * TILE + (TILE - CW) / 2, y: b.pr * TILE - CH, g: true };
      const alone = search(f, goal, aim, true, null, 60, 500);
      const helped = search(f, goal, aim, true, partner, 60, 500);
      return { t: helped, note: alone === null ? 'boost' : `boost, but alone ${alone.toFixed(1)}s!` };
    }
    return { t: search(f, goal, aim, true, null, 90, 500) ?? search(f, goal, null, true, null, 90, 700), note: '' };
  });
  const shut = f.plates.length ? search(f, (c) => inDoor(f, c), null, false, null, 60, 400) : null;
  const ratio = solo ? doorTide / solo : 0;
  const lints = lint(f);
  const ok = solo !== null && ratio >= 1.35 && stars.every((s) => s.t !== null && !s.note.includes('!')) && (f.plates.length === 0 || shut === null) && lints.length === 0;
  if (!ok) bad++;
  console.log(
    `${ok ? 'ok ' : 'BAD'} ${i + 1}. ${f.name.padEnd(18)} door ${solo === null ? 'NO' : solo.toFixed(1) + 's'}, ${f.tide.speed > 0 ? `water ${doorTide.toFixed(1)}s (x${ratio.toFixed(2)})` : 'no water'}, stars ${stars.map((s) => (s.t === null ? 'NO' : s.t.toFixed(1)) + (s.note ? ` (${s.note})` : '')).join(' ')}` +
      (f.plates.length ? `, gates shut: ${shut === null ? 'no way' : 'door at ' + shut.toFixed(1) + 's!'}` : '') +
      (lints.length ? ` ${lints.join('; ')}` : '') +
      `  (${((Date.now() - t0) / 1000).toFixed(0)}s)`,
  );
}
if (soloMode) console.log(JSON.stringify(solos));
if (bad) process.exitCode = 1;
