/**
 * Soultied's small server (Firebase Cloud Functions, in Mumbai).
 *
 *   plusOrder   GET:  Plus's prices (in rupees, and from anywhere else)
 *               POST {plan: 'month'|'year'}: a Razorpay order to pay (India, in rupees)
 *               POST {plan, provider: 'dodo'}: a Dodo Payments checkout page (anywhere else)
 *   plusCode    POST {orderId, paymentId?, signature?} (or just {paymentId}),
 *               or {provider: 'dodo', paymentId}: the code for a paid order
 *   plusApple   POST {sid, jws} from the iPhone app, signed in (Authorization: Bearer <Firebase ID token)):
 *               an App Store subscription's signed transaction; once it checks out, the place has Plus
 *               until the subscription's period ends
 *   appleNotify POST from Apple (App Store Server Notifications, version 2): renewals push Plus's end
 *               date on, refunds take it away
 *   pushNote    POST {sid, kind, args} from the app or soultied.app, signed in: a notification on your
 *               person's iPhone (you sealed today's letter, sent a hug, made your move…); push.js decides
 *               whether, and what it says
 *   seatNudges  any method, no sign-in: the hourly look at every invite that's still open (a GitHub Action
 *               asks for it each hour, and it does nothing if it ran in the last 20 minutes). Nudges the
 *               one who sent it while their person's seat is empty, and keeps the totals in stats/seat;
 *               seat.js decides when, and what it says
 *
 * Keys live in Google's Secret Manager (RAZORPAY_KEY_ID, RAZORPAY_KEY_SECRET and
 * DODO_API_KEY); the GitHub Action that deploys this puts them there ("unset" for a
 * way to pay that isn't set up yet). Rupee prices are in paise (PLUS_MONTH_PAISE,
 * PLUS_YEAR_PAISE); Dodo's prices are the ones on its products (DODO_PRODUCT_MONTH,
 * DODO_PRODUCT_YEAR), in DODO_MODE 'test' or 'live'.
 */
import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore, Timestamp } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions';
import { defineInt, defineSecret, defineString } from 'firebase-functions/params';
import { onRequest } from 'firebase-functions/v2/https';
import { getAuth } from 'firebase-admin/auth';
import { dodoApi, PlusError, plusService, razorpayApi } from './plus.js';
import { APPLE, AppleError, checkTransaction, verifyAppleJws } from './apple.js';
import { getMessaging } from 'firebase-admin/messaging';
import { PUSH_GROUP, pushMessage, pushPlan, pushText } from './push.js';
import { daysLeft, RUN_GAP, seatMessage, seatPlan, seatTally, seatText } from './seat.js';

initializeApp();

const KEY_ID = defineSecret('RAZORPAY_KEY_ID');
const KEY_SECRET = defineSecret('RAZORPAY_KEY_SECRET');
const MONTH = defineInt('PLUS_MONTH_PAISE', { default: 14900, description: 'Soultied Plus for a month, in paise' });
const YEAR = defineInt('PLUS_YEAR_PAISE', { default: 119900, description: 'Soultied Plus for a year, in paise' });
const DODO_KEY = defineSecret('DODO_API_KEY');
const DODO_MODE = defineString('DODO_MODE', { default: 'test', description: "Dodo Payments: 'test' or 'live'" });
const DODO_MONTH = defineString('DODO_PRODUCT_MONTH', { default: 'unset', description: 'Dodo product id (pdt_…) for a month of Plus' });
const DODO_YEAR = defineString('DODO_PRODUCT_YEAR', { default: 'unset', description: 'Dodo product id (pdt_…) for a year of Plus' });

/** Only Soultied's own pages (and previews of them) can ask. */
const ORIGINS = ['https://soultied.app', 'https://www.soultied.app', /\.run\.app$/, /^http:\/\/localhost(:\d+)?$/, /^http:\/\/127\.0\.0\.1(:\d+)?$/];

