import React, { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { useApp } from '../context/AppContext';
import { useSharedDoc, newKey } from '../together/useSharedDoc';
import { useSharedList } from '../together/useSharedList';
import { CHAT_MAX, CHAT_PREFIX, chatAll, chatClean, chatDay, chatDocName, chatUnread, normalizeChat, type ChatMessage } from '../together/chat';
import { nudge } from '../cloud/push';
import { tone } from '../escape/sfx';
import { AvatarThumb } from './PixelAvatarRenderer';
import { Sprite } from './games/Pixel';

/**
 * Texting each other, in the corner of the room: a speech-bubble button that opens a small conversation (the iPhone
 * app has the same one, between your names on Home). What it's kept in is in together/chat.ts.
 */

const BUBBLE = ['..kkkkkkkk..', '.kpppppppPk.', 'kpppppppppPk', 'kpprpprppPPk', 'kpprpprpprPk', 'kpppppppppPk', '.kppppppPPk.', '..kppkkkkk..', '..kpk.......', '..kk........'];
const BUBBLE_PAL = { k: '#3a2a26', p: '#fffaf0', P: '#e3d3b3', r: '#b8674f' };
const DAY = 86_400_000;

const time = (at: number) => new Date(at).toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
const dayName = (at: number) => {
  const d = new Date(at);
  const days = Math.round((new Date().setHours(0, 0, 0, 0) - new Date(at).setHours(0, 0, 0, 0)) / DAY);
  return days === 0 ? 'Today' : days === 1 ? 'Yesterday' : d.toLocaleDateString([], { weekday: 'long', day: 'numeric', month: 'short' });
};

/** the demo room's last few messages (in one day's document, whichever day it is) */
const demoDays = () => {
  const now = Date.now();
  const said: Array<[string, string, number]> = [
    ['user-rohan', 'did you eat', 200],
    ['user-aanya', 'yes. maggi counts', 197],
    ['user-rohan', 'it does not', 196],
    ['user-aanya', 'it had an egg in it', 195],
    ['user-rohan', 'okay it counts', 190],
    ['user-aanya', 'text me when you land', 62],
    ['user-rohan', 'landed! call you from the cab?', 4],
  ];
  return { [chatDocName(now)]: { m: Object.fromEntries(said.map(([by, text, ago], i) => [`m-demo-${i}`, { by, text, at: now - ago * 60e3 }])) } };
};
const demoChat = () => ({ last: {}, seen: { 'user-aanya': Date.now() - 62 * 60e3, 'user-rohan': Date.now() - 62 * 60e3 } });

export const ChatDock: React.FC = () => {
  const { currentUser, partnerUser, space } = useApp();
  const me = currentUser.id;
  const them = partnerUser?.id || null;
  const name = partnerUser?.name || 'your person';
  const [open, setOpen] = useState(false);
  const [days, setDays] = useState(7);
  const [text, setText] = useState('');
  const from = useMemo(() => chatDocName(Date.now() - days * DAY), [days]);
  const list = useSharedList(CHAT_PREFIX, chatDay, demoDays, true, from);
  const info = useSharedDoc('chat', normalizeChat, demoChat);
  const all = useMemo(() => chatAll(list.items), [list.items]);
  const unread = chatUnread(all, info.doc, me, them);
  const newest = unread[unread.length - 1];

  // reading it (only while the page is really in front of you)
  const markSeen = useCallback(() => {
    if (open && newest && document.visibilityState === 'visible') info.write({ seen: { [me]: newest.at } });
  }, [open, newest, info, me]);
  useEffect(() => {
    markSeen();
    document.addEventListener('visibilitychange', markSeen);
    return () => document.removeEventListener('visibilitychange', markSeen);
  }, [markSeen]);

  // something new came in: a soft pop
  const heard = useRef<string | null>(null);
  useEffect(() => {
    if (newest && heard.current !== null && heard.current !== newest.id) tone(880, 0.06, 0, 'triangle', 0.03);
    heard.current = newest?.id || heard.current || '';
  }, [newest]);

  const end = useRef<HTMLDivElement | null>(null);
  const lastId = all[all.length - 1]?.id;
  useEffect(() => {
    if (open) end.current?.scrollIntoView({ block: 'end' });
  }, [open, lastId]);

  const put = useCallback(
    (m: ChatMessage) => {
      list.patch(chatDocName(m.at), { m: { [m.id]: { by: m.by, text: m.text, at: m.at } } });
      info.write({ last: { [m.by]: { id: m.id, text: m.text, at: m.at } } });
    },
    [list, info]
  );
  const send = () => {
    const t = chatClean(text);
    if (!t) return;
    put({ id: newKey('m-'), by: me, text: t, at: Math.max(Date.now(), (all[all.length - 1]?.at || 0) + 1) });
    setText('');
    if (list.mode === 'cloud' && them) nudge(space?.id, 'chat', { text: t.slice(0, 140) });
    if (list.mode === 'demo' && them) window.setTimeout(() => put({ id: newKey('m-'), by: them, text: 'haha okay okay', at: Date.now() }), 2400);
  };
  const takeBack = (m: ChatMessage) => {
    list.patch(chatDocName(m.at), { m: { [m.id]: { text: '', gone: true } } });
    if (info.doc.last[me]?.id === m.id) {
      const before = all.filter((x) => x.by === me && x.id !== m.id).pop();
      info.write({ last: { [me]: before ? { id: before.id, text: before.text, at: before.at } : { id: '', text: '', at: 0 } } });
    }
  };

  const theirSeen = them ? info.doc.seen[them] || 0 : 0;
  const seenId = all.filter((m) => m.by === me && m.at <= theirSeen).pop()?.id;

  return (
    <div className="fixed right-3 bottom-3 z-[31] px-ui flex flex-col items-end gap-2">
      {open && (
        <section className="px-box px-shadow px-pop flex flex-col" style={{ width: 'min(92vw, 340px)', height: 'min(70dvh, 460px)' }} aria-label={`Chat with ${name}`}>
          <header className="flex items-center gap-2 px-3 py-2" style={{ borderBottom: '3px solid var(--paper-2)' }}>
            {partnerUser && <AvatarThumb config={partnerUser.avatar} region="head" size={32} />}
            <span className="flex-1 min-w-0">
              <strong className="block truncate leading-tight">{name}</strong>
              <span className="block text-xs opacity-70">{partnerUser?.status === 'online' ? 'Here now' : 'They’ll see it when they’re back'}</span>
            </span>
            <button className="px-btn px-btn--paper px-btn--small" onClick={() => setOpen(false)} aria-label="Close the chat">
              ✕
            </button>
          </header>
          <div className="flex-1 overflow-y-auto px-3 py-2 flex flex-col gap-1" role="log" aria-live="polite">
            {all.length === 0 ? (
              <p className="text-sm opacity-70 text-center my-auto">Say anything. It goes to {name}’s phone too.</p>
            ) : (
              list.mode === 'cloud' &&
              days < 370 && (
                <button className="px-link text-xs self-center" onClick={() => setDays((d) => d + 30)}>
                  Earlier messages
                </button>
              )
            )}
            {all.map((m, i) => {
              const mine = m.by === me;
              const before = all[i - 1];
              const after = all[i + 1];
              const newDay = !before || new Date(before.at).toDateString() !== new Date(m.at).toDateString();
              const ends = !after || after.by !== m.by || after.at - m.at > 10 * 60e3;
              return (
                <React.Fragment key={m.id}>
                  {newDay && <div className="text-xs font-bold opacity-60 text-center mt-2">{dayName(m.at)}</div>}
                  <div
                    className={`max-w-[80%] px-2.5 py-1.5 text-sm leading-snug whitespace-pre-wrap break-words ${mine ? 'self-end' : 'self-start'}`}
                    style={{ background: mine ? '#fbe3d3' : '#fffaf0', boxShadow: `0 0 0 2px ${mine ? '#d9a48e' : '#d8c8a6'}` }}
                  >
                    {m.text}
                  </div>
                  {ends && (
                    <div className={`text-[11px] opacity-60 mb-1 ${mine ? 'self-end' : 'self-start'}`}>
                      {time(m.at)}
                      {m.id === seenId ? ' · Seen' : ''}
                      {mine && (
                        <button className="px-link ml-2" onClick={() => takeBack(m)}>
                          Take it back
                        </button>
                      )}
                    </div>
                  )}
                </React.Fragment>
              );
            })}
            <div ref={end} />
          </div>
          <form
            className="flex gap-2 p-2"
            style={{ background: 'var(--paper-2)' }}
            onSubmit={(e) => {
              e.preventDefault();
              send();
            }}
          >
            <input className="px-input flex-1 min-w-0" value={text} maxLength={CHAT_MAX} placeholder={`Message ${name}`} aria-label={`Message ${name}`} autoFocus onChange={(e) => setText(e.target.value)} />
            <button className="px-btn px-btn--small" type="submit" disabled={!chatClean(text)}>
              Send
            </button>
          </form>
        </section>
      )}
      {!open && (
        <div className="flex items-end gap-2">
          {newest && (
            <button className="px-box px-pop px-3 py-2 text-sm text-left max-w-[220px] leading-snug" style={{ cursor: 'pointer' }} onClick={() => setOpen(true)}>
              <strong>{name}:</strong> {newest.text.length > 90 ? `${newest.text.slice(0, 89)}…` : newest.text}
            </button>
          )}
          <button className="px-btn px-btn--paper relative" onClick={() => setOpen(true)} aria-label={unread.length ? `Chat: ${unread.length} new from ${name}` : `Chat with ${name}`}>
            <Sprite rows={BUBBLE} pal={BUBBLE_PAL} scale={3} />
            {unread.length > 0 && (
              <span className="absolute -top-2 -right-1 px-1.5 text-xs font-bold" style={{ background: 'var(--thread, #c4453f)', color: '#fff4e2' }}>
                {unread.length > 9 ? '9+' : unread.length}
              </span>
            )}
          </button>
        </div>
      )}
    </div>
  );
};
