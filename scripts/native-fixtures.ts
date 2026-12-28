// Works out a few thousand answers with the website's letters engine (which cards on which day, streaks,
// scores, the 30 days), for the iPhone app's tests to check its own engine against. Both apps must agree
// exactly, or partners on a phone and a laptop would get different letters.
//   npx esbuild scripts/native-fixtures.ts --bundle --platform=node --outfile=/tmp/fx.cjs && node /tmp/fx.cjs out.json
import { writeFileSync } from 'node:fs';
import { addDays, cardsFor, emptyLetters, hashStr, journeyInfo, journeyChapter, rng, streakInfo, weekday, weekStart, type LetterKind, type LettersState } from '../src/letters/engine';
import { cardsOf, demoLetters, isAnswered, sameAnswer, scoreDay } from '../src/letters/cards';
import type { GameKind, Match, Seat } from '../src/games/types';
import * as play from '../src/games/registry';
import { botColumn } from '../src/games/fireflies';
import { noughtsBot } from '../src/games/noughts';
import { botEdge } from '../src/games/fence';
import { botLantern } from '../src/games/lanterns';
import { botShot, randomFleet } from '../src/games/boats';
import { type LudoState, botToken, rollD6 } from '../src/games/ludo';
import { type ChessState, botMove } from '../src/games/chess';
import { type CarromState, botShot as carromBot, simulate as carromSim } from '../src/games/carrom';
import { TUG } from '../src/games/tug';
import { RPS } from '../src/games/rps';
import { QUICK } from '../src/games/quickdraw';
import { COUNTDOWN_MS, type LiveDef, seeded } from '../src/games/live/lobby';
import { DH, DW, OLD_DH, OLD_DW, WORDS, brushLine, brushSize, fillCells, fullCanvas, fullOps, judge, packCells, pickChoices } from '../src/games/doodle';
import { COASTERS } from '../src/games/coasters';
import gameMusic from '../src/music/games.json';
import { KITCHEN, SHIFTS, newestShift, payFor } from '../src/games/kitchen';
import { CLEAR_MS, FLOORS, floorAt, stepClimber, tideAt, tiedEnv, tiedRules, type TiedAct, type TiedOptions, type TiedState } from '../src/games/tied';
import { CH, CW, STEP, TILE, crumbled, critterAt, gatesOpen, moverOut, spawnBody, stepBody, tileKey, type Body, type Item, type Other, type StepOut } from '../src/games/platform';
import { RULES as TRAP_RULES, ROUNDS as TRAP_ROUNDS, botAt, canTrap, courseAt, edgeAt, trapOver, trapRules, type TrapAct, type TrapKind, type TrapState, type Trap } from '../src/games/trapSwap';
import { TRAP_COURSES } from '../src/games/trapCourses';
import { TRUST_RULES, dropped, inFakeDoor, seerOf, trustLevel, trustNextFrom, trustOver, trustRules, trustSprung, trustTouch, type TrustAct, type TrustPos, type TrustState } from '../src/games/trustFall';
import { TRUST_LEVELS } from '../src/games/trustLevels';
import { ROOMS } from '../src/escape/rooms';
import { Scene } from '../src/escape/scene';
import { RECORD_MS, shelf, startFor, whereAt } from '../src/music/records';
import { parseYouTubeId, parseYouTubeStart } from '../src/watch/youtubeLink';
import { renderWatchRoom, type WatchState } from '../src/pixel/watchRoom';
import { renderRoom, type RoomState } from '../src/pixel/room';
import { START_DECOR } from '../src/decor/catalogue';
import { TOUCHES } from '../src/together/moods';
import { fireOf, type CouchState } from '../src/couch';
import { daysLeft, normalizeVisit, visitLine } from '../src/together/visit';
import { christmasSeason } from '../src/season';
import { continueTapes, demoStreamShows, resumeAt, resumeUrl, tapeAgo, tapeClock, tapeLeft, tapePlatform, tapeService, tapeShare, tapeSprite, tapeTitle, tapeWho, youTubeTapePatch } from '../src/watch/tapes';
import { PET_ACTS, carePatch, demoPet, missingDays, normalizePet, petLevel, petLevelUp, petLine, petReaction, petView, petCareState } from '../src/together/pet';
import { SNAP_PROMPTS, normalizeSnap, snapPrompt, snapStage } from '../src/together/snap';
import { type RecapInput, monthRecap, recapMonth } from '../src/together/recap';
import { aheadLine, apartKm, apartLabel, distanceKm, normalizeWhere } from '../src/together/where';
import { BUCKET_IDEAS, bucketOverflow, bucketView, cleanText, normalizeBucket, plannedLine } from '../src/together/bucket';
import { normalizeVoice, peaksFrom, unheardVoice, voiceLength } from '../src/together/voice';
import {
  BOARD_IDS,
  RANK_FIRST,
  RANK_SECOND,
  type RankName,
  bestsPatch,
  boardQuery,
  boardRows,
  demoBoards,
  escapePatch,
  normalizeBests,
  normalizeRanks,
  rankEntry,
  rankName,
  rankStage,
  suggestNames,
  valueText,
  weekOf,
} from '../src/together/ranks';
import { randomAvatar } from '../src/pixel/character';
import { renderCharacterBack } from '../src/pixel/characterBack';
import { DEMO_DOODLE, OLD_DOODLE_H, OLD_DOODLE_W, DOODLE_H, DOODLE_W, doodleArt, fullDoodle, smallDoodle } from '../src/together/board';

const r = rng(20261029);
const int = (n: number) => Math.floor(r() * n);
const pickOf = <T,>(xs: T[]) => xs[int(xs.length)];
const date = (from: number, span: number) => new Date(Date.UTC(2000, 0, 1) + (from + int(span)) * 86400000).toISOString().slice(0, 10);
const ID = 'abcdefghijklmnopqrstuvwxyz0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
const coupleId = () => {
  const k = int(4);
  if (k === 0) return 'space-demo';
  if (k === 1) return 'space-' + Array.from({ length: 12 }, () => ID[int(36)]).join('');
  if (k === 2) return Array.from({ length: 20 }, () => ID[int(ID.length)]).join('');
  return pickOf(['space-ü', 'space-😀-love', 'घर', 'space-ﬁ']) + int(1000);
};

// which cards on which day
const cards: Array<{ kind: LetterKind; coupleId: string; dateKey: string; startKey: string; heat: number; ids: string[] }> = [];
for (let i = 0; i < 1500; i++) {
  const kind = pickOf<LetterKind>(['daily', 'daily', 'daily', 'afterDark', 'afterDark', 'journey']);
  const startKey = date(8000, 3000);
  // mostly after the start, sometimes long after (cards cycle), sometimes before
  const dateKey = i % 10 === 0 ? date(7000, 2000) : addDays(startKey, int(i % 7 === 0 ? 3000 : 400));
  const key = kind === 'journey' ? pickOf(['j01', 'j05', 'j17', 'j30', 'j31', 'j00', '2026-10-29', `j${String(1 + int(30)).padStart(2, '0')}`]) : dateKey;
  const heat = 1 + int(2);
  const id = coupleId();
  cards.push({ kind, coupleId: id, dateKey: key, startKey, heat, ids: cardsFor(kind, id, key, startKey, heat) });
}

// dates
const days = Array.from({ length: 400 }, (_, i) => {
  const k = i < 6 ? ['2024-02-29', '1999-12-31', '2000-03-01', '1970-01-01', '2100-02-28', '2026-10-29'][i] : date(-12000, 40000);
  const n = int(800) - 400;
  return { key: k, n, added: addDays(k, n), weekday: weekday(k), weekStart: weekStart(k) };
});

const hashes = ['', 'a', 'space-demo:tot', 'space-😀:open', 'घर:lk', 'x'.repeat(300)].map((s) => ({ s, h: hashStr(s) }));
const rngSeq = [0, 1, 123456789, 4294967295].map((seed) => {
  const g = rng(seed);
  return { seed, xs: Array.from({ length: 8 }, () => g()) };
});

// streaks
const today0 = '2026-10-29';
const streaks: Array<{ today: string; sinceKey?: string; revealed: string[]; unopened: string[]; repairs: string[]; out: unknown }> = [];
for (let i = 0; i < 300; i++) {
  const today = addDays(today0, int(60) - 30);
  const revealed: string[] = [];
  const unopened: string[] = [];
  const density = r();
  for (let back = 0; back < 40; back++) {
    const k = addDays(today, -back);
    const x = r();
    if (x < density) revealed.push(k);
    else if (x < density + 0.1) unopened.push(k);
  }
  const repairs = Array.from({ length: int(3) }, () => addDays(today, -int(20)));
  const sinceKey = r() < 0.4 ? undefined : addDays(today, -int(25));
  const st: LettersState = emptyLetters();
  for (const k of revealed) st.daily[k] = { dateKey: k, cardIds: [], by: {}, revealedAt: k + 'T21:00:00' };
  for (const k of unopened) st.daily[k] = { dateKey: k, cardIds: [], by: {} };
  st.repairs = repairs;
  streaks.push({ today, sinceKey, revealed, unopened, repairs, out: streakInfo(st, today, sinceKey) });
}

// scores and the 30 days, from the demo room's made-up history (and some random answers)
const demo: Array<{ today: string; state: LettersState; me: string; them: string; scores: Record<string, unknown>; journey: unknown; answered: Record<string, boolean[]> }> = [];
for (let i = 0; i < 25; i++) {
  const today = addDays(today0, int(400) - 200);
  const id = coupleId();
  const start = addDays(today, -int(300));
  const st = demoLetters(id, start, 'ua', 'ub', today);
  if (i % 3 === 0) st.journeyStart = undefined;
  const scores: Record<string, unknown> = {};
  const answered: Record<string, boolean[]> = {};
  for (const [k, d] of Object.entries(st.daily)) {
    scores[k] = scoreDay(d, 'ua', 'ub');
    answered[k] = cardsOf(d.cardIds).flatMap((c) => [isAnswered(c, d.by.ua?.cards[c.id]), isAnswered(c, d.by.ub?.cards[c.id])]);
  }
  for (const [k, d] of Object.entries(st.journey)) scores[k] = scoreDay(d, 'ub', 'ua');
  demo.push({ today, state: st, me: i % 2 ? 'ua' : 'ub', them: i % 2 ? 'ub' : 'ua', scores, journey: journeyInfo(st, i % 2 ? 'ua' : 'ub', today), answered });
}
const same = cardsOf(['tot-3', 'lk-7', 'open-2', 'know-9']).map((c) => [sameAnswer(c, { pick: 0 }, { pick: 0 }), sameAnswer(c, { pick: 0 }, { pick: 1 })]);
const chapters = Array.from({ length: 32 }, (_, i) => {
  const c = journeyChapter(i);
  return { n: i, index: c.index, dayInChapter: c.dayInChapter, last: c.last };
});

// the games you take turns at: whole games between two of the demo room's partners, every move written down
// (with the random numbers each pick was made from), so the iPhone's rules and partner can be checked move by move
// (`exact`: carrom's numbers as text too, since some JSON readers are a hair off on the last digit)
const games: Array<{ kind: GameKind; seat: Seat; seed: number; arg: unknown; before: Match; after: Match; exact?: Record<string, string | string[]> }> = [];
const starters: Record<string, (s: Seat) => Match> = {
  fireflies: (s) => play.newFireflies(s),
  noughts: (s) => play.newNoughts(s),
  fence: (s) => play.newFence(s),
  lanterns: (s) => play.newLanterns(s),
  boats: (s) => play.newBoats(s),
};
for (const kind of Object.keys(starters) as GameKind[]) {
  for (let g = 0; g < 8; g++) {
    let m: Match = { ...starters[kind](g % 2 ? 'b' : 'a'), id: `mtest${g}`, startedAt: 0, updatedAt: 0 };
    // (half of them the way older apps play: marks that stay, and a guess each)
    if (g >= 4) {
      const { fade: _f, order: _o, n: _n, again: _a, ...old } = m.state as Record<string, unknown>;
      m = { ...m, state: old };
    }
    for (let step = 0; step < 400 && m.status !== 'over'; step++) {
      const seed = int(2 ** 31);
      const r = rng(seed);
      // eslint-disable-next-line @typescript-eslint/no-explicit-any
      const st = m.state as any;
      let seat: Seat;
      let arg: unknown;
      let after: Match | null;
      if (kind === 'boats' && m.status === 'setup') {
        seat = st.fleets.a ? 'b' : 'a';
        arg = randomFleet(r);
        // eslint-disable-next-line @typescript-eslint/no-explicit-any
        after = play.boatsReady(m as any, seat, arg as any);
      } else {
        seat = m.turn as Seat;
        // eslint-disable-next-line @typescript-eslint/no-explicit-any
        const mm = m as any;
        if (kind === 'fireflies') after = play.fireflyMove(mm, seat, (arg = botColumn(st.board, seat, r)) as number);
        else if (kind === 'noughts') after = play.noughtsMove(mm, seat, (arg = noughtsBot(st, seat, r)) as number);
        else if (kind === 'fence') after = play.fenceMove(mm, seat, (arg = botEdge(st, seat, r)) as number);
        else if (kind === 'lanterns') after = play.lanternMove(mm, seat, (arg = botLantern(st.board, seat, r)) as number);
        else after = play.boatsShot(mm, seat, (arg = botShot(st, seat, r)) as number);
      }
      if (!after) throw new Error(`no move in ${kind}`);
      games.push({ kind, seat, seed, arg, before: m, after });
      m = after;
    }
  }
}

// Ludo: whole games (two quick, two full), every roll and every move written down
for (let g = 0; g < 4; g++) {
  let m: Match = { ...play.newLudo(g % 2 ? 'b' : 'a', undefined, g < 2 ? 2 : 4), id: `mludo${g}`, startedAt: 0, updatedAt: 0 };
  for (let step = 0; step < 4000 && m.status !== 'over'; step++) {
    const seed = int(2 ** 31);
    const r = rng(seed);
    const st = m.state as LudoState;
    const seat = m.turn as Seat;
    let arg: number;
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const mm = m as any;
    const after: Match | null = st.phase === 'roll' ? play.ludoRoll(mm, seat, (arg = rollD6(r))) : play.ludoMove(mm, seat, (arg = botToken(st, seat, r)));
    if (!after) throw new Error('no move in ludo');
    games.push({ kind: 'ludo', seat, seed, arg, before: m, after });
    m = after;
  }
  if (m.status !== 'over') throw new Error('a game of ludo that never ended');
}

