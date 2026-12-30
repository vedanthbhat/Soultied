# Handoff

Shared between Claude and Codex. Keep it short: what's going on, what changed last, what was really tested, what's
next. Everything older is in `docs/history-2026.md` (how each game, look and feature works, and why).

- `main` is what's live: soultied.app deploys from it, Firebase's rules and functions too, and `[testflight]` in a
  commit message sends the iPhone app to TestFlight.
- Claude pushes only to `main`, through Google AI Studio (Code › + › Upload Zip file, then the GitHub button). It
  carries text files only.

## 30 Dec 2026: nothing flickers, pops or vanishes (2.3, the build after 1128)
Vedanth, on 1128: "the beanstalk on level one is glitching in tied", then "check for all these… these bugs should not come through in builds". It had been looked at in stills only.
- **The glitch finder** (`native/Glitches`, how to run it is at the top of its `main.swift`) plays every Tied, Trap Swap and Trust Fall level and every moving scene, frame by frame. EDGE: there in the whole level but not in a screenful (thrown away because its top's off the screen; the camera also goes ~76 rows under the level, for the thumbs). FLICKER: pixels swapping back over 14 times a second. POP: a frame that changes far more than its neighbours. **native-ios.yml runs it before every build and nothing goes to TestFlight if it finds anything.** Add new games and scenes to it.
- Rules it taught: draw by where a thing is in the level, not by where its moving end is; things fade in and out, or go off the screen; nothing blinks across the screen, nothing flashes the whole screen, ever (lightning did, 30 times a second); repeating stripes and windows wide enough for the speed they go.
- Fixed: the beanstalk (rooted in a pot now, behind the ledges), steam and bubbles, lightning, the cat's paw, gumballs and meteors (they burst; they didn't use to end), the wheels' legs, Halfway's trains and crossings, the heave in Tug of War, the lamp in Quick Draw, the running bob, crumbling ledges.
- `Platform.riding`: your person on a moving ledge is drawn on it (their place arrives a little late, so they sank or floated).
- A clock can be a hair under zero on a screen's first frame, and an array looked up by it closes the app: `max(0, …)` in every TimelineView, and `testNothingMindsAClockBeforeZero`.

## 29 Dec 2026: 2.3, the big one (build 1128)
Vedanth's list: joysticks; levels with a purpose; a pop-up when your person goes to play; Ludo that's ours; escape rooms you can play without a call; Guess Which stopping; Hot with Flirty; an ending worth sharing; the Midnight Snack crash. All done, all on the preview and in tests; **nobody's played it on an iPhone yet**.
- **Closed the app in 2.1 and 2.2**: Midnight Snack saved a list inside a list, which Firestore throws on. Fixed there, and `Wire` (Backend.swift) now checks everything on its way out. This is why 2.3 shouldn't wait long.
- **Games that stopped by themselves**: the greeting went by when we last *heard*, so the phone being greeted never greeted back. Now by when we last *said* anything; a game waits 60 s (`patienceMs`). Same fix on the website (`src/games/live/link.ts`, `useLiveGame.ts`).
- **Tied, Trap Swap, Trust Fall**: ten places, six machines, ten rooms, each with one idea of its own. `Platform.swift` gained trains, wheels, wind, steam, bubbles, belts, hazards, rockets, gravity. Levels are written by `scripts/floors/tied.py > …/Games/TiedPlaces.swift` and `others.py`; `scripts/floors/stages.swift` (a little executable over SoultiedCore) draws them (`tower`, `trust`, `trap`) and climbs them (`solve`): **run the climber after changing any floor**. Everything moves by time since the try began, and that's negative in the countdown: use `.part`, never `truncatingRemainder`.
- **Phones that haven't updated**: the live greeting carries `v` (`GameLink.levels` = 2). With an older app or the website you both get the old floors (TiedFloors, TrustLevels…): keep them.
- **Joystick or arrows** (`GameTouch.swift`), picked on the start screen. The start button is pinned under the scroll view.
- **Ludo's a town** (`LudoTown.swift`, `LudoTownArt.swift`; `town` in the state, absent = the old rules): trains, puddles, letters with dares, kiss or kick. It moves for you when there's only one thing to do.
- **Escape rooms** (`Escape/Quest*.swift`, `QuestArt`, `QuestViews`): The Last Train (free) and Room 13, Twice (Plus). You walk, find, and send things across; saved in `meta/quest-*`, a bit whenever you like. Save only `news(since:)`, or one phone undoes the other. The first four rooms are underneath, and still want a call.
- **The end of a game** (`VictoryViews`, `VictoryArt`, `Brag`): a podium, and a 1080 × 1920 picture for Instagram stories (`instagram-stories://`, link `soultied.app/ios/?ct=story`). Doodle Guess has one too.
- **"Rohan's gone to play"** (`GameCall.swift`, `GameCalls.swift`): `meta/playing`, a card over anything, Join.
- **After dark**: Hot is a second deck beside Flirty, not instead of it; sweet cards taken out of Hot, bolder ones in (never explicit). `deckHot.ts` is the website's too.
- **What's new** (`WhatsNew.swift`): five pictures, once, after an update; not for a place less than a day old. **Every update from now on changes `version` and `pages`** (Vedanth).
- Posters: Tied (the cat) and Ludo (the town) show the new games.
- **"Unable to type-check this expression in reasonable time"** only happens in Xcode, never in the preview. To look for it here: build the preview with `-Xswiftc -Xfrontend -Xswiftc -warn-long-expression-type-checking=40`, and give sums in a view their own `let x: Double`.
- Launch flags: `-whatsNew`, `-podium win|lose|draw|team|winstory|teamstory|doodle`, `-escape -quest train|hotel`, `-questFlags a,b`, `-gameCall`.
- Tested: 187 tests with the website's fixtures; the climber gets to every door; 300 Ludo games end; the website type-checks and builds. Not tested: a real iPhone, two real phones, Instagram's hand-over.

