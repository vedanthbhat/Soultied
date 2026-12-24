import type { Seat } from './types';
import { otherSeat } from './types';
import { COUNTDOWN_MS, type LiveDef, type LiveResult } from './live/lobby';
import { CH, CW, STEP, TILE, readLevel, solid, tileAt, type Level, type LevelDef, type Rules } from './platform';
import { TRAP_COURSES } from './trapCourses';

/**
 * Trap Swap: a race up a tall course, two of you, untied (the iPhone has it first:
 * native/SoultiedCore/Sources/SoultiedCore/Games/TrapSwap.swift is the same arithmetic, checked against fixtures).
 *
 * Each round starts with twenty seconds to set three traps on the course for your person: spikes on a ledge, a
 * trapdoor where a ledge was, or a block in mid-air. Your person can't see yours, and yours can't catch you. Then
 * you race: the bottom of the screen closes in from below, faster and faster, and whoever it catches first loses
 * the round; whoever reaches the door at the top first wins it. Land on your person's head and you bounce off it,
 * and they're dizzy for a moment. First to two rounds.
 *
 * Each phone runs its own runner (in the little platformer in platform.ts) and says where it is about fifteen
 * times a second; the traps and the closing edge go by the host's clock. Whoever sent the invitation keeps the game.
 */

/* ---------- the courses ---------- */

/** the closing edge: it waits, then rises `speed` units a second, gathering `accel` a second every second */
export interface Closing {
  wait: number;
  speed: number;
  accel: number;
}

export interface CourseDef extends LevelDef {
  closing: Closing;
  /** the demo room's partner: its way up (x, y and 1 on the ground or 0, every PATH_DT seconds) and its traps */
  path: number[];
  traps: Trap[];
}

export interface Course extends Level {
  index: number;
  closing: Closing;
  path: number[];
  botTraps: Trap[];
}

const courseCache = new Map<number, Course>();

export function courseAt(index: number): Course {
  const i = Math.max(0, Math.min(TRAP_COURSES.length - 1, index));
  let c = courseCache.get(i);
  if (!c) {
    const def = TRAP_COURSES[i];
    c = { ...readLevel(def), index: i, closing: def.closing, path: def.path, botTraps: def.traps };
    courseCache.set(i, c);
  }
  return c;
}

/* ---------- the rules' numbers ---------- */

/** setting traps, then the race's own three-second count, then the round's result on screen */
export const SET_MS = 20000;
export const RACE_COUNT_MS = 3000;
export const DONE_MS = 3500;
/** traps each, a round; rounds to win; rounds at most */
export const TRAPS = 3;
export const WINS = 2;
export const ROUNDS = 3;
/** landed on, spiked or bitten: this long dizzy (no running or jumping), knocked down this fast */
export const DIZZY = 1;
export const KNOCK_V = 90;
/** untied, and landing on a head bounces you off it */
export const RULES: Rules = { rope: 0, heads: 'bounce' };
/** the demo room's partner: its path has a point every eight steps; it climbs it this many times slower than the
 * best way up, and stops this long at each of your traps */
export const PATH_DT = 8 * STEP;
export const BOT_PACE = 2.2;
export const BOT_STALL = 2.5;

/* ---------- traps ---------- */

export type TrapKind = 'spikes' | 'drop' | 'block';

export interface Trap {
  key: number;
  kind: TrapKind;
}

/** what a trap puts in its tile, for whoever it's for: spikes, nothing (the ledge is gone), or a brick */
export const TRAP_TILE: Record<TrapKind, string> = { spikes: '^', drop: '.', block: 'X' };

export function trapOver(traps: Trap[]): Record<number, string> | null {
  if (traps.length === 0) return null;
  const o: Record<number, string> = {};
  for (const t of traps) o[t.key] = TRAP_TILE[t.kind];
  return o;
}

/**
 * whether a trap can go in a tile: not in the bottom four rows or the top three, not by the door, not next to
 * another trap; spikes on a free tile with something to stand on under it, a trapdoor in a ledge you can jump
 * through, a block in the air with air above and below it
 */