// Chess: whole games between two of the demo room's partners (up to 300 moves), every move written down
for (let g = 0; g < 6; g++) {
  let m: Match = { ...play.newChess(g % 2 ? 'b' : 'a'), id: `mchess${g}`, startedAt: 0, updatedAt: 0 };
  for (let step = 0; step < 300 && m.status !== 'over'; step++) {
    const seed = int(2 ** 31);
    const r = rng(seed);
    const seat = m.turn as Seat;
    const arg = botMove(m.state as ChessState, r);
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const after = play.chessMove(m as any, seat, arg);
    if (!after) throw new Error('no move in chess');
    games.push({ kind: 'chess', seat, seed, arg, before: m, after });
    m = after;
  }
}

// Carrom: the shots of two games (where each one was taken from and how), and what came of them; plus a few
// shots played out frame by frame, to check the physics move for move
const carromFrames: Array<Record<string, unknown>> = [];
for (let g = 0; g < 2; g++) {
  let m: Match = { ...play.newCarrom(g % 2 ? 'b' : 'a'), id: `mcarrom${g}`, startedAt: 0, updatedAt: 0 };
  const r = rng(77 + g);
  for (let step = 0; step < 40 && m.status !== 'over'; step++) {
    const seat = m.turn as Seat;
    const st = m.state as CarromState;
    const s = carromBot(st, seat, r);
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const after = play.carromShot(m as any, seat, s.x, s.dx, s.dy, s.power);
    if (!after) throw new Error('no shot in carrom');
    const as = after.state as CarromState;
    const exact = { bx: st.xs.map(String), by: st.ys.map(String), ax: as.xs.map(String), ay: as.ys.map(String), x: String(s.x), dx: String(s.dx), dy: String(s.dy), power: String(s.power) };
    games.push({ kind: 'carrom', seat, seed: 0, arg: s, before: m, after, exact });
    if (step < 3 && g === 0) {
      const sim = carromSim(st.xs, st.ys, seat, s.x, s.dx, s.dy, s.power, 4);
      carromFrames.push({ ...exact, seat, steps: sim.steps, frames: sim.frames.filter((_, i) => i % 6 === 0).map((f) => f.map(String)) });
    }
    m = after;
  }
}

// the live games: whole games between two of the demo room's partners as the host runs them (time passing in
// small steps, each partner asked for a move every so often), with Math.random made repeatable, so the iPhone's
// rules can be checked step by step
type LiveStep = { t: number; op: 'init' | 'tick' | 'act'; seat?: Seat; a?: unknown; changed?: boolean; s: unknown };
const live: Array<{ kind: string; seed: number; start: number; rule?: string; steps: LiveStep[]; result: unknown }> = [];
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const liveDefs: Record<string, LiveDef<any, any>> = { tug: TUG, rps: RPS, quickdraw: QUICK, kitchen: KITCHEN };
const SET_TO: Record<string, string[]> = {
  tug: ['final', 'final', 'short', 'short', 'sprint', 'sprint'],
  rps: ['quick', 'quick', 'banned', 'banned', 'quickest', 'quickest'],
  quickdraw: ['fake', 'fake', 'fuse', 'fuse', 'five', 'five'],
  kitchen: SHIFTS.map((_, i) => String(i + 1)),
};
const realRandom = Math.random;
for (const kind of Object.keys(liveDefs)) {
  const def = liveDefs[kind];
  // six plain games, then two by each of the house rules older apps still start games with (Kitchen Rush: a game on
  // each of its shifts)
  const rules = [...Array(6).fill(undefined), ...(SET_TO[kind] || [])] as Array<string | undefined>;
  for (let g = 0; g < rules.length; g++) {
    const rule = rules[g];
    const seed = int(2 ** 31);
    Math.random = rng(seed ^ 0x5bd1e995);
    const start = 1_790_000_000_000 + g * 1000;
    let s = def.init(seeded(seed), start, rule);
    const steps: LiveStep[] = [{ t: start, op: 'init', s }];
    const begin = start + COUNTDOWN_MS;
    let res = null;
    for (let t = begin; t < begin + 180_000 && !res; t += 5) {
      const el = t - begin;
      if (def.tick && el % (def.tickMs || 100) === 0) {
        const n = def.tick(s, t);
        if (n !== s) steps.push({ t, op: 'tick', s: (s = n) });
        res = def.result(s);
        if (res) break;
      }
      if (def.bot && el % (def.botMs || 400) === 0) {
        for (const seat of ['a', 'b'] as Seat[]) {
          const a = def.bot(s, seat, t);
          if (a === null || a === undefined) continue;
          const n = def.act(s, seat, a, t);
          steps.push({ t, op: 'act', seat, a, changed: n !== s, s: n });
          s = n;
          res = def.result(s);
          if (res) break;
        }
      }
    }
    Math.random = realRandom;
    live.push({ kind, seed, start, ...(rule ? { rule } : {}), steps: JSON.parse(JSON.stringify(steps)), result: res });
  }
}

// Doodle Guess: how guesses are judged, the brush, the paint bucket, the words offered, and whole games
// between two of the demo room's partners (with Math.random and the clock made repeatable)
const typo = (w: string) => {
  const i = int(w.length);
  const k = int(3);
  const ch = 'abcdefghijklmnopqrstuvwxyz'[int(26)];
  return k === 0 ? w.slice(0, i) + w.slice(i + 1) : k === 1 ? w.slice(0, i) + ch + w.slice(i) : w.slice(0, i) + ch + w.slice(i + 1);
};
const judges: Array<[string, string, string]> = [];
for (let i = 0; i < 1500; i++) {
  const w = pickOf(WORDS);
  const k = int(12);
  const g =
    k === 0 ? w
    : k === 1 ? w + 's'
    : k === 2 ? w + 'es'
    : k === 3 ? w.toUpperCase() + '!'
    : k === 4 ? `the ${w}`
    : k === 5 ? `  A ${w}  `
    : k === 6 ? typo(w)
    : k === 7 ? typo(typo(w))
    : k === 8 ? w.slice(0, 1 + int(w.length))
    : k === 9 ? pickOf(WORDS)
    : k === 10 ? pickOf(['', '   ', 'the', 'an a', 'Café', 'naïve', '😀 cat', 'ice-cream', 'icecream', 'the end', 'thermos', 'another'])
    : `${pickOf(WORDS)} ${w}`;
  judges.push([g, w, judge(g, w)]);
}
const brushes = Array.from({ length: 400 }, () => {
  const a = [int(DW + 10) - 5, int(DH + 10) - 5, int(DW + 10) - 5, int(DH + 10) - 5, 1 + int(6)];
  return [...a, brushLine(a[0], a[1], a[2], a[3], a[4])];
});
const fills = Array.from({ length: 60 }, () => {
  const cols = ['.', 'k', 'r', 'y'];
  let p = '';
  for (let i = 0; i < DW * DH; i++) p += i % DW === 0 || int(5) === 0 ? pickOf(cols) : p[i - 1];
  const start = int(DW * DH);
  return [p, start, fillCells(p, start)];
});
// drawings and ink from older apps, on the first, coarser page, made today's size; and the brush sizes offered
const olds = Array.from({ length: 30 }, (_, k) => {
  const cols = ['.', 'k', 'r', 'y', 'w'];
  let p = '';
  for (let i = 0; i < OLD_DW * OLD_DH; i++) p += int(4) === 0 ? pickOf(cols) : p[i - 1] || '.';
  // (now and then one that isn't a page at all)
  const px = k === 0 ? p.slice(1) : k === 1 ? '.'.repeat(DW * DH) : p;
  const ops = Array.from({ length: 1 + int(3) }, () =>
    int(5) === 0 ? { c: pickOf(cols), s: '*' } : { c: pickOf(cols), s: packCells(Array.from({ length: 1 + int(20) }, () => int(OLD_DW * OLD_DH + 3) - 1)) }
  );
  const g = pickOf([undefined, OLD_DW, DW]);
  return { px, full: fullCanvas(px), ops, g: g ?? null, fullOps: fullOps(ops, g) };
});
const sizes = [1, 2, 3].map((pick) => [pick, brushSize(pick, false), brushSize(pick, true)]);
const choices = Array.from({ length: 200 }, () => {
  const seed = int(2 ** 31);
  const avoid = Array.from({ length: int(6) }, () => pickOf(WORDS));
  return [seed, avoid, pickChoices(rng(seed), avoid)];
});
const doodles: Array<{ seat: Seat; seed: number; now: number; before: Match; after: Match }> = [];
const realNow = Date.now;
for (let g = 0; g < 12; g++) {
  let t = 1_790_000_000_000 + g * 3_600_000;
  Date.now = () => t;
  let m: Match = { ...play.newDoodle(g % 2 ? 'b' : 'a', g), id: `mdoodle${g}` };
  for (let step = 0; step < 400 && m.status !== 'over'; step++) {
    const seat = (['a', 'b'] as Seat[]).find((s) => play.botTurn(m, s));
    if (!seat) throw new Error('nobody to move in doodle');
    t += 1000 + int(20000);
    const seed = int(2 ** 31);
    Math.random = rng(seed);
    const after = play.botAct(m, seat);
    Math.random = realRandom;
    if (!after) throw new Error(`no doodle move for ${seat} in ${(m.state as { phase: string }).phase}`);
    doodles.push({ seat, seed, now: t, before: m, after });
    m = { ...after, seq: m.seq + 1, updatedAt: t, updatedBy: seat };
  }
}
Date.now = realNow;

// Coasters: the host's steps between two of the demo room's partners (every touch, a sample of the ticks), so the
// iPhone's table can be checked against the website's, step by step
type CoasterStep = { op: 'tick' | 'act'; now: number; seat?: Seat; a?: unknown; before: unknown; after: unknown };
const coasterSteps: CoasterStep[] = [];
// (three plain games, then one by each house rule)
for (const [g, rule] of ([undefined, undefined, undefined, 'big', 'turbo', 'sudden'] as Array<string | undefined>).entries()) {
  const seed = int(2 ** 31);
  const start = 1_790_000_000_000 + g * 100_000;
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  let s: any = COASTERS.init(seeded(seed), start, rule);
  const begin = start + COUNTDOWN_MS;
  let ticks = 0;
  for (let t = begin; t < begin + (rule ? 30_000 : 60_000) && !COASTERS.result(s); t += 2) {
    const el = t - begin;
    if (el % 16 === 0) {
      const n = COASTERS.tick!(s, t);
      if (ticks++ % 5 === 0 || n.score.a + n.score.b !== s.score.a + s.score.b) coasterSteps.push({ op: 'tick', now: t, before: s, after: n });
      s = n;
      if (COASTERS.result(s)) break;
    }
    if (el % 90 === 0) {
      for (const seat of ['a', 'b'] as Seat[]) {
        const a = COASTERS.bot!(s, seat, t);
        if (!a) continue;
        const n = COASTERS.act(s, seat, a, t);
        coasterSteps.push({ op: 'act', now: t, seat, a, before: s, after: n === s ? null : n });
        s = n;
      }
    }
  }
}
// and some shots at an open goal (the bots above defend too well to score), up to the goal and the serve after
for (const [x, y, vx, vy] of [[40, 140, 10, 200], [60, 25, -20, -230], [30, 120, 60, 240], [52, 100, 0, 90]]) {
  const start = 1_790_100_000_000 + x * 1000;
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  let s: any = COASTERS.init(seeded(x), start);
  s = { ...s, serveAt: start, puck: { x, y, vx, vy }, mal: { a: { x: 90, y: 150, vx: 0, vy: 0, tx: 90, ty: 150 }, b: { x: 10, y: 10, vx: 0, vy: 0, tx: 10, ty: 10 } }, score: { a: 6, b: 6 } };
  for (let t = start + 16, k = 0; k < 120 && !COASTERS.result(s); t += 16, k++) {
    const n = COASTERS.tick!(s, t);
    coasterSteps.push({ op: 'tick', now: t, before: s, after: n });
    s = n;
  }
}

// every escape room, both halves, at every step and a few moments: a hash of the pixels (and which ones glow)
const fnv = (a: ArrayLike<number>, h: number) => {
  for (let i = 0; i < a.length; i++) h = Math.imul(h ^ a[i], 0x01000193) >>> 0;
  return h;
};
const escape: Array<{ room: string; side: string; step: number; t: number; hash: number }> = [];
for (const room of ROOMS)
  for (const side of ['a', 'b'] as const)
    for (let step = 0; step <= room.puzzles.length; step++)
      for (const t of [0, 0.73, 2.41, 7.9]) {
        const s = new Scene();
        s.reset();
        room.draw(s, side, step, t);
        escape.push({ room: room.id, side, step, t, hash: fnv(s.data, fnv(s.emit, 0x811c9dc5)) });
      }

// Kitchen Rush: the shifts, how stars open them, and what orders pay
const kitchen = {
  shifts: SHIFTS.map((x) => [x.name, x.menu, x.gap, x.patience, x.stars]),
  opens: [{}, { 1: 1 }, { 1: 3, 2: 2 }, { 2: 3 }, { 1: 1, 2: 1, 3: 1, 4: 1, 5: 1, 6: 1, 7: 1, 8: 1, 9: 1, 10: 3 }].map((x) => [x, newestShift(x as Record<string, number>)]),
  pays: [0, 1, 2, 5, 9].flatMap((streak) => [0, 9_999, 22_500, 45_000, 60_000].map((t) => [streak + 1, t, payFor({ id: 1, dish: 'stew', at: 0, until: 45_000 }, streak + 1, t)])),
};

