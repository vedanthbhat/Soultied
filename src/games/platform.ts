import type { Seat } from './types';

/**
 * The little platformer the climbing games share (Tied, and the games after it): a level of tiles, a runner's
 * physics, ledges that move or crumble, ? blocks to bump, critters to stomp, coins and stars. The iPhone has these
 * games first: native/SoultiedCore/Sources/SoultiedCore/Games/Platform.swift is the same arithmetic, checked
 * against fixtures, so a phone and a laptop always agree.
 *
 * Everything that moves on its own (the sliding ledges, the critters) goes by the time since the try began, so both
 * screens see it in the same place without saying so. Nothing here uses sin or cos.
 */

/* ---------- sizes and feel ---------- */

export const TILE = 8;
/** a runner's box */
export const CW = 6;
export const CH = 12;
export const GRAVITY = 760;
export const MAX_FALL = 330;
export const RUN = 64;
export const ACCEL = 900;
export const AIR_ACCEL = 600;
/** how quickly you stop when you let go, on the ground */
export const STOP = 1100;
export const JUMP_V = 212;
export const SPRING_V = 330;
/** bouncing off a critter's back (or someone's head) */
export const BOUNCE_V = 190;
/** you can still jump this long after running off a ledge, and a jump pressed this long before landing counts */
export const COYOTE = 0.08;
export const BUFFER = 0.1;
/** steps a second */
export const HZ = 120;
export const STEP = 1 / HZ;
export const EPS = 0.001;
/** a crumbling ledge goes this long after someone lands on it, and comes back this long after that */
export const CRUMBLE_AFTER = 0.45;
export const CRUMBLE_BACK = 3;
/** a critter's box, and how fast it walks */
export const KW = 8;
export const KH = 7;
export const K_SPEED = 16;
/** a thread between two runners: tapping jump while you hang from it climbs you this far up it, with a little hop */
export const REEL = 14;
const REEL_HOP = 120;
/** the one holding the thread gets pulled towards the edge this fast, unless they walk away */
export const DRAG = 14;
/** the thread pulls you back at most this far each step */
const MAX_PULL = 2.5;

/* ---------- a level ---------- */

/**
 * '#' ground, 'X' bricks, '?' a block with a coin in it, 'Q' a block with a star in it, 'P' a pipe, '=' a ledge you
 * can jump up through, '~' a ledge that crumbles, 'v' a ledge that drops away under you, 'h' a hidden block (only
 * there from below, until it's found), 'f' a fake ledge (just air), 'i' an invisible ledge (a ledge all the same), '^' spikes, 'S' a spring, 'c' a coin, '*' a star, 'g' a critter
 * (it walks its ledge), 'o' a plate, 'G' a gate (shut until someone stands on a plate), 'A' and 'B' where each of
 * you starts, 'D' the door, '.' air
 */
export interface LevelDef {
  name: string;
  line: string;
  /** ledges that move: `w` tiles wide, from column c, row r, out by dx, dy tiles and back every `period` seconds */
  movers: MoverDef[];
  rows: string[];
}

export interface MoverDef {
  c: number;
  r: number;
  w: number;
  dx: number;
  dy: number;
  period: number;
  /** how far through its trip it starts (0 to 1) */
  phase: number;
}

export interface Mover {
  /** where its left end and top are at the start of its trip, in units */
  x: number;
  y: number;
  /** wide, in units */
  w: number;
  dx: number;
  dy: number;
  period: number;
  phase: number;
}

/** a critter walks to and fro along its ledge, from x0 to x1 (its left edge), its top at y */
export interface Critter {
  c: number;
  r: number;
  x0: number;
  x1: number;
  y: number;
  period: number;
  phase: number;
}

/** a coin or a star: where it is, and the block it's in (its tileKey), or -1 */
export interface Item {
  c: number;
  r: number;
  block: number;
}