export function canTrap(L: Course, kind: TrapKind, key: number, all: Trap[]): boolean {
  const c = key % 64;
  const r = Math.floor(key / 64);
  if (c < 0 || c >= L.cols || r < 3 || r >= L.height - 4) return false;
  const dc0 = Math.floor(L.door.x0 / TILE);
  const dc1 = Math.floor((L.door.x1 - 1) / TILE);
  const dr0 = Math.floor(L.door.y0 / TILE);
  const dr1 = Math.floor((L.door.y1 - 1) / TILE);
  if (r >= dr0 - 1 && r <= dr1 + 2 && c >= dc0 - 1 && c <= dc1 + 1) return false;
  for (const t of all) {
    if (Math.abs((t.key % 64) - c) + Math.abs(Math.floor(t.key / 64) - r) <= 1) return false;
  }
  const here = tileAt(L, c, r);
  const below = tileAt(L, c, r + 1);
  if (kind === 'drop') return here === '=';
  if (here !== '.') return false;
  if (kind === 'spikes') return solid(below) || below === '=';
  return below === '.' && tileAt(L, c, r - 1) === '.';
}

/* ---------- the closing edge ---------- */

/** where the closing edge is, t seconds into the race (below it, you're caught) */
export function edgeAt(L: Course, t: number): number {
  const u = Math.max(0, t - L.closing.wait);
  return L.height * TILE + 8 - (L.closing.speed * u + 0.5 * L.closing.accel * u * u);
}

/* ---------- the game, as the host keeps it ---------- */

export interface RacePos {
  x: number;
  y: number;
  vx: number;
  vy: number;
  g: boolean;
  f: number;
  /** the round this belongs to */
  round: number;
  /** dizzy for this many seconds more */
  dz: number;
}

export type TrapPhase = 'set' | 'race' | 'done' | 'over';

export interface RoundEnd {
  winner: Seat | 'draw';
  how: 'door' | 'caught';
}

export interface TrapState {
  /** 0, 1 or 2 */
  round: number;
  /** the course for each round */
  order: number[];
  phase: TrapPhase;
  phaseAt: number;
  /** when the race starts (the host's clock): the closing edge and the moving ledges go by it */
  raceAt: number;
  traps: Record<Seat, Trap[]>;
  ready: Record<Seat, boolean>;
  /** traps that have gone off (their tileKeys): both of you see those */
  sprung: number[];
  at: Record<Seat, RacePos | null>;
  /** when each of you was last landed on (the host's clock; 0 for never) */
  bonked: Record<Seat, number>;
  /** coins taken this round (their numbers), ? blocks bumped (tileKeys), and each of you's coins over the game */
  coins: number[];
  bumped: number[];
  coinCount: Record<Seat, number>;
  wins: Record<Seat, number>;
  last: RoundEnd | null;
}

export type TrapAct =
  | { k: 'place'; key: number; kind: TrapKind }
  | { k: 'unplace'; key: number }
  | { k: 'ready' }
  | { k: 'pos'; p: RacePos }
  | { k: 'sprung'; key: number; round: number }
  | { k: 'bonk'; round: number }
  | { k: 'coin'; i: number; round: number }
  | { k: 'bump'; key: number; round: number }
  | { k: 'caught'; round: number }
  | { k: 'door'; round: number };

export function courseOf(s: TrapState): Course {
  return courseAt(s.order[Math.min(s.round, s.order.length - 1)] ?? 0);
}

function startRace(s: TrapState, now: number): TrapState {
  return { ...s, phase: 'race', phaseAt: now, raceAt: now + RACE_COUNT_MS };
}

function endRound(s: TrapState, winner: Seat | 'draw', how: RoundEnd['how'], now: number): TrapState {
  const wins = winner === 'draw' ? s.wins : { ...s.wins, [winner]: s.wins[winner] + 1 };
  return { ...s, phase: 'done', phaseAt: now, wins, last: { winner, how } };
}

function nextRound(s: TrapState, now: number): TrapState {
  if (s.wins.a >= WINS || s.wins.b >= WINS || s.round + 1 >= ROUNDS) return { ...s, phase: 'over', phaseAt: now };
  return {
    ...s,
    round: s.round + 1,
    phase: 'set',
    phaseAt: now,
    raceAt: 0,
    traps: { a: [], b: [] },
    ready: { a: false, b: false },
    sprung: [],
    at: { a: null, b: null },
    bonked: { a: 0, b: 0 },
    coins: [],
    bumped: [],
    last: null,
  };
}