// the record player: where the record is at any moment (from both sides of the start, and many times round),
// where each track starts, and reading YouTube links
const record: {
  where: Array<[number, string, number, string]>;
  starts: number[][];
  links: Array<[string, string | null, number]>;
  shelf: Array<{ id: string; title: string; artist: string; source: string; license: string; tracks: Array<[string, string, number]> }>;
  albums: Array<[string, number, string, number, string]>;
} = { where: [], starts: [], links: [], shelf: [], albums: [] };
{
  const r = rng(77);
  const base = 1_790_000_000_000;
  for (let i = 0; i < 400; i++) {
    const startedAt = base + Math.floor(r() * 4e9) - 2e9;
    const now = i % 7 === 0 ? startedAt + Math.floor(r() * 5) * RECORD_MS / 5 : base + Math.floor(r() * 4e9) - 2e9 + r();
    const w = whereAt(startedAt, now);
    // (fractions as text: JSON readers don't all turn a long number back into exactly the same double)
    record.where.push([startedAt, String(now), w.index, String(w.offset)]);
  }
  for (const i of [-7, -1, 0, 1, 2, 3, 4, 5, 6, 11]) record.starts.push([i, base + i, startFor(i, base + i)]);
  // the shelf's records (the same songs, in the same order and of the same lengths, on both), and where each one is
  for (const rec of shelf) {
    const c = rec.credit;
    record.shelf.push({ id: rec.id, title: rec.title, artist: c.artist, source: c.source, license: c.license, tracks: rec.tracks.map((t) => [t.slug, t.title, t.secs]) });
    const ms = rec.tracks.reduce((sum, t) => sum + t.secs * 1000, 0);
    for (let i = 0; i < 40; i++) {
      const startedAt = base + Math.floor(r() * 4e9) - 2e9;
      const now = i % 5 === 0 ? startedAt + Math.floor(r() * 7) * ms / 3 : base + Math.floor(r() * 4e9) - 2e9 + r();
      const w = whereAt(startedAt, now, rec.tracks);
      record.albums.push([rec.id, startedAt, String(now), w.index, String(w.offset)]);
    }
  }
  for (const l of [
    'dQw4w9WgXcQ', ' dQw4w9WgXcQ ', 'https://www.youtube.com/watch?v=dQw4w9WgXcQ', 'youtube.com/watch?v=dQw4w9WgXcQ&t=1m30s',
    'https://youtu.be/dQw4w9WgXcQ?t=42', 'https://youtu.be/dQw4w9WgXcQ?si=abc&t=2h3m4s', 'https://m.youtube.com/watch?v=dQw4w9WgXcQ&start=75',
    'https://music.youtube.com/watch?v=dQw4w9WgXcQ&list=RD', 'https://www.youtube.com/shorts/dQw4w9WgXcQ', 'https://www.youtube.com/embed/dQw4w9WgXcQ?start=9',
    'https://www.youtube.com/live/dQw4w9WgXcQ', 'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ', 'https://www.youtube.com/watch?v=short',
    'https://www.youtube.com/watch?v=&t=5', 'https://www.youtube.com/watch?t=5&v=dQw4w9WgXcQ', 'https://vimeo.com/123456', 'not a link',
    'https://youtu.be/dQw4w9WgXcQ?t=1m30', 'https://youtu.be/dQw4w9WgXcQ?t=30s1m', 'https://youtu.be/dQw4w9WgXcQ?t=&start=12',
    'https://youtu.be/dQw4w9WgXcQ?t=1h', 'https://youtu.be/dQw4w9WgXcQ?t=m', 'https://youtu.be/dQw4w9WgXcQ?t=007', 'https://youtu.be/abc',
    'https://www.youtube.com/playlist?list=PL123', 'https://WWW.YouTube.com/watch?v=dQw4w9WgXcQ', '',
  ])
    record.links.push([l, parseYouTubeId(l), parseYouTubeStart(l)]);
}

// the watch room (watching together, from behind the couch) and the characters seen from behind, as hashes of
// their pixels: every hair style, hat, extra and top, both seats, the TV idle, paused and playing, reactions
// at different ages, and karaoke's microphones
const looks = (() => {
  const base = { rendererVersion: 2, height: 'medium', skin: 'wheat', hairStyle: 'long', hairColor: 'cocoa', facialHair: 'none', top: 'sweater', topColor: 'sage', bottom: 'trousers', bottomColor: 'cream', shoes: 'socks', shoesColor: 'terracotta', glasses: 'none', hat: 'none', extra: 'none' };
  const v = (o: Record<string, string>) => ({ ...base, ...o });
  return [
    v({}),
    v({ hairStyle: 'tousled', hairColor: 'black', skin: 'caramel', height: 'tall', top: 'cardigan', topColor: 'terracotta', extra: 'hoops' }),
    v({ hairStyle: 'crop', hairColor: 'chestnut', skin: 'chestnut', top: 'hoodie', topColor: 'denim', hat: 'cap' }),
    v({ hairStyle: 'curls', hairColor: 'auburn', skin: 'porcelain', top: 'turtleneck', topColor: 'mustard', hat: 'beanie', extra: 'hoops' }),
    v({ hairStyle: 'bob', hairColor: 'honey', skin: 'peach', height: 'short', top: 'shirt', topColor: 'forest', hat: 'clip' }),
    v({ hairStyle: 'bun', hairColor: 'ash', skin: 'espresso', top: 'kurta', topColor: 'plum', extra: 'scarf' }),
    v({ hairStyle: 'braid', hairColor: 'lilac', skin: 'wheat', top: 'tee', topColor: 'rose', extra: 'headphones' }),
    v({ hairStyle: 'hijab', hairColor: 'forest', skin: 'caramel', top: 'sweater', topColor: 'cream' }),
    v({ hairStyle: 'buzz', hairColor: 'black', skin: 'chestnut', height: 'tall', top: 'hoodie', topColor: 'charcoal', hat: 'beanie', extra: 'headphones' }),
    v({ hairStyle: 'bald', hairColor: 'cocoa', skin: 'espresso', top: 'shirt', topColor: 'cocoa', extra: 'scarf' }),
    v({ hairStyle: 'hijab', hairColor: 'nope', skin: 'peach', height: 'short', top: 'cardigan', topColor: 'mustard', hat: 'beanie' }),
    // the sillier pieces, and the newer hair
    v({ hairStyle: 'afro', hairColor: 'black', skin: 'espresso', top: 'hoodie', topColor: 'coral', hat: 'party' }),
    v({ hairStyle: 'pigtails', hairColor: 'honey', skin: 'peach', height: 'short', top: 'tee', topColor: 'sky', hat: 'crown' }),
    v({ hairStyle: 'afro', hairColor: 'auburn', skin: 'caramel', height: 'tall', topColor: 'lilac', hat: 'bunny', extra: 'headphones' }),
    v({ hairStyle: 'tousled', hairColor: 'cocoa', top: 'shirt', topColor: 'sky', hat: 'propeller' }),
    v({ hairStyle: 'pigtails', hairColor: 'auburn', top: 'cardigan', topColor: 'rose', hat: 'flowers', extra: 'scarf' }),
    v({ hairStyle: 'bun', hairColor: 'ash', skin: 'chestnut', top: 'turtleneck', topColor: 'forest', hat: 'frog' }),
  ];
})();
const watch: { backs: Array<{ look: number; lean: number; bob: number; hash: number; headTop: number }>; scenes: Array<{ left: number; right: number; tv: string; t: number; reactions: Array<[string, string, number]>; singing: [boolean, boolean] | null; hash: number }> } = { backs: [], scenes: [] };
for (let i = 0; i < looks.length; i++)
  for (const [lean, bob] of [[0, 0], [1, 0], [-1, 1]]) {
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    const r = renderCharacterBack(looks[i] as any, { lean, bob });
    watch.backs.push({ look: i, lean, bob, hash: fnv(r.buf.data, 0x811c9dc5), headTop: r.headTop });
  }
{
  const now = 1_790_000_000_000;
  const pairs: Array<[number, number]> = [[0, 1], [2, 3], [4, 5], [6, 7], [8, 9], [10, -1], [-1, 3], [-1, -1], [1, 0]];
  let n = 0;
  for (const [l, r] of pairs)
    for (const tv of ['idle', 'paused', 'playing'] as const)
      for (const t of [0.4, 3.17]) {
        n++;
        const reactions: Array<[string, string, number]> = n % 3 === 0 ? [] : [['heart', 'left', now - 200], ['laugh', 'right', now - 900], ['star', 'left', now - 1500], ['cry', 'right', now - 2500], ['wow', 'right', now + 50]];
        const singing: [boolean, boolean] | null = n % 5 === 0 ? [true, n % 2 === 0] : null;
        const state: WatchState = {
          // eslint-disable-next-line @typescript-eslint/no-explicit-any
          left: { avatar: l >= 0 ? (looks[l] as any) : null },
          // eslint-disable-next-line @typescript-eslint/no-explicit-any
          right: { avatar: r >= 0 ? (looks[r] as any) : null },
          tv,
          reactions: reactions.map(([kind, seat, t0]) => ({ kind: kind as 'heart', seat: seat as 'left', t0 })),
          singing: singing ? { left: singing[0], right: singing[1] } : undefined,
        };
        const buf = renderWatchRoom(state, t, now);
        watch.scenes.push({ left: l, right: r, tv, t, reactions, singing, hash: fnv(buf.data, 0x811c9dc5) });
      }
}

// doodles on the wall: made today's size, shrunk for apps from before and for the frame over the couch
const wallDoodles: Array<{ px: string; full: string; small: string; art: string }> = [];
for (let k = 0; k < 24; k++) {
  const [w, h] = k % 3 ? [DOODLE_W, DOODLE_H] : [OLD_DOODLE_W, OLD_DOODLE_H];
  const a = new Array<string>(w * h).fill('0');
  // a few strokes and a few lone dots, in a few inks
  for (let n = 0, m = 3 + int(30); n < m; n++) {
    const ink = (1 + int(15)).toString(16);
    let x = int(w);
    let y = int(h);
    for (let t = 0, len = int(k % 2 ? 40 : 3); t < len; t++) {
      a[y * w + x] = ink;
      x = Math.max(0, Math.min(w - 1, x + int(3) - 1));
      y = Math.max(0, Math.min(h - 1, y + int(3) - 1));
    }
  }
  const px = a.join('');
  wallDoodles.push({ px, full: fullDoodle(px), small: smallDoodle(px), art: doodleArt(px, 'n', 'u').px });
}
wallDoodles.push({ px: DEMO_DOODLE, full: fullDoodle(DEMO_DOODLE), small: smallDoodle(DEMO_DOODLE), art: doodleArt(DEMO_DOODLE, 'n', 'u').px });

// the living room, as hashes of its pixels: the fire at every strength (with your logs on it, and poked), the two
// of you near and far, a few decors, a picture on the wall, touches, moods, and things hovered
type RoomScene = { left: number; right: number; leftStatus?: string; rightStatus?: string; t: number; hash?: number; [k: string]: unknown };
const roomScenes: RoomScene[] = [];
{
  const heart = { rows: ['.##.##.', '#h#####', '#######', '.#####.', '..###..', '...#...'], pal: { '#': '#d9534f', h: '#f3a19c' } };
  const five = { rows: ['y..y..y', '.y.y.y.', '..yyy..', 'yyywyyy', '..yyy..', '.y.y.y.', 'y..y..y'], pal: { y: '#d99a2b', w: '#fff1c9' } };
  const art = doodleArt(DEMO_DOODLE, 'n', 'u');
  const wallArt = { w: art.w, h: art.h, pal: art.pal, px: art.px };
  const scenes: RoomScene[] = [
    { left: 0, right: 1, t: 1.3 },
    { left: 1, right: 2, t: 2.7, letterUnread: true, music: true, gamesWaiting: true, hover: 'door', fire: 0.9, closeness: 0.5, decor: { wall: 'blush', view: 'rain', rug: 'kilim', couch: 'navy', pet: 'pug', painting: 'sea', plant: 'fern' } },
    { left: 3, right: 4, rightStatus: 'away', t: 5.1, closeness: 1, moodLeft: heart, wallNews: true, wallArt, decor: { wall: 'midnight', view: 'aurora', rug: 'braided', couch: 'plum', pet: 'corgi', painting: 'peaks', plant: 'cactus' } },
    { left: 5, right: 6, t: 7.9, closeness: 0.3, moodRight: heart, touch: { kind: 'hug', together: true, from: 'left', at: 6.9, glyph: heart } },
    { left: 7, right: -1, t: 3.3, hover: 'right', decor: { wall: 'clay', view: 'blossom', rug: 'moss', couch: 'mustard', pet: 'tuxedo', painting: 'us', plant: 'snake' } },
    { left: 8, right: 9, rightStatus: 'offline', t: 11.45, hover: 'board', letterUnread: true, heartAt: 10.5, closeness: 0.8, scooting: true, decor: { wall: 'gingham', view: 'summer', rug: 'diamond', couch: 'sage', pet: 'none', painting: 'shapes', plant: 'monstera' } },
    { left: 11, right: 12, t: 20.2, closeness: 0.2, touch: { kind: 'highfive', together: true, from: 'right', at: 19.4, glyph: five }, hover: 'music', music: true },
    { left: 13, right: 14, t: 1.3, bare: true, decor: { wall: 'forest', couch: 'plum' } },
    // the fire
    { left: 0, right: 1, t: 2.1, flame: 0 },
    { left: 0, right: 1, t: 4.4, flame: 0, fire: 1, logs: { left: true, right: false } },
    { left: 15, right: 16, t: 3.3, flame: 1, logs: { left: false, right: true }, wallArt },
    { left: 2, right: 3, t: 6.25, flame: 2, logs: { left: true, right: true }, hover: 'fire' },
    { left: 4, right: 5, t: 8.8, flame: 3, logs: { left: true, right: true }, closeness: 1 },
    { left: 6, right: -1, t: 12.05, flame: 3, fire: 1, hover: 'photo' },
    { left: 0, right: 1, t: 0.37, flame: 3, fire: 0.75, decor: { view: 'rain', wall: 'midnight' } },
    // the pet: waiting on you (a heart over it), fed and played with, cuddled and both been (hearts), every level
    { left: 0, right: 1, t: 1.3, petCare: { fed: true, played: true, cuddled: false, both: false, waiting: true, level: 0 } },
    { left: 2, right: 3, t: 2.3, petCare: { fed: true, played: true, cuddled: true, both: true, waiting: false, level: 2 }, decor: { pet: 'pug' } },
    { left: 4, right: 5, t: 3.65, closeness: 1, petCare: { fed: false, played: false, cuddled: true, both: true, waiting: false, level: 3 }, decor: { pet: 'tuxedo' } },
    { left: 6, right: 7, t: 6.1, petCare: { fed: true, played: false, cuddled: false, both: false, waiting: false, level: 4 }, decor: { pet: 'fox' } },
    { left: 8, right: 9, t: 9.42, petCare: { fed: true, played: true, cuddled: true, both: false, waiting: true, level: 1 }, decor: { pet: 'none' } },
    { left: 1, right: 0, t: 4.8, petCare: { fed: false, played: true, cuddled: false, both: true, waiting: false, level: 1 }, decor: { pet: 'bunny' }, bare: true },
    // Christmas: the tree, the lights and stockings, the wreath, snow whatever the view (not in the catalogue's pictures)
    { left: 0, right: 1, t: 2.35, christmas: true },
    { left: 3, right: 4, t: 5.55, christmas: true, closeness: 0.6, decor: { view: 'rain', plant: 'cactus', pet: 'pug' }, petCare: { fed: true, played: true, cuddled: true, both: true, waiting: false, level: 3 } },
    { left: 5, right: -1, t: 0.9, christmas: true, bare: true, decor: { view: 'aurora' } },
    // every touch its own way, from either side, apart and already snug, at moments through it (the room's clock
    // at moments the scenes above already use: the firelight's flicker isn't what's being checked here)
    ...TOUCHES.flatMap((d, k) =>
      // (none right on a moment something starts or stops, where a rounding error either side would tell)
      [0.13, 0.37, 0.61, 0.67, 0.81, 0.97, 1.21, 1.57, 1.91, 2.31, 2.73].map((age, i) => {
        const t = [7.9, 2.7, 5.1, 20.2, 11.45, 1.3, 3.3][(k + i) % 7];
        return {
          left: (k + i) % 16,
          right: (k + i + 5) % 16,
          t,
          closeness: i % 3 === 2 ? 1 : i % 3 === 1 ? 0.4 : 0,
          touch: { kind: d.id, together: d.together, from: i % 2 ? 'right' : 'left', at: t - age, glyph: { rows: d.rows, pal: d.pal } },
        };
      })
    ),
  ];
  const seat = (l: number, status = 'online') => (l >= 0 ? { avatar: looks[l], name: 'x', status } : { avatar: null, name: '', status: 'empty' });
  for (const sc of scenes) {
    const st = {
      left: seat(sc.left, sc.leftStatus),
      right: seat(sc.right, sc.rightStatus),
      letterUnread: !!sc.letterUnread,
      fire: sc.fire ?? 0.6,
      flame: sc.flame,
      logs: sc.logs,
      hover: sc.hover ?? null,
      closeness: sc.closeness ?? 0,
      scooting: !!sc.scooting,
      heartAt: sc.heartAt ?? -1,
      gamesWaiting: !!sc.gamesWaiting,
      music: !!sc.music,
      decor: { ...START_DECOR, ...(sc.decor as object) },
      bare: !!sc.bare,
      moods: { left: sc.moodLeft || null, right: sc.moodRight || null },
      touch: sc.touch || null,
      wallArt: sc.wallArt || null,
      wallNews: !!sc.wallNews,
      petCare: sc.petCare || null,
      christmas: !!sc.christmas,
    } as unknown as RoomState;
    roomScenes.push({ ...sc, hash: fnv(renderRoom(st, sc.t).data, 0x811c9dc5) });
  }
}