## 28 Dec 2026: the games made over (2.3; 2.2 is with Apple without them)
Vedanth: some games were made long ago; make them more fun (design, levels, difficulty). What changed, and where:
- **Full-screen scenes** (`Pixel/GameStages.swift`, screens in `Soultied/ArcadeViews.swift`): Tug of War, Quick Draw, Paper Scissors Stone, Copy Me. `LiveFrame`'s `encore` lets the ending play before who won comes up, at the bottom. Coasters has a table of its own (`Pixel/CoasterStage.swift`).
- **Boards** (`Pixel/BoardArt.swift`, shown by `BoardPicture` with `BoardSpot`s to tap): Fireflies, Noughts & Hearts, Fence, Lanterns, Paper Boats. The last move plays out as it arrives and when you open the game. A game you haven't started opens on its poster (`GameBlurbs.points`).
- **Rules**, in Swift and TypeScript both (the fixtures compare them). Every one falls back when the other phone's app is older, by a field it doesn't know:
  - Tug: three HEAVEs a game (first tap after the call pulls five). Only if both apps say `v: 2` (`up` in the state).
  - Paper Scissors Stone: the same pick raises the next round's `stake` (to 3). Quick Draw: flickers from round two (`fakeAt`, as the old "fake" rule had).
  - Copy Me: two spare hearts (`lives`), less time a tap as the chain grows, a note for each beat.
  - Noughts: three marks each, the oldest fades (`fade`, `order`, `n`). Boats: a hit goes again (`again`). Coasters: the cap gets livelier with the `rally`.
  - Meet Me Halfway: trains (lane kind `T`), levels 9 to 12 (two at night), stars (kept in meta/bests `halfway`), a level picker. `old` in the state when an app without trains is playing: it stops at eight.
- Guess Which: ready-made questions, bigger cards. Midnight Snack: each house its own night, cookies you can just see. Moving In and Snack: the hint line is under the board. Doodle: 83 more words.
- **Android**: a drawn border took every tap meant for what's under it (`Shapes.swift`, `ShapeNode.hit`), so Chess, Ludo and the boards couldn't be tapped. Fixed: only the line itself does.
- **Arms** (Vedanth: "the hand floats away from the character"): a figure's own arm comes off (`person(free:)`) and `reach` draws it back jointed at the shoulder and elbow, never longer than an arm. It replaced loose bars laid over the figure in every poster and scene. `testArmsAreJoinedOn` fails if any arm's in a separate piece, for 62 outfits. Anything held goes where `reach` says the hand is.
- **The bottom of the screen**: ask `CallSize.screenBottom`, never `g.safeAreaInsets.bottom`, in a game filling the screen (inside `ignoresSafeArea` it's 0, so every pad sat on the home bar). And `.background(someColor)` touching the safe area runs down to the screen's edge on an iPhone: use `Rectangle().fill(…)`. `LOOK_EDGES=59,34` gives the preview an iPhone's margins; `LOOK_EDGES=20,0` with 375x667 is the small one.
- Arms again (Vedanth: Coasters looked cut off, holding hands looked odd): in Coasters you sit up so the shoulders show, one hand on the coaster and one on the table's edge; holding hands is two straight arms and a `clasp`; the hug has one arm round and one hand coming from behind.
- **New games: two a month** (Vedanth, 28 Dec), Plus first.
- **No pushes for very small things** (Vedanth, 28 Dec): keep nitpicks in a list and send them with the next real update. Only something broken goes on its own.
- Doodle Guess: while you draw, their latest guess is in their name tag (the list is off the bottom of most phones). The demo partner waits for ink.
- **Android's pretend phone died as the Play tab opened**: a three-colour LinearGradient that ends before 1 (the fade over the big card) crashes its graphics driver, every time. Found by leaving out one kind of drawing at a time (`-skip90` lived, all the others died). `Look.kt` now lays washes of more than two colours as a strip (`ramp`). A real phone may never have minded, but this way nobody finds out.
- The reels already made for these games are scrapped (Vedanth): new ones once this is out. See his recipe in the playbook: hook, build-up, payoff, several camera angles.

## 28 Dec 2026: a scene for every game (for the next version, not in 2.2)

- The 18 games that only had an icon, and the escape rooms, have posters like Tied's: `GameScenes*.swift` in SoultiedCore's
  `Pixel` folder (shapes and people in the first, the scenes in `Turns` and `Live`). What never moves is painted once
  for each pair of looks; the rest goes by `clock`. `GamePosters.moment` picks the instant the still tiles show.
- They're on the tiles, the "Your move" card, Home's game card and every live game's start screen (`GamePosterArt`,
  `GamePosterCard`), whose title now sits under the picture instead of over the two of you.