export interface Level {
  name: string;
  line: string;
  rows: string[];
  /** in tiles */
  cols: number;
  height: number;
  spawn: Record<Seat, { x: number; y: number }>;
  /** the door, in units (all zero if there isn't one) */
  door: { x0: number; y0: number; x1: number; y1: number };
  plates: Array<{ c: number; r: number }>;
  gates: Array<{ c: number; r: number }>;
  stars: Item[];
  coins: Item[];
  critters: Critter[];
  movers: Mover[];
}

/** whether a tile is solid all round */
export function solid(t: string): boolean {
  return t === '#' || t === 'X' || t === '?' || t === 'Q' || t === 'P';
}

/** whether bumping a tile from underneath does something */
export function bumpable(t: string): boolean {
  return t === 'X' || t === '?' || t === 'Q' || t === 'h';
}

/** a tile's number, for the crumbled ledges and the bumped blocks */
export function tileKey(c: number, r: number): number {
  return r * 64 + c;
}

function raw(rows: string[], cols: number, c: number, r: number): string {
  if (c < 0 || c >= cols || r < 0) return '#';
  if (r >= rows.length) return '.';
  return rows[r][c];
}

/** a level, read from its rows */
export function readLevel(def: LevelDef): Level {
  const rows = def.rows;
  const cols = rows[0].length;
  const spawn: Record<Seat, { x: number; y: number }> = { a: { x: 0, y: 0 }, b: { x: 0, y: 0 } };
  let dx0 = Infinity;
  let dy0 = Infinity;
  let dx1 = -Infinity;
  let dy1 = -Infinity;
  const plates: Array<{ c: number; r: number }> = [];
  const gates: Array<{ c: number; r: number }> = [];
  const stars: Item[] = [];
  const coins: Item[] = [];
  const critters: Critter[] = [];
  for (let r = 0; r < rows.length; r++) {
    for (let c = 0; c < cols; c++) {
      const ch = rows[r][c];
      if (ch === 'A' || ch === 'B') spawn[ch === 'A' ? 'a' : 'b'] = { x: c * TILE + (TILE - CW) / 2, y: (r + 1) * TILE - CH };
      if (ch === 'D') {
        dx0 = Math.min(dx0, c * TILE);
        dy0 = Math.min(dy0, r * TILE);
        dx1 = Math.max(dx1, (c + 1) * TILE);
        dy1 = Math.max(dy1, (r + 1) * TILE);
      }
      if (ch === 'o') plates.push({ c, r });
      if (ch === 'G') gates.push({ c, r });
      if (ch === '*') stars.push({ c, r, block: -1 });
      if (ch === 'Q') stars.push({ c, r: r - 1, block: tileKey(c, r) });
      if (ch === 'c') coins.push({ c, r, block: -1 });
      if (ch === '?') coins.push({ c, r: r - 1, block: tileKey(c, r) });
      if (ch === 'g') critters.push(critterOn(rows, cols, c, r));
    }
  }
  const movers = def.movers.map((m) => ({ x: m.c * TILE, y: m.r * TILE, w: m.w * TILE, dx: m.dx * TILE, dy: m.dy * TILE, period: m.period, phase: m.phase }));
  const door = dx0 === Infinity ? { x0: 0, y0: 0, x1: 0, y1: 0 } : { x0: dx0, y0: dy0, x1: dx1, y1: dy1 };
  return { name: def.name, line: def.line, rows, cols, height: rows.length, spawn, door, plates, gates, stars, coins, critters, movers };
}

/** where a critter can walk: along its row, as far as there's ground under it and nothing in its way */
function critterOn(rows: string[], cols: number, c: number, r: number): Critter {
  const walk = (cc: number) => !solid(raw(rows, cols, cc, r)) && raw(rows, cols, cc, r) !== '^' && (solid(raw(rows, cols, cc, r + 1)) || raw(rows, cols, cc, r + 1) === '=');
  let l = c;
  let h = c;
  while (l - 1 >= 0 && walk(l - 1)) l--;
  while (h + 1 < cols && walk(h + 1)) h++;
  const x0 = l * TILE;
  const x1 = (h + 1) * TILE - KW;
  const span = x1 - x0;
  const z0 = span > 0 ? Math.max(0, Math.min(1, (c * TILE - x0) / span)) : 0;
  return { c, r, x0, x1, y: (r + 1) * TILE - KH, period: span > 0 ? (2 * span) / K_SPEED : 1, phase: z0 / 2 };
}

