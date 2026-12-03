/**
 * Can every Trap Swap course be raced before the closing edge? For each course this plays one runner with the
 * game's own arithmetic (src/games/trapSwap.ts and platform.ts), trying every input (run left, right or neither,
 * with or without a jump) a fifteenth of a second at a time and keeping the most promising few hundred runners each
 * time (the highest, spread across the course). The ledges move and crumble and the critters walk as they do in the
 * game. It says how soon one runner can reach the door, and how long the edge gives you; it checks the demo
 * partner's traps can be set and that it gets up its own path ahead of the edge.
 *
 *   npx tsx scripts/trap-check.ts          every course
 *   npx tsx scripts/trap-check.ts 2        just the third
 *   npx tsx scripts/trap-check.ts --solo   prints each course's best time and way up (from where b starts) as
 *                                          JSON, with the edge held back (the course script turns it into the edge
 *                                          and the demo partner's path)
 */
import { CH, CW, STEP, crumbled, spawnBody, stepBody, type Body, type Env } from '../src/games/platform';
import { BOT_PACE, PATH_DT, RULES, TRAPS, botAt, canTrap, courseAt, edgeAt, type Course } from '../src/games/trapSwap';
import { TRAP_COURSES } from '../src/games/trapCourses';

interface Node {
  c: Body;
  t: number;
  touched: Map<number, number>;
  stomped: number[];
  /** where it was after each fifteenth of a second, from the start */
  back: Node | null;
}

const MACRO = Math.round(PATH_DT / STEP);
const ACTIONS: Array<[number, boolean]> = [
  [-1, false], [0, false], [1, false],
  [-1, true], [0, true], [1, true],
];

const soloMode = process.argv.includes('--solo');

/** plays one input for a fifteenth of a second; null if the runner was hurt */
function play(L: Course, n: Node, dir: number, jump: boolean, edge: boolean, goal: (c: Body) => boolean): { n: Node; won: boolean } | null {
  let c = n.c;
  let t = n.t;
  let touched = n.touched;
  let stomped = n.stomped;
  for (let i = 0; i < MACRO; i++) {
    t += STEP;
    const bottom = edge ? edgeAt(L, t) : Infinity;
    const o = stepBodyOf(L, c, dir, jump && i === 0, { t, gone: crumbled(touched, t), stomped, over: null, bottom });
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
    if (goal(c)) return { n: { c, t, touched, stomped, back: n }, won: true };
  }
  return { n: { c, t, touched, stomped, back: n }, won: false };
}

function stepBodyOf(L: Course, c: Body, dir: number, jump: boolean, env: Env) {
  return stepBody(L, c, { dir, jump }, null, true, env, RULES);
}

/** the soonest a lone runner can reach the door, in seconds, and its way up; null within `limit` */
function search(L: Course, edge: boolean, limit = 120, width = 700): Node | null {
  const goal = (c: Body) => inDoor(L, c);
  let beam: Node[] = [{ c: spawnBody(L, 'b'), t: 0, touched: new Map(), stomped: [], back: null }];
  const iters = Math.ceil(limit / (MACRO * STEP));
  for (let it = 0; it < iters && beam.length; it++) {
    const next = new Map<string, Node>();
    for (const n of beam) {
      for (const [d, j] of ACTIONS) {
        if (j && !n.c.g && n.c.coy <= 0) continue;
        const r = play(L, n, d, j, edge, goal);
        if (!r) continue;
        if (r.won) return r.n;
        const c = r.n.c;
        const key = `${Math.round(c.x / 3)},${Math.round(c.y / 3)},${c.g ? 1 : 0},${c.on},${Math.round(c.vy / 40)}`;
        const old = next.get(key);
        if (!old || old.c.y > c.y) next.set(key, r.n);
      }
    }
    const bands = new Map<number, Node[]>();
    for (const n of next.values()) {
      const band = Math.floor((n.c.x + CW / 2) / 16);
      if (!bands.has(band)) bands.set(band, []);
      bands.get(band)!.push(n);
    }
    for (const list of bands.values()) list.sort((a, b) => a.c.y - b.c.y);
    const keep: Node[] = [];
    const lists = [...bands.values()];
    for (let rank = 0; keep.length < width && lists.some((l) => l.length > rank); rank++) {
      for (const l of lists) if (rank < l.length && keep.length < width) keep.push(l[rank]);
    }
    beam = keep;
  }
  return null;
}

