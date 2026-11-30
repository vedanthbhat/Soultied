import type { Seat } from './types';
import type { LiveDef, LiveResult } from './live/lobby';

/**
 * Tied: the two of you, tied together by a red thread, climbing a tower floor by floor (the iPhone has it first:
 * native/SoultiedCore/Sources/SoultiedCore/Games/Tied.swift is the same arithmetic, checked against fixtures).
 *
 * Each floor is a grid of tiles, COLS wide, climbed from the bottom to the door at the top. Each of you runs and
 * jumps your own climber on your own screen and tells the other screen where you are, about fifteen times a
 * second. The thread is ROPE long: stretch it and it pulls you back. Slip off a ledge while your person is
 * standing and the thread holds you; tap jump to climb back up it. If either of you lands on the spikes, or both
 * fall off the bottom, you both start the floor again. When you're both at the door, the floor's done.
 *
 * Whoever sent the invitation keeps the game (the host): which floor you're on, how many tries, where each of
 * you last said you were, and when you've both reached the door.
 */

/* ---------- the tower ---------- */

export const TILE = 8;
export const COLS = 20;
/** a climber's box */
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
/** the thread's length, between your middles */
export const ROPE = 56;
/** you can still jump this long after running off a ledge, and a jump pressed this long before landing counts */
export const COYOTE = 0.08;
export const BUFFER = 0.1;
/** tapping jump while you hang from the thread climbs you this far up it, with a little hop */
export const REEL = 14;
const REEL_HOP = 120;
/** the one holding the thread gets pulled towards the edge this fast, unless they walk away */
export const DRAG = 14;
/** the thread pulls you back at most this far each step */
const MAX_PULL = 2.5;
/** steps a second */
export const HZ = 120;
export const STEP = 1 / HZ;
const EPS = 0.001;

/** the first floors anyone can climb; the rest are Plus */
export const FREE_FLOORS = 3;
/** after you've both reached the door, the next floor starts on its own after this long */
export const CLEAR_MS = 4000;

/**
 * '#' wall, '=' a ledge you can jump up through, '^' spikes, 'S' a spring, 'o' a plate, 'G' a gate (shut until
 * someone stands on a plate), 'A' and 'B' where each of you starts, 'D' the door, '.' air
 */
export interface FloorDef {
  name: string;
  line: string;
  rows: string[];
}