/** the tile at a column and row: walls past the sides and the top, air past the bottom; `over` lays tiles over the level */
export function tileAt(L: Level, c: number, r: number, over: Record<number, string> | null = null): string {
  if (over && c >= 0 && c < L.cols && r >= 0) {
    const o = over[tileKey(c, r)];
    if (o !== undefined) return o;
  }
  return raw(L.rows, L.cols, c, r);
}

/** how far through its trip a moving ledge is (0 to 1 and back): a smoothed zigzag */
export function moverOut(m: Mover, t: number): number {
  const u = t / m.period + m.phase;
  const p = u - Math.floor(u);
  const z = 1 - Math.abs(2 * p - 1);
  return z * z * (3 - 2 * z);
}

/** where a moving ledge's left end and top are, t seconds into the try */
export function moverAt(m: Mover, t: number): { x: number; y: number } {
  const o = moverOut(m, t);
  return { x: m.x + m.dx * o, y: m.y + m.dy * o };
}

/** where a critter is, t seconds into the try, and which way it's walking */
export function critterAt(k: Critter, t: number): { x: number; y: number; dir: number } {
  if (k.x1 <= k.x0) return { x: k.x0, y: k.y, dir: 1 };
  const u = t / k.period + k.phase;
  const p = u - Math.floor(u);
  const z = 1 - Math.abs(2 * p - 1);
  return { x: k.x0 + (k.x1 - k.x0) * z, y: k.y, dir: p < 0.5 ? 1 : -1 };
}

/** the crumbling ledges that are gone at time t, given when each was first stood on (tileKey → seconds) */
export function crumbled(touched: Map<number, number>, t: number): number[] {
  const out: number[] = [];
  for (const [k, at] of touched) if (t - at >= CRUMBLE_AFTER && t - at < CRUMBLE_AFTER + CRUMBLE_BACK) out.push(k);
  return out.sort((a, b) => a - b);
}

/* ---------- a runner ---------- */

export interface Body {
  x: number;
  y: number;
  vx: number;
  vy: number;
  /** standing on something */
  g: boolean;
  /** facing: 1 right, -1 left */
  f: number;
  /** coyote time and the jump buffer, in seconds */
  coy: number;
  buf: number;
  /** how far up the thread you've climbed (your end of it is this much shorter, until you land) */
  reel: number;
  /** what you're standing on: a moving ledge (its number), HEAD (the other one's head), or -1 */
  on: number;
  /** standing on the other one's head: where they were, to move with them */
  rx: number;
}

export const HEAD = -2;

/** the other runner, as you last heard */
export interface Other {
  x: number;
  y: number;
  g: boolean;
}

export interface Input {
  /** -1 left, 0, 1 right */
  dir: number;
  /** jump pressed (since the last step) */
  jump: boolean;
}

/** what's going on around you this step */
export interface Env {
  /** the time into the try at the end of this step */
  t: number;
  /** crumbled ledges (tileKey) */
  gone: number[];
  /** critters already stomped */
  stomped: number[];
  /** tiles laid over the level, for you (tileKey → tile), or null */
  over: Record<number, string> | null;
  /** below this line (water, or the edge of the screen) you're done; Infinity for none */
  bottom: number;
}

/** how the two of you meet: a thread between you (0 for none), and what landing on their head does */
export interface Rules {
  rope: number;
  heads: 'stand' | 'bounce' | 'none';
}