// how the fire burns: the days in a row you've both been here, seen from different days
const fires: Array<{ together: string[]; today: string; streak: number; level: number }> = [];
{
  const t0 = '2026-02-26';
  const runs: number[][] = [[], [0], [-1], [-2], [0, -1], [-1, -2, -3], [0, -1, -2], [-1, -2, -3, -4, -5, -6], [0, -1, -2, -3, -4, -5, -6], [-1, -2, -3, -4, -5, -6, -7, -9], [0, -2, -3, -4], [3, 2, 1, 0, -1], [-30, -29, -1, 0], [0, -1, -2, -3, -4, -5, -6, -7, -8, -9, -10, -11, -12, -13, -14, -15, -16, -17, -18, -19, -20, -21, -22, -23, -24, -25, -26, -27, -28, -29, -30, -31, -32, -33, -34, -35, -36, -37, -38, -39, -40]];
  for (const r of runs)
    for (const today of [t0, '2026-03-01', '2024-03-01', '2026-01-01']) {
      const c: CouchState = { seen: {}, together: r.map((n) => addDays(today, n)).sort(), shown: {} };
      fires.push({ together: c.together, today, ...fireOf(c, today) });
    }
}

// the next time you're together: what's kept, and the countdown to it, seen from different days
const visits: Array<{ raw: unknown; today: string; doc: unknown; days: number | null; line: string | null }> = [];
for (const raw of [
  null,
  { date: '2026-03-12', what: 'Goa', by: 'u1', at: 5 },
  { date: '2026-03-01', what: '' },
  { date: '2026-02-28', what: '  the wedding  ' },
  { date: '2026-3-1', what: 'bad date' },
  { date: 20260301, what: 'a number' },
  { date: '2027-01-01', what: 'a very long name for where we are going to be, longer than thirty' },
  { date: '2024-02-29', what: 'leap day' },
  { what: 'no date' },
])
  for (const today of ['2026-02-26', '2026-02-28', '2026-03-01', '2026-03-12', '2024-02-28', '2026-12-31']) {
    const v = normalizeVisit(raw);
    visits.push({ raw, today, doc: v, days: daysLeft(v, today), line: visitLine(v, today) });
  }

// the pet you both raise: what's kept, how it's doing seen by each of you on different days, the lines, and
// what looking after it writes
const pets: Array<{ raw: unknown; doc: unknown; cases: unknown[] }> = [];
{
  const now = Date.UTC(2026, 10, 18, 9, 30);
  const raws: unknown[] = [
    null,
    { care: 'x', days: [1, 2] },
    {
      care: {
        '2026-11-18': { a: { feed: now - 3600e3, play: 'yes', cuddle: true }, b: { cuddle: now - 60e3, nap: now }, '': { feed: now } },
        '2026-11-17': { a: { feed: now - 86400e3 }, b: { play: now - 86400e3 - 5, feed: 12 } },
        '2026-11-16': { b: { feed: now - 2 * 86400e3 } },
        '2026-11-3': { a: { feed: now } },
        '2026-10-30': { a: { feed: now - 19 * 86400e3 }, b: {} },
        '2026-11-12': 'nothing',
        '2026-11-11': { a: null },
      },
      days: { '2026-11-17': true, '2026-11-10': true, '2026-11-09': 'yes', '2026-11-08': false, '2026-11-07': 2, nope: true },
    },
    { care: { '2026-11-14': { a: { feed: now - 4 * 86400e3 } } }, days: { '2026-11-01': true } },
    { care: { '2026-11-18': { b: { feed: now - 7200e3, play: now - 7000e3 } } }, days: Object.fromEntries(Array.from({ length: 13 }, (_, i) => [addDays('2026-11-17', -i), true])) },
    { care: { '2026-11-18': { a: { play: now - 100 } } }, days: Object.fromEntries(Array.from({ length: 31 }, (_, i) => [addDays('2026-11-17', -i * 2), true])) },
    demoPet('2026-11-18', now, 'a', 'b'),
  ];
  for (const raw of raws) {
    const d = normalizePet(raw);
    const cases: unknown[] = [];
    for (const today of ['2026-11-18', '2026-11-19', '2026-11-22', '2026-12-05'])
      for (const [me, them] of [
        ['a', 'b'],
        ['b', 'a'],
        ['a', null],
      ] as const) {
        const v = petView(d, today, me, them);
        cases.push({
          today,
          me,
          them,
          view: v,
          care: petCareState(v),
          lines: [petLine(v, 'Biscuit', them ? 'Rohan' : null), petLine(v, 'your ginger cat', them ? 'Rohan' : null)],
          patches: PET_ACTS.map((a) => carePatch(d, today, me, them, a, now + 0.4)),
          missing: missingDays(d, me, them),
        });
      }
    pets.push({ raw, doc: d, cases });
  }
}
// Christmas: which days it's on
const seasons: Array<[string, boolean]> = [];
for (let i = -5; i < 48; i++) {
  const day = addDays('2026-11-25', i);
  seasons.push([day, christmasSeason(day)]);
}
for (const day of ['2027-01-07', '2026-07-15', '2028-12-31', '2029-01-01', '2026-02-06']) seasons.push([day, christmasSeason(day)]);

const petWords = {
  levels: [0, 1, 2, 3, 4, 6, 7, 13, 14, 29, 30, 31, 400].map((n) => [n, petLevel(n)]),
  reactions: PET_ACTS.map((a) => [a, petReaction(a, 'Biscuit'), petReaction(a, 'your duckling')]),
  levelUps: [0, 1, 2, 3, 4, 9].map((l) => [l, petLevelUp(l, 'Biscuit')]),
};

// Continue watching: the tapes from meta/stream, where each carries on, and the words and pixels on them
const tapeNow = 1_790_000_000_000;
const H = 3600 * 1000;
const tapeRaws: unknown[] = [
  null,
  { shows: 'nope' },
  {
    shows: {
      'youtube:M7lc1UVf-VE': { show: 'A Sunday roast', episode: '', key: 'youtube:M7lc1UVf-VE', url: 'https://www.youtube.com/watch?v=M7lc1UVf-VE', pos: 754.6, dur: 1820, by: 'u2', at: tapeNow - 3 * H },
      'netflix-show:dark': { show: 'Dark', episode: 'S1:E3 · Past and Present', key: 'netflix:80100173', url: 'https://www.netflix.com/watch/80100173', pos: 1312, at: tapeNow - 26 * H },
      'prime-show:good-omens': { show: 'Good Omens', episode: 'S1:E2 · The Book', key: 'prime:B07FMHTRFH', url: 'https://www.primevideo.com/detail/B07FMHTRFH?ref=x', pos: 1903, dur: 3240, by: 'both', at: tapeNow - 98 * H },
      'hotstar-show:panchayat': { show: 'Panchayat', episode: 'S2:E1', key: 'hotstar:1260', url: 'https://www.hotstar.com/in/shows/1260', pos: 60, dur: 0, at: tapeNow - 5 * H },
      'youtube:aaaaaaaaaaa': { show: 'Finished', key: 'youtube:aaaaaaaaaaa', url: 'https://www.youtube.com/watch?v=aaaaaaaaaaa', pos: 1795, dur: 1810, by: 'u1', at: tapeNow - H },
      'youtube:bbbbbbbbbbb': { show: 'Barely started', key: 'youtube:bbbbbbbbbbb', url: 'https://www.youtube.com/watch?v=bbbbbbbbbbb', pos: 6, dur: 600, by: 'u1', at: tapeNow - H },
      'netflix-show:old': { show: 'Old', episode: '', key: 'netflix:1', url: 'https://www.netflix.com/watch/1', pos: 600, at: tapeNow - 61 * 24 * H },
      'netflix-show:nourl': { show: 'No link', key: 'netflix:2', pos: 600, at: tapeNow },
      'netflix-show:nokey': { show: '', episode: 'S3:E1 · Kept', url: 'https://www.netflix.com/watch/3?trackId=9', pos: 4000.9, dur: 3000, at: tapeNow - 2 * 24 * H },
      'youtube:ccccccccccc': { show: 'Short and nearly over', key: 'youtube:ccccccccccc', url: 'https://www.youtube.com/watch?v=ccccccccccc', pos: 270, dur: 300, by: '', at: tapeNow - 2 * H },
      'youtube:ddddddddddd': { show: 'Long one', key: 'youtube:ddddddddddd', url: 'https://www.youtube.com/watch?v=ddddddddddd', pos: 9100, dur: 10_000, at: tapeNow - 9 * 24 * H },
      broken: null,
      odd: 'x',
      'zee5-show:x': { show: 'Same time', key: 'zee5:9', url: 'https://www.zee5.com/x', pos: 100, by: 'u2', at: tapeNow - 26 * H },
    },
  },
  demoStreamShows(tapeNow, 'u2'),
  { shows: { 'youtube:M7lc1UVf-VE': youTubeTapePatch('M7lc1UVf-VE', '', 30, 0, 'u1', tapeNow - 30 * 60000).shows['youtube:M7lc1UVf-VE'] } },
];
const tapeSets = [
  [6, null],
  [6, ['youtube', 'netflix', 'prime']],
  [2, null],
] as const;
const tapes = {
  now: tapeNow,
  docs: tapeRaws.map((raw) => ({
    raw,
    sets: tapeSets.map(([max, platforms]) => {
      const list = continueTapes(raw, tapeNow, max, platforms ? [...platforms] : null);
      return {
        max,
        platforms,
        tapes: list,
        words: list.map((t) => ({
          url: resumeUrl(t),
          title: tapeTitle(t),
          left: tapeLeft(t),
          whoMe: tapeWho(t, 'u1', 'Rohan', tapeNow),
          whoThem: tapeWho(t, 'u2', '', tapeNow),
          service: tapeService(t.platform),
          share: tapeShare(t),
        })),
      };
    }),
  })),
  ago: [0, 59_000, 119_000, 120_000, 5 * 60000, 59 * 60000, 89 * 60000, 90 * 60000, 23 * H, 23.5 * H, 25 * H, 36 * H, 6 * 24 * H, 6.6 * 24 * H, 10 * 24 * H, 40 * 24 * H, -5000].map((d) => [d, tapeAgo(tapeNow - d, tapeNow)]),
  clocks: [0, 9.9, 61, 3599, 3600, 3725.5, 36000, -4].map((x) => [x, tapeClock(x)]),
  resumes: [0, 4.9, 5, 12.7, 600].map((x) => [x, resumeAt(x)]),
  platforms: ['netflix:1', 'netflix-show:dark', 'youtube:abc', 'nope', ':x', 'prime-show:a:b'].map((k) => [k, tapePlatform(k)]),
  patches: [
    ['M7lc1UVf-VE', '  A title  ', 12.9, 300.4, 'u1', 5],
    ['M7lc1UVf-VE', '', 12, 0, 'both', 6],
    ['M7lc1UVf-VE', 'x'.repeat(150), 1, -3, 'u2', 7],
  ].map((a) => [a, youTubeTapePatch(...(a as [string, string, number, number, string, number]))]),
  sprites: ([[0, 'youtube'], [0.12, 'netflix'], [0.3, 'prime'], [0.5, 'hotstar'], [0.62, 'zee5'], [0.88, 'crunchyroll'], [1, 'youtube']] as const).map(([sh, pl]) => ({ share: sh, platform: pl, ...tapeSprite(sh, pl) })),
};

