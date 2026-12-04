import type { Seat } from './types';
import { COUNTDOWN_MS, type LiveDef, type LiveResult } from './live/lobby';
import { CH, CW, TILE, readLevel, tileAt, tileKey, type Body, type Level, type LevelDef, type Rules, type StepOut } from './platform';
import { TRUST_LEVELS } from './trustLevels';

/**
 * Trust Fall: the two of you climb a course full of unfair traps, together (the iPhone has it first:
 * native/SoultiedCore/Sources/SoultiedCore/Games/TrustFall.swift is the same arithmetic, checked against fixtures).
 *
 * The traps are the mean kind: a ledge that's only air, one that drops away the moment you land, a block that
 * isn't there until you hit your head on it, a ledge you can't see (it's there: jump), spikes that spring up as
 * you walk past, and a door that isn't the door. Only one of you can see them (the seer: you take turns, a level each), so the seer talks the other one up,
 * and can tap a tile to flash a warning on their screen. A trap that goes off shows for both of you for the rest of
 * the level. If either of you falls or gets hurt, you both start the level again; the falls are counted (that's
 * the fun of it). Reach the door together to clear a level. The first three levels are free; the rest are Plus.
 *
 * Each phone runs its own runner (platform.ts) and says where it is about fifteen times a second. Whoever sent the
 * invitation keeps the game: the level, the tries, the falls, the traps found and the seer's warnings.
 */

/* ---------- the levels ---------- */

export type TrustLevelDef = LevelDef;

/** a trap: where (its tile, or a fake door's top-left), and what kind */
export type TrustKind = 'hidden' | 'fake' | 'drop' | 'pop' | 'door' | 'invisible';

export interface TrustTrap {
  key: number;
  kind: TrustKind;
}

export interface TrustLevel extends Level {
  index: number;
  traps: TrustTrap[];
  /** the fake door, in units (all zero if there isn't one) */
  fakeDoor: { x0: number; y0: number; x1: number; y1: number };
}

const KIND_OF: Record<string, TrustKind> = { h: 'hidden', f: 'fake', v: 'drop', p: 'pop', F: 'door', i: 'invisible' };

const cache = new Map<number, TrustLevel>();

export function trustLevel(index: number): TrustLevel {
  const i = Math.max(0, Math.min(TRUST_LEVELS.length - 1, index));
  let L = cache.get(i);
  if (!L) {
    const base = readLevel(TRUST_LEVELS[i]);
    const traps: TrustTrap[] = [];
    let fx0 = Infinity;
    let fy0 = Infinity;
    let fx1 = -Infinity;
    let fy1 = -Infinity;
    base.rows.forEach((row, r) => {
      [...row].forEach((ch, c) => {
        if (ch === 'F') {
          fx0 = Math.min(fx0, c * TILE);
          fy0 = Math.min(fy0, r * TILE);
          fx1 = Math.max(fx1, (c + 1) * TILE);
          fy1 = Math.max(fy1, (r + 1) * TILE);
          if (row[c - 1] !== 'F' && (r === 0 || base.rows[r - 1][c] !== 'F')) traps.push({ key: tileKey(c, r), kind: 'door' });
        } else if (KIND_OF[ch]) traps.push({ key: tileKey(c, r), kind: KIND_OF[ch] });
      });
    });
    const fakeDoor = fx0 === Infinity ? { x0: 0, y0: 0, x1: 0, y1: 0 } : { x0: fx0, y0: fy0, x1: fx1, y1: fy1 };
    L = { ...base, index: i, traps, fakeDoor };
    cache.set(i, L);
  }
  return L;
}

/* ---------- the rules' numbers ---------- */

export const FREE_LEVELS = 3;
/** after you've both reached the door, the next level starts on its own after this long */
export const CLEAR_MS = 4000;
/** a drop-away ledge goes this long after someone lands on it (and stays gone for the try) */
export const DROP_AFTER = 0.3;
/** pop-up spikes come up when someone's middle is this close (sideways), standing at their foot */
export const POP_NEAR = 11;
/** the seer's warnings last this long, and there are at most this many at once */
export const PING_MS = 2500;
export const PINGS = 4;
/** no thread, and you pass through each other (heads to stand on were too jumpy over the network) */
export const TRUST_RULES: Rules = { rope: 0, heads: 'none' };

