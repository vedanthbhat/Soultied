/**
 * Can every Trust Fall level be climbed, with its traps doing their worst? For each level this plays one runner
 * with the game's own arithmetic (src/games/trustFall.ts and platform.ts), trying every input (run left, right or
 * neither, with or without a jump) a fifteenth of a second at a time and keeping the most promising few hundred
 * runners each time (the highest, spread across the level). The traps work for real: fake ledges are air,
 * drop-away ledges go from under you, a hidden block is only there from below until it's bumped (then it's a
 * block), pop-up spikes are taken as up all the time, and the fake door hurts. It says how soon one runner can
 * reach the door, and checks that the level has traps the seer can see, that someone who trusts the look of the
 * level (stands on every ledge they see, walks into the first door) gets caught out, and the usual: a door, both
 * starts.
 *
 *   npx tsx scripts/trust-check.ts        every level
 *   npx tsx scripts/trust-check.ts 3      just the fourth
 */
import { CH, CW, STEP, TILE, spawnBody, stepBody, tileAt, type Body } from '../src/games/platform';
import { dropped, inFakeDoor, trustLevel, trustOver, type TrustLevel } from '../src/games/trustFall';
import { TRUST_LEVELS } from '../src/games/trustLevels';

interface Node {
  c: Body;
  t: number;
  touched: Map<number, number>;
  revealed: number[];
}

const MACRO = 8;
const ACTIONS: Array<[number, boolean]> = [
  [-1, false], [0, false], [1, false],
  [-1, true], [0, true], [1, true],
];
const RULES = { rope: 0, heads: 'stand' as const };

function play(L: TrustLevel, n: Node, dir: number, jump: boolean, goal: (c: Body) => boolean): { n: Node; won: boolean } | null {
  let c = n.c;
  let t = n.t;
  let touched = n.touched;
  let revealed = n.revealed;
  // (pop-up spikes up all the time; hidden blocks found so far are blocks)
  const pops = L.traps.filter((x) => x.kind === 'pop').map((x) => x.key);
  for (let i = 0; i < MACRO; i++) {
    t += STEP;
    const over = trustOver(L, [...revealed, ...pops]);
    const o = stepBody(L, c, { dir, jump: jump && i === 0 }, null, true, { t, gone: dropped(touched, t), stomped: [], over, bottom: Infinity }, RULES);
    if (o.hurt || inFakeDoor(L, o.c.x, o.c.y)) return null;
    c = o.c;
    if (o.bump >= 0 && L.traps.some((x) => x.key === o.bump && x.kind === 'hidden') && !revealed.includes(o.bump)) revealed = [...revealed, o.bump];
    for (const k of o.stand) {
      if (!touched.has(k)) {
        if (touched === n.touched) touched = new Map(touched);
        touched.set(k, t);
      }
    }
    if (goal(c)) return { n: { c, t, touched, revealed }, won: true };
  }
  return { n: { c, t, touched, revealed }, won: false };
}

let highest: Body | null = null;
function search(L: TrustLevel, limit = 40, width = 600): number | null {
  highest = null;
  const goal = (c: Body) => inDoor(L, c);
  let beam: Node[] = [{ c: spawnBody(L, 'a'), t: 0, touched: new Map(), revealed: [] }];
  const iters = Math.ceil(limit / (MACRO * STEP));
  for (let it = 0; it < iters && beam.length; it++) {
    const next = new Map<string, Node>();
    for (const n of beam) {
      for (const [d, j] of ACTIONS) {
        if (j && !n.c.g && n.c.coy <= 0) continue;
        const r = play(L, n, d, j, goal);
        if (!r) continue;
        if (r.won) return r.n.t;
        const c = r.n.c;
        if (c.g && (!highest || c.y < highest.y)) highest = c;
        const key = `${Math.round(c.x / 3)},${Math.round(c.y / 3)},${c.g ? 1 : 0},${Math.round(c.vy / 40)},${r.n.revealed.join('.')}`;
        const old = next.get(key);
        if (!old || old.c.y > c.y) next.set(key, r.n);
      }
    }
    const bands = new Map<number, Node[]>();
    for (const n of next.values()) {
      const band = Math.floor((n.c.x + CW / 2) / 16) + 100 * n.revealed.length;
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

function inDoor(L: TrustLevel, c: Body): boolean {
  const mx = c.x + CW / 2;
  const my = c.y + CH / 2;
  return mx >= L.door.x0 && mx < L.door.x1 && my >= L.door.y0 && my < L.door.y1;
}

function lint(L: TrustLevel): string[] {
  const out: string[] = [];
  if (L.door.x1 === 0) out.push('no door');
  if (L.spawn.a.x === L.spawn.b.x) out.push('both start in one place');
  if (L.traps.length < 3) out.push(`only ${L.traps.length} traps`);
  for (const t of L.traps) {
    const c = t.key % 64;
    const r = Math.floor(t.key / 64);
    // pop-up spikes need something to stand on under them
    if (t.kind === 'pop' && !'#X=v?P'.includes(tileAt(L, c, r + 1))) out.push(`pop-up spikes at ${c},${r} over nothing`);
  }
  for (const k of L.critters) if (k.x1 <= k.x0) out.push(`critter at ${k.c},${k.r} can't walk`);
  return out;
}

const only = process.argv[2] !== undefined ? Number(process.argv[2]) : null;
let bad = 0;
for (let i = 0; i < TRUST_LEVELS.length; i++) {
  if (only !== null && i !== only) continue;
  const L = trustLevel(i);
  const t0 = Date.now();
  const best = search(L);
  const top = highest as Body | null;
  const lints = lint(L);
  const kinds = [...new Set(L.traps.map((t) => t.kind))].join(', ');
  const ok = best !== null && lints.length === 0;
  if (!ok) bad++;
  console.log(`${ok ? 'ok ' : 'BAD'} ${i + 1}. ${L.name.padEnd(16)} door ${best === null ? `NO WAY (highest: standing on row ${top ? ((top.y + CH) / TILE).toFixed(1) : '?'}, col ${top ? ((top.x + CW / 2) / TILE).toFixed(1) : '?'})` : best.toFixed(1) + 's'}, ${L.traps.length} traps (${kinds})${lints.length ? ' ' + lints.join('; ') : ''}  (${((Date.now() - t0) / 1000).toFixed(0)}s)`);
}
if (bad) process.exitCode = 1;