export function bodyAt(x: number, y: number, f: number): Body {
  return { x, y, vx: 0, vy: 0, g: true, f, coy: 0, buf: 0, reel: 0, on: -1, rx: 0 };
}

export function spawnBody(L: Level, seat: Seat): Body {
  const s = L.spawn[seat];
  return bodyAt(s.x, s.y, seat === 'a' ? 1 : -1);
}

/** whether a tile stops you, moving sideways or up */
function blocks(t: string, open: boolean): boolean {
  return solid(t) || (t === 'G' && !open);
}

/** whether you can land on a tile from above */
function ledge(t: string, key: number, env: Env): boolean {
  return t === '=' || t === 'S' || t === 'i' || ((t === '~' || t === 'v') && !env.gone.includes(key));
}

/** whether you're standing on a plate (your feet on its floor, your middle over it) */
export function onPlate(L: Level, c: Other): boolean {
  if (!c.g) return false;
  const mid = c.x + CW / 2;
  const feet = c.y + CH;
  for (const p of L.plates) {
    if (mid >= p.c * TILE && mid < (p.c + 1) * TILE && Math.abs(feet - (p.r + 1) * TILE) < 1.5) return true;
  }
  return false;
}

/** the gates are open while either of you stands on a plate */
export function gatesOpen(L: Level, a: Other | null, b: Other | null): boolean {
  if (L.plates.length === 0) return false;
  return (!!a && onPlate(L, a)) || (!!b && onPlate(L, b));
}

/** whether a box overlaps a gate (a gate shutting on you lets you out) */
function inGate(L: Level, x: number, y: number, over: Record<number, string> | null): boolean {
  const c0 = Math.floor(x / TILE);
  const c1 = Math.floor((x + CW - EPS) / TILE);
  const r0 = Math.floor(y / TILE);
  const r1 = Math.floor((y + CH - EPS) / TILE);
  for (let r = r0; r <= r1; r++) for (let c = c0; c <= c1; c++) if (tileAt(L, c, r, over) === 'G') return true;
  return false;
}

/** whether anything solid overlaps a box */
function boxHits(L: Level, x: number, y: number, open: boolean, over: Record<number, string> | null): boolean {
  const c0 = Math.floor(x / TILE);
  const c1 = Math.floor((x + CW - EPS) / TILE);
  const r0 = Math.floor(y / TILE);
  const r1 = Math.floor((y + CH - EPS) / TILE);
  for (let r = r0; r <= r1; r++) for (let c = c0; c <= c1; c++) if (blocks(tileAt(L, c, r, over), open)) return true;
  return false;
}

/** the item (its number) your box touches, or -1 (only the loose ones: those in blocks come out when bumped) */
export function itemAt(items: Item[], x: number, y: number): number {
  for (let i = 0; i < items.length; i++) {
    if (items[i].block >= 0) continue;
    const sx = items[i].c * TILE + TILE / 2;
    const sy = items[i].r * TILE + TILE / 2;
    if (sx >= x - 2 && sx <= x + CW + 2 && sy >= y - 2 && sy <= y + CH + 2) return i;
  }
  return -1;
}

export interface Thread {
  /** between your middles */
  d: number;
  /** from them to you */
  nx: number;
  ny: number;
  /** how far past its length it's stretched */
  excess: number;
}

export function threadOf(c: Other, o: Other, len: number): Thread {
  const dx = c.x + CW / 2 - (o.x + CW / 2);
  const dy = c.y + CH / 2 - (o.y + CH / 2);
  const d = Math.sqrt(dx * dx + dy * dy);
  if (d < EPS) return { d, nx: 0, ny: 0, excess: 0 };
  return { d, nx: dx / d, ny: dy / d, excess: Math.max(0, d - len) };
}

/** hanging from the thread: in the air, stretched tight, with your person standing above you */
export function hanging(c: Body, o: Other | null, rope: number): boolean {
  if (!o || rope <= 0 || c.g || !o.g) return false;
  const t = threadOf(c, o, rope - c.reel);
  return t.d >= rope - c.reel - 0.75 && o.y < c.y;
}

