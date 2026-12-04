import type { Seat } from './types';
import { COUNTDOWN_MS, type LiveDef, type LiveResult } from './live/lobby';
import { CH, CW, TILE, readLevel, stepBody, type Body, type Env, type Input, type Level, type LevelDef, type Other, type Rules, type StepOut } from './platform';
import { TIED_FLOORS } from './tiedFloors';

/**
 * Tied: the two of you, tied together by a red thread, climbing a tower floor by floor (the iPhone has it
 * first: native/SoultiedCore/Sources/SoultiedCore/Games/Tied.swift is the same arithmetic, checked against fixtures).
 *
 * Each floor is a level of the little platformer in platform.ts, taller than the screen, climbed from the bottom to
 * the door at the top (from floor 7 the water rises behind you). Each of you runs and jumps your own climber on
 * your own screen and tells the other screen where you are, about fifteen times a second. The thread is ROPE long:
 * stretch it and it pulls you back. Slip off a ledge while your person is standing and the thread holds you; tap
 * jump to climb back up it. You pass through each other (standing on heads was too jumpy over the network, with
 * your person's place always a moment old). Bump the blocks from underneath for coins and
 * stars, squash the critters by jumping on them. If either of you lands on the spikes, walks into a critter or
 * goes under the water, you both start the floor again. When you're both at the door, the floor's done.
 *
 * Whoever sent the invitation keeps the game (the host): which floor you're on, how many tries, where each of
 * you last said you were, the stars and coins found, and when you've both reached the door.
 */

/** the thread's length, between your middles */
export const ROPE = 56;
/** the water starts this far below the floor's bottom edge */
export const TIDE_BELOW = 12;
/** the first floors anyone can climb; the rest are Plus */
export const FREE_FLOORS = 3;
/** after you've both reached the door, the next floor starts on its own after this long */
export const CLEAR_MS = 4000;

export const TIED_RULES: Rules = { rope: ROPE, heads: 'none' };

export interface FloorDef extends LevelDef {
  /** the water: it waits this many seconds, then rises this many units a second (speed 0: no water) */
  tide: { wait: number; speed: number };
}

export const FLOORS: FloorDef[] = TIED_FLOORS;

export interface Floor extends Level {
  index: number;
  tide: { wait: number; speed: number };
}

const floorCache = new Map<number, Floor>();

/** a floor, read from its rows */
export function floorAt(index: number): Floor {
  const i = Math.max(0, Math.min(FLOORS.length - 1, index));
  const hit = floorCache.get(i);
  if (hit) return hit;
  const f: Floor = { ...readLevel(FLOORS[i]), index: i, tide: FLOORS[i].tide };
  floorCache.set(i, f);
  return f;
}

/** whether the water rises on a floor (from floor 7) */
export function floods(f: Floor): boolean {
  return f.tide.speed > 0;
}

/** the water's surface, t seconds into the try (it stops just under the door; on a dry floor it stays below) */
export function tideAt(f: Floor, t: number): number {
  const y = f.height * TILE + TIDE_BELOW - Math.max(0, t - f.tide.wait) * f.tide.speed;
  return Math.max(f.door.y1 + 4, y);
}

/** what's going on around a climber, t seconds into the try */
export function tiedEnv(f: Floor, t: number, gone: number[], stomped: number[]): Env {
  return { t, gone, stomped, over: null, bottom: tideAt(f, t) };
}

/** one step of your own climber (the water is in env.bottom) */
export function stepClimber(f: Floor, me: Body, input: Input, other: Other | null, open: boolean, env: Env): StepOut {
  return stepBody(f, me, input, other, open, env, TIED_RULES);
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
  /** when this try began (the host's clock): the water, the moving ledges and the critters go by it */
  tryAt: number;
  /** floors cleared this climb */
  clears: number;
  at: Record<Seat, TiedPos | null>;
  phase: TiedPhase;
  phaseAt: number;
  plus: boolean;
  /** the stars found on this floor (their numbers), and on the whole climb */
  got: number[];
  stars: number;
  /** the coins found on this floor (their numbers), and on the whole climb */
  coins: number[];
  coinCount: number;
  /** the ? blocks bumped on this floor (tileKey): they stay empty */
  bumped: number[];
  /** the critters squashed this try (they're back when the floor starts again) */
  stomped: number[];
  /** in the demo room: where each of you has been, for the pretend partner to follow */
  trail: TrailStep[];
}