// today's photo: the prompt for a place and a day, what's kept, and who sees what
const snaps: { prompts: Array<[string, string, string]>; docs: Array<{ raw: unknown; doc: unknown; stages: Array<[string, string | null, string]> }>; count: number } = { prompts: [], docs: [], count: SNAP_PROMPTS.length };
for (const sid of ['space-demo', 'abc123', 'घर-😀', ''])
  for (let d = 0; d < 40; d++) {
    const day = addDays('2026-02-20', d * 3);
    snaps.prompts.push([sid, day, snapPrompt(sid, day)]);
  }
{
  const pic = 'data:image/jpeg;base64,/9j/AAA';
  for (const raw of [
    null,
    { by: { a: { photo: pic, w: 640, h: 480, caption: '  the hills  ', at: 7 } } },
    { by: { a: { photo: pic, w: 640, h: 480, caption: '', at: 7 }, b: { photo: pic, w: 480, h: 640, caption: 'x'.repeat(100), at: 9 } } },
    { by: { a: { photo: 'http://no', w: 1 }, b: { photo: pic } } },
    { by: { a: 'nope', b: null } },
  ]) {
    const doc = normalizeSnap(raw);
    snaps.docs.push({ raw, doc, stages: [['a', 'b', snapStage(doc, 'a', 'b')], ['b', 'a', snapStage(doc, 'b', 'a')], ['a', null, snapStage(doc, 'a', null)]] });
  }
}

// your month together: random months of showing up, letters, photos and notes, and what the recap makes of them
const recaps: Array<{ input: RecapInput; month: string; recap: unknown }> = [];
const recapMonths: Array<[string, string, boolean]> = [];
for (let k = 0; k < 12; k++) {
  const start = addDays('2025-12-10', k * 17);
  const day = () => addDays(start, int(70) - 10);
  const input: RecapInput = {
    together: Array.from({ length: int(60) }, day),
    letters: Array.from({ length: int(40) }, () => ({ day: day(), opened: int(4) > 0, same: int(6), total: 5 + int(2) })),
    photos: Array.from({ length: int(12) }, day),
    notes: Array.from({ length: int(15) }, () => ({ day: day(), doodle: int(2) === 1 })),
  };
  for (const month of [start.slice(0, 7), addDays(start, 31).slice(0, 7)]) recaps.push({ input, month, recap: monthRecap(input, month) });
}
for (const t of ['2026-01-01', '2026-01-03', '2026-01-04', '2026-03-02', '2026-03-31', '2024-03-01', '2026-12-04']) {
  const r = recapMonth(t);
  recapMonths.push([t, r.month, r.done]);
}

// how far apart: what's kept, the distance between two places, and how it's all said
const wheres: { docs: unknown[]; dists: number[][]; labels: Array<[number, string, string]>; aheads: Array<[number, string]> } = { docs: [], dists: [], labels: [], aheads: [] };
for (const raw of [
  null,
  { by: { a: { lat: 12.97, lon: 77.59, tz: 'Asia/Kolkata', at: 5 }, b: { lat: 51.507, lon: -0.128, tz: 'Europe/London', at: 7 } } },
  { by: { a: { lat: -33.87, lon: 151.21, tz: 'Australia/Sydney' }, b: { lat: 40.71, lon: -74.01, tz: 'America/New_York' } } },
  { by: { a: { lat: 91, lon: 10, tz: 'Bad Zone!' }, b: { lat: -0.04, lon: -0.15, tz: 'Etc/GMT+5' } } },
  { by: { a: { lat: 10, tz: 'UTC' }, b: { lat: '10', lon: 20, tz: 5 }, c: 'nope' } },
  { by: { a: { lat: 45.25, lon: -179.95, tz: 'America/Argentina/Buenos_Aires' }, b: { lat: -45.25, lon: 179.95, tz: 'Pacific/Auckland', at: 1e12 } } },
  { by: 'nope' },
]) {
  const doc = normalizeWhere(raw);
  wheres.docs.push({ raw, doc, km: apartKm(doc, 'a', 'b') });
}
for (let k = 0; k < 80; k++) {
  const a = { lat: int(1801) / 10 - 90, lon: int(3601) / 10 - 180 };
  const b = k % 4 === 0 ? { lat: a.lat + (int(41) - 20) / 10, lon: a.lon + (int(41) - 20) / 10 } : { lat: int(1801) / 10 - 90, lon: int(3601) / 10 - 180 };
  wheres.dists.push([a.lat, a.lon, b.lat, b.lon, distanceKm(a, b)]);
}
for (const km of [0, 5, 19.9, 20, 22.4, 24.9, 97.4, 97.6, 99.9, 102, 104.9, 999, 1000, 1024, 1608, 8049, 8075, 12345.6, 20015, ...Array.from({ length: 30 }, () => int(2000000) / 100)])
  wheres.labels.push([km, apartLabel(km), apartLabel(km, true)]);
for (const d of [0, 7, 8, -8, 15, 22, 23, 29, 30, 44, 52, 53, 60, 337, -330, 345, 525, -600, 780, -9.6, 59.6, ...Array.from({ length: 30 }, () => int(1561) - 720)]) wheres.aheads.push([d, aheadLine(d)]);

// our list: what's kept, how it's ordered, what goes when it's too long, and how what's typed is tidied
const bucketRaws: unknown[] = [
  null,
  { items: 'nope' },
  {
    items: {
      a: { text: 'Watch the sunrise', by: 'u1', at: 300, next: true },
      b: { text: '  Eat   at the shack\twith the\nlights  ', by: 'u2', at: 500, next: true },
      c: { text: 'Read the same book', by: 'u1', at: 500 },
      d: { text: 'Escape room', by: 'u1', at: 100, done: 900, doneBy: 'u2' },
      e: { text: 'Fall asleep on a call', by: 'u2', at: 50, done: 900, doneBy: 'u1' },
      f: { text: '   ', by: 'u1', at: 1 },
      g: null,
      h: 'nope',
      i: { text: 42, at: 2 },
      j: { text: 'Next is a string', next: 'yes', at: 'soon', done: 'no' },
      k: { text: '😀'.repeat(100) },
      l: { text: 'x'.repeat(120) },
      m: { text: 'no\u00a0break\u2003space', at: 500 },
    },
  },
];
{
  const items: Record<string, unknown> = {};
  for (let k = 0; k < 206; k++) items[`w${String(k).padStart(3, '0')}`] = { text: `thing ${k}`, at: int(1000), next: int(5) === 0, ...(int(3) === 0 ? { done: 1 + int(1000), doneBy: 'u1' } : {}) };
  bucketRaws.push({ items });
}
const buckets = {
  ideas: BUCKET_IDEAS,
  docs: bucketRaws.map((raw) => {
    const doc = normalizeBucket(raw);
    const v = bucketView(doc);
    return { raw, doc, todo: v.todo.map((i) => i.id), done: v.done.map((i) => i.id), overflow: bucketOverflow(doc), planned: [plannedLine(doc, 'Goa'), plannedLine(doc, '')] };
  }),
  clean: ['', '  hi  ', 'a\tb\n\nc', 'x'.repeat(85), '😀'.repeat(81), ' é '.repeat(30), 'mixed 😀 text '.repeat(8)].map((s) => [s, cleanText(s)]),
};

// voice notes: what's kept (and what isn't), the loudness bars, and how long they say they are
const voiceRaws: Array<[string, unknown]> = [
  ['voice-a', { by: 'u2', at: 500, secs: 6.06, mime: 'audio/mp4', audio: 'AAAAHGZ0eXBNNEEg', peaks: '123456789', heard: { u1: 700, u3: 'x' } }],
  ['voice-b', { by: 'u2', at: 900, secs: 61.3, mime: 'audio/mp4;codecs=mp4a.40.2', audio: 'QUJD', peaks: '12a' }],
  ['voice-c', { by: 'u1', at: 800, secs: -2, mime: 'AUDIO/X-M4A', audio: 'QUJDRA==' }],
  ['voice-d', { by: 'u2', at: 950, mime: 'audio/webm', audio: 'QUJD' }],
  ['voice-e', { by: 'u2', at: 960, mime: 'audio/mp4', audio: 'QU JD' }],
  ['voice-f', { by: 'u2', at: 970, mime: 'audio/mp4', audio: 'QUJD===' }],
  ['voice-g', { by: 'u2', at: 980, gone: true, audio: '' }],
  ['voice-h', { by: '', mime: 'audio/mp4', audio: 'QUJD' }],
  ['voice-i', { by: 'u2', at: 'soon', secs: 'long', mime: 'audio/aac', audio: 'QUJD', peaks: '0'.repeat(65) }],
  ['voice-j', null],
  ['voice-k', { by: 'u2', at: 990, mime: 'audio/mp4', audio: 'A'.repeat(420_001) }],
];
const voiceDocs = voiceRaws.map(([id, raw]) => ({ id, raw: id === 'voice-k' ? { ...(raw as object), audio: 'long' } : raw, long: id === 'voice-k', voice: normalizeVoice(id, raw) }));
const kept = voiceRaws.map(([id, raw]) => normalizeVoice(id, raw)).filter((v): v is NonNullable<typeof v> => !!v);
const voices = {
  docs: voiceDocs,
  unheard: [unheardVoice(kept, 'u1', 'u2')?.id ?? null, unheardVoice(kept, 'u3', 'u2')?.id ?? null, unheardVoice(kept, 'u2', 'u1')?.id ?? null, unheardVoice(kept, 'u1', null)?.id ?? null],
  peaks: [[] as number[], [0, 0, 0], [0.5], [0.1, 0.2, 0.3], ...Array.from({ length: 30 }, () => Array.from({ length: 1 + int(700) }, () => (int(5) === 0 ? 0 : int(10000) / 20000)))].map((l) => [l, peaksFrom(l), peaksFrom(l, 8)]),
  lengths: [0, 0.4, 0.5, 6.06, 59.5, 60, 61, 125.2].map((s) => [s, voiceLength(s)]),
};

