# Handoff

Shared between Claude and Codex. Keep it short: what's going on, what changed last, what was really tested, what's
next. Everything older is in `docs/history-2026.md` (how each game, look and feature works, and why).

- `main` is what's live: soultied.app deploys from it, Firebase's rules and functions too, and `[testflight]` in a
  commit message sends the iPhone app to TestFlight.
- Claude pushes only to `main`, through Google AI Studio (Code › + › Upload Zip file, then the GitHub button). It
  carries text files only.

## Now (23 Dec 2026): 2.2, the first week

2.1 is on the App Store. A review of the whole app found that most of what loses a couple happens before there are two
of them, so 2.2 is about that:

- **Invite links open the app.** `public/apple-app-site-association` (and `.well-known/`), the `associated-domains`
  entitlement in `native/project.yml`, and `soultied.app/seat/` offering the app to iPhones that don't have it (the code
  is copied for the app's Paste button).
- **Two places become one** (`JoinInstead.swift`, `AppModel.joinInstead`). If you'd each made a place, an invite did
  nothing. Now the link, or "They sent me one" on Home, moves you into theirs as you are.
- **Practice rounds** (`LiveSession.practise`). Every live game but Doodle Guess can be played against its demo bot:
  before your person's here, or as a warm-up while you wait for them. Nothing is saved or sent, and a real game takes
  over the moment they join. The whole Play tab was greyed out before.
- **The first letter** (`FirstLetter`, `PlaceModel.waitingLetter`). You can answer today's cards alone; they find it
  sealed when they move in, even days later.
- **The free week starts again when your person sits down** (`members/{uid}.joinedAtMs`, `SpaceDoc.freeWeekUntil`; the
  website's AppContext does the same). Couples from before have no `joinedAtMs`, and nothing changes for them.
- **Reminders** (`Reminders.swift`, `Push.planReminders`). The phone's own: tonight's letter, then 1, 2, 4 and 7 days
  on and no more; a week before, the day before and the day you meet; the evening before the free week ends. One a day
  at most, planned again each time the app closes, with a switch in Notifications.
- **The font.** 2 read as 8 ("$89.99 a year"), 7 as 1, C as O, and "fi" as "A". Redrawn in `scripts/pixel-five.py`,
  which the builds already run.
- **Rules:** a new place can't come with Plus in it or a date in the future (`firestore.rules`).
- Small: a rating can be asked for again after four months; "Five games are free" says the real number; an invite with
  no name no longer opens with "my person"; game start screens keep their button at the bottom.
- **Gone:** nine empty components, `untitled.tsx`, seven unused packages, and the workflows of the old web-shell iPhone
  app (`ios.yml`, `testflight.yml`), which could have sent the wrong app to testers. `ios/App/App/Assets.xcassets` stays:
  the app's icons are made there.

## Tested

- Core: 140 tests on Linux, 9 of them new (`FirstWeekTests`). `tied-check`, `trap-check` and `trust-check`: every floor,
  course and level can be finished.
- Rules: 17 checks against the Firestore emulator, today's app version included.
- Website: `tsc`, the build, and `/seat/` on an iPhone and a desktop.
- **Not yet:** the SwiftUI screens (they build only on CI), and invite links on a real iPhone.

## Next

1. CI: does it build, and do `play`, the posters, `letters` and `plus-plans` look right on `native-shots`?
2. TestFlight. If the upload refuses the entitlement, tick **Associated Domains** under Identifiers ›
   `app.soultied.ios` › Capabilities.
3. On two iPhones: tap an invite link with the app installed; again when both of you have a place already; a practice
   round that your person interrupts by joining.
4. Vedanth, after New Year: swap the icon back (`scripts/ios-assets.mjs`).

## Working in this repo

- Keep the TypeScript and Swift versions in step. Shared logic gets fixtures in `scripts/native-fixtures.ts` and tests
  in `native/SoultiedCore/Tests`. The core builds on Linux (Swift 6.2): `SOULTIED_FIXTURES=… swift test`.
- The iPhone workflow runs only when `native/**` or the other paths in it change. Its screenshots go to `native-shots`.
- New files use LF line endings. Never commit `zz-test.config.ts`.
- Words: cozy, but clear about what a feature does. Explain anything Soultied-only (stitches, After dark) the first
  time it comes up.
- Pixelify Sans only, pixel characters only, no service logos. Aanya and Rohan are made up.