const OPTS = { region: 'asia-south1', cors: ORIGINS, secrets: [KEY_ID, KEY_SECRET, DODO_KEY], maxInstances: 5, memory: '256MiB', timeoutSeconds: 30 };

/** where Dodo's checkout sends you back to: the Plus page you came from (only Soultied's own) */
const PLUS_PAGE = 'https://soultied.app/plus/';
function plusPage(req) {
  const o = String(req.get('origin') || '');
  return ORIGINS.some((x) => (typeof x === 'string' ? x === o : x.test(o))) && /^https?:\/\/[^/]+$/.test(o) ? `${o}/plus/` : PLUS_PAGE;
}

/** Makes each order's code once, in one go: the order's record and the code in Soultied's list. */
const store = {
  async claim(orderId, mint) {
    const db = getFirestore();
    const orderRef = db.collection('plusOrders').doc(orderId);
    return db.runTransaction(async (tx) => {
      const snap = await tx.get(orderRef);
      if (snap.exists) {
        const d = snap.data();
        return { code: d.code, plan: d.plan, validUntil: d.validUntil.toMillis() };
      }
      const m = mint();
      const until = Timestamp.fromMillis(m.validUntil);
      tx.create(db.collection('plusCodes').doc(m.hash), {
        plan: m.plan,
        days: m.days,
        validUntil: until,
        activations: [],
        orderId,
        createdAt: FieldValue.serverTimestamp(),
      });
      tx.create(orderRef, {
        code: m.code,
        hash: m.hash,
        plan: m.plan,
        validUntil: until,
        paymentId: m.paymentId,
        createdAt: FieldValue.serverTimestamp(),
      });
      return { code: m.code, plan: m.plan, validUntil: m.validUntil };
    });
  },
};

/** A price setting, or Plus's usual price if it isn't set (at least ₹1). */
function paise(param, usual) {
  const v = Number(param.value());
  return Number.isInteger(v) && v >= 100 ? v : usual;
}

/** a key that's really there (the deploy puts "unset" for a way to pay that isn't set up yet) */
const real = (v) => {
  const t = String(v || '').trim();
  return t && t.toLowerCase() !== 'unset' ? t : '';
};

/** Dodo's product prices change rarely: ask again every ten minutes. */
let pricesCache = { at: 0, value: null };

function service() {
  const keyId = real(KEY_ID.value());
  const keySecret = real(KEY_SECRET.value());
  const dodoKey = real(DODO_KEY.value());
  return plusService({
    razorpay: keyId && keySecret ? razorpayApi(keyId, keySecret) : null,
    dodo: dodoKey ? dodoApi(dodoKey, DODO_MODE.value() === 'live' ? 'live' : 'test') : null,
    dodoProducts: { month: real(DODO_MONTH.value()), year: real(DODO_YEAR.value()) },
    store,
    prices: { month: paise(MONTH, 14900), year: paise(YEAR, 119900) },
    keyId,
    keySecret,
  });
}

async function prices() {
  if (pricesCache.value && Date.now() - pricesCache.at < 10 * 60 * 1000) return pricesCache.value;
  const value = await service().prices();
  pricesCache = { at: Date.now(), value };
  return value;
}

function reply(res, work) {
  return work().then(
    (body) => res.json(body),
    (err) => {
      if (err instanceof PlusError) return res.status(err.status).json({ error: err.code, message: err.message });
      logger.error('Soultied Plus', err);
      return res.status(502).json({ error: 'failed', message: 'Something went wrong on our side. Try again in a moment.' });
    },
  );
}

export const plusOrder = onRequest(OPTS, (req, res) => {
  if (req.method === 'GET') return reply(res, prices);
  if (req.method !== 'POST') return res.status(405).json({ error: 'method' });
  const plan = String(req.body?.plan || '');
  if (req.body?.provider === 'dodo') return reply(res, () => service().dodoCheckout(plan, plusPage(req)));
  return reply(res, () => service().order(plan));
});