// the couples board: names, weeks, who's said yes, your bests (and what a finished game changes), your line,
// and the boards as they show (from the demo room's made-up couples, and some lines that aren't right)
const DAY = 86400000;
const rankNow = Date.UTC(2026, 10, 18, 15, 30);
const rankToday = '2026-11-18';
const kitchenMatch = (served: number, status: string, at: number) => ({ kind: 'kitchen', id: `k${at}`, status, turn: null, winner: 'draw', startedBy: 'a', startedAt: at - 90000, updatedAt: at, updatedBy: 'a', seq: 3, state: { phase: 'done', joined: { a: true, b: true }, seed: 1, result: { winner: 'draw', line: 'x', score: { a: served, b: served } } }, wins: { a: 0, b: 0 }, last: '' });
const doodleMatch = (got: number, best: number, status: string, at: number) => ({ kind: 'doodle', id: `d${at}`, status, turn: null, winner: null, startedBy: 'a', startedAt: at - 600000, updatedAt: at, updatedBy: 'b', seq: 30, state: { phase: 'reveal', joined: { a: true, b: true }, round: 6, drawer: 'a', choices: [], word: null, startedAt: null, endsAt: null, guesses: [], rounds: Array.from({ length: 6 }, (_, i) => ({ word: `w${i}`, drawer: i % 2 ? 'b' : 'a', secs: i < got ? 10 + i : null })), best }, wins: { a: 0, b: 0 }, last: '' });
const bestsRaws: unknown[] = [
  null,
  { kitchen: 'lots', doodle: 9, week: 'x', escape: 'y' },
  { kitchen: 12.7, doodle: 4, week: { w: weekOf(rankNow), kitchen: 9, doodle: 2 }, escape: { attic: 872000.4, cellar: 5000, office: 'fast', library: 40_000_000, hall: 90000 } },
  { kitchen: -3, doodle: 6, week: { w: weekOf(rankNow - 8 * DAY), kitchen: 20, doodle: 6 }, escape: { library: 600000 } },
  { kitchen: 150, doodle: 2.9, week: { w: weekOf(rankNow), kitchen: 0, doodle: 0 } },
];
const games2 = [
  {},
  { kitchen: kitchenMatch(14, 'over', rankNow - 3600000) },
  { kitchen: kitchenMatch(5, 'over', rankNow - 10 * DAY) },
  { kitchen: kitchenMatch(30, 'playing', rankNow) },
  { kitchen: kitchenMatch(200, 'over', rankNow) },
  { doodle: doodleMatch(5, 3, 'over', rankNow - 60000) },
  { doodle: doodleMatch(1, 6, 'playing', rankNow) },
  { doodle: doodleMatch(2, 2, 'over', rankNow - 9 * DAY) },
  { kitchen: kitchenMatch(9, 'over', rankNow - 1000), doodle: doodleMatch(4, 4, 'over', rankNow - 1000) },
  { kitchen: { ...kitchenMatch(3, 'over', rankNow), state: { phase: 'done', result: null } } },
];
const looksA = randomAvatar(seeded(1));
const looksB = randomAvatar(seeded(2));
const rankCouches: CouchState[] = [
  { seen: {}, together: [], shown: {} },
  { seen: {}, together: ['2026-11-15', '2026-11-16', '2026-11-17', '2026-11-18'], shown: {} },
  { seen: {}, together: ['2026-11-10', '2026-11-16', '2026-11-17'], shown: {} },
  { seen: {}, together: ['2026-11-12', '2026-11-13'], shown: {} },
];
const oddLines: Array<{ id: string; data: unknown }> = [
  { id: 'odd-1', data: null },
  { id: 'odd-2', data: { name: [1, 50], looks: [{}, {}], fire: 10, fireDay: rankToday } },
  { id: 'odd-3', data: { name: [1.5, 2], looks: [{}, {}], fire: 10, fireDay: rankToday } },
  { id: 'odd-4', data: { name: [3, 4], looks: [{}], fire: 10, fireDay: rankToday } },
  { id: 'odd-5', data: { name: [3, 4], looks: [{ rendererVersion: 2, skin: 'nope', hat: 'crown' }, 'x'], fire: 10.8, fireDay: '2026-11-16', kitchen: '7', doodle: 3, kw: weekOf(rankNow) * 100 + 4, dw: weekOf(rankNow - 7 * DAY) * 100 + 5, esc: { attic: 9000, cellar: 600000, office: 'x' } } },
  { id: 'odd-6', data: { name: [5, 6], looks: [looksA, looksB], fire: 3, fireDay: '2026-11-15', kitchen: 17, doodle: 6, kw: weekOf(rankNow) * 100 + 17, esc: { library: 1_200_000 } } },
  { id: 'odd-7', data: { name: [7, 8], looks: [looksB, looksA], fire: 0, fireDay: rankToday, kitchen: 17, esc: {} } },
];
const ranks = {
  first: RANK_FIRST,
  second: RANK_SECOND,
  weeks: [0, DAY * 3, Date.UTC(2020, 11, 31), Date.UTC(2021, 0, 3, 23, 59), Date.UTC(2021, 0, 4), Date.UTC(2024, 11, 30), Date.UTC(2026, 0, 1), Date.UTC(2026, 11, 28), Date.UTC(2027, 0, 1), Date.UTC(2032, 11, 31), rankNow, ...Array.from({ length: 40 }, () => int(4_000_000) * 1_000_000)].map((ms) => [ms, weekOf(ms)]),
  names: [1, 2, 3, 99, 4711].flatMap((s) => [3, 5, 40].map((n) => ({ seed: s, count: n, avoid: s === 99 ? [[0, 2], [5, 5]] : [], names: suggestNames(seeded(s), n, s === 99 ? [[0, 2], [5, 5]] : []) }))),
  nameTexts: [[0, 0], [0, 2], [39, 39], [17, 7]].map((n) => [n, rankName(n as RankName)]),
  docs: [null, { yes: 'x', name: 'y' }, { yes: { u1: 5, u2: 'yes', u3: -1, u4: 0 }, name: [1, 2] }, { yes: { u1: 5, u2: 6 }, name: [40, 1] }, { yes: { u2: 6 }, name: [2.5, 1] }, { yes: { u2: 6 }, name: [3, 4, 5] }, { yes: {}, name: [0, 0] }].map((raw) => {
    const d = normalizeRanks(raw);
    return { raw, doc: d, stages: [rankStage(d, 'u1', 'u2'), rankStage(d, 'u2', 'u1'), rankStage(d, 'u1', null), rankStage(d, 'u3', 'u2')] };
  }),
  bests: bestsRaws.map((raw) => {
    const b = normalizeBests(raw);
    return {
      raw,
      doc: b,
      patches: games2.map((g) => bestsPatch(b, g as never, rankNow)),
      escapes: (['attic', 'cellar', 'office', 'library'] as const).flatMap((room) => [5000, 500000, 872000, 872000.6, 900000, 50_000_000].map((ms) => [room, ms, escapePatch(b, room, ms)])),
    };
  }),
  entries: rankCouches.flatMap((couch) =>
    bestsRaws.map((raw) => {
      const e = rankEntry({ name: [3, 9], looks: [looksA, looksB], couch, today: rankToday, bests: normalizeBests(raw), now: rankNow });
      return { couch, raw, entry: JSON.parse(JSON.stringify(e)) };
    })
  ),
  avatars: [1, 2, 3, 42, 4711, 20261116].map((s) => randomAvatar(seeded(s))),
  boards: BOARD_IDS.map((id) => {
    const rows = [...demoBoards(rankToday, rankNow), ...oddLines];
    return { id, query: boardQuery(id), rows: boardRows(id, rows, 'odd-6', rankToday, rankNow), values: [1, 2, 59, 600000].map((v) => valueText(id, v)) };
  }),
  demo: demoBoards(rankToday, rankNow),
  now: rankNow,
  today: rankToday,
};

// Tied: every floor as the game reads it; climbers run and jump with made-up inputs (with and without someone on
// the other end of the thread, standing or walking, some time into the try, with some cracked ledges gone), written
// down every few steps; riding the moving ledges and someone's head; the critters' walks; and climbs as the host
// keeps them
const itemsOf = (xs: Item[]) => xs.map((x) => [x.c, x.r, x.block]);
const tiedFloors = FLOORS.map((_, i) => {
  const f = floorAt(i);
  return {
    name: f.name,
    rows: f.rows,
    cols: f.cols,
    spawn: f.spawn,
    door: f.door,
    plates: f.plates.map((p) => [p.c, p.r]),
    gates: f.gates.map((g) => [g.c, g.r]),
    stars: itemsOf(f.stars),
    coins: itemsOf(f.coins),
    critters: f.critters,
    movers: f.movers,
    tide: f.tide,
  };
});
// (onHurt: after a fall, start again where the run began, stop, or carry on; your person walks otherVx a second)
type TiedRun = { floor: number; seat: Seat; other: Other | null; otherVx: number; t0: number; gone: number[]; inputs: string; marks: Array<Record<string, unknown>>; start: Body; onHurt: 'restart' | 'stop' | 'go' };
const tiedRuns: TiedRun[] = [];
const tiedMark = (i: number, c: Body, o: StepOut, open: boolean) => ({
  i,
  c: { ...c },
  hurt: o.hurt,
  under: o.under,
  door: o.door,
  star: o.star,
  coin: o.coin,
  bump: o.bump,
  stomp: o.stomp,
  head: o.head,
  stand: o.stand,
  jumped: o.jumped,
  reeled: o.reeled,
  landed: o.landed,
  sprang: o.sprang,
  open,
});
/** plays a run as the app would: the water, cracked ledges, squashed critters (back after a fall) */
const tiedPlay = (run: Omit<TiedRun, 'marks'>, every: number) => {
  const f = floorAt(run.floor);
  let c: Body = { ...run.start };
  let stomped: number[] = [];
  const marks: Array<Record<string, unknown>> = [];
  for (let i = 0; i < run.inputs.length; i++) {
    const ch = run.inputs[i];
    const dir = ch === 'l' || ch === 'L' ? -1 : ch === 'r' || ch === 'R' ? 1 : 0;
    const jump = ch === 'L' || ch === 'R' || ch === 'J';
    const other: Other | null = run.other ? { ...run.other, x: run.other.x + run.otherVx * i * STEP } : null;
    const open = gatesOpen(f, c, other);
    const o = stepClimber(f, c, { dir, jump }, other, open, tiedEnv(f, run.t0 + (i + 1) * STEP, run.gone, stomped));
    c = o.c;
    if (o.stomp >= 0) stomped = [...stomped, o.stomp].sort((a, b) => a - b);
    const ev = o.hurt || o.door || o.jumped || o.landed || o.sprang || o.star >= 0 || o.coin >= 0 || o.bump >= 0 || o.stomp >= 0 || o.head || o.stand.length > 0;
    if (i % every === every - 1 || ev) marks.push(tiedMark(i, c, o, open));
    if (o.hurt) {
      if (run.onHurt === 'stop') break;
      if (run.onHurt === 'restart') {
        c = { ...run.start };
        stomped = [];
      }
    }
  }
  tiedRuns.push({ ...run, marks });
};
for (let run = 0; run < 54; run++) {
  const fi = run % FLOORS.length;
  const f = floorAt(fi);
  const seat: Seat = run % 2 ? 'b' : 'a';
  const sp = f.spawn[seat === 'a' ? 'b' : 'a'];
  // your person: nowhere, standing at their start, or up on a ledge above you (sometimes walking)
  const k = run % 3;
  const other: Other | null = k === 0 ? null : k === 1 ? { x: sp.x, y: sp.y, g: true } : { x: sp.x + 8 * (int(5) - 2), y: sp.y - 8 * (3 + int(4)), g: int(2) === 0 };
  const otherVx = k === 1 && run % 4 === 1 ? 12 * (int(3) - 1) : 0;
  // some time into the try (the ledges have moved, the water may be up), and some cracked ledges already gone
  const t0 = int(4) + int(10) / 10;
  const cracked: number[] = [];
  f.rows.forEach((row, rr) => [...row].forEach((ch, cc) => ch === '~' && cracked.push(tileKey(cc, rr))));
  const gone = cracked.filter(() => r() < 0.3);
  let inputs = '';
  while (inputs.length < 900) {
    const len = 10 + int(50);
    const dir = int(3) - 1;
    for (let i = 0; i < len; i++) {
      const jump = r() < 0.05;
      inputs += jump ? (dir < 0 ? 'L' : dir > 0 ? 'R' : 'J') : dir < 0 ? 'l' : dir > 0 ? 'r' : '.';
    }
  }
  inputs = inputs.slice(0, 900);
  // (two in three start on top of something in the top half, clear of the water)
  const tops: Array<[number, number]> = [];
  for (let rr = 2; rr < f.height / 2; rr++) {
    for (let cc = 0; cc < f.cols; cc++) if ('=#~XP?Q'.includes(f.rows[rr][cc]) && f.rows[rr - 1][cc] === '.' && f.rows[rr - 2][cc] === '.') tops.push([cc, rr]);
  }
  const top = tops[int(tops.length)];
  const start: Body = run % 3 === 0 ? spawnBody(f, seat) : { ...spawnBody(f, seat), x: top[0] * 8 + 1, y: top[1] * 8 - CH };
  tiedPlay({ floor: fi, seat, other, otherVx, t0, gone, inputs, start, onHurt: 'restart' }, 15);
}
// riding the moving ledges: standing on each one (and walking off it) through a whole trip
for (let fi = 0; fi < FLOORS.length; fi++) {
  const f = floorAt(fi);
  f.movers.forEach((m, mi) => {
    const t0 = 0.5 + mi * 0.7;
    const at = { x: m.x + m.dx * moverOut(m, t0), y: m.y + m.dy * moverOut(m, t0) };
    const start: Body = { ...spawnBody(f, 'a'), x: at.x + 4, y: at.y - CH, on: mi };
    const inputs = '.'.repeat(240) + 'r'.repeat(30) + 'J' + '.'.repeat(120) + 'l'.repeat(40) + '.'.repeat(100);
    tiedPlay({ floor: fi, seat: 'a', other: null, otherVx: 0, t0, gone: [], inputs, start, onHurt: 'stop' }, 8);
  });
}
// slipping off a ledge while your person stands on it: you hang from the thread, swing, and climb back up
{
  const other: Other = { x: 2 * 8 + 1, y: 28 * 8 - CH, g: true };
  const start: Body = { ...spawnBody(floorAt(0), 'b'), x: 3 * 8 + 1, y: 28 * 8 - CH };
  const inputs = 'r'.repeat(90) + '.'.repeat(60) + 'l'.repeat(80) + ('J' + 'l'.repeat(23)).repeat(10) + '.'.repeat(60);
  tiedPlay({ floor: 0, seat: 'b', other, otherVx: 0, t0: 0, gone: [], inputs, start, onHurt: 'go' }, 10);
}
// standing on your person's head, while they stand still and while they walk
for (const [fi, vx] of [[0, 0], [0, 14], [0, -20], [1, 0], [2, 9]] as Array<[number, number]>) {
  const f = floorAt(fi);
  const sp = f.spawn.a;
  // (they're under where you come down, and walk on with you on their head)
  const other: Other = { x: sp.x + 10 - vx * 0.55, y: sp.y, g: true };
  const start: Body = { ...spawnBody(f, 'b'), x: sp.x - 4, y: sp.y };
  const inputs = 'r'.repeat(6) + 'R' + 'r'.repeat(10) + '.'.repeat(150) + 'J' + '.'.repeat(80) + 'l'.repeat(40) + '.'.repeat(60);
  tiedPlay({ floor: fi, seat: 'b', other, otherVx: vx, t0: 1, gone: [], inputs, start, onHurt: 'go' }, 5);
}
// the critters' walks
const tiedCritters = FLOORS.map((_, i) => floorAt(i).critters.map((kk) => [0, 1.3, 2.7, 5, 11.1, 40.25].map((t) => critterAt(kk, t))));
// cracked ledges going and coming back
const tiedCrumbles = [0, 0.2, 0.44, 0.45, 1.2, 3.44, 3.45, 3.46, 5].map((t) => ({ t, gone: crumbled(new Map([[41, 0], [57, 0.3], [100, 1]]), t) }));
// climbs, as the host keeps them: the moves, the clock, and the game after each
type TiedOp = { op: 'init' | 'act' | 'tick' | 'bot'; t: number; seat?: Seat; a?: TiedAct | null; s: TiedState };
const tiedGames: Array<{ opts: TiedOptions; ops: TiedOp[]; result: unknown }> = [];
const doorPos = (fi: number, tries: number, dx = 0) => {
  const d = floorAt(fi).door;
  return { x: (d.x0 + d.x1) / 2 - CW / 2 + dx, y: (d.y0 + d.y1) / 2 - CH / 2, vx: 0, vy: 0, g: true, f: 1, tries };
};
const tiedScript = (opts: TiedOptions, script: (go: (op: 'act' | 'tick' | 'bot', seat?: Seat, a?: TiedAct, dt?: number) => TiedState) => void) => {
  const def = tiedRules(opts);
  let t = 1_790_000_000_000;
  let s = def.init(() => 0.5, t);
  const ops: TiedOp[] = [{ op: 'init', t, s }];
  script((op, seat, a, dt = 100) => {
    t += dt;
    if (op === 'tick') s = def.tick!(s, t);
    else if (op === 'bot') {
      // the state after the pretend partner's move (the app checks its state after each op)
      const b = def.bot!(s, seat!, t);
      if (b) s = def.act(s, seat!, b, t);
      ops.push({ op: 'bot', t, seat, a: b, s });
      return s;
    } else s = def.act(s, seat!, a!, t);
    ops.push({ op, t, seat, a, s });
    return s;
  });
  tiedGames.push({ opts, ops: JSON.parse(JSON.stringify(ops)), result: def.result(s) });
};
// the free floors, then the Plus ones locked; stars, coins, blocks and critters on the way
tiedScript({ plus: false, from: 0, demo: false }, (go) => {
  const f0 = floorAt(0);
  const loose = f0.stars.findIndex((x) => x.block < 0);
  const inBlock = f0.stars.find((x) => x.block >= 0)!.block;
  const coinBlock = f0.coins.find((x) => x.block >= 0)!.block;
  go('act', 'a', { k: 'star', i: loose, tries: 0 });
  go('act', 'b', { k: 'star', i: loose, tries: 0 });
  go('act', 'b', { k: 'star', i: loose, tries: 3 });
  go('act', 'b', { k: 'star', i: 9, tries: 0 });
  go('act', 'b', { k: 'star', i: f0.stars.findIndex((x) => x.block >= 0), tries: 0 });
  go('act', 'a', { k: 'bump', key: inBlock, tries: 0 });
  go('act', 'b', { k: 'bump', key: inBlock, tries: 0 });
  go('act', 'b', { k: 'bump', key: coinBlock, tries: 0 });
  go('act', 'b', { k: 'bump', key: tileKey(0, 0), tries: 0 });
  go('act', 'a', { k: 'coin', i: 0, tries: 0 });
  go('act', 'a', { k: 'coin', i: 0, tries: 0 });
  go('act', 'a', { k: 'coin', i: f0.coins.findIndex((x) => x.block >= 0), tries: 0 });
  go('act', 'b', { k: 'coin', i: 3, tries: 0 });
  go('act', 'a', { k: 'stomp', i: 0, tries: 0 });
  go('act', 'b', { k: 'stomp', i: 0, tries: 0 });
  go('act', 'b', { k: 'stomp', i: 5, tries: 0 });
  let s = go('act', 'a', { k: 'pos', p: { ...doorPos(0, 0), y: 150 } });
  s = go('act', 'b', { k: 'pos', p: { ...doorPos(0, 0), x: 30, y: 180 } });
  go('act', 'a', { k: 'fall', tries: 0 });
  go('act', 'a', { k: 'stomp', i: 0, tries: 1 });
  go('act', 'a', { k: 'coin', i: 1, tries: 1 });
  go('tick');
  go('act', 'a', { k: 'pos', p: doorPos(0, 1) });
  go('tick');
  go('act', 'b', { k: 'pos', p: doorPos(0, 1, 3) });
  s = go('tick');
  go('act', 'a', { k: 'pos', p: doorPos(0, 1) });
  go('tick', undefined, undefined, CLEAR_MS - 200);
  s = go('tick', undefined, undefined, 300);
  go('act', 'a', { k: 'pos', p: doorPos(1, s.tries - 1) });
  go('act', 'b', { k: 'fall', tries: s.tries });
  s = go('act', 'a', { k: 'fall', tries: s.tries - 1 });
  go('act', 'a', { k: 'pos', p: doorPos(1, s.tries) });
  go('act', 'b', { k: 'pos', p: doorPos(1, s.tries, -2) });
  go('act', 'a', { k: 'on' });
  s = go('tick');
  s = go('act', 'b', { k: 'on' });
  go('act', 'a', { k: 'pos', p: doorPos(2, s.tries) });
  go('act', 'b', { k: 'pos', p: doorPos(2, s.tries) });
  go('tick');
  go('tick', undefined, undefined, CLEAR_MS);
});
// resting partway up
tiedScript({ plus: true, from: 4, demo: false }, (go) => {
  go('act', 'a', { k: 'pos', p: doorPos(4, 0) });
  go('act', 'b', { k: 'pos', p: doorPos(4, 0) });
  go('tick');
  go('act', 'b', { k: 'rest' });
});
// the last floor: the top of the tower
tiedScript({ plus: true, from: FLOORS.length - 1, demo: false }, (go) => {
  go('act', 'a', { k: 'pos', p: doorPos(FLOORS.length - 1, 0) });
  go('act', 'b', { k: 'pos', p: doorPos(FLOORS.length - 1, 0) });
  go('tick');
});
// the demo room: the pretend partner follows you, a moment behind
tiedScript({ plus: true, from: 0, demo: true }, (go) => {
  go('bot', 'b');
  for (let i = 0; i < 16; i++) {
    go('act', 'a', { k: 'pos', p: { ...doorPos(0, 0), x: 20 + i * 3, y: 196 - i, g: i % 3 !== 0, f: i % 2 ? 1 : -1 } }, 66);
    go('bot', 'b', undefined, 0);
  }
  go('act', 'a', { k: 'fall', tries: 0 });
  go('bot', 'b');
});
const tied = { step: STEP, floors: tiedFloors, runs: tiedRuns, games: tiedGames, crumbles: tiedCrumbles, critters: tiedCritters, tides: FLOORS.map((_, i) => [0, 2, 4.5, 9, 30].map((t) => tideAt(floorAt(i), t))) };

