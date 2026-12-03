/**
 * Can every floor of Tied be climbed before the water? For each floor this plays one climber with the game's own
 * arithmetic (src/games/tied.ts), trying every input (run left, right or neither, with or without a jump) a
 * fifteenth of a second at a time and keeping the most promising few hundred climbers each time (the highest,
 * spread across the floor). The water rises and the ledges move and crumble as they do in the game; the gates
 * are taken as open (your person on a plate). It says how soon one climber can reach the door, how long the
 * water gives you (two of you on a thread are slower), and whether each star can be reached. On floors with gates
 * it checks the door can't be reached with them shut.
 *
 *   npx tsx scripts/tied-check.ts        every floor
 *   npx tsx scripts/tied-check.ts 4      just the fifth
 */
import { CH, CW, FLOORS, STEP, TILE, crumbled, floorAt, spawnOf, starAt, stepClimber, tideAt, type Climber, type Floor } from '../src/games/tied';

interface Node {
  c: Climber;
  t: number;
  touched: Map<number, number>;
}

const MACRO = 8;
const ACTIONS: Array<[number, boolean]> = [
  [-1, false], [0, false], [1, false],
  [-1, true], [0, true], [1, true],
];

/** plays one input for a fifteenth of a second; null if the climber was hurt */
function play(f: Floor, n: Node, dir: number, jump: boolean, open: boolean, goal: (c: Climber) => boolean): { n: Node; won: boolean } | null {
  let c = n.c;
  let t = n.t;
  let touched = n.touched;
  for (let i = 0; i < MACRO; i++) {
    t += STEP;
    const o = stepClimber(f, c, { dir, jump: jump && i === 0 }, null, open, { t, gone: crumbled(touched, t) });
    if (o.hurt) return null;
    c = o.c;
    for (const k of o.stand) {
      const at = touched.get(k);
      if (at === undefined || t - at > 3.6) {
        if (touched === n.touched) touched = new Map(touched);
        touched.set(k, t);
      }
    }
    if (goal(c)) return { n: { c, t, touched }, won: true };
  }
  return { n: { c, t, touched }, won: false };
}

/** the soonest a lone climber can do `goal`, in seconds, or null within `limit` */
function search(f: Floor, goal: (c: Climber) => boolean, aim: { x: number; y: number } | null, open: boolean, limit = 120, width = 700): number | null {
  // for the door, higher is better; for a star, nearer (height counting most)
  const far = (c: Climber) => (aim ? Math.abs(c.y + CH / 2 - aim.y) + 0.35 * Math.abs(c.x + CW / 2 - aim.x) : c.y);
  let beam: Node[] = [{ c: spawnOf(f, 'a'), t: 0, touched: new Map() }];
  const iters = Math.ceil(limit / (MACRO * STEP));
  for (let it = 0; it < iters && beam.length; it++) {
    const next = new Map<string, Node>();
    for (const n of beam) {
      for (const [d, j] of ACTIONS) {
        if (j && !n.c.g && n.c.coy <= 0) continue;
        const r = play(f, n, d, j, open, goal);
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

function inDoor(f: Floor, c: Climber): boolean {
  const mx = c.x + CW / 2;
  const my = c.y + CH / 2;
  return mx >= f.door.x0 && mx < f.door.x1 && my >= f.door.y0 && my < f.door.y1;
}

const only = process.argv[2] !== undefined ? Number(process.argv[2]) : null;
let bad = 0;
for (let i = 0; i < FLOORS.length; i++) {
  if (only !== null && i !== only) continue;
  const f = floorAt(i);
  const t0 = Date.now();
  const solo = search(f, (c) => inDoor(f, c), null, true);
  // the water reaches the door's ledge at
  const doorTide = f.tide.speed > 0 ? f.tide.wait + (f.height * TILE + 12 - (f.door.y1 + 12)) / f.tide.speed : Infinity;
  const stars = f.stars.map((s, k) => search(f, (c) => starAt(f, c.x, c.y) === k, { x: s.c * TILE + TILE / 2, y: s.r * TILE + TILE / 2 }, true, 90, 500) ?? search(f, (c) => starAt(f, c.x, c.y) === k, null, true, 90, 700));
  const shut = f.plates.length ? search(f, (c) => inDoor(f, c), null, false, 60, 400) : null;
  const ratio = solo ? doorTide / solo : 0;
  const ok = solo !== null && ratio >= 1.35 && stars.every((s) => s !== null) && (f.plates.length === 0 || shut === null);
  if (!ok) bad++;
  console.log(
    `${ok ? 'ok ' : 'BAD'} ${i + 1}. ${f.name.padEnd(18)} door ${solo === null ? 'NO' : solo.toFixed(1) + 's'}, water ${doorTide.toFixed(1)}s (x${ratio.toFixed(2)}), stars ${stars.map((s) => (s === null ? 'NO' : s.toFixed(1))).join(' ')}` +
      (f.plates.length ? `, gates shut: ${shut === null ? 'no way' : 'door at ' + shut.toFixed(1) + 's!'}` : '') +
      `  (${((Date.now() - t0) / 1000).toFixed(0)}s)`,
  );
}
if (bad) process.exitCode = 1;