export const plusCode = onRequest(OPTS, (req, res) => {
  if (req.method !== 'POST') return res.status(405).json({ error: 'method' });
  const b = req.body || {};
  return reply(res, () =>
    service().code({
      provider: b.provider === 'dodo' ? 'dodo' : 'razorpay',
      orderId: String(b.orderId || ''),
      paymentId: String(b.paymentId || ''),
      signature: String(b.signature || ''),
    }),
  );
});

/* ---------- Plus from the App Store (the iPhone app) ---------- */

/** no secrets needed: Apple's signatures are checked against Apple's root certificate */
const APPLE_OPTS = { region: 'asia-south1', maxInstances: 5, memory: '256MiB', timeoutSeconds: 30 };

/**
 * A checked subscription, for a place: remembered under its original transaction (so one subscription can't
 * be claimed by somebody else's account too), and the place has Plus until its period ends (a longer Plus the
 * place already has stays).
 */
async function plusFromApple(sid, uid, t) {
  const db = getFirestore();
  const space = db.collection('spaces').doc(sid);
  const sub = db.collection('appleSubs').doc(t.originalTransactionId);
  return db.runTransaction(async (tx) => {
    const [s, b] = await Promise.all([tx.get(space), tx.get(sub)]);
    if (!s.exists || !(s.data().members || []).includes(uid)) throw new AppleError('place', 403);
    if (b.exists && b.data().uid !== uid) throw new AppleError('taken', 409);
    const cur = s.data().plus?.until?.toMillis?.() ?? 0;
    tx.set(
      sub,
      { uid, sid, plan: t.plan, expires: Timestamp.fromMillis(t.expires), environment: t.environment, updatedAt: FieldValue.serverTimestamp() },
      { merge: true },
    );
    if (t.expires > cur) {
      tx.update(space, { plus: { by: uid, until: Timestamp.fromMillis(t.expires), store: 'apple', plan: t.plan, tx: t.originalTransactionId } });
    }
    return { ok: true, until: Math.max(cur, t.expires) };
  });
}

export const plusApple = onRequest(APPLE_OPTS, async (req, res) => {
  if (req.method !== 'POST') return res.status(405).json({ error: 'method' });
  try {
    const token = String(req.get('authorization') || '').replace(/^Bearer\s+/i, '');
    const who = await getAuth()
      .verifyIdToken(token)
      .catch(() => {
        throw new AppleError('signin', 401);
      });
    const sid = String(req.body?.sid || '');
    if (!sid) throw new AppleError('place', 400);
    const t = checkTransaction(verifyAppleJws(req.body?.jws), { uid: who.uid });
    return res.json(await plusFromApple(sid, who.uid, t));
  } catch (e) {
    if (e instanceof AppleError) return res.status(e.status).json({ error: e.code });
    logger.error('Plus from the App Store', e);
    return res.status(502).json({ error: 'failed' });
  }
});