/** whether two boxes side by side overlap (with a little give) */
function across(ax: number, bx: number, w: number): boolean {
  return ax + CW > bx + 1 && ax < bx + w - 1;
}

export interface StepOut {
  c: Body;
  /** on the spikes, caught by a critter, past the bottom line, or fallen out of the level */
  hurt: boolean;
  /** (it was the bottom line: the water, or the edge) */
  under: boolean;
  /** your middle's in the doorway */
  door: boolean;
  /** the loose star or coin you're touching, or -1 */
  star: number;
  coin: number;
  /** the block you bumped your head on (its tileKey), or -1 */
  bump: number;
  /** the critter you stomped, or -1 */
  stomp: number;
  /** you landed on the other one's head (to stand on it, or bounce off it) */
  head: boolean;
  /** the crumbling ledges under your feet (by tileKey) */
  stand: number[];
  /** what happened this step, for sounds */
  jumped: boolean;
  reeled: boolean;
  landed: boolean;
  sprang: boolean;
}

function toward(v: number, target: number, by: number): number {
  if (v < target) return Math.min(target, v + by);
  if (v > target) return Math.max(target, v - by);
  return v;
}

function clampPull(v: number): number {
  return Math.max(-MAX_PULL, Math.min(MAX_PULL, v));
}