/** the demo room's partner, t seconds into the race: where it is on its path (stopping at your traps), the first
 * of your traps it has reached that hasn't gone off yet, and whether it's at the end of its path */
export function botAt(L: Course, theirs: Trap[], sprung: number[], t: number): { x: number; y: number; vx: number; g: boolean; hit: number; done: boolean } {
  const n = Math.floor(L.path.length / 3);
  const per = PATH_DT * BOT_PACE;
  let clock = 0;
  let hit = -1;
  const met = new Set<number>();
  for (let i = 0; i < n; i++) {
    const x = L.path[i * 3];
    const y = L.path[i * 3 + 1];
    for (const tr of theirs) {
      if (met.has(tr.key)) continue;
      const tx = (tr.key % 64) * TILE + TILE / 2;
      const ty = Math.floor(tr.key / 64) * TILE + TILE / 2;
      if (Math.abs(tx - (x + CW / 2)) < 7 && Math.abs(ty - (y + CH / 2)) < 10) {
        met.add(tr.key);
        if (clock <= t) {
          clock += BOT_STALL;
          if (hit < 0 && !sprung.includes(tr.key)) hit = tr.key;
        }
      }
    }
    if (i + 1 >= n) return { x, y, vx: 0, g: L.path[i * 3 + 2] === 1, hit, done: clock <= t };
    if (clock + per > t) {
      const k = Math.max(0, Math.min(1, (t - clock) / per));
      const x1 = L.path[i * 3 + 3];
      const y1 = L.path[i * 3 + 4];
      return { x: x + (x1 - x) * k, y: y + (y1 - y) * k, vx: (x1 - x) / per, g: L.path[i * 3 + 2] === 1, hit, done: false };
    }
    clock += per;
  }
  return { x: 0, y: 0, vx: 0, g: true, hit, done: true };
}

/** the line under the result */
export function resultLine(s: TrapState): string {
  return `${s.wins.a} to ${s.wins.b}`;
}

