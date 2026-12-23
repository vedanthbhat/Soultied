import type { Seat } from './types';
import type { LiveDef } from './live/lobby';
import { COUNTDOWN_MS } from './live/lobby';

/**
 * Kitchen Rush: one of you chops, the other cooks, and the orders keep coming. Ninety seconds, on the same side.
 *
 * The chopper takes vegetables from the crates and chops them (CHOPS taps each); chopped ones go on the pass.
 * The cook puts what an order needs from the pass into the pot, puts it on, stirs (every stir cooks it a little
 * faster) and serves it. Leave a cooked pot too long and it catches fire, and nobody cooks until the two of you
 * have put it out. Every order pays for what's in it, plus a tip for being quick and for serving a few in a row.
 *
 * There are ten shifts, each a little busier, and up to three stars for what you make in each. The iPhone plays
 * by the same rules (SoultiedCore's Kitchen.swift; scripts/native-fixtures.ts checks one against the other).
 */

export const SHIFT_MS = 90_000;
export const CHOPS = 4;
export const COOK_MS = 3500;
/** a finished pot burns this long after it's done */
export const BURN_MS = 7000;
export const PASS_MAX = 4;
export const POT_MAX = 3;
export const MAX_ORDERS = 4;
/** how much sooner a stir gets the pot done */
export const STIR_MS = 250;
/** taps to put out a kitchen fire (either of you) */
export const FIRE_TAPS = 8;
/** what an order pays: this for each vegetable in it, and up to TIP_MAX more the sooner it goes out */
export const PRICE = 10;
export const TIP_MAX = 10;
/** serving in a row (nothing burnt, missed or binned in between) pays this much more each time, up to five in a row */
export const STREAK_PAY = 2;
export const STREAK_MAX = 5;

export type Ing = 'tomato' | 'onion' | 'carrot' | 'mushroom' | 'potato';
export const INGS: Ing[] = ['tomato', 'onion', 'carrot', 'mushroom', 'potato'];
export const ING_NAME: Record<Ing, string> = { tomato: 'Tomato', onion: 'Onion', carrot: 'Carrot', mushroom: 'Mushroom', potato: 'Potato' };

export type DishId = 'tomatoSoup' | 'mushroomSoup' | 'stirFry' | 'stew' | 'minestrone' | 'carrotSoup' | 'curry' | 'pie';
export const DISHES: Record<DishId, { name: string; needs: Ing[] }> = {
  tomatoSoup: { name: 'Tomato soup', needs: ['tomato', 'onion'] },
  mushroomSoup: { name: 'Mushroom soup', needs: ['mushroom', 'onion'] },
  stirFry: { name: 'Stir-fry', needs: ['carrot', 'mushroom', 'onion'] },
  stew: { name: 'Potato stew', needs: ['potato', 'carrot', 'onion'] },
  minestrone: { name: 'Minestrone', needs: ['tomato', 'carrot', 'potato'] },
  carrotSoup: { name: 'Carrot soup', needs: ['carrot', 'onion'] },
  curry: { name: 'Curry', needs: ['potato', 'tomato', 'onion'] },
  pie: { name: 'Veggie pie', needs: ['potato', 'mushroom', 'carrot'] },
};

export interface Shift {
  name: string;
  /** what's on the menu (the first two orders are always from the first two) */
  menu: DishId[];
  /** the gap between new orders: starts at the first, and shrinks to the second as the shift goes on */
  gap: [number, number];
  /** how long an order waits before the customer gives up */
  patience: number;
  /** what to make for one, two and three stars */
  stars: [number, number, number];
}