export const FLOORS: FloorDef[] = [
  {
    name: 'The stairwell',
    line: 'Up the ledges to the door. Jump up through a ledge from underneath.',
    rows: [
      '####################',
      '#..................#',
      '#..................#',
      '#..DD..............#',
      '#..DD..............#',
      '#=======...........#',
      '#..................#',
      '#..................#',
      '#.........======...#',
      '#..................#',
      '#..................#',
      '#....======........#',
      '#..................#',
      '#..................#',
      '#...........=====..#',
      '#..................#',
      '#..................#',
      '#.....=====........#',
      '#..................#',
      '#..................#',
      '#............====..#',
      '#..................#',
      '#..................#',
      '#.......=====......#',
      '#..................#',
      '#..AB..............#',
      '####################',
    ],
  },
  {
    name: 'Mind the gap',
    line: 'Little stones over a long drop. Miss one and the thread holds you: tap jump to climb back up it.',
    rows: [
      '####################',
      '#..................#',
      '#..................#',
      '#..DD..............#',
      '#..DD..............#',
      '#======............#',
      '#..................#',
      '#..................#',
      '#.........==.......#',
      '#..................#',
      '#..................#',
      '#.............===..#',
      '#..................#',
      '#..................#',
      '#.........==.......#',
      '#..................#',
      '#..................#',
      '#.....==...........#',
      '#..................#',
      '#..................#',
      '#.==...............#',
      '#..................#',
      '#..................#',
      '#....====..........#',
      '#..................#',
      '#.AB...............#',
      '####^^^^^^^^^^^^^^^#',
      '####################',
    ],
  },
  {
    name: 'The hatch',
    line: 'One of you stands on the plate to open the hatch. Whoever’s through holds it open from above.',
    rows: [
      '####################',
      '#..................#',
      '#..................#',
      '#.............DD...#',
      '#.............DD...#',
      '#...........=======#',
      '#..................#',
      '#..................#',
      '#.......====.......#',
      '#..................#',
      '#..................#',
      '#...====...........#',
      '#..................#',
      '#...........o......#',
      '#########GG#########',
      '#..................#',
      '#.....o............#',
      '#..==========......#',
      '#..................#',
      '#..................#',
      '#..........=====...#',
      '#..................#',
      '#..................#',
      '#....=====.........#',
      '#..................#',
      '#..AB..............#',
      '####################',
    ],
  },
  {
    name: 'Springs',
    line: 'Step on a spring and up you go. Steer while you fly.',
    rows: [
      '####################',
      '#..................#',
      '#..................#',
      '#.............DD...#',
      '#.............DD...#',
      '#...........=======#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#.====S====........#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#...........===S...#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#..AB..............#',
      '########S###^^^^^^^#',
      '####################',
    ],
  },
  {
    name: 'The corridor',
    line: 'A long low corridor with spikes in the floor. Keep close: the thread’s only so long.',
    rows: [
      '####################',
      '#..................#',
      '#.............DD...#',
      '#.............DD...#',
      '#...........=======#',
      '#..................#',
      '#..................#',
      '#.......====.......#',
      '#..................#',
      '#..................#',
      '#...====...........#',
      '#..................#',
      '#..................#',
      '#.......====.......#',
      '#..................#',
      '#..................#',
      '#..............====#',
      '################...#',
      '#................==#',
      '#..................#',
      '#AB................#',
      '###^^###^##^^##^^###',
      '####################',
    ],
  },
  {
    name: 'The narrow shaft',
    line: 'Up a shaft barely wider than the two of you, ledge by ledge.',
    rows: [
      '####################',
      '#..................#',
      '#........DD........#',
      '#........DD........#',
      '#.....##====##.....#',
      '#.....#......#.....#',
      '#.....#.==...#.....#',
      '#.....#......#.....#',
      '#.....#......#.....#',
      '#.....#...==.#.....#',
      '#.....#......#.....#',
      '#.....#......#.....#',
      '#.....#.==...#.....#',
      '#.....#......#.....#',
      '#.....#......#.....#',
      '#.....#...==.#.....#',
      '#.....#......#.....#',
      '#.....#......#.....#',
      '#.....#.==...#.....#',
      '#.....#......#.....#',
      '#.....#......#.....#',
      '#.....#...==.#.....#',
      '#.....#......#.....#',
      '#.......AB.........#',
      '####################',
    ],
  },
  {
    name: 'Two plates',
    line: 'Two hatches this time, and a plate for each.',
    rows: [
      '####################',
      '#..................#',
      '#..DD..............#',
      '#..DD..............#',
      '#=====.............#',
      '#..................#',
      '#..................#',
      '#......===.........#',
      '#..................#',
      '#.............o....#',
      '############GG######',
      '#..................#',
      '#........o.........#',
      '#.......=======....#',
      '#..................#',
      '#..................#',
      '#...====...........#',
      '#..................#',
      '#....o.............#',
      '#######GG###########',
      '#..................#',
      '#..........o.......#',
      '#.......=========..#',
      '#..................#',
      '#..................#',
      '#..====............#',
      '#..................#',
      '#.AB...............#',
      '####################',
    ],
  },
  {
    name: 'Stepping stones',
    line: 'Narrower stones, with spikes all the way down. One at a time.',
    rows: [
      '####################',
      '#..................#',
      '#..................#',
      '#..............DD..#',
      '#..............DD..#',
      '#............======#',
      '#..................#',
      '#..................#',
      '#........==........#',
      '#..................#',
      '#..................#',
      '#....==............#',
      '#..................#',
      '#..................#',
      '#.==...............#',
      '#..................#',
      '#..................#',
      '#.....==...........#',
      '#..................#',
      '#..................#',
      '#.........==.......#',
      '#..................#',
      '#..................#',
      '#.............==...#',
      '#..................#',
      '#.AB...............#',
      '#####^^#^^^#^^^#^^^#',
      '####################',
    ],
  },
  {
    name: 'The roof',
    line: 'The last climb: springs, spikes and a hatch, then the stars.',
    rows: [
      '####################',
      '#..................#',
      '#..................#',
      '#........DD........#',
      '#........DD........#',
      '#......======......#',
      '#..................#',
      '#..................#',
      '#..====............#',
      '#..................#',
      '#...........o......#',
      '#########GG#########',
      '#..................#',
      '#.....o............#',
      '#..=======.........#',
      '#..................#',
      '#..................#',
      '#.........====S....#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#..................#',
      '#.AB...............#',
      '#######S##^^^^^^^^^#',
      '####################',
    ],
  },
];