export function trapRules(): LiveDef<TrapState, TrapAct> {
  return {
    init: (rng, now) => {
      // three different courses, in a shuffled order
      const all = TRAP_COURSES.map((_, i) => i);
      for (let i = all.length - 1; i > 0; i--) {
        const j = Math.floor(rng() * (i + 1));
        [all[i], all[j]] = [all[j], all[i]];
      }
      return {
        round: 0,
        order: all.slice(0, ROUNDS),
        phase: 'set',
        // (setting traps starts when the countdown ends)
        phaseAt: now + COUNTDOWN_MS,
        raceAt: 0,
        traps: { a: [], b: [] },
        ready: { a: false, b: false },
        sprung: [],
        at: { a: null, b: null },
        bonked: { a: 0, b: 0 },
        coins: [],
        bumped: [],
        coinCount: { a: 0, b: 0 },
        wins: { a: 0, b: 0 },
        last: null,
      };
    },
    act: (s, seat, a, now) => {
      const L = courseOf(s);
      const other = otherSeat(seat);
      switch (a.k) {
        case 'place': {
          if (s.phase !== 'set' || s.ready[seat] || s.traps[seat].length >= TRAPS) return s;
          if (a.kind !== 'spikes' && a.kind !== 'drop' && a.kind !== 'block') return s;
          if (!canTrap(L, a.kind, a.key, [...s.traps.a, ...s.traps.b])) return s;
          return { ...s, traps: { ...s.traps, [seat]: [...s.traps[seat], { key: a.key, kind: a.kind }] } };
        }
        case 'unplace': {
          if (s.phase !== 'set' || s.ready[seat] || !s.traps[seat].some((t) => t.key === a.key)) return s;
          return { ...s, traps: { ...s.traps, [seat]: s.traps[seat].filter((t) => t.key !== a.key) } };
        }
        case 'ready': {
          if (s.phase !== 'set' || now < s.phaseAt || s.ready[seat]) return s;
          const n = { ...s, ready: { ...s.ready, [seat]: true } };
          return n.ready.a && n.ready.b ? startRace(n, now) : n;
        }
        case 'pos':
          if ((s.phase !== 'race' && s.phase !== 'done') || a.p.round !== s.round) return s;
          return { ...s, at: { ...s.at, [seat]: a.p } };
        case 'sprung':
          if (s.phase !== 'race' || a.round !== s.round || s.sprung.includes(a.key) || !s.traps[other].some((t) => t.key === a.key)) return s;
          return { ...s, sprung: [...s.sprung, a.key].sort((x, y) => x - y) };
        case 'bonk':
          if (s.phase !== 'race' || a.round !== s.round || now - s.bonked[other] < DIZZY * 1000) return s;
          return { ...s, bonked: { ...s.bonked, [other]: now } };
        case 'coin':
          if (s.phase !== 'race' || a.round !== s.round || a.i < 0 || a.i >= L.coins.length || L.coins[a.i].block >= 0 || s.coins.includes(a.i)) return s;
          return { ...s, coins: [...s.coins, a.i].sort((x, y) => x - y), coinCount: { ...s.coinCount, [seat]: s.coinCount[seat] + 1 } };
        case 'bump': {
          if (s.phase !== 'race' || a.round !== s.round || s.bumped.includes(a.key)) return s;
          const coin = L.coins.findIndex((c) => c.block === a.key);
          if (coin < 0) return s;
          return {
            ...s,
            bumped: [...s.bumped, a.key].sort((x, y) => x - y),
            coins: [...s.coins, coin].sort((x, y) => x - y),
            coinCount: { ...s.coinCount, [seat]: s.coinCount[seat] + 1 },
          };
        }
        case 'caught':
          if (s.phase !== 'race' || a.round !== s.round || now < s.raceAt) return s;
          return endRound(s, other, 'caught', now);
        case 'door':
          if (s.phase !== 'race' || a.round !== s.round || now < s.raceAt) return s;
          return endRound(s, seat, 'door', now);
      }
      return s;
    },
    tick: (s, now) => {
      if (s.phase === 'set' && now - s.phaseAt >= SET_MS) return startRace(s, now);
      if (s.phase === 'done' && now - s.phaseAt >= DONE_MS) return nextRound(s, now);
      return s;
    },
    result: (s) => {
      if (s.phase !== 'over') return null;
      const winner = s.wins.a > s.wins.b ? 'a' : s.wins.b > s.wins.a ? 'b' : 'draw';
      const { a, b } = s.wins;
      const r: LiveResult = { winner, line: a === b ? `tied ${a} to ${b}` : `won ${Math.max(a, b)} to ${Math.min(a, b)}`, score: { a: s.wins.a, b: s.wins.b } };
      return r;
    },
    // the demo room's partner: sets its traps, says it's ready, then climbs its path (and gets caught if it's slow)
    bot: (s, seat, now) => {
      const L = courseOf(s);
      if (s.phase === 'set') {
        if (now < s.phaseAt) return null;
        if (!s.ready[seat] && s.traps[seat].length < TRAPS) {
          const all = [...s.traps.a, ...s.traps.b];
          const t = L.botTraps.find((x) => canTrap(L, x.kind, x.key, all));
          if (t) return { k: 'place', key: t.key, kind: t.kind };
        }
        return s.ready[seat] ? null : { k: 'ready' };
      }
      if (s.phase !== 'race') return null;
      const t = (now - s.raceAt) / 1000;
      if (t < 0) return null;
      const b = botAt(L, s.traps[otherSeat(seat)], s.sprung, t);
      if (b.hit >= 0) return { k: 'sprung', key: b.hit, round: s.round };
      if (b.y + CH / 2 > edgeAt(L, t)) return { k: 'caught', round: s.round };
      if (b.done) return { k: 'door', round: s.round };
      return { k: 'pos', p: { x: b.x, y: b.y, vx: b.vx, vy: 0, g: b.g, f: b.vx < 0 ? -1 : 1, round: s.round, dz: 0 } };
    },
    botMs: 66,
    tickMs: 100,
    continuous: true,
    phase: (s) =>
      [s.phase, s.round, s.traps.a.length, s.traps.b.length, s.ready.a, s.ready.b, s.sprung.length, s.coins.length, s.bonked.a, s.bonked.b].join(':'),
  };
}