export const SHIFTS: Shift[] = [
  { name: 'Soup night', menu: ['tomatoSoup', 'mushroomSoup'], gap: [12_000, 8_000], patience: 50_000, stars: [100, 190, 280] },
  { name: 'Stir-fry Friday', menu: ['tomatoSoup', 'mushroomSoup', 'stirFry'], gap: [12_000, 7_500], patience: 48_000, stars: [110, 200, 300] },
  { name: 'Stew weather', menu: ['mushroomSoup', 'tomatoSoup', 'stew', 'stirFry'], gap: [11_500, 7_000], patience: 46_000, stars: [110, 210, 310] },
  { name: 'Soup for a crowd', menu: ['carrotSoup', 'tomatoSoup', 'mushroomSoup'], gap: [8_500, 5_500], patience: 38_000, stars: [140, 250, 360] },
  { name: 'Curry night', menu: ['tomatoSoup', 'carrotSoup', 'curry', 'stew'], gap: [11_000, 6_500], patience: 44_000, stars: [120, 220, 320] },
  { name: 'The lunch queue', menu: ['tomatoSoup', 'carrotSoup', 'stirFry', 'curry'], gap: [9_000, 5_500], patience: 38_000, stars: [140, 250, 370] },
  { name: 'Pie day', menu: ['carrotSoup', 'mushroomSoup', 'pie', 'minestrone', 'stew'], gap: [10_000, 6_000], patience: 42_000, stars: [130, 240, 350] },
  { name: 'The critic', menu: ['mushroomSoup', 'tomatoSoup', 'curry', 'pie', 'stirFry'], gap: [10_000, 6_500], patience: 30_000, stars: [130, 240, 350] },
  { name: 'Everyone’s here', menu: ['tomatoSoup', 'carrotSoup', 'mushroomSoup', 'curry', 'stirFry', 'stew'], gap: [7_500, 5_000], patience: 36_000, stars: [160, 290, 430] },
  { name: 'Full house', menu: ['carrotSoup', 'tomatoSoup', 'minestrone', 'pie', 'curry', 'stew', 'stirFry'], gap: [7_000, 4_500], patience: 32_000, stars: [170, 300, 440] },
];

/** the shift with this number (1 is the first) */
export const shiftOf = (n: number | null | undefined): Shift => SHIFTS[Math.max(0, Math.min(SHIFTS.length - 1, Math.floor(n || 1) - 1))];
/** how many stars that many coins is, on that shift */
export const starsFor = (shift: number, coins: number) => shiftOf(shift).stars.filter((x) => coins >= x).length;

/**
 * How far the two of you have got: the most stars you've had on each shift (spaces/{sid}/meta/bests `shifts`, by
 * number). A star on one opens the next.
 */
export type ShiftStars = Record<string, number>;
export const cleanStars = (v: unknown): ShiftStars =>
  Object.fromEntries(
    Object.entries((v && typeof v === 'object' ? v : {}) as Record<string, unknown>)
      .filter(([k, x]) => /^([1-9]|10)$/.test(k) && typeof x === 'number' && Number.isFinite(x) && x >= 1)
      .map(([k, x]) => [k, Math.min(3, Math.floor(x as number))])
  );
/** the newest shift that's open (1 to 10) */
export const newestShift = (stars: ShiftStars) => {
  let n = 1;
  while (n < SHIFTS.length && (stars[String(n)] || 0) >= 1) n++;
  return n;
};

export interface Order {
  id: number;
  dish: DishId;
  at: number;
  until: number;
}

/** `coins`: what a served order paid */
export type KitchenNews = { kind: 'served' | 'wrong' | 'burnt' | 'missed' | 'out'; at: number; dish?: DishId; coins?: number };

export interface KitchenState {
  roles: { chop: Seat; cook: Seat };
  /** which shift (1 to 10) */
  shift: number;
  startAt: number;
  endsAt: number;
  orders: Order[];
  nextOrderAt: number;
  nextId: number;
  /** the shift's own little random numbers, so new orders are the same on both screens */
  seed: number;
  board: { ing: Ing; chops: number } | null;
  /** chopped and waiting for the cook */
  pass: Ing[];
  pot: Ing[];
  /** when the pot went on the stove (null: not cooking); a stir moves it back a little */
  cookStart: number | null;
  /** taps left to put the fire out (0: nothing's on fire) */
  fire: number;
  coins: number;
  /** served in a row */
  streak: number;
  served: number;
  missed: number;
  burnt: number;
  news: KitchenNews | null;
  over: boolean;
}

export type KitchenAct =
  | { t: 'take'; ing: Ing }
  | { t: 'chop' }
  | { t: 'toss' }
  | { t: 'add'; i: number }
  | { t: 'cook' }
  | { t: 'stir' }
  | { t: 'serve' }
  | { t: 'bin' }
  | { t: 'douse' };

const rand = (seed: number) => {
  const next = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
  return { next, r: next / 4294967296 };
};