- `GameScenesTests`: no holes in any scene, and no moment or outfit that falls over. The website still has its own.

## 28 Dec 2026: Trap Swap closed the app

- Every Trap Swap race closed the iPhone app about halfway up: a lollipop's stick just under the screen made a range that
  ran backwards (`PlatformArt.candyBackdrop`). It had been there since 7 Dec, so it's in 2.1. Build 1117 of 2.2 had it too
  and was swapped for a fixed build on 28 Dec. Found by tapping the Android build at random.
- `PaintEverywhereTests` now paints every climbing game from every height. Drawing code that depends on the camera
  needs both ends of a range clamped, never one.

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

## Android (27 Dec): the iPhone app's own screens, on Android

`android/`. Not a website in a box, and not a second app to keep in step: the iPhone's Swift files are compiled for
Android as they are, on a small SwiftUI of our own.

- `prepare.sh` copies `native/Soultied/*.swift` over (never edit the copies). What only an iPhone can do has an Android
  version in `swift/Android` (Firestore and sign-in, notifications, the games' music; no widgets, SharePlay or Apple
  Music yet, and Plus isn't sold there, so nothing's locked).
- `swift/Sources/SwiftUI` is the SwiftUI the screens see: state, layout, gestures, sheets. It ends in a list of drawing
  commands (`Pen.swift`). `swift/Sources/UIKit` is every other Apple name they use (sound, web pages, photos, places).
- `app/` is Kotlin: plays the list on a canvas (`Look.kt`), text boxes, web pages, sound, Firebase. `Sources/Phone` and
  `Sources/Glue` are the bridge.
- **See a screen without a phone:** `swift run Look <folder> 393x852 wait:2 shot:home -- -demo -noIntro -tab play`, then
  `tools/look.py <folder>`.
- `[android]` in a commit message builds it on GitHub (`android.yml`): the app for a phone is kept with the run, and
  pictures from a pretend phone go to the `android-check` branch.
- **To sign in.** Android is in the Firebase project (`android/firebase-android.json`, 28 Dec). Still missing: a signing
  key in the repo's secrets (`ANDROID_KEYSTORE`, base64, alias `soultied`, and `ANDROID_KEYSTORE_PASSWORD`), with its SHA-1
  and SHA-256 added in Firebase, and later the ones Google Play signs with. Without a key the build still works, minus sign-in.
- New SwiftUI in an iPhone screen may need adding to our SwiftUI: the Android build says what's missing.
- **Speed.** A frame is worked out in Swift (`Pace` in `Core.swift` times it) and drawn in Kotlin (`Look.kt`). A view whose
  stored values are the very same bytes, in the same environment, isn't looked at again (`Fields.same`), and nothing out of
  sight ticks (`Ticker.due`). So anything a node reads outside a view's `body` has to go through `Node.watching`, or it
  won't hear about changes. `SOULTIED_ALWAYS=1` turns the skipping off, to compare. Opened with `-demo`, the app logs
  `pace:` lines every 90 frames.
- **Squares, not shapes.** `Pen.fill` sends a path made only of upright rectangles as plain squares (op 20): phones draw those
  far quicker. Glows are drawn small, blurred once and kept (`Look.kt`, `soft`).
- **NDK 30** (the workflow and `build-swift.sh` pin it): the Swift SDK's C++ needs it.

## Also in 2.2 (24 Dec): buttons, fewer widgets, the app on film