/** who can see the traps on a level: you take turns */
export function seerOf(level: number): Seat {
  return level % 2 === 0 ? 'a' : 'b';
}

/** what the course is for your runner: the traps found so far, laid over it (a hidden block is a block, pop-up
 * spikes are spikes); a fake ledge is air and a drop-away ledge stands until it drops, on their own */
export function trustOver(L: TrustLevel, revealed: number[]): Record<number, string> | null {
  let o: Record<number, string> | null = null;
  for (const t of L.traps) {
    if (!revealed.includes(t.key)) continue;
    if (t.kind === 'hidden') (o ??= {})[t.key] = 'X';
    if (t.kind === 'pop') (o ??= {})[t.key] = '^';
  }
  return o;
}

/** the pop-up spikes that someone's runner sets off: standing (or landing) at their foot, close by */
export function popsNear(L: TrustLevel, x: number, y: number): number[] {
  const out: number[] = [];
  const mx = x + CW / 2;
  const feet = y + CH;
  for (const t of L.traps) {
    if (t.kind !== 'pop') continue;
    const c = t.key % 64;
    const r = Math.floor(t.key / 64);
    if (Math.abs(mx - (c * TILE + TILE / 2)) < POP_NEAR && feet > r * TILE && feet <= (r + 1) * TILE + 1) out.push(t.key);
  }
  return out;
}

/** whether someone's middle is in the fake door */
export function inFakeDoor(L: TrustLevel, x: number, y: number): boolean {
  const d = L.fakeDoor;
  const mx = x + CW / 2;
  const my = y + CH / 2;
  return mx >= d.x0 && mx < d.x1 && my >= d.y0 && my < d.y1;
}

/** the fake ledges someone has fallen through this step (from above their row to below it) */
export function fakesPassed(L: TrustLevel, x0: number, y0: number, x1: number, y1: number): number[] {
  const out: number[] = [];
  for (const t of L.traps) {
    if (t.kind !== 'fake') continue;
    const c = t.key % 64;
    const r = Math.floor(t.key / 64);
    const across = x1 + CW > c * TILE && x1 < (c + 1) * TILE;
    if (across && y0 + CH <= r * TILE + 1 && y1 + CH > r * TILE + 1) out.push(t.key);
  }
  return out;
}

/** the drop-away ledges gone at time t, given when each was first stood on */
export function dropped(touched: Map<number, number>, t: number): number[] {
  const out: number[] = [];
  for (const [k, at] of touched) if (t - at >= DROP_AFTER) out.push(k);
  return out.sort((a, b) => a - b);
}

/** the traps one step of your runner set off, for the host to show you both: a hidden block you bumped, an
 * invisible ledge you stood on, a drop-away ledge that's gone (time t, by when each ledge was first stood on), pop-up
 * spikes you came up to, fake ledges you fell through, and the fake door. (Sorted; some may have gone off already.) */
export function trustSprung(L: TrustLevel, before: Body, o: StepOut, touched: Map<number, number>, t: number): number[] {
  const out = new Set<number>();
  const kind = (k: number) => L.traps.find((x) => x.key === k)?.kind;
  if (o.bump >= 0 && kind(o.bump) === 'hidden') out.add(o.bump);
  for (const k of o.stand) if (kind(k) === 'invisible') out.add(k);
  for (const k of dropped(touched, t)) if (kind(k) === 'drop') out.add(k);
  for (const k of popsNear(L, o.c.x, o.c.y)) out.add(k);
  for (const k of fakesPassed(L, before.x, before.y, o.c.x, o.c.y)) out.add(k);
  if (inFakeDoor(L, o.c.x, o.c.y)) for (const x of L.traps) if (x.kind === 'door') out.add(x.key);
  return [...out].sort((a, b) => a - b);
}