// Trap Swap: every course as the game reads it, where traps can go, the closing edge, runners racing with your
// person's traps laid over the course and your person to bounce off, the demo partner's climb, and races as the
// host keeps them
const trapCourses = TRAP_COURSES.map((_, i) => {
  const L = courseAt(i);
  return {
    name: L.name,
    cols: L.cols,
    height: L.height,
    spawn: L.spawn,
    door: L.door,
    coins: itemsOf(L.coins),
    critters: L.critters,
    movers: L.movers,
    closing: L.closing,
    path: L.path,
    botTraps: L.botTraps,
    edges: [0, 2.5, 3, 5.25, 9, 14.5, 30].map((t) => edgeAt(L, t)),
    // every tile, for each kind of trap: can one go there (with none set yet, and next to three already set)
    can: (['spikes', 'drop', 'block'] as TrapKind[]).map((kind) => {
      let bits = '';
      for (let k = 0; k < L.height * 64; k++) bits += canTrap(L, kind, k, []) ? '1' : '0';
      return bits;
    }),
    near: (['spikes', 'drop', 'block'] as TrapKind[]).map((kind) => {
      const set: Trap[] = L.botTraps;
      let bits = '';
      for (let k = 0; k < L.height * 64; k++) bits += canTrap(L, kind, k, set) ? '1' : '0';
      return bits;
    }),
  };
});
type TrapRun = { course: number; theirs: Trap[]; other: Other | null; otherVx: number; t0: number; inputs: string; start: Body; marks: Array<Record<string, unknown>> };
const trapRuns: TrapRun[] = [];
for (let run = 0; run < 40; run++) {
  const ci = run % TRAP_COURSES.length;
  const L = courseAt(ci);
  const seat: Seat = run % 2 ? 'b' : 'a';
  // your person's traps: none, the demo partner's, or a few more along the lower half
  const theirs: Trap[] = run % 3 === 0 ? [] : [...L.botTraps];
  if (run % 3 === 2) {
    for (let k = 0; k < L.height * 64 && theirs.length < 6; k += 7 + int(9)) {
      const kind = (['spikes', 'drop', 'block'] as TrapKind[])[int(3)];
      if (Math.floor(k / 64) > L.height / 2 && canTrap(L, kind, k, theirs)) theirs.push({ key: k, kind });
    }
  }
  const sp = L.spawn[seat === 'a' ? 'b' : 'a'];
  const other: Other | null = run % 4 === 0 ? null : run % 4 === 1 ? { x: sp.x, y: sp.y, g: true } : { x: L.spawn[seat].x + 2, y: sp.y, g: true };
  const otherVx = run % 4 === 3 ? 10 * (int(3) - 1) : 0;
  const t0 = int(6) + int(10) / 10;
  let inputs = '';
  while (inputs.length < 900) {
    const len = 10 + int(50);
    const dir = int(3) - 1;
    for (let i = 0; i < len; i++) {
      const jump = r() < 0.06;
      inputs += jump ? (dir < 0 ? 'L' : dir > 0 ? 'R' : 'J') : dir < 0 ? 'l' : dir > 0 ? 'r' : '.';
    }
  }
  inputs = inputs.slice(0, 900);
  const start = spawnBody(L, seat);
  let c: Body = { ...start };
  let stomped: number[] = [];
  const marks: Array<Record<string, unknown>> = [];
  const over = trapOver(theirs);
  for (let i = 0; i < inputs.length; i++) {
    const ch = inputs[i];
    const dir = ch === 'l' || ch === 'L' ? -1 : ch === 'r' || ch === 'R' ? 1 : 0;
    const jump = ch === 'L' || ch === 'R' || ch === 'J';
    const o2: Other | null = other ? { ...other, x: other.x + otherVx * i * STEP } : null;
    const t = t0 + (i + 1) * STEP;
    const o = stepBody(L, c, { dir, jump }, o2, true, { t, gone: [], stomped, over, bottom: edgeAt(L, t) }, TRAP_RULES);
    c = o.c;
    if (o.stomp >= 0) stomped = [...stomped, o.stomp].sort((a, b) => a - b);
    const ev = o.hurt || o.door || o.jumped || o.landed || o.sprang || o.coin >= 0 || o.bump >= 0 || o.stomp >= 0 || o.head;
    if (i % 15 === 14 || ev) marks.push(tiedMark(i, c, o, true));
    if (o.hurt) break;
  }
  trapRuns.push({ course: ci, theirs, other, otherVx, t0, inputs, start, marks });
}
// the demo partner's climb, with and without your traps in its way
const trapBots = TRAP_COURSES.map((_, i) => {
  const L = courseAt(i);
  const theirs = run3(L.botTraps);
  return [0, 0.5, 1.7, 3.33, 6, 9.9, 14, 22].map((t) => ({ t, free: botAt(L, [], [], t), trapped: botAt(L, theirs, [theirs[0]?.key ?? -1], t) }));
});
function run3(ts: Trap[]): Trap[] {
  return ts.map((x) => ({ ...x }));
}
// races, as the host keeps them
type TrapOp = { op: 'init' | 'act' | 'tick' | 'bot'; t: number; seat?: Seat; a?: TrapAct | null; s: TrapState };
const trapGames: Array<{ seed: number; ops: TrapOp[]; result: unknown }> = [];
const trapScript = (seed: number, script: (go: (op: 'act' | 'tick' | 'bot', seat?: Seat, a?: TrapAct, dt?: number) => TrapState, s0: TrapState) => void) => {
  const def = trapRules();
  let t = 1_790_000_000_000;
  let s = def.init(seeded(seed), t);
  const ops: TrapOp[] = [{ op: 'init', t, s }];
  script((op, seat, a, dt = 100) => {
    t += dt;
    if (op === 'tick') s = def.tick!(s, t);
    else if (op === 'bot') {
      const b = def.bot!(s, seat!, t);
      if (b) s = def.act(s, seat!, b, t);
      ops.push({ op: 'bot', t, seat, a: b, s });
      return s;
    } else s = def.act(s, seat!, a!, t);
    ops.push({ op, t, seat, a, s });
    return s;
  }, s);
  trapGames.push({ seed, ops: JSON.parse(JSON.stringify(ops)), result: def.result(s) });
};
const okTraps = (ci: number, kind: TrapKind, n: number, taken: Trap[] = []) => {
  const L = courseAt(ci);
  const out: Trap[] = [];
  for (let k = 0; k < L.height * 64 && out.length < n; k++) if (canTrap(L, kind, k, [...taken, ...out])) out.push({ key: k, kind });
  return out;
};
// a whole game: traps set (some refused), the race, coins, a bonk, traps going off, a door, then a catch
trapScript(7, (go, s0) => {
  const L = courseAt(s0.order[0]);
  go('act', 'a', { k: 'ready' });
  go('tick', undefined, undefined, COUNTDOWN_MS);
  const spikes = okTraps(s0.order[0], 'spikes', 2);
  const drop = okTraps(s0.order[0], 'drop', 1, spikes);
  const block = okTraps(s0.order[0], 'block', 2, [...spikes, ...drop]);
  go('act', 'a', { k: 'place', key: spikes[0].key, kind: 'spikes' });
  go('act', 'b', { k: 'place', key: spikes[0].key, kind: 'spikes' });
  go('act', 'b', { k: 'place', key: spikes[0].key + 1, kind: 'spikes' });
  go('act', 'b', { k: 'place', key: 0, kind: 'block' });
  go('act', 'b', { k: 'place', key: drop[0].key, kind: 'drop' });
  go('act', 'b', { k: 'place', key: block[0].key, kind: 'block' });
  go('act', 'b', { k: 'unplace', key: block[0].key });
  go('act', 'b', { k: 'place', key: block[1].key, kind: 'block' });
  go('act', 'b', { k: 'place', key: spikes[1].key, kind: 'spikes' });
  go('act', 'b', { k: 'place', key: block[0].key, kind: 'block' });
  go('act', 'a', { k: 'ready' });
  go('act', 'a', { k: 'place', key: block[0].key, kind: 'block' });
  go('act', 'b', { k: 'ready' });
  go('act', 'a', { k: 'pos', p: { x: 30, y: 300, vx: 4, vy: 0, g: true, f: 1, round: 0, dz: 0 } });
  go('act', 'a', { k: 'caught', round: 0 });
  go('tick', undefined, undefined, 3000);
  go('act', 'b', { k: 'pos', p: { x: 50, y: 290, vx: -4, vy: -40, g: false, f: -1, round: 0, dz: 0.5 } });
  go('act', 'a', { k: 'pos', p: { x: 50, y: 290, vx: 0, vy: 0, g: true, f: 1, round: 1, dz: 0 } });
  go('act', 'a', { k: 'sprung', key: drop[0].key, round: 0 });
  go('act', 'b', { k: 'sprung', key: drop[0].key, round: 0 });
  go('act', 'a', { k: 'sprung', key: 5, round: 0 });
  go('act', 'a', { k: 'bonk', round: 0 });
  go('act', 'a', { k: 'bonk', round: 0 }, 300);
  go('act', 'a', { k: 'bonk', round: 0 }, 900);
  const loose = L.coins.findIndex((x) => x.block < 0);
  const inBlock = L.coins.find((x) => x.block >= 0);
  go('act', 'a', { k: 'coin', i: loose, round: 0 });
  go('act', 'b', { k: 'coin', i: loose, round: 0 });
  go('act', 'b', { k: 'coin', i: 99, round: 0 });
  if (inBlock) {
    go('act', 'b', { k: 'bump', key: inBlock.block, round: 0 });
    go('act', 'a', { k: 'bump', key: inBlock.block, round: 0 });
  }
  go('act', 'b', { k: 'bump', key: 3, round: 0 });
  go('act', 'b', { k: 'door', round: 1 });
  go('act', 'b', { k: 'door', round: 0 });
  go('act', 'a', { k: 'door', round: 0 });
  go('tick', undefined, undefined, 1000);
  go('tick', undefined, undefined, 3000);
  // round two: nobody sets anything; the twenty seconds run out
  go('tick', undefined, undefined, 19000);
  go('tick', undefined, undefined, 1200);
  go('act', 'b', { k: 'caught', round: 1 });
  go('act', 'a', { k: 'caught', round: 1 }, 3100);
  go('act', 'a', { k: 'caught', round: 1 });
  go('tick', undefined, undefined, 3600);
  // round three
  go('act', 'a', { k: 'ready' });
  go('act', 'b', { k: 'ready' });
  go('act', 'a', { k: 'door', round: 2 }, 3100);
  go('tick', undefined, undefined, 3600);
  go('act', 'a', { k: 'ready' });
});
// the demo room: the pretend partner sets its traps, says it's ready, then climbs
trapScript(11, (go, s0) => {
  go('bot', 'b');
  go('tick', undefined, undefined, COUNTDOWN_MS);
  for (let i = 0; i < 5; i++) go('bot', 'b', undefined, 66);
  const mine = okTraps(s0.order[0], 'spikes', 3, [...(courseAt(s0.order[0]).botTraps)]);
  for (const m of mine) go('act', 'a', { k: 'place', key: m.key, kind: m.kind });
  go('act', 'a', { k: 'ready' });
  for (let i = 0; i < 40; i++) go('bot', 'b', undefined, 700);
  go('tick', undefined, undefined, 3600);
  go('bot', 'b');
});
const trap = { rounds: TRAP_ROUNDS, courses: trapCourses, runs: trapRuns, bots: trapBots, games: trapGames };