- **Game buttons** (`GameTouch.swift`). The arrows in Tied, Trap Swap and Trust Fall stuck or ignored presses: they were
  SwiftUI drag gestures, which end silently when iOS takes a touch away. Every held button (`RunPads`, `GamePad`, `DPad`,
  `PressPad`, the escape rooms' `HoldPad`) is now a plain view (`TouchZone`) that's told about every touch, several at once.
  In a game `LiveFrame` also defers iOS's edge swipes, which held touches back near the bottom of the screen. Use
  `TouchZone`, not `DragGesture(minimumDistance: 0)`, for anything you hold.
  Never fade or hide a `TouchZone` itself (`dim:` fades the faces): SwiftUI swaps the view, and a thumb already on it is lost.
- **Seven widgets, not ten.** Gone: Memories, Their mood (Their words has your person in it; Us has the mood), and The fire
  as a widget of its own: it's the small size of Us now (same `kind`, so ones already up stay).
- **Small things the films showed.** The line under the name in Meet Me Halfway, Midnight Snack and Moving In was hidden behind
  the board; Trap Swap's result said "They 0 to 2"; the mood note on Home never left (nine seconds now); pages scrolled through
  the clock (`ClockShade`); cut-off labels.
- **The app on film** (`native/SoultiedCheck`, `.github/workflows/native-check.yml`). Put `[video]` in a commit message:
  GitHub presses the buttons on a simulated iPhone, looks round every tab, plays a bit of every game, films it, and keeps the
  recordings and `checks.txt` on the `native-check` branch.

## Also in 2.2 (23 Dec, after the first push): talking, Kitchen Rush, the table

- **Chat** (`Chat.swift`, `ChatViews.swift`; the website's `together/chat.ts`, `ChatDock.tsx`). A button between your
  names on Home and in the turn-by-turn games; what they said shows as a bubble over the couch until it's read. A day's
  messages are one document (`meta/chat-YYYY-MM-DD`, UTC), so it costs few reads; `meta/chat` has the last thing each of
  you said and what's been seen. Notifications: `functions/push.js` kind `chat`, which also comes through at night, but
  silently. **The website's is off in real places** (`CHAT_ON_WEB` in `chat.ts`): turn it on the day 2.2 is on the App
  Store, since a 2.1 iPhone has nowhere to answer. No rules change was needed (`meta/*` is open to the two of you).
- **Widgets.** New: Their words (home and lock screen), and their doodle on the lock screen. The lock screen had widgets
  all along (fire, countdown, mood, their time) and nobody knew, so `WidgetsPage.swift` shows them and how to add one,
  from Us and once on Home. A notification now wakes the app so widgets update straight away (`UIBackgroundModes`).
  Redrawn: each is now a small scene from your place (`SoultiedCore/Pixel/WidgetArt.swift`): the two of you by the fire,
  a plane between your two houses, their sky at their hour, your person with their mood or their last words, a voice note
  on tape. The app leaves the widgets both looks and the room's couch, rug and pet (`WidgetShare.Us`); without them the
  couch is empty. Lock screen pictures are drawn in white only, because iOS tints them.
- **Without opening Soultied.** Their words has quick replies (yours to change in Edit Widget); their voice note plays from
  the widget, and one can be recorded back there (iOS 18, with a Live Activity while the microphone's on; otherwise the
  button opens Soultied, already recording). A text or voice note notification can be answered by typing on it. The
  buttons are `Shared/WidgetIntents.swift`; they send with `Shared/QuietCloud.swift` (Firestore over REST) and the sound
  is `Soultied/VoiceAway.swift`. iOS doesn't allow a keyboard inside a widget. Developers report iOS sometimes refusing
  to start a recording from the background: if it does once, the button opens the app until the next version
  (`recordsInApp`). This needs trying on a real phone; the simulator can't show it.
- **House rules are gone.** New games never have one. The engines still play by a `rule` in a game an older app (2.1)
  started; take those branches out once nobody's on 2.1.
- **Kitchen Rush, remade.** `Kitchen.swift` and `games/kitchen.ts`: ten shifts with stars (`meta/bests` `shifts`), coins,
  tips and streaks, stirring, and a fire you put out together. `KitchenArt.swift` draws the whole kitchen as one picture;
  you tap the things in it. Three new dishes, which a 2.1 partner can't see (they start at shift 4).
- **Real music in the games** (iPhone only). `src/music/games.json` lists a public-domain loop for each game, nearly all
  by Komiku; `scripts/game-audio.mjs` makes them ready in the site's build; `GameMusic.swift` fetches each once and plays
  it. `LiveFrame(heat:hush:)` is how a game says it's tense or should be quiet: some loops have an intense version in step
  with the calm one, the rest speed up a little. `GameTracks.swift` must match the list (there's a test). The app is
  silent in games until the site with these files is live. The old made-up tunes are gone.
- **The turn-by-turn games** (`GameFrame`) are played on the coffee table: your own room and the two of you on the couch
  over the board, your names under whoever's sitting there. Chess pieces glide.

## Tested

- Core: 145 tests on Linux (new: `FirstWeekTests`, `ChatTests`, Kitchen Rush's shifts and fire). `tied-check`, `trap-check` and `trust-check`: every floor,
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