export interface Floor {
  index: number;
  name: string;
  line: string;
  rows: string[];
  /** in tiles */
  cols: number;
  height: number;
  spawn: Record<Seat, { x: number; y: number }>;
  /** the door, in units */
  door: { x0: number; y0: number; x1: number; y1: number };
  plates: Array<{ c: number; r: number }>;
  gates: Array<{ c: number; r: number }>;
}

const floorCache = new Map<number, Floor>();

/** a floor, read from its rows */
export function floorAt(index: number): Floor {
  const i = Math.max(0, Math.min(FLOORS.length - 1, index));
  const hit = floorCache.get(i);
  if (hit) return hit;
  const def = FLOORS[i];
  const rows = def.rows;
  const spawn: Record<Seat, { x: number; y: number }> = { a: { x: 0, y: 0 }, b: { x: 0, y: 0 } };
  let dx0 = Infinity;
  let dy0 = Infinity;
  let dx1 = -Infinity;
  let dy1 = -Infinity;
  const plates: Array<{ c: number; r: number }> = [];
  const gates: Array<{ c: number; r: number }> = [];
  for (let r = 0; r < rows.length; r++) {
    for (let c = 0; c < COLS; c++) {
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
    }
  }
  const f: Floor = { index: i, name: def.name, line: def.line, rows, cols: COLS, height: rows.length, spawn, door: { x0: dx0, y0: dy0, x1: dx1, y1: dy1 }, plates, gates };
  floorCache.set(i, f);
  return f;
}

/** the tile at a column and row: walls past the sides and the top, air past the bottom */
export function tileAt(f: Floor, c: number, r: number): string {
  if (c < 0 || c >= COLS || r < 0) return '#';
  if (r >= f.height) return '.';
  return f.rows[r][c];
}

/* ---------- a climber ---------- */

export interface Climber {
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
}

/** your person's climber, as you last heard */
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

export function spawnOf(f: Floor, seat: Seat): Climber {
  const s = f.spawn[seat];
  return { x: s.x, y: s.y, vx: 0, vy: 0, g: true, f: seat === 'a' ? 1 : -1, coy: 0, buf: 0, reel: 0 };
}

/** whether a tile stops you, moving sideways or up */
function blocks(t: string, open: boolean): boolean {
  return t === '#' || (t === 'G' && !open);
}

/** whether you're standing on a plate (your feet on its floor, your middle over it) */
export function onPlate(f: Floor, c: Climber | Other): boolean {
  if (!c.g) return false;
  const mid = c.x + CW / 2;
  const feet = c.y + CH;
  for (const p of f.plates) {
    if (mid >= p.c * TILE && mid < (p.c + 1) * TILE && Math.abs(feet - (p.r + 1) * TILE) < 1.5) return true;
  }
  return false;
}

/** the gates are open while either of you stands on a plate */
export function gatesOpen(f: Floor, a: Climber | Other | null, b: Climber | Other | null): boolean {
  if (f.plates.length === 0) return false;
  return (!!a && onPlate(f, a)) || (!!b && onPlate(f, b));
}