/** one step (STEP seconds) of your own runner */
export function stepBody(L: Level, me: Body, input: Input, other: Other | null, open: boolean, env: Env, rules: Rules): StepOut {
  const c: Body = { ...me };
  const dt = STEP;
  const t0 = env.t - dt;
  const over = env.over;
  let jumped = false;
  let reeled = false;
  let landed = false;
  let sprang = false;
  let head = false;
  let stomp = -1;
  let bump = -1;
  const wasGround = c.g;
  // a gate shutting on you doesn't trap you
  const gateOpen = open || inGate(L, c.x, c.y, over);
  const rope = other ? rules.rope : 0;

  // riding a moving ledge, or someone's head: it carries you
  let rideX = 0;
  if (c.g && c.on >= 0 && c.on < L.movers.length) {
    const m = L.movers[c.on];
    const a = moverAt(m, t0);
    const b = moverAt(m, env.t);
    rideX = b.x - a.x;
    c.y += b.y - a.y;
  } else if (c.g && c.on === HEAD) {
    // (riding them up into a ceiling: you slide off instead)
    if (other && rules.heads === 'stand' && across(c.x, other.x, CW) && !boxHits(L, c.x, other.y - CH, gateOpen, over)) {
      rideX = other.x - c.rx;
      c.y = other.y - CH;
      c.rx = other.x;
    } else {
      c.g = false;
      c.on = -1;
    }
  }

  c.coy = c.g ? COYOTE : Math.max(0, c.coy - dt);
  c.buf = input.jump ? BUFFER : Math.max(0, c.buf - dt);

  // running
  if (input.dir !== 0) c.f = input.dir > 0 ? 1 : -1;
  if (input.dir === 0 && c.g) c.vx = toward(c.vx, 0, STOP * dt);
  else c.vx = toward(c.vx, input.dir * RUN, (c.g ? ACCEL : AIR_ACCEL) * dt);

  // jumping, or climbing the thread you're hanging from
  if (c.buf > 0) {
    if (c.coy > 0) {
      c.vy = -JUMP_V;
      c.buf = 0;
      c.coy = 0;
      c.g = false;
      c.on = -1;
      jumped = true;
    } else if (other && hanging(c, other, rope)) {
      c.reel = Math.min(rope - 8, c.reel + REEL);
      c.vy = Math.min(c.vy, -REEL_HOP);
      c.buf = 0;
      jumped = true;
      reeled = true;
    }
  }
  const t = other && rope > 0 ? threadOf(c, other, rope - c.reel) : null;

  c.vy = Math.min(MAX_FALL, c.vy + GRAVITY * dt);

  // the thread
  let px = 0;
  let py = 0;
  if (other && t && t.excess > 0) {
    // who gives: whoever's in the air hangs from whoever's standing; both in the air, half each
    const share = wasGround && !other.g ? 0 : !wasGround && other.g ? 1 : 0.5;
    px = -t.nx * t.excess * share;
    py = -t.ny * t.excess * share;
    // both standing: it only stops you walking further apart
    if (wasGround && other.g) py = 0;
    if (share > 0) {
      const vr = c.vx * t.nx + c.vy * t.ny;
      if (vr > 0) {
        c.vx -= t.nx * vr * share;
        c.vy -= t.ny * vr * share;
      }
    }
    // holding someone up: you're pulled towards the edge, unless you walk away
    if (wasGround && !other.g && other.y > c.y) {
      const towards = t.nx > 0 ? -1 : 1;
      if (input.dir !== -towards) px += towards * DRAG * dt;
    }
    px = clampPull(px);
    py = clampPull(py);
  }

  // sideways
  const dx = c.vx * dt + px + rideX;
  if (dx !== 0) {
    const nx = c.x + dx;
    const r0 = Math.floor(c.y / TILE);
    const r1 = Math.floor((c.y + CH - EPS) / TILE);
    if (dx > 0) {
      const col = Math.floor((nx + CW - EPS) / TILE);
      let hit = false;
      for (let r = r0; r <= r1; r++) if (blocks(tileAt(L, col, r, over), gateOpen)) hit = true;
      if (hit) {
        c.x = col * TILE - CW;
        c.vx = 0;
      } else c.x = nx;
    } else {
      const col = Math.floor(nx / TILE);
      let hit = false;
      for (let r = r0; r <= r1; r++) if (blocks(tileAt(L, col, r, over), gateOpen)) hit = true;
      if (hit) {
        c.x = (col + 1) * TILE;
        c.vx = 0;
      } else c.x = nx;
    }
  }

  // up and down
  const dy = c.vy * dt + py;
  const c0 = Math.floor(c.x / TILE);
  const c1 = Math.floor((c.x + CW - EPS) / TILE);
  const stand: number[] = [];
  if (dy > 0) {
    const oldFeet = c.y + CH;
    const ny = c.y + dy;
    const row = Math.floor((ny + CH - EPS) / TILE);
    let land = false;
    let spring = false;
    for (let col = c0; col <= c1; col++) {
      const tile = tileAt(L, col, row, over);
      if (blocks(tile, gateOpen) || (ledge(tile, tileKey(col, row), env) && oldFeet <= row * TILE + EPS)) {
        land = true;
        if (tile === 'S') spring = true;
        if (tile === '~' || tile === 'v' || tile === 'i') stand.push(tileKey(col, row));
      }
    }
    // whatever you'd meet first: the tiles, a moving ledge, a critter's back, someone's head
    let what = land ? 0 : -1;
    let top = land ? row * TILE : Infinity;
    let mover = -1;
    for (let i = 0; i < L.movers.length; i++) {
      const m = L.movers[i];
      const b = moverAt(m, env.t);
      const a = moverAt(m, t0);
      if (c.x + CW <= b.x + EPS || c.x >= b.x + m.w - EPS) continue;
      if (oldFeet <= Math.max(a.y, b.y) + EPS && ny + CH >= b.y && b.y < top) {
        top = b.y;
        mover = i;
        what = 1;
      }
    }
    for (let i = 0; i < L.critters.length; i++) {
      if (env.stomped.includes(i)) continue;
      const k = critterAt(L.critters[i], env.t);
      if (!across(c.x, k.x, KW)) continue;
      if (oldFeet <= k.y + 3 && ny + CH >= k.y && k.y < top) {
        top = k.y;
        stomp = i;
        what = 2;
      }
    }
    if (other && rules.heads !== 'none' && across(c.x, other.x, CW) && oldFeet <= other.y + 2 && ny + CH >= other.y && other.y < top) {
      top = other.y;
      what = 3;
    }
    if (what !== 2) stomp = -1;
    if (what === 1) {
      c.y = top - CH;
      if (!wasGround) landed = true;
      c.vy = 0;
      c.g = true;
      c.reel = 0;
      c.on = mover;
    } else if (what === 2 || (what === 3 && rules.heads === 'bounce')) {
      // (never lifted up past where you were: under a low ceiling that would put you in it)
      c.y = Math.max(c.y, top - CH);
      c.vy = -BOUNCE_V;
      c.g = false;
      c.on = -1;
      head = what === 3;
      sprang = true;
    } else if (what === 3) {
      c.y = Math.max(c.y, top - CH);
      if (!wasGround) landed = true;
      c.vy = 0;
      c.g = true;
      c.reel = 0;
      c.on = HEAD;
      c.rx = other ? other.x : 0;
      head = true;
    } else if (what === 0) {
      c.y = row * TILE - CH;
      c.on = -1;
      if (spring) {
        c.vy = -SPRING_V;
        c.g = false;
        sprang = true;
      } else {
        if (!wasGround) landed = true;
        c.vy = 0;
        c.g = true;
        c.reel = 0;
      }
    } else {
      c.y = ny;
      c.g = false;
      c.on = -1;
    }
    if (what !== 0) stand.length = 0;
  } else if (dy < 0) {
    const ny = c.y + dy;
    const row = Math.floor(ny / TILE);
    let hit = false;
    // (a hidden block stops you only from below: that's how it's found)
    for (let col = c0; col <= c1; col++) {
      const t = tileAt(L, col, row, over);
      if (blocks(t, gateOpen) || t === 'h') hit = true;
    }
    if (hit) {
      c.y = (row + 1) * TILE;
      c.vy = 0;
      // the block over your middle takes the bump (or, if that one doesn't care, the other one)
      const mid = Math.floor((c.x + CW / 2) / TILE);
      if (bumpable(tileAt(L, mid, row, over))) bump = tileKey(mid, row);
      else for (let col = c0; col <= c1 && bump < 0; col++) if (bumpable(tileAt(L, col, row, over))) bump = tileKey(col, row);
    } else c.y = ny;
    c.g = false;
    c.on = -1;
  }

  // spikes, critters, the bottom line, the door
  const under = c.y + CH / 2 > env.bottom;
  let hurt = under || c.y > L.height * TILE + 24;
  const hr0 = Math.floor((c.y + 1) / TILE);
  const hr1 = Math.floor((c.y + CH - 1) / TILE);
  const hc0 = Math.floor((c.x + 1) / TILE);
  const hc1 = Math.floor((c.x + CW - 1) / TILE);
  for (let r = hr0; r <= hr1 && !hurt; r++) {
    for (let col = hc0; col <= hc1; col++) {
      if (tileAt(L, col, r, over) !== '^') continue;
      // the spikes fill the bottom half of their tile
      if (c.y + CH - 1 > r * TILE + 4 && c.x + CW - 1 > col * TILE + 1 && c.x + 1 < (col + 1) * TILE - 1) hurt = true;
    }
  }
  for (let i = 0; i < L.critters.length && !hurt; i++) {
    if (i === stomp || env.stomped.includes(i)) continue;
    const k = critterAt(L.critters[i], env.t);
    if (across(c.x, k.x, KW) && c.y + CH > k.y + 2 && c.y < k.y + KH - 1) hurt = true;
  }
  const mx = c.x + CW / 2;
  const my = c.y + CH / 2;
  const door = mx >= L.door.x0 && mx < L.door.x1 && my >= L.door.y0 && my < L.door.y1;
  return { c, hurt, under, door, star: itemAt(L.stars, c.x, c.y), coin: itemAt(L.coins, c.x, c.y), bump, stomp, head, stand, jumped, reeled, landed, sprang };
}