export interface TrailStep {
  s: Seat;
  p: TiedPos;
}

export type TiedAct =
  | { k: 'pos'; p: TiedPos }
  | { k: 'fall'; tries: number }
  | { k: 'star'; i: number; tries: number }
  | { k: 'coin'; i: number; tries: number }
  | { k: 'bump'; key: number; tries: number }
  | { k: 'stomp'; i: number; tries: number }
  | { k: 'on' }
  | { k: 'rest' };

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
  return { ...s, floor: next, tries: s.tries + 1, tryAt: now, at: { a: null, b: null }, phase: 'climb', phaseAt: now, got: [], coins: [], bumped: [], stomped: [], trail: [] };
}

/** the line under the result: how high, and the stars */
export function resultLine(s: TiedState): string {
  const n = reached(s);
  const where = s.phase === 'top' ? 'reached the top of the tower together' : `climbed to floor ${n} together`;
  return s.stars > 0 ? `${where}, with ${s.stars} ${s.stars === 1 ? 'star' : 'stars'}` : where;
}

export function tiedRules(o: TiedOptions): LiveDef<TiedState, TiedAct> {
  return {
    init: (_rng, now) => ({
      floor: Math.max(0, Math.min(FLOORS.length - 1, o.from)),
      from: Math.max(0, Math.min(FLOORS.length - 1, o.from)),
      tries: 0,
      // (the first try starts when the countdown ends)
      tryAt: now + COUNTDOWN_MS,
      clears: 0,
      at: { a: null, b: null },
      phase: 'climb',
      phaseAt: now,
      plus: o.plus,
      got: [],
      stars: 0,
      coins: [],
      coinCount: 0,
      bumped: [],
      stomped: [],
      trail: [],
    }),
    act: (s, seat, a, now) => {
      if (a.k === 'pos') {
        if (s.phase !== 'climb' || a.p.tries !== s.tries) return s;
        const trail = o.demo ? [...s.trail, { s: seat, p: a.p }].slice(-TRAIL_MAX * 2) : s.trail;
        return { ...s, at: { ...s.at, [seat]: a.p }, trail };
      }
      if (a.k === 'on') return s.phase === 'clear' ? advance(s, now) : s;
      if (a.k === 'rest') return s.phase === 'clear' ? { ...s, phase: 'rest', phaseAt: now } : s;
      if (s.phase !== 'climb' || a.tries !== s.tries) return s;
      const f = floorAt(s.floor);
      if (a.k === 'fall') return { ...s, tries: s.tries + 1, tryAt: now, at: { a: null, b: null }, stomped: [], trail: [] };
      if (a.k === 'star') {
        if (a.i < 0 || a.i >= f.stars.length || f.stars[a.i].block >= 0 || s.got.includes(a.i)) return s;
        return { ...s, got: [...s.got, a.i].sort((x, y) => x - y), stars: s.stars + 1 };
      }
      if (a.k === 'coin') {
        if (a.i < 0 || a.i >= f.coins.length || f.coins[a.i].block >= 0 || s.coins.includes(a.i)) return s;
        return { ...s, coins: [...s.coins, a.i].sort((x, y) => x - y), coinCount: s.coinCount + 1 };
      }
      if (a.k === 'bump') {
        if (s.bumped.includes(a.key)) return s;
        const star = f.stars.findIndex((x) => x.block === a.key);
        const coin = f.coins.findIndex((x) => x.block === a.key);
        if (star < 0 && coin < 0) return s;
        const bumped = [...s.bumped, a.key].sort((x, y) => x - y);
        if (star >= 0) return { ...s, bumped, got: [...s.got, star].sort((x, y) => x - y), stars: s.stars + 1 };
        return { ...s, bumped, coins: [...s.coins, coin].sort((x, y) => x - y), coinCount: s.coinCount + 1 };
      }
      if (a.k === 'stomp') {
        if (a.i < 0 || a.i >= f.critters.length || s.stomped.includes(a.i)) return s;
        return { ...s, stomped: [...s.stomped, a.i].sort((x, y) => x - y) };
      }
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
      const r: LiveResult = { winner: 'draw', line: resultLine(s), score: { a: n, b: n } };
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