function inDoor(L: Course, c: Body): boolean {
  const mx = c.x + CW / 2;
  const my = c.y + CH / 2;
  return mx >= L.door.x0 && mx < L.door.x1 && my >= L.door.y0 && my < L.door.y1;
}

/** the way up, as the course file keeps it: x, y and on-the-ground, every fifteenth of a second */
function pathOf(n: Node): number[] {
  const out: Node[] = [];
  for (let k: Node | null = n; k; k = k.back) out.push(k);
  out.reverse();
  return out.flatMap((k) => [Math.round(k.c.x * 2) / 2, Math.round(k.c.y * 2) / 2, k.c.g ? 1 : 0]);
}

/** sanity: every critter has ground to walk, every course has a door and both starts */
function lint(L: Course): string[] {
  const out: string[] = [];
  for (const k of L.critters) if (k.x1 <= k.x0) out.push(`critter at ${k.c},${k.r} can't walk`);
  if (L.door.x1 === 0) out.push('no door');
  if (L.spawn.a.x === L.spawn.b.x) out.push('both start in one place');
  return out;
}

const only = process.argv[2] !== undefined && !soloMode ? Number(process.argv[2]) : null;
let bad = 0;
const solos: Array<{ t: number; path: number[] } | null> = [];
for (let i = 0; i < TRAP_COURSES.length; i++) {
  if (only !== null && i !== only) continue;
  const L = courseAt(i);
  const t0 = Date.now();
  const best = search(L, false);
  if (soloMode) {
    solos.push(best ? { t: Math.round(best.t * 100) / 100, path: pathOf(best) } : null);
    console.error(`${i + 1}. ${L.name}: ${best === null ? 'NO WAY' : best.t.toFixed(1) + 's'}`);
    continue;
  }
  const raced = search(L, true);
  // when the edge reaches the door's sill
  let edgeDoor = 0;
  while (edgeAt(L, edgeDoor) > L.door.y1 && edgeDoor < 600) edgeDoor += 0.05;
  // the demo partner's traps, and its own way up ahead of the edge
  const all: typeof L.botTraps = [];
  const trapsOk = L.botTraps.length === TRAPS && L.botTraps.every((t) => {
    const ok = canTrap(L, t.kind, t.key, all);
    all.push(t);
    return ok;
  });
  let botDone: number | null = null;
  for (let t = 0; t < 300; t += 0.1) {
    const b = botAt(L, [], [], t);
    if (b.y + CH / 2 > edgeAt(L, t)) break;
    if (b.done) {
      botDone = t;
      break;
    }
  }
  const ratio = best ? edgeDoor / best.t : 0;
  const lints = lint(L);
  const ok = best !== null && raced !== null && ratio >= 2 && trapsOk && botDone !== null && lints.length === 0;
  if (!ok) bad++;
  console.log(
    `${ok ? 'ok ' : 'BAD'} ${i + 1}. ${L.name.padEnd(18)} door ${best === null ? 'NO' : best.t.toFixed(1) + 's'}, edge at the door ${edgeDoor.toFixed(1)}s (x${ratio.toFixed(2)}), ` +
      `demo partner ${botDone === null ? 'CAUGHT' : botDone.toFixed(1) + 's'} (pace x${BOT_PACE}), its traps ${trapsOk ? 'ok' : 'BAD'}` +
      (lints.length ? ` ${lints.join('; ')}` : '') +
      `  (${((Date.now() - t0) / 1000).toFixed(0)}s)`,
  );
}
if (soloMode) console.log(JSON.stringify(solos));
if (bad) process.exitCode = 1;