/** the ledges first stood on this step go down in `touched` with the time (they start to drop) */
export function trustTouch(touched: Map<number, number>, stand: number[], t: number): Map<number, number> {
  let out = touched;
  for (const k of stand) {
    if (out.has(k)) continue;
    if (out === touched) out = new Map(touched);
    out.set(k, t);
  }
  return out;
}

/* ---------- the game, as the host keeps it ---------- */

export interface TrustPos {
  x: number;
  y: number;
  vx: number;
  vy: number;
  g: boolean;
  f: number;
  tries: number;
}

export type TrustPhase = 'climb' | 'clear' | 'top' | 'rest' | 'locked';

export interface TrustPing {
  key: number;
  at: number;
}

export interface TrustState {
  level: number;
  from: number;
  tries: number;
  tryAt: number;
  /** falls on this level, and on the whole climb */
  falls: number;
  totalFalls: number;
  clears: number;
  at: Record<Seat, TrustPos | null>;
  phase: TrustPhase;
  phaseAt: number;
  plus: boolean;
  /** the traps that have gone off on this level (their keys): both of you see them now */
  revealed: number[];
  /** the seer's warnings (the host's clock) */
  pings: TrustPing[];
  /** in the demo room: where each of you has been, for the pretend partner to follow */
  trail: Array<{ s: Seat; p: TrustPos }>;
}

export type TrustAct =
  | { k: 'pos'; p: TrustPos }
  | { k: 'fall'; tries: number }
  | { k: 'reveal'; key: number; tries: number }
  | { k: 'ping'; key: number }
  | { k: 'on' }
  | { k: 'rest' };

const TRAIL_LAG = 10;
const TRAIL_MAX = 60;

export function trustInDoor(L: TrustLevel, p: TrustPos | null): boolean {
  if (!p) return false;
  const mx = p.x + CW / 2;
  const my = p.y + CH / 2;
  return mx >= L.door.x0 && mx < L.door.x1 && my >= L.door.y0 && my < L.door.y1;
}

/** the highest level a climb reached (1 for the first) */
export function trustReached(s: TrustState): number {
  return Math.min(TRUST_LEVELS.length, s.level + (s.phase === 'climb' ? 0 : 1));
}

/** where the next climb starts: the level after the last one you reached */
export function trustNextFrom(best: number, plus: boolean): number {
  if (best >= TRUST_LEVELS.length) return 0;
  const top = plus ? TRUST_LEVELS.length - 1 : FREE_LEVELS - 1;
  return Math.max(0, Math.min(best, top));
}

export function trustLine(s: TrustState): string {
  const n = trustReached(s);
  const where = s.phase === 'top' ? 'cleared every level together' : `got to level ${n} together`;
  return `${where}, with ${s.totalFalls} ${s.totalFalls === 1 ? 'fall' : 'falls'}`;
}

export interface TrustOptions {
  plus: boolean;
  from: number;
  demo: boolean;
}

function advance(s: TrustState, now: number): TrustState {
  const next = s.level + 1;
  if (next >= TRUST_LEVELS.length) return { ...s, phase: 'top', phaseAt: now };
  if (next >= FREE_LEVELS && !s.plus) return { ...s, phase: 'locked', phaseAt: now };
  return { ...s, level: next, tries: s.tries + 1, tryAt: now, falls: 0, at: { a: null, b: null }, phase: 'climb', phaseAt: now, revealed: [], pings: [], trail: [] };
}

