/**
 * The two of you, texting. Messages are kept a day to a document (spaces/{id}/meta/chat-2026-12-23, by UTC day):
 *   { m: { [message id]: { by, text, at } } }        (one you took back has gone: true and no text)
 * so opening Soultied reads a few documents, not one for every message. Beside them, meta/chat keeps what the
 * widgets and the unread mark need:
 *   { last: { [uid]: { id, text, at } }, seen: { [uid]: at of the newest message they've seen } }
 * The iPhone does the same (SoultiedCore's Chat.swift).
 */

/**
 * Whether the website shows the chat in a real place (the demo room always does). Off until version 2.2 is on the App
 * Store: an iPhone on 2.1 would get your message as a notification, with nowhere to answer it.
 */
export const CHAT_ON_WEB = false;

export const CHAT_PREFIX = 'chat-';
export const CHAT_MAX = 500;

export interface ChatMessage {
  id: string;
  by: string;
  text: string;
  at: number;
}

export interface ChatDoc {
  last: Record<string, { id: string; text: string; at: number }>;
  seen: Record<string, number>;
}

const isMap = (v: unknown): v is Record<string, unknown> => !!v && typeof v === 'object' && !Array.isArray(v);
const num = (v: unknown) => (typeof v === 'number' && Number.isFinite(v) ? v : 0);

/** the document a message from this moment goes in */
export const chatDocName = (at: number) => CHAT_PREFIX + new Date(at).toISOString().slice(0, 10);

/** what you typed, ready to send: no spaces round it, no more than two line breaks in a row, not too long */
export const chatClean = (s: string) =>
  [...s.replace(/\r\n?/g, '\n').replace(/\n{3,}/g, '\n\n').trim()].slice(0, CHAT_MAX).join('');

/** a day's document, as messages (what was taken back left out) */
export function chatDay(id: string, raw: unknown): { id: string; messages: ChatMessage[] } | null {
  if (!isMap(raw) || !/^chat-\d{4}-\d{2}-\d{2}$/.test(id)) return null;
  const m = isMap(raw.m) ? raw.m : {};
  const messages = Object.entries(m).flatMap(([key, v]) =>
    isMap(v) && typeof v.by === 'string' && v.by && typeof v.text === 'string' && v.text && v.gone !== true ? [{ id: key, by: v.by, text: v.text.slice(0, CHAT_MAX * 2), at: num(v.at) }] : []
  );
  return { id, messages };
}

/** every message, oldest first */
export const chatAll = (days: Array<{ messages: ChatMessage[] }>): ChatMessage[] =>
  days.flatMap((d) => d.messages).sort((a, b) => a.at - b.at || (a.id < b.id ? -1 : 1));

export function normalizeChat(raw: unknown): ChatDoc {
  const r = isMap(raw) ? raw : {};
  const last: ChatDoc['last'] = {};
  for (const [uid, v] of Object.entries(isMap(r.last) ? r.last : {}))
    if (isMap(v) && typeof v.text === 'string' && typeof v.id === 'string') last[uid] = { id: v.id, text: v.text, at: num(v.at) };
  const seen: ChatDoc['seen'] = {};
  for (const [uid, v] of Object.entries(isMap(r.seen) ? r.seen : {})) if (num(v)) seen[uid] = num(v);
  return { last, seen };
}

/** what they've said since you last looked */
export const chatUnread = (all: ChatMessage[], doc: ChatDoc, me: string, them: string | null) => (them ? all.filter((m) => m.by === them && m.at > (doc.seen[me] || 0)) : []);