/** App Store Server Notifications (version 2): set this function's address for both Production and Sandbox. */
export const appleNotify = onRequest(APPLE_OPTS, async (req, res) => {
  if (req.method !== 'POST') return res.status(405).json({ error: 'method' });
  try {
    const n = verifyAppleJws(req.body?.signedPayload);
    const info = n.data?.signedTransactionInfo ? verifyAppleJws(n.data.signedTransactionInfo) : null;
    if (!info || !APPLE.bundleIds.includes(info.bundleId)) return res.json({ ok: true, ignored: true });
    const db = getFirestore();
    const original = String(info.originalTransactionId || '');
    const sub = await db.collection('appleSubs').doc(original).get();
    // (a subscription the app hasn't told us about yet: it will, the next time it's opened)
    if (!sub.exists) return res.json({ ok: true, unknown: true });
    const { sid, uid } = sub.data();
    const space = db.collection('spaces').doc(sid);
    const type = String(n.notificationType || '');
    const expires = Number(info.expiresDate) || 0;
    await db.runTransaction(async (tx) => {
      const s = await tx.get(space);
      if (!s.exists) return;
      const p = s.data().plus || {};
      const cur = p.until?.toMillis?.() ?? 0;
      const ours = p.store === 'apple' && p.tx === original;
      if (type === 'REFUND' || type === 'REVOKE' || info.revocationDate) {
        if (ours && cur > Date.now()) tx.update(space, { 'plus.until': Timestamp.fromMillis(Date.now()) });
      } else if (expires > cur && expires > Date.now()) {
        tx.update(space, { plus: { by: uid, until: Timestamp.fromMillis(expires), store: 'apple', plan: APPLE.products[info.productId] || 'month', tx: original } });
      }
      tx.set(sub.ref, { expires: Timestamp.fromMillis(expires), last: type, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
    });
    return res.json({ ok: true });
  } catch (e) {
    logger.warn('App Store notification', e?.code || e);
    return res.status(e instanceof AppleError ? 400 : 500).json({ error: e?.code || 'failed' });
  }
});

/* ---------- notifications on your person's iPhone ---------- */

const PUSH_OPTS = { region: 'asia-south1', cors: ORIGINS, maxInstances: 10, memory: '256MiB', timeoutSeconds: 20 };

export const pushNote = onRequest(PUSH_OPTS, async (req, res) => {
  if (req.method !== 'POST') return res.status(405).json({ error: 'method' });
  let who;
  try {
    who = await getAuth().verifyIdToken(String(req.get('authorization') || '').replace(/^Bearer\s+/i, ''));
  } catch {
    return res.status(401).json({ error: 'signin' });
  }
  const sid = String(req.body?.sid || '');
  const kind = String(req.body?.kind || '');
  const args = req.body?.args && typeof req.body.args === 'object' ? req.body.args : {};
  if (!sid || !PUSH_GROUP[kind]) return res.status(400).json({ error: 'kind' });
  try {
    const db = getFirestore();
    const space = await db.collection('spaces').doc(sid).get();
    const members = space.exists ? space.data().members || [] : [];
    if (!members.includes(who.uid)) return res.status(403).json({ error: 'place' });
    const to = members.find((m) => m !== who.uid);
    if (!to) return res.json({ ok: true, sent: 0, why: 'alone' });
    const me = await db.collection('spaces').doc(sid).collection('members').doc(who.uid).get();
    const text = pushText(kind, args, me.exists ? me.data().name : '');
    if (!text) return res.status(400).json({ error: 'kind' });
    const ref = db.collection('spaces').doc(sid).collection('meta').doc('push');
    // decided (and the time noted) in one go, so two taps at once send one notification
    const plan = await db.runTransaction(async (tx) => {
      const p = pushPlan((await tx.get(ref)).data(), { from: who.uid, to, kind, args });
      if (p.send) tx.set(ref, { sent: { [p.key]: Date.now() } }, { merge: true });
      return p;
    });
    if (!plan.send) return res.json({ ok: true, sent: 0, why: plan.why });
    const out = await getMessaging().sendEachForMulticast({ ...pushMessage(kind, text, sid, plan.quiet), tokens: plan.tokens });
    // phones that have gone (the app deleted, notifications reset): forget them
    const gone = {};
    out.responses.forEach((r, i) => {
      const c = r.error?.code || '';
      if (c === 'messaging/registration-token-not-registered' || c === 'messaging/invalid-registration-token') gone[plan.keys[i]] = FieldValue.delete();
    });
    if (Object.keys(gone).length) await ref.set({ devices: { [to]: gone } }, { merge: true });
    return res.json({ ok: true, sent: out.successCount });
  } catch (e) {
    logger.error('pushNote', e);
    return res.status(500).json({ error: 'failed' });
  }
});

/* ---------- your person's seat, while it's empty: nudges to whoever sent the invite, and the totals ---------- */

const SEAT_OPTS = { region: 'asia-south1', maxInstances: 1, memory: '256MiB', timeoutSeconds: 120 };

/** one place with a live invite: the notes and totals, and a nudge if one's due. Adds to `stats`. */
async function seatOne(db, inv, now, stats) {
  const d = inv.data();
  const sid = typeof d.spaceId === 'string' ? d.spaceId : '';
  if (!sid) return 'no place';
  const spaceRef = db.collection('spaces').doc(sid);
  const space = await spaceRef.get();
  if (!space.exists) return 'no place';
  const s = space.data();
  // an older invite of a place that has made a fresh one
  if (String(s.inviteCode || '').toUpperCase() !== inv.id.toUpperCase()) return 'old';
  const joined = !!s.partnerId || (s.members || []).length > 1;
  const seatRef = spaceRef.collection('meta').doc('seat');
  const seat = (await seatRef.get()).data() || {};
  const expiresAtMs = d.expiresAt?.toMillis ? d.expiresAt.toMillis() : 0;
  const openedAtMs = Number(d.openedAtMs) || 0;

  let nudged;
  if (!joined) {
    const pushRef = spaceRef.collection('meta').doc('push');
    const push = (await pushRef.get()).data() || {};
    const who = s.creatorId;
    const devices = Object.entries((push.devices && push.devices[who]) || {}).filter(([, v]) => v && typeof v.token === 'string' && v.token);
    const tz = devices.map(([, v]) => v).sort((a, b) => (Number(b.at) || 0) - (Number(a.at) || 0))[0]?.tz ?? null;
    const off = push.prefs && push.prefs[who] && push.prefs[who].seat === false;
    const plan = seatPlan({ seat, expiresAtMs, joined, tz, phone: devices.length > 0 && !off, now });
    if (plan.send) {
      const text = seatText(plan.n, { partner: s.partnerPlaceholderName, shared: !!seat.sharedAtMs, opened: !!openedAtMs, daysLeft: daysLeft(expiresAtMs, now) });
      const out = await getMessaging().sendEachForMulticast({ ...seatMessage(text, sid), tokens: devices.map(([, v]) => v.token) });
      const gone = {};
      out.responses.forEach((r, i) => {
        const c = r.error?.code || '';
        if (c === 'messaging/registration-token-not-registered' || c === 'messaging/invalid-registration-token') gone[devices[i][0]] = FieldValue.delete();
      });
      if (Object.keys(gone).length) await pushRef.set({ devices: { [who]: gone } }, { merge: true });
      if (out.successCount > 0) nudged = plan.n;
    }
  }
  const t = seatTally({ seat, openedAtMs, joined, nudged, now });
  if (Object.keys(t.note).length) await seatRef.set(t.note, { merge: true });
  for (const [k, v] of Object.entries(t.stats)) stats[k] = (stats[k] || 0) + v;
  return nudged !== undefined ? `nudge ${nudged + 1}` : joined ? 'joined' : 'waiting';
}

export const seatNudges = onRequest(SEAT_OPTS, async (req, res) => {
  const db = getFirestore();
  const now = Date.now();
  const statsRef = db.collection('stats').doc('seat');
  try {
    // once at a time, and not more than every 20 minutes, however often it's asked
    const go = await db.runTransaction(async (tx) => {
      const last = Number((await tx.get(statsRef)).data()?.lastRunMs) || 0;
      if (now - last < RUN_GAP) return false;
      tx.set(statsRef, { lastRunMs: now }, { merge: true });
      return true;
    });
    if (!go) return res.json({ ok: true, ran: false });
    const live = await db.collection('invites').where('expiresAt', '>', Timestamp.fromMillis(now)).limit(1000).get();
    const stats = {};
    const seen = {};
    for (const inv of live.docs) {
      try {
        const r = await seatOne(db, inv, now, stats);
        seen[r] = (seen[r] || 0) + 1;
      } catch (e) {
        logger.warn('seatNudges', inv.id, e);
      }
    }
    const add = Object.fromEntries(Object.entries(stats).map(([k, v]) => [k, FieldValue.increment(v)]));
    // (update, so lastRun is this run's alone)
    await statsRef.update({ ...add, lastRun: seen });
    return res.json({ ok: true, ran: true, invites: live.size, ...seen });
  } catch (e) {
    logger.error('seatNudges', e);
    return res.status(500).json({ error: 'failed' });
  }
});