export function trustRules(o: TrustOptions): LiveDef<TrustState, TrustAct> {
  const start = Math.max(0, Math.min(TRUST_LEVELS.length - 1, o.from));
  return {
    init: (_rng, now) => ({
      level: start,
      from: start,
      tries: 0,
      tryAt: now + COUNTDOWN_MS,
      falls: 0,
      totalFalls: 0,
      clears: 0,
      at: { a: null, b: null },
      phase: 'climb',
      phaseAt: now,
      plus: o.plus,
      revealed: [],
      pings: [],
      trail: [],
    }),
    act: (s, seat, a, now) => {
      const L = trustLevel(s.level);
      if (a.k === 'pos') {
        if (s.phase !== 'climb' || a.p.tries !== s.tries) return s;
        const trail = o.demo ? [...s.trail, { s: seat, p: a.p }].slice(-TRAIL_MAX * 2) : s.trail;
        return { ...s, at: { ...s.at, [seat]: a.p }, trail };
      }
      if (a.k === 'fall') {
        if (s.phase !== 'climb' || a.tries !== s.tries) return s;
        return { ...s, tries: s.tries + 1, tryAt: now, falls: s.falls + 1, totalFalls: s.totalFalls + 1, at: { a: null, b: null }, trail: [] };
      }
      if (a.k === 'reveal') {
        if (s.phase !== 'climb' || a.tries !== s.tries || s.revealed.includes(a.key) || !L.traps.some((t) => t.key === a.key)) return s;
        return { ...s, revealed: [...s.revealed, a.key].sort((x, y) => x - y) };
      }
      if (a.k === 'ping') {
        const c = a.key % 64;
        const r = Math.floor(a.key / 64);
        if (s.phase !== 'climb' || seat !== seerOf(s.level) || a.key < 0 || c >= L.cols || r >= L.height) return s;
        const pings = [...s.pings.filter((p) => now - p.at < PING_MS && p.key !== a.key), { key: a.key, at: now }].slice(-PINGS);
        return { ...s, pings };
      }
      if (a.k === 'on') return s.phase === 'clear' ? advance(s, now) : s;
      if (a.k === 'rest') return s.phase === 'clear' ? { ...s, phase: 'rest', phaseAt: now } : s;
      return s;
    },
    tick: (s, now) => {
      if (s.phase === 'climb') {
        const L = trustLevel(s.level);
        const a = s.at.a;
        const b = s.at.b;
        if (a && b && a.tries === s.tries && b.tries === s.tries && trustInDoor(L, a) && trustInDoor(L, b)) {
          return { ...s, clears: s.clears + 1, phase: s.level + 1 >= TRUST_LEVELS.length ? 'top' : 'clear', phaseAt: now };
        }
        return s;
      }
      if (s.phase === 'clear' && now - s.phaseAt >= CLEAR_MS) return advance(s, now);
      return s;
    },
    result: (s) => {
      if (s.phase !== 'top' && s.phase !== 'rest' && s.phase !== 'locked') return null;
      const n = trustReached(s);
      const r: LiveResult = { winner: 'draw', line: trustLine(s), score: { a: n, b: n } };
      return r;
    },
    // the demo room's partner: follows your path a moment behind, and (when it's the seer) warns you of the next
    // trap above you that hasn't gone off
    bot: (s, seat, now) => {
      if (s.phase !== 'climb') return null;
      const L = trustLevel(s.level);
      const yours = s.trail.filter((t) => t.s !== seat);
      if (seerOf(s.level) === seat && yours.length > 0) {
        const me = yours[yours.length - 1].p;
        const last = s.pings.length ? s.pings[s.pings.length - 1].at : 0;
        if (now - last >= PING_MS) {
          let best: TrustTrap | null = null;
          for (const t of L.traps) {
            if (s.revealed.includes(t.key)) continue;
            const ty = Math.floor(t.key / 64) * TILE;
            if (ty > me.y + CH + TILE || ty < me.y - 6 * TILE) continue;
            if (!best || Math.abs(ty - me.y) < Math.abs(Math.floor(best.key / 64) * TILE - me.y)) best = t;
          }
          if (best && !s.pings.some((p) => p.key === best!.key && now - p.at < PING_MS)) return { k: 'ping', key: best.key };
        }
      }
      if (yours.length === 0) return null;
      const p = yours[Math.max(0, yours.length - 1 - TRAIL_LAG)].p;
      return { k: 'pos', p: { ...p, x: p.x - 2, tries: s.tries } };
    },
    botMs: 66,
    tickMs: 100,
    continuous: true,
    phase: (s) => `${s.phase}:${s.level}:${s.tries}:${s.revealed.length}:${s.pings.map((p) => p.key).join(',')}`,
  };
}

/** for the levels' own checks: the tile a key is, as drawn */
export function trustTile(L: TrustLevel, key: number): string {
  return tileAt(L, key % 64, Math.floor(key / 64));
}
