import type { Seat } from './types';
import { otherSeat } from './types';

/**
 * Noughts & Hearts: three in a row on a 3x3 board, best of five. The board is
 * a 9-character string, top row first: '.' empty, 'a' / 'b' each person's mark.
 * Whoever went second in one round goes first in the next.
 *
 * You each have only three marks on the board: put a fourth down and your
 * oldest fades away, so nobody can sit on a draw. (`fade`: a game an older app
 * started, or has made a move in, plays the old way.)
 */

export const ROUNDS_TO_WIN = 3;
export const MAX_ROUNDS = 5;
/** how many marks each of you can have on the board */
export const MARKS = 3;
/** a round that's gone on this many moves is a draw */
export const LONGEST = 40;

export interface NoughtsState {
  board: string;
  round: number;
  /** who went first this round */
  opener: Seat;
  score: Record<Seat, number>;
  /** each finished round: who won it (or 'draw') */
  history: Array<Seat | 'draw'>;
  lastCell: number | null;
  /** the three that won the round just finished (shown until the next move) */
  line: number[] | null;
  /** how the last round's board ended, shown until the next round's first move */
  lastBoard: string | null;
  /** your oldest mark fades when you put a fourth down */
  fade?: boolean;
  /** the marks on the board, oldest first, and how many moves this round's had (when they fade) */
  order?: number[];
  n?: number;
}

/** the mark that goes when this person puts their next one down (null: they've room) */
export function fadingMark(st: NoughtsState, seat: Seat): number | null {
  if (!st.fade) return null;
  const mine = (st.order || []).filter((c) => st.board[c] === seat);
  return mine.length >= MARKS ? mine[0] : null;
}

const swap = (b: string, i: number, c: string) => b.slice(0, i) + c + b.slice(i + 1);

export const emptyNoughts = (opener: Seat): NoughtsState => ({
  board: '.........',
  round: 1,
  opener,
  score: { a: 0, b: 0 },
  history: [],
  lastCell: null,
  line: null,
  lastBoard: null,
  fade: true,
  order: [],
  n: 0,
});

export const LINES = [
  [0, 1, 2],
  [3, 4, 5],
  [6, 7, 8],
  [0, 3, 6],
  [1, 4, 7],
  [2, 5, 8],
  [0, 4, 8],
  [2, 4, 6],
];

export function threeInRow(board: string): { seat: Seat; cells: number[] } | null {
  for (const l of LINES) {
    const s = board[l[0]];
    if (s !== '.' && s === board[l[1]] && s === board[l[2]]) return { seat: s as Seat, cells: l };
  }
  return null;
}

const PLACES = ['the top left', 'the top', 'the top right', 'the left', 'the middle', 'the right', 'the bottom left', 'the bottom', 'the bottom right'];
export const placeName = (i: number) => PLACES[i] || 'a square';

export interface NoughtsMove {
  state: NoughtsState;
  /** whose move it is next (null once the series is over) */
  next: Seat | null;
  /** the series is decided */
  over: boolean;
  winner: Seat | 'draw' | null;
  line: string;
}