// Trust Fall: every level as the game reads it (its traps and the fake door), runners climbing with the traps going
// off as they would in the app (from the start, and dropped in next to each trap), and climbs as the host keeps them
const trustLevels = TRUST_LEVELS.map((_, i) => {
  const L = trustLevel(i);
  return {
    name: L.name,
    line: L.line,
    cols: L.cols,
    height: L.height,
    spawn: L.spawn,
    door: L.door,
    coins: itemsOf(L.coins),
    critters: L.critters,
    movers: L.movers,
    traps: L.traps,
    fakeDoor: L.fakeDoor,
    seer: seerOf(i),
    over: trustOver(L, L.traps.map((t) => t.key)),
  };
});
type TrustRun = { level: number; other: Other | null; start: Body; inputs: string; marks: Array<Record<string, unknown>> };
const trustRuns: TrustRun[] = [];
const trustInputs = (n: number, jumps: number) => {
  let inputs = '';
  while (inputs.length < n) {
    const len = 10 + int(40);
    const dir = int(3) - 1;
    for (let i = 0; i < len; i++) {
      const jump = r() < jumps;
      inputs += jump ? (dir < 0 ? 'L' : dir > 0 ? 'R' : 'J') : dir < 0 ? 'l' : dir > 0 ? 'r' : '.';
    }
  }
  return inputs.slice(0, n);
};
const trustPlay = (level: number, start: Body, other: Other | null, inputs: string) => {
  const L = trustLevel(level);
  let c: Body = { ...start };
  let touched = new Map<number, number>();
  let revealed: number[] = [];
  const marks: Array<Record<string, unknown>> = [];
  for (let i = 0; i < inputs.length; i++) {
    const ch = inputs[i];
    const dir = ch === 'l' || ch === 'L' ? -1 : ch === 'r' || ch === 'R' ? 1 : 0;
    const jump = ch === 'L' || ch === 'R' || ch === 'J';
    const t = (i + 1) * STEP;
    const o = stepBody(L, c, { dir, jump }, other, true, { t, gone: dropped(touched, t), stomped: [], over: trustOver(L, revealed), bottom: Infinity }, TRUST_RULES);
    const sprung = trustSprung(L, c, o, touched, t).filter((k) => !revealed.includes(k));
    touched = trustTouch(touched, o.stand, t);
    revealed = [...revealed, ...sprung].sort((a, b) => a - b);
    c = o.c;
    const hurt = o.hurt || inFakeDoor(L, c.x, c.y);
    const ev = hurt || o.door || o.jumped || o.landed || o.sprang || o.coin >= 0 || o.bump >= 0 || o.head || sprung.length > 0;
    if (i % 15 === 14 || ev) marks.push({ ...tiedMark(i, c, o, true), sprung, fell: hurt });
    if (hurt) break;
  }
  trustRuns.push({ level, other, start, inputs, marks });
};
for (let i = 0; i < TRUST_LEVELS.length; i++) {
  const L = trustLevel(i);
  // from the start, alone and with your person to stand on
  trustPlay(i, spawnBody(L, 'a'), null, trustInputs(720, 0.08));
  const sb = spawnBody(L, 'b');
  trustPlay(i, sb, { x: sb.x, y: sb.y, g: true }, trustInputs(720, 0.08));
  // dropped in next to each trap: above it (to land on it or by it), under a hidden block (on the way up), or beside the fake door
  for (const tr of L.traps) {
    const c = tr.key % 64;
    const row = Math.floor(tr.key / 64);
    const x = c * TILE + (TILE - CW) / 2 + (int(5) - 2);
    const start: Body =
      tr.kind === 'hidden'
        ? { ...spawnBody(L, 'a'), x, y: (row + 1) * TILE + 1, vy: -200, g: false }
        : tr.kind === 'door'
          ? { ...spawnBody(L, 'a'), x: L.fakeDoor.x0 - TILE * 2, y: L.fakeDoor.y1 - CH - 1, g: false }
          : { ...spawnBody(L, 'a'), x, y: (row - 2) * TILE, g: false };
    trustPlay(i, start, null, trustInputs(360, 0.05));
  }
}
const trustNexts = [0, 1, 2, 3, 4, 7, 9, 10, 11].map((best) => [trustNextFrom(best, false), trustNextFrom(best, true)]);
// climbs, as the host keeps them
type TrustOp = { op: 'init' | 'act' | 'tick' | 'bot'; t: number; seat?: Seat; a?: TrustAct | null; s: TrustState };
const trustGames: Array<{ opts: { plus: boolean; from: number; demo: boolean }; ops: TrustOp[]; result: unknown }> = [];
const trustScript = (opts: { plus: boolean; from: number; demo: boolean }, script: (go: (op: 'act' | 'tick' | 'bot', seat?: Seat, a?: TrustAct, dt?: number) => TrustState, s0: TrustState) => void) => {
  const def = trustRules(opts);
  let t = 1_790_000_000_000;
  let s = def.init(seeded(1), t);
  const ops: TrustOp[] = [{ op: 'init', t, s }];
  script((op, seat, a, dt = 100) => {
    t += dt;
    if (op === 'tick') s = def.tick!(s, t);
    else if (op === 'bot') {
      const b = def.bot!(s, seat!, t);
      if (b) s = def.act(s, seat!, b, t);
      ops.push({ op: 'bot', t, seat, a: b, s });
      return s;
    } else s = def.act(s, seat!, a!, t);
    ops.push({ op, t, seat, a, s });
    return s;
  }, s);
  trustGames.push({ opts, ops: JSON.parse(JSON.stringify(ops)), result: def.result(s) });
};
const trustAt = (level: number, tries: number, dx = 0, dy = 0): TrustPos => {
  const L = trustLevel(level);
  return { x: L.spawn.a.x + dx, y: L.spawn.a.y + dy, vx: dx ? 40 : 0, vy: dy ? -120 : 0, g: !dy, f: dx < 0 ? -1 : 1, tries };
};
const trustDoor = (level: number, tries: number, dx = 0): TrustPos => {
  const L = trustLevel(level);
  return { x: L.door.x0 + 1 + dx, y: L.door.y1 - CH, vx: 0, vy: 0, g: true, f: 1, tries };
};
// three free levels: warnings (only from the seer, a few at once), traps going off, falls, the door, and the lock
trustScript({ plus: false, from: 0, demo: false }, (go) => {
  const L0 = trustLevel(0);
  go('act', 'a', { k: 'pos', p: trustAt(0, 0) });
  go('act', 'b', { k: 'pos', p: trustAt(0, 0, 9, -14) });
  go('act', 'b', { k: 'ping', key: L0.traps[0].key });
  for (const tr of [...L0.traps, ...L0.traps].slice(0, 6)) go('act', 'a', { k: 'ping', key: tr.key }, 300);
  go('act', 'a', { k: 'ping', key: 64 * L0.height + 3 });
  go('act', 'a', { k: 'ping', key: L0.traps[0].key }, 3000);
  go('act', 'a', { k: 'reveal', key: L0.traps[1].key, tries: 0 });
  go('act', 'b', { k: 'reveal', key: L0.traps[1].key, tries: 0 });
  go('act', 'b', { k: 'reveal', key: L0.traps[0].key, tries: 0 });
  go('act', 'b', { k: 'reveal', key: 0, tries: 0 });
  go('act', 'a', { k: 'fall', tries: 0 });
  go('act', 'b', { k: 'fall', tries: 0 });
  go('act', 'a', { k: 'pos', p: trustAt(0, 0) });
  go('act', 'a', { k: 'reveal', key: L0.traps[2].key, tries: 0 });
  go('act', 'a', { k: 'reveal', key: L0.traps[2].key, tries: 1 });
  go('act', 'a', { k: 'pos', p: trustDoor(0, 1) });
  go('tick');
  go('act', 'b', { k: 'pos', p: trustDoor(0, 1, 3) });
  go('act', 'a', { k: 'on' });
  go('tick');
  go('tick');
  go('act', 'a', { k: 'pos', p: trustDoor(0, 1) });
  go('act', 'b', { k: 'on' });
  go('act', 'b', { k: 'ping', key: trustLevel(1).traps[0].key });
  go('act', 'a', { k: 'ping', key: trustLevel(1).traps[0].key });
  go('act', 'a', { k: 'fall', tries: 2 });
  go('act', 'a', { k: 'pos', p: trustDoor(1, 3) });
  go('act', 'b', { k: 'pos', p: trustDoor(1, 3, 2) });
  go('tick');
  go('tick', undefined, undefined, 3000);
  go('tick', undefined, undefined, 1000);
  go('act', 'a', { k: 'pos', p: trustDoor(2, 4) });
  go('act', 'b', { k: 'pos', p: trustDoor(2, 4) });
  go('tick');
  go('act', 'b', { k: 'on' });
  go('act', 'a', { k: 'pos', p: trustDoor(2, 4) });
});
// with Plus, from the ninth level, in the demo room: the pretend partner follows you, and warns you when it's the seer
trustScript({ plus: true, from: 8, demo: true }, (go) => {
  go('bot', 'b');
  for (let i = 0; i < 16; i++) {
    go('act', 'a', { k: 'pos', p: trustAt(8, 0, i * 2, i % 5 === 4 ? -10 : 0) }, 66);
    go('bot', 'b', undefined, 0);
  }
  go('act', 'a', { k: 'fall', tries: 0 });
  go('bot', 'b');
  go('act', 'a', { k: 'pos', p: trustDoor(8, 1) });
  for (let i = 0; i < 12; i++) go('bot', 'b', undefined, 66);
  go('act', 'b', { k: 'pos', p: trustDoor(8, 1) });
  go('tick');
  go('act', 'a', { k: 'on' });
  for (let i = 0; i < 6; i++) {
    go('act', 'a', { k: 'pos', p: trustAt(9, 2, i * 3) }, 66);
    go('bot', 'b', undefined, 0);
  }
  go('bot', 'b', undefined, 2600);
  go('act', 'a', { k: 'reveal', key: trustLevel(9).traps[0].key, tries: 2 });
  go('bot', 'b', undefined, 2600);
  go('act', 'a', { k: 'pos', p: trustDoor(9, 2) });
  go('act', 'b', { k: 'pos', p: trustDoor(9, 2) });
  go('tick');
  go('act', 'a', { k: 'pos', p: trustDoor(9, 2) });
});
// stopping after a level
trustScript({ plus: true, from: 30, demo: false }, (go) => {
  go('act', 'a', { k: 'rest' });
  go('act', 'a', { k: 'pos', p: trustDoor(9, 0) });
  go('act', 'b', { k: 'pos', p: trustDoor(9, 1) });
  go('act', 'b', { k: 'pos', p: trustDoor(9, 0) });
  go('tick');
});
trustScript({ plus: true, from: 4, demo: false }, (go) => {
  go('act', 'a', { k: 'pos', p: trustDoor(4, 0) });
  go('act', 'b', { k: 'pos', p: trustDoor(4, 0) });
  go('tick');
  go('act', 'b', { k: 'rest' });
  go('act', 'a', { k: 'on' });
});
const trust = { free: 3, levels: trustLevels, runs: trustRuns, nexts: trustNexts, games: trustGames };

const out = process.argv[2] || 'native-fixtures.json';
writeFileSync(out, JSON.stringify({ kitchen, gameMusic, cards, days, hashes, rngSeq, streaks, demo, same, chapters, games, live, doodle: { judges, brushes, fills, choices, games: doodles, olds, sizes }, coasters: coasterSteps, escape, record, watch: { looks, ...watch }, wall: { doodles: wallDoodles }, room: { scenes: roomScenes, fires, visits, seasons }, snaps, recaps: { cases: recaps, months: recapMonths }, wheres, buckets, voices, carromFrames, ranks, pet: { docs: pets, ...petWords }, tapes, tied, trap, trust }));
console.log(`wrote ${cards.length} card days, ${streaks.length} streaks, ${demo.length} demo rooms, ${games.length} game moves, ${live.length} live games, ${doodles.length} doodle moves to ${out}`);