/** whether your box overlaps a gate (a gate shutting on you lets you out) */
function inGate(f: Floor, x: number, y: number): boolean {
  const c0 = Math.floor(x / TILE);
  const c1 = Math.floor((x + CW - EPS) / TILE);
  const r0 = Math.floor(y / TILE);
  const r1 = Math.floor((y + CH - EPS) / TILE);
  for (let r = r0; r <= r1; r++) for (let c = c0; c <= c1; c++) if (tileAt(f, c, r) === 'G') return true;
  return false;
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

export function threadOf(c: Climber | Other, o: Other, len = ROPE): Thread {
  const dx = c.x + CW / 2 - (o.x + CW / 2);
  const dy = c.y + CH / 2 - (o.y + CH / 2);
  const d = Math.sqrt(dx * dx + dy * dy);
  if (d < EPS) return { d, nx: 0, ny: 0, excess: 0 };
  return { d, nx: dx / d, ny: dy / d, excess: Math.max(0, d - len) };
}

/** hanging from the thread: in the air, stretched tight, with your person standing above you */
export function hanging(c: Climber, o: Other | null): boolean {
  if (!o || c.g || !o.g) return false;
  const t = threadOf(c, o, ROPE - c.reel);
  return t.d >= ROPE - c.reel - 0.75 && o.y < c.y;
}

export interface StepOut {
  c: Climber;
  /** on the spikes, or fallen out of the bottom */
  hurt: boolean;
  /** your middle's in the doorway */
  door: boolean;
  /** what happened this step, for sounds */
  jumped: boolean;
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

/** one step (STEP seconds) of your own climber */
export function stepClimber(f: Floor, me: Climber, input: Input, other: Other | null, open: boolean): StepOut {
  const c: Climber = { ...me };
  const dt = STEP;
  let jumped = false;
  let landed = false;
  let sprang = false;
  const wasGround = c.g;
  // a gate shutting on you doesn't trap you
  const gateOpen = open || inGate(f, c.x, c.y);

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
      jumped = true;
    } else if (other && hanging(c, other)) {
      c.reel = Math.min(ROPE - 8, c.reel + REEL);
      c.vy = Math.min(c.vy, -REEL_HOP);
      c.buf = 0;
      jumped = true;
    }
  }
  const t = other ? threadOf(c, other, ROPE - c.reel) : null;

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
  const dx = c.vx * dt + px;
  if (dx !== 0) {
    const nx = c.x + dx;
    const r0 = Math.floor(c.y / TILE);
    const r1 = Math.floor((c.y + CH - EPS) / TILE);
    if (dx > 0) {
      const col = Math.floor((nx + CW - EPS) / TILE);
      let hit = false;
      for (let r = r0; r <= r1; r++) if (blocks(tileAt(f, col, r), gateOpen)) hit = true;
      if (hit) {
        c.x = col * TILE - CW;
        c.vx = 0;
      } else c.x = nx;
    } else {
      const col = Math.floor(nx / TILE);
      let hit = false;
      for (let r = r0; r <= r1; r++) if (blocks(tileAt(f, col, r), gateOpen)) hit = true;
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
  if (dy > 0) {
    const oldFeet = c.y + CH;
    const ny = c.y + dy;
    const row = Math.floor((ny + CH - EPS) / TILE);
    let land = false;
    let spring = false;
    for (let col = c0; col <= c1; col++) {
      const tile = tileAt(f, col, row);
      const ledge = tile === '=' || tile === 'S';
      if (blocks(tile, gateOpen) || (ledge && oldFeet <= row * TILE + EPS)) {
        land = true;
        if (tile === 'S') spring = true;
      }
    }
    if (land) {
      c.y = row * TILE - CH;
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
    }
  } else if (dy < 0) {
    const ny = c.y + dy;
    const row = Math.floor(ny / TILE);
    let hit = false;
    for (let col = c0; col <= c1; col++) if (blocks(tileAt(f, col, row), gateOpen)) hit = true;
    if (hit) {
      c.y = (row + 1) * TILE;
      c.vy = 0;
    } else c.y = ny;
    c.g = false;
  }

  // spikes, the bottom, the door
  let hurt = c.y > f.height * TILE + 24;
  const hr0 = Math.floor((c.y + 1) / TILE);
  const hr1 = Math.floor((c.y + CH - 1) / TILE);
  const hc0 = Math.floor((c.x + 1) / TILE);
  const hc1 = Math.floor((c.x + CW - 1) / TILE);
  for (let r = hr0; r <= hr1 && !hurt; r++) {
    for (let col = hc0; col <= hc1; col++) {
      if (tileAt(f, col, r) !== '^') continue;
      // the spikes fill the bottom half of their tile
      if (c.y + CH - 1 > r * TILE + 4 && c.x + CW - 1 > col * TILE + 1 && c.x + 1 < (col + 1) * TILE - 1) hurt = true;
    }
  }
  const mx = c.x + CW / 2;
  const my = c.y + CH / 2;
  const door = mx >= f.door.x0 && mx < f.door.x1 && my >= f.door.y0 && my < f.door.y1;
  return { c, hurt, door, jumped, landed, sprang };
}

/* ---------- the game, as the host keeps it ---------- */

export interface TiedPos {
  x: number;
  y: number;
  vx: number;
  vy: number;
  g: boolean;
  f: number;
  /** the try this belongs to (a position from before a restart is ignored) */
  tries: number;
}

export type TiedPhase = 'climb' | 'clear' | 'top' | 'rest' | 'locked';

export interface TiedState {
  floor: number;
  /** the floor this climb started on */
  from: number;
  /** goes up by one every time the floor starts again (someone fell, or a new floor) */
  tries: number;
  /** floors cleared this climb */
  clears: number;
  at: Record<Seat, TiedPos | null>;
  phase: TiedPhase;
  phaseAt: number;
  plus: boolean;
  /** in the demo room: where each of you has been, for the pretend partner to follow */
  trail: TrailStep[];
}

export interface TrailStep {
  s: Seat;
  p: TiedPos;
}

export type TiedAct = { k: 'pos'; p: TiedPos } | { k: 'fall'; tries: number } | { k: 'on' } | { k: 'rest' };

/** the demo room's partner follows your path this many of your updates behind */
const TRAIL_LAG = 10;
const TRAIL_MAX = 60;

/** the highest floor a climb reached (1 for the first) */
export function reached(s: TiedState): number {
  const done = s.phase === 'climb' ? 0 : 1;
  return Math.min(FLOORS.length, s.floor + done);
}

export function inDoor(f: Floor, p: TiedPos | null): boolean {
  if (!p) return false;
  const mx = p.x + CW / 2;
  const my = p.y + CH / 2;
  return mx >= f.door.x0 && mx < f.door.x1 && my >= f.door.y0 && my < f.door.y1;
}

/** where the next climb starts: the floor after the last one you reached (from the top, back to the bottom) */
export function nextFrom(best: number, plus: boolean): number {
  if (best >= FLOORS.length) return 0;
  const top = plus ? FLOORS.length - 1 : FREE_FLOORS - 1;
  return Math.max(0, Math.min(best, top));
}

export interface TiedOptions {
  /** Plus is on for the place (the host's say) */
  plus: boolean;
  /** the floor to start on */
  from: number;
  /** the demo room: keep a trail for the pretend partner */
  demo: boolean;
}

function advance(s: TiedState, now: number): TiedState {
  const next = s.floor + 1;
  if (next >= FLOORS.length) return { ...s, phase: 'top', phaseAt: now };
  if (next >= FREE_FLOORS && !s.plus) return { ...s, phase: 'locked', phaseAt: now };
  return { ...s, floor: next, tries: s.tries + 1, at: { a: null, b: null }, phase: 'climb', phaseAt: now, trail: [] };
}

export function tiedRules(o: TiedOptions): LiveDef<TiedState, TiedAct> {
  return {
    init: (_rng, now) => ({
      floor: Math.max(0, Math.min(FLOORS.length - 1, o.from)),
      from: Math.max(0, Math.min(FLOORS.length - 1, o.from)),
      tries: 0,
      clears: 0,
      at: { a: null, b: null },
      phase: 'climb',
      phaseAt: now,
      plus: o.plus,
      trail: [],
    }),
    act: (s, seat, a, now) => {
      if (a.k === 'pos') {
        if (s.phase !== 'climb' || a.p.tries !== s.tries) return s;
        const trail = o.demo ? [...s.trail, { s: seat, p: a.p }].slice(-TRAIL_MAX * 2) : s.trail;
        return { ...s, at: { ...s.at, [seat]: a.p }, trail };
      }
      if (a.k === 'fall') {
        if (s.phase !== 'climb' || a.tries !== s.tries) return s;
        return { ...s, tries: s.tries + 1, at: { a: null, b: null }, trail: [] };
      }
      if (a.k === 'on') return s.phase === 'clear' ? advance(s, now) : s;
      if (a.k === 'rest') return s.phase === 'clear' ? { ...s, phase: 'rest', phaseAt: now } : s;
      return s;
    },
    tick: (s, now) => {
      if (s.phase === 'climb') {
        const f = floorAt(s.floor);
        const a = s.at.a;
        const b = s.at.b;
        if (a && b && a.tries === s.tries && b.tries === s.tries && inDoor(f, a) && inDoor(f, b)) {
          return { ...s, clears: s.clears + 1, phase: s.floor + 1 >= FLOORS.length ? 'top' : 'clear', phaseAt: now };
        }
        return s;
      }
      if (s.phase === 'clear' && now - s.phaseAt >= CLEAR_MS) return advance(s, now);
      return s;
    },
    result: (s) => {
      if (s.phase !== 'top' && s.phase !== 'rest' && s.phase !== 'locked') return null;
      const n = reached(s);
      const line = s.phase === 'top' ? 'reached the top of the tower together' : `climbed to floor ${n} together`;
      const r: LiveResult = { winner: 'draw', line, score: { a: n, b: n } };
      return r;
    },
    // the demo room's partner follows the path you took, a moment behind
    bot: (s, seat) => {
      if (s.phase !== 'climb') return null;
      const yours = s.trail.filter((t) => t.s !== seat);
      if (yours.length === 0) return null;
      const p = yours[Math.max(0, yours.length - 1 - TRAIL_LAG)].p;
      return { k: 'pos', p: { ...p, x: p.x - 2, tries: s.tries } };
    },
    botMs: 66,
    tickMs: 100,
    continuous: true,
    phase: (s) => `${s.phase}:${s.floor}:${s.tries}`,
  };
}