/** same ingredients, in any order */
export const sameDish = (a: Ing[], b: Ing[]) => a.length === b.length && [...a].sort().join() === [...b].sort().join();
/** can this pot still become that dish? */
export const fitsDish = (pot: Ing[], dish: DishId) => {
  const left = [...DISHES[dish].needs];
  for (const i of pot) {
    const k = left.indexOf(i);
    if (k < 0) return false;
    left.splice(k, 1);
  }
  return true;
};
export const potState = (s: KitchenState, now: number): 'empty' | 'filling' | 'cooking' | 'done' | 'burning' => {
  if (s.cookStart === null) return s.pot.length ? 'filling' : 'empty';
  const t = now - s.cookStart;
  if (t < COOK_MS) return 'cooking';
  return t < COOK_MS + BURN_MS * 0.6 ? 'done' : 'burning';
};

function newOrder(s: KitchenState, now: number, easy: boolean): KitchenState {
  const { next, r } = rand(s.seed);
  const { menu, patience } = shiftOf(s.shift);
  const list = easy ? menu.slice(0, 2) : menu;
  const dish = list[Math.floor(r * list.length) % list.length];
  return { ...s, seed: next, nextId: s.nextId + 1, orders: [...s.orders, { id: s.nextId, dish, at: now, until: now + patience }] };
}

/** what an order pays, going out now, as the `streak`th in a row */
export function payFor(o: Order, streak: number, now: number): number {
  const left = Math.max(0, Math.min(1, (o.until - now) / (o.until - o.at)));
  return DISHES[o.dish].needs.length * PRICE + Math.floor(left * TIP_MAX) + Math.min(streak - 1, STREAK_MAX) * STREAK_PAY;
}

/** what the orders still need, less what's chopped, on the board or in the pot (the demo partner uses it) */
export function stillNeeded(s: KitchenState): Ing[] {
  const need: Ing[] = s.orders.flatMap((o) => DISHES[o.dish].needs);
  for (const have of [...s.pass, ...s.pot, ...(s.board ? [s.board.ing] : [])]) {
    const k = need.indexOf(have);
    if (k >= 0) need.splice(k, 1);
  }
  return need;
}

