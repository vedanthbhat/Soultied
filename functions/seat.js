/**
 * Your person's seat, while it's still empty. Everything the server decides about it is here (index.js does the
 * reading and writing):
 *
 *   - when to nudge the one who sent the invite (at most three times: about 2 hours after they sent it, a day,
 *     two days), only between 10am and 9pm where they are, never once your person has sat down, never after the
 *     invite has run out
 *   - what each nudge says (a different reason each time: the link might be buried, the room can be made cozy
 *     meanwhile, the invite has a few days left)
 *   - the running totals for the Firebase console (stats/seat): how many invites were made, sent (and how: WhatsApp,
 *     the share sheet, copied), opened and taken, how many nudges went out and how many places filled after one
 *
 * What it reads:
 *   spaces/{sid}/meta/seat   the inviter's app: sharedAtMs (first time sent), lastSharedAtMs, via; the server's
 *                            own notes: nudges, nudgedAtMs, joinedAtMs, counted {invited, shared, opened, joined}
 *   invites/{code}           openedAtMs: the first time the link was opened (soultied.app writes it)
 */
import { clean, hourIn } from './push.js';

const HOUR = 3600e3;
const DAY = 24 * HOUR;
/** an invite lasts a week */
export const INVITE_LIFE = 7 * DAY;
/** how long after the invite went out (or was made, if it never did) each nudge comes */
export const NUDGE_AFTER = [2 * HOUR, 24 * HOUR, 48 * HOUR];
/** and never two closer than this (if the night pushed one back) */
export const NUDGE_GAP = 18 * HOUR;
/** the hours they can come in, where the inviter is: 10am to 9pm */
export const DAYTIME = [10, 21];
/** how often the check may run (anyone can ask it to; it just does nothing in between) */
export const RUN_GAP = 20 * 60e3;

/** the ways an invite goes out, as the apps name them */
export const VIAS = ['whatsapp', 'share', 'copy'];

/**
 * Whether to nudge now: { send: true, n } (n = which nudge, 0 to 2) or { send: false, why }.
 *   seat      meta/seat as stored
 *   expiresAtMs  when the invite runs out
 *   joined    your person has taken the seat
 *   tz        where the inviter's phone is (null if unknown)
 *   phone     the inviter has a phone that takes notifications
 */
export function seatPlan({ seat, expiresAtMs, joined, tz, phone, now = Date.now() }) {
  const s = seat && typeof seat === 'object' ? seat : {};
  if (joined) return { send: false, why: 'joined' };
  if (!phone) return { send: false, why: 'no phone' };
  if (!(expiresAtMs > now)) return { send: false, why: 'expired' };
  const n = Math.max(0, Math.floor(Number(s.nudges) || 0));
  if (n >= NUDGE_AFTER.length) return { send: false, why: 'done' };
  const base = Number(s.sharedAtMs) || expiresAtMs - INVITE_LIFE;
  if (now - base < NUDGE_AFTER[n]) return { send: false, why: 'not yet' };
  if (now - (Number(s.nudgedAtMs) || 0) < NUDGE_GAP) return { send: false, why: 'too soon' };
  // no point the day it runs out at night: the last one only while there's a day left
  if (n === NUDGE_AFTER.length - 1 && expiresAtMs - now < 12 * HOUR) return { send: false, why: 'expired' };
  const h = hourIn(tz, now);
  if (h !== null && (h < DAYTIME[0] || h >= DAYTIME[1])) return { send: false, why: 'not now' };
  return { send: true, n };
}

const cap = (s) => (s ? s[0].toUpperCase() + s.slice(1) : s);

/**
 * What nudge n says: { title, body }.
 *   partner   the name the inviter gave their person
 *   shared    the invite has been sent at least once
 *   opened    someone has opened the link
 *   daysLeft  whole days until it runs out
 */
export function seatText(n, { partner, shared, opened, daysLeft }) {
  const said = clean(partner, 24);
  // ("my person": what a place without their name was started with)
  const name = said.toLowerCase() === 'my person' ? '' : said;
  const p = name || 'your person';
  const seen = name ? `${cap(name)} has seen` : 'They’ve seen';
  if (n === 0) {
    if (!shared) return { title: `${cap(p)}’s seat is still empty`, body: 'Send them your invite: it takes a minute to sit down next to you.' };
    if (opened) return { title: `${cap(p)} opened your invite`, body: `${seen} the couch. A little nudge from you might do it.` };
    return { title: `Your invite is waiting for ${p}`, body: 'Maybe it got buried. Send it again where they’ll see it?' };
  }
  if (n === 1) return { title: `Make it cozy for ${p}`, body: 'Put a record on, pin something to the wall: it’ll all be there when they sit down.' };
  const d = Math.max(1, Math.floor(Number(daysLeft) || 0));
  return {
    title: d <= 1 ? 'Your invite runs out tomorrow' : `Your invite lasts ${d} more days`,
    body: opened ? `${seen} it. One more nudge, or a doodle with the link?` : `Send ${p} a nudge, or a doodle with the link.`,
  };
}

/** The message for Firebase Cloud Messaging: a tap opens the invite in the app. */
export function seatMessage(text, sid) {
  return {
    notification: { title: text.title, body: text.body },
    data: { open: 'invite', kind: 'seat', sid },
    apns: { payload: { aps: { sound: 'default', 'thread-id': 'seat' } } },
  };
}

/**
 * The notes to keep and the totals to add, for one place with a live invite:
 * { note (merged into meta/seat), stats ({ field: +n }) }. `nudged` is the nudge just sent (or undefined).
 */
export function seatTally({ seat, openedAtMs, joined, nudged, now = Date.now() }) {
  const s = seat && typeof seat === 'object' ? seat : {};
  const counted = s.counted && typeof s.counted === 'object' ? s.counted : {};
  const note = {};
  const stats = {};
  const add = (k, v = 1) => (stats[k] = (stats[k] || 0) + v);
  const mark = {};
  const once = (k, ok) => {
    if (ok && !counted[k]) {
      mark[k] = true;
      add(k);
    }
  };
  once('invited', true);
  once('shared', !!s.sharedAtMs);
  if (mark.shared && VIAS.includes(s.via)) add(`via_${s.via}`);
  once('opened', !!openedAtMs);
  once('joined', joined);
  if (mark.joined) {
    note.joinedAtMs = now;
    if (Number(s.nudges) > 0) add('joinedAfterNudge');
    if (s.sharedAtMs) add('hoursToJoinTotal', Math.round((now - Number(s.sharedAtMs)) / HOUR));
  }
  if (nudged !== undefined) {
    note.nudges = nudged + 1;
    note.nudgedAtMs = now;
    add(`nudge${nudged + 1}`);
  }
  if (Object.keys(mark).length) note.counted = mark;
  return { note, stats };
}

/** whole days left on an invite */
export const daysLeft = (expiresAtMs, now = Date.now()) => Math.floor((expiresAtMs - now) / DAY);