/** Put a mark down. Ends the round (and maybe the series) when someone gets three or the board fills. */
export function placeMark(before: NoughtsState, seat: Seat, cell: number): NoughtsMove | null {
  if (cell < 0 || cell > 8 || before.board[cell] !== '.') return null;
  const gone = fadingMark(before, seat);
  const board = swap(gone === null ? before.board : swap(before.board, gone, '.'), cell, seat);
  const three = threeInRow(board);
  const full = before.fade ? (before.n || 0) + 1 >= LONGEST : !board.includes('.');
  const st: NoughtsState = before.fade ? { ...before, order: [...(before.order || []).filter((c) => c !== gone), cell], n: (before.n || 0) + 1 } : before;
  if (!three && !full) {
    return { state: { ...st, board, lastCell: cell, line: null, lastBoard: null }, next: otherSeat(seat), over: false, winner: null, line: `put a mark in ${placeName(cell)}` };
  }
  const roundWinner: Seat | 'draw' = three ? three.seat : 'draw';
  const score = { ...st.score };
  if (roundWinner !== 'draw') score[roundWinner] += 1;
  const history = [...st.history, roundWinner];
  const decided = score.a >= ROUNDS_TO_WIN || score.b >= ROUNDS_TO_WIN || history.length >= MAX_ROUNDS;
  if (decided) {
    const winner: Seat | 'draw' = score.a === score.b ? 'draw' : score.a > score.b ? 'a' : 'b';
    return {
      state: { ...st, board, score, history, lastCell: cell, line: three ? three.cells : null, lastBoard: null },
      next: null,
      over: true,
      winner,
      line: winner === 'draw' ? `finished level at ${score.a}–${score.b}` : `won the series ${Math.max(score.a, score.b)}–${Math.min(score.a, score.b)}`,
    };
  }
  // next round: the other person opens
  const opener = otherSeat(st.opener);
  return {
    state: { board: '.........', round: st.round + 1, opener, score, history, lastCell: null, line: three ? three.cells : null, lastBoard: board, ...(st.fade ? { fade: true, order: [], n: 0 } : {}) },
    next: opener,
    over: false,
    winner: null,
    line: roundWinner === 'draw' ? `${st.fade ? 'went round in circles' : 'filled the board'}, so round ${st.round} is a draw` : `got three in a row and took round ${st.round}`,
  };
}

/** The demo room's partner. */
export const noughtsBot = (st: NoughtsState, bot: Seat, rng = Math.random) => (st.fade ? botFade(st, bot, rng) : botCell(st.board, bot, rng));

/** when marks fade: takes a win, doesn't leave you one, and likes a square that threatens to win next time whatever you do */
function botFade(st: NoughtsState, me: Seat, rng: () => number): number {
  const open = (b: string) => [...Array(9).keys()].filter((i) => b[i] === '.');
  const put = (s: NoughtsState, who: Seat, c: number) => {
    const gone = fadingMark(s, who);
    const board = swap(gone === null ? s.board : swap(s.board, gone, '.'), c, who);
    return { s: { ...s, board, order: [...(s.order || []).filter((x) => x !== gone), c] }, won: !!threeInRow(board) };
  };
  const cells = open(st.board);
  if (rng() < 0.12) return cells[Math.floor(rng() * cells.length)];
  const you = otherSeat(me);
  let best = cells[0];
  let bestV = -Infinity;
  for (const c of cells) {
    const a = put(st, me, c);
    let v = rng() * 2 + (c === 4 ? 1.5 : 0);
    if (a.won) v += 100;
    else {
      const replies = open(a.s.board).map((r) => put(a.s, you, r));
      if (replies.some((r) => r.won)) v -= 50;
      else v += (10 * replies.filter((r) => open(r.s.board).some((x) => put(r.s, me, x).won)).length) / replies.length;
    }
    if (v > bestV) {
      bestV = v;
      best = c;
    }
  }
  return best;
}

/** Perfect play for the demo partner, with a little forgetfulness so it can be beaten. */
export function botCell(board: string, bot: Seat, rng = Math.random): number {
  const open = [...board].map((c, i) => (c === '.' ? i : -1)).filter((i) => i >= 0);
  if (rng() < 0.18) return open[Math.floor(rng() * open.length)];
  const you = otherSeat(bot);
  const score = (b: string, turn: Seat, depth: number): number => {
    const t = threeInRow(b);
    if (t) return t.seat === bot ? 10 - depth : depth - 10;
    if (!b.includes('.')) return 0;
    const vals: number[] = [];
    for (let i = 0; i < 9; i++) if (b[i] === '.') vals.push(score(b.slice(0, i) + turn + b.slice(i + 1), turn === bot ? you : bot, depth + 1));
    return turn === bot ? Math.max(...vals) : Math.min(...vals);
  };
  let best = open[0];
  let bestV = -Infinity;
  for (const i of open) {
    const v = score(board.slice(0, i) + bot + board.slice(i + 1), you, 1) + rng() * 0.5;
    if (v > bestV) {
      bestV = v;
      best = i;
    }
  }
  return best;
}