export const KITCHEN: LiveDef<KitchenState, KitchenAct> = {
  // (`opt` is the shift's number; without one, the first)
  init: (rng, now, opt) => {
    const shift = Math.max(1, Math.min(SHIFTS.length, Math.floor(Number(opt)) || 1));
    const startAt = now + COUNTDOWN_MS;
    const chop: Seat = rng() < 0.5 ? 'a' : 'b';
    let s: KitchenState = {
      roles: { chop, cook: chop === 'a' ? 'b' : 'a' },
      shift,
      startAt,
      endsAt: startAt + SHIFT_MS,
      orders: [],
      nextOrderAt: startAt + shiftOf(shift).gap[0],
      nextId: 1,
      seed: Math.floor(rng() * 4294967296) >>> 0,
      board: null,
      pass: [],
      pot: [],
      cookStart: null,
      fire: 0,
      coins: 0,
      streak: 0,
      served: 0,
      missed: 0,
      burnt: 0,
      news: null,
      over: false,
    };
    s = newOrder(s, startAt, true);
    s = newOrder(s, startAt, true);
    return s;
  },
  act: (s, seat, a, now) => {
    if (s.over || !a || now >= s.endsAt) return s;
    // a fire: either of you can put it out
    if (a.t === 'douse') {
      if (s.fire <= 0) return s;
      return s.fire > 1 ? { ...s, fire: s.fire - 1 } : { ...s, fire: 0, news: { kind: 'out', at: now } };
    }
    if (seat === s.roles.chop) {
      if (a.t === 'take' && !s.board && (INGS as string[]).includes(a.ing)) return { ...s, board: { ing: a.ing, chops: 0 } };
      if (a.t === 'toss' && s.board) return { ...s, board: null };
      if (a.t === 'chop' && s.board && s.board.chops < CHOPS) {
        const chops = s.board.chops + 1;
        if (chops >= CHOPS && s.pass.length < PASS_MAX) return { ...s, board: null, pass: [...s.pass, s.board.ing] };
        return { ...s, board: { ...s.board, chops } };
      }
      return s;
    }
    // the cook (nothing cooks while the stove's on fire)
    if (s.fire > 0) return s;
    if (a.t === 'add') {
      if (s.cookStart !== null || s.pot.length >= POT_MAX || !Number.isInteger(a.i) || a.i < 0 || a.i >= s.pass.length) return s;
      const pass = [...s.pass];
      const [ing] = pass.splice(a.i, 1);
      return { ...s, pass, pot: [...s.pot, ing] };
    }
    if (a.t === 'cook' && s.cookStart === null && s.pot.length) return { ...s, cookStart: now };
    if (a.t === 'stir' && s.cookStart !== null && now - s.cookStart < COOK_MS) return { ...s, cookStart: Math.max(s.cookStart - STIR_MS, now - COOK_MS) };
    if (a.t === 'bin' && (s.pot.length || s.cookStart !== null)) return { ...s, pot: [], cookStart: null };
    if (a.t === 'serve' && s.cookStart !== null && now - s.cookStart >= COOK_MS) {
      const o = s.orders.find((x) => sameDish(DISHES[x.dish].needs, s.pot));
      if (!o) return { ...s, pot: [], cookStart: null, streak: 0, news: { kind: 'wrong', at: now } };
      const coins = payFor(o, s.streak + 1, now);
      return { ...s, pot: [], cookStart: null, coins: s.coins + coins, streak: s.streak + 1, served: s.served + 1, orders: s.orders.filter((x) => x.id !== o.id), news: { kind: 'served', at: now, dish: o.dish, coins } };
    }
    return s;
  },
  tick: (s, now) => {
    if (s.over || now < s.startAt) return s;
    if (now >= s.endsAt) return { ...s, over: true };
    let n = s;
    // a pot left on the stove catches fire
    if (n.cookStart !== null && now - n.cookStart >= COOK_MS + BURN_MS) n = { ...n, pot: [], cookStart: null, fire: FIRE_TAPS, streak: 0, burnt: n.burnt + 1, news: { kind: 'burnt', at: now } };
    // customers who gave up
    const late = n.orders.filter((o) => o.until <= now);
    if (late.length) n = { ...n, orders: n.orders.filter((o) => o.until > now), missed: n.missed + late.length, streak: 0, news: { kind: 'missed', at: now, dish: late[0].dish } };
    // new orders, more often as the shift goes on
    if (now >= n.nextOrderAt) {
      const k = Math.min(1, (now - n.startAt) / SHIFT_MS);
      const g = shiftOf(n.shift).gap;
      const gap = g[0] + (g[1] - g[0]) * k;
      n = n.orders.length < MAX_ORDERS ? newOrder(n, now, n.served + n.missed < 1) : n;
      n = { ...n, nextOrderAt: now + gap };
    }
    // something chopped, waiting for room on the pass
    if (n.board && n.board.chops >= CHOPS && n.pass.length < PASS_MAX) n = { ...n, board: null, pass: [...n.pass, n.board.ing] };
    return n;
  },
  result: (s) => {
    if (!s.over) return null;
    const line = `served ${s.served} ${s.served === 1 ? 'order' : 'orders'} together and made ${s.coins} coins`;
    return { winner: 'draw', line, score: { a: s.served, b: s.served } };
  },
  // the demo room's partner plays whichever job they were given
  bot: (s, seat, now) => {
    if (s.over || now < s.startAt) return null;
    if (s.fire > 0) return { t: 'douse' };
    if (seat === s.roles.chop) {
      if (s.board) return s.board.chops < CHOPS ? { t: 'chop' } : null;
      if (s.pass.length >= PASS_MAX) return null;
      const need = stillNeeded(s);
      const ing = need[0] || (s.orders[0] ? DISHES[s.orders[0].dish].needs[0] : null);
      return ing ? { t: 'take', ing } : null;
    }
    const pot = potState(s, now);
    if (pot === 'done' || pot === 'burning') return { t: 'serve' };
    if (pot === 'cooking') return { t: 'stir' };
    const fits = s.orders.filter((o) => fitsDish(s.pot, o.dish));
    if (!fits.length) return s.pot.length ? { t: 'bin' } : null;
    if (fits.some((o) => sameDish(s.pot, DISHES[o.dish].needs))) return { t: 'cook' };
    // add something from the pass that one of those orders still needs
    for (const o of fits) {
      const want = [...DISHES[o.dish].needs];
      for (const i of s.pot) want.splice(want.indexOf(i), 1);
      const i = s.pass.findIndex((x) => want.includes(x));
      if (i >= 0) return { t: 'add', i };
    }
    // the pass is full of things nobody wants: clear some of it through the pot
    if (s.pass.length >= PASS_MAX && s.pot.length < POT_MAX) return { t: 'add', i: 0 };
    return null;
  },
  botMs: 480,
  tickMs: 200,
  phase: (s) => (s.over ? 'over' : 'shift'),
};
