# What changed, 2026 (the old HANDOFF.md, kept for looking things up)

Shared between Claude and Codex. Update it at every checkpoint.

- `main` is what's live: soultied.app deploys from it, and `[testflight]` commits build the iPhone app.
- Claude pushes only to `main`, through Google AI Studio's GitHub sync, which can't push to other branches.
- PR #1 (`review/couples-widgets`) is on `main` since 23 Nov. The branch is behind `main`, so work on `main`.

## Current goal

Soultied 2.0 is live on the App Store (submitted 25 Nov). Now the first update, **iPhone first** (Vedanth, 30 Nov:
the website catches up later):

1. The Christmas look, as a third look beside Cozy and Starlight. **Done (30 Nov).**
2. Tied, the main new game (two climbers tied by a thread, up a tower). **First version done (30 Nov).**
3. Vedanth, 3 Dec: a Christmas icon (the heart in a Santa hat) and Christmas App Store screenshots for 2.1's
   listing. **Done (3 Dec).** Then the three flagship games, each with its own character, on one shared
   Mario-style kit (Vedanth, 3 Dec: vertical, more Mario-like levels, bigger characters you can interact with, a
   newer look): Tied redone on the kit (**done, 3 Dec**), then Trap Swap (a vertical race: the bottom of the screen
   rises and whoever it catches first loses; you set traps for each other; **done, 3 Dec**) and Trust Fall (co-op,
   Unfair Mario style traps, and only one of you can see them; **done, 3 Dec**). **The unfair traps are Trust
   Fall's alone:** Tied and Trap Swap stay fair. Then anything left on the plan.
4. Vedanth, 4 Dec: no standing on each other's heads in Tied (it jumped about over the network); Tied's water only
   from floor 7; every game's start screen a real poster with two or three points, not a box of text; the games
   page with a showcase of the flagship games' posters and bigger tiles; and a pixel font 5 that reads as a 5.
   **Done (4 Dec).**
5. Vedanth, 6 Dec: free starts for Plus (a week free on the month, a month free on the year, cancel anytime), and
   a look of its own for each flagship game (Tied stays as it is). **Done in the app (6 Dec)**; the free starts
   need setting up in App Store Connect (below).
6. Vedanth, 6 Dec (from the ideas brief): an invite kit, what your person sees when the link arrives, and knowing
   how invites do. **Done (6 Dec)**, below. Five more games approved for later (end of this file).
7. Vedanth, 6 Dec: take out holding the couch (it wasn't adding anything). **Done (6 Dec).**
8. Vedanth, 6 Dec: build the five approved games, then make FaceTime part of the scene (render C), then push; and the
   invite messages should sound like a person texting, not a feature list. **Done in the app (6 Dec)**, below; not
   built on a Mac before pushing, so check CI.
9. Vedanth, 7 Dec: Meet Me Halfway didn't move on after meeting on level 2, and should be properly hard (not too
   easy); letters should open the moment the second of you finishes (no "Seal it and open together" step); SharePlay
   for YouTube instead of pasting links; free vs Plus re-split (simple games free, one bigger game of each kind free
   as the hook, "more of the same" in Plus); and a game-world look for each flagship game: Trust Fall a stone temple
   (Fireboy and Watergirl's kind of place), Trap Swap a candy factory (his pick). **Done (7 Dec)**, below; not
   built on a Mac before pushing, so check CI.

## What changed

Claude, 21 Dec:

- **Free week of Plus for every new place** (Vedanth's idea, like Fitbit's): the place's first 7 days have
  everything open, no payment details asked for, then it's the free version unless one of you gets Plus.
  Worked out from the place's `createdAt` on both sides (SpaceDoc `freeWeekUntil` / `paidPlus` / `onFreeWeek`;
  the website's AppContext, `FREE_WEEK_MS`), so nothing new is written. The month's bonus stitches stay for paid
  Plus. The Plus sheet says "Your free week: everything's on" above the plans, onboarding's last step says
  "Start my free week", Us shows a "Free week" tag, and when the week ends without Plus the sheet comes up once
  (`FreeWeekEnd`, Plus.swift). The browser extension's own Plus check (party docs) doesn't know about it yet.
- **Meta's SDK** (FacebookSDK.swift, project.yml): App Installs ads need it. Run #108 built fine but the reel
  clips step hung for two hours; that step is now skipped on TestFlight runs and stopped after 12 minutes.
- **soultied.app/ios** forwards to the App Store listing (for Instagram ads that can't link to the App Store).

Claude, 10 Dec:

- **Reel clips:** CI now records short screen videos of the demo room (step "Record the reel clips", kept in
  `native-shots/clips/`: watch, tied, letters, decor, home, play, halfway, trapswap). The `-reel` launch flag makes
  the demo room play itself: Tied's first floor climbs itself (`TiedReel` in TiedViews.swift: a run of inputs per
  seat, found by searching the floor with SoultiedCore's own steps; it ends standing in the doorway), today's letter
  answers itself card by card (`LetterFlowView.answerItself`), and Decorate tries pieces on (`DecorView.tryThingsOn`).
  Only in the demo room with `-reel`; nothing changes for anyone else.

Claude, 7 Dec:

- **Meet Me Halfway, the stuck level:** meeting only counted if the host knew where both of you were, and a level
  forgot where you were until you hopped, so waiting at home while your person walked over never cleared it (and a
  hop in the moment before the level's clock started was dropped). Now someone who hasn't hopped is at their own
  side (`Halfway.spot`), early hops count, two of you overlapping on a log count a little more loosely, and hopping
  waits for the level's clock. The demo partner comes to you if you wait. `HalfwayTuningTests` covers both.
- **Meet Me Halfway, the difficulty:** busier, faster roads (`Halfway.tune`: three to four cars a lane, more vans,
  1.2 to 2.3 squares a second), faster rivers with shorter logs later on, and "Rush hour" and the last level
  reworked. Tuned with two pretend players (`HalfwayTuningTests.testCurve`): level 1 about 3 s and no splashes, level
  8 about 20 s and a dozen splashes for a sharp player (people will take longer).
- **Letters open straight away:** the second of you to finish no longer sees a look-back and a seal button; the last
  answer seals it and the letter opens for both (and it opens by itself if you're looking yours over when they
  finish). The first one still seals as before. iPhone (`LetterFlowView.openNow`) and the website (`LetterFlow.tsx`).
- **Free and Plus, one hook per kind:** free is Paper Scissors Stone, Tug, Quick Draw, Doodle, Fireflies, Noughts &
  Hearts, Copy Me, Guess Which, and the whole of Tied and Meet Me Halfway; Plus is the rest, and a free game's result
  says what's more of the same ("Liked it? Trust Fall and Trap Swap are more of it, with Soultied Plus.",
  `PlusRules.moreLike`). `PlaceModel.allOf(_:)` says whether every level's open. The website's free list gains
  Noughts & Hearts.
- **YouTube without links, and SharePlay:** Watch's first button is "Find a video on YouTube": YouTube's own mobile
  site inside the app (`YouTubeBrowser.swift`); open any video and "Put it on the TV" puts it on both TVs. On a
  FaceTime call, whatever goes on the TV is offered to the call over SharePlay (`SharePlay.swift`,
  `WatchTogetherActivity`): your person gets FaceTime's banner, a tap opens Soultied on Watch with the same video,
  and the two TVs keep in step over your place's own line as always. The app listens for SharePlay from launch.
  Needs the Group Activities entitlement (`com.apple.developer.group-session` in `project.yml`): Xcode's automatic
  signing should add it to the App ID; if TestFlight's upload complains about the entitlement, tick **Group
  Activities** under Identifiers › `app.soultied.ios` › Capabilities. New screenshot: `watch-find`.
- **Trust Fall is a stone temple, Trap Swap a candy factory** (`PlatformLooks.swift`): mossy stone blocks, carved
  blocks, pillars, stone slabs, fire pits where the spikes were, a doorway with a gem, torches and vines on the back
  wall (moss, ember and tide temples by stretch); and chocolate-wafer ground under dripping icing, biscuits,
  candy-cane pipes, striped candy-bar ledges, candy-corn spikes, a gingerbread door, conveyor belts, tubes of sweets
  and giant lollipops, and melted chocolate rising instead of the floor (strawberry, mint and caramel by round). The
  HUD and pads match (`GameChrome.temple`, `.candy`); the posters too. Neon and paper stay in `PlatformStyles.swift`
  for another game.
- **Controls that sit where you'd expect** (Vedanth: the buttons looked misplaced): Meet Me Halfway and Midnight
  Snack had their four arrows split, left and down on one side, up and right on the other; now they're a cross like
  a game controller (`DPad` in `TiedViews.swift`, slide your thumb round it without lifting). Tap Meet Me Halfway's
  road to hop forward (swipe to hop any way); swipe anywhere in Midnight Snack to turn, straight away and again
  mid-swipe. Moving In: Left and Right under your left thumb; Turn (big), Drop and Faster under your right, each
  with its word under it (`GamePad.caption`); and on the well itself, tap to turn, drag sideways to slide, drag down
  for faster, flick down to drop. The climbing games keep run on the left, jump on the right.
- **Trap Swap crash fixed** (CI caught it on e59d989): the floor's edge a pixel or three under the picture drew from
  below the bottom (`PlatformArt.closing`); `testClosingEdgeJustUnderThePicture`.

Claude, 6 Dec (later still: five new games, and FaceTime as part of the scene):

- **Five live games, iPhone only for now** (each one's rules in SoultiedCore with tests in `NewGamesTests.swift`, the
  pictures drawn in SoultiedCore too, the screens in the app; all have the demo room's partner, so `-game X -invite`
  plays them):
  - **Moving In** (`MoveIn.swift`, `MoveInArt.swift`, `MoveInViews.swift`): Tetris for two. A 12-wide well, a piece
    each falling at once (furniture: sofa, bed, table, plant stand, shelf, wardrobe, lamp), your own bag of seven.
    Each phone moves its own piece (it bumps into your person's where they last said it was) and says where it
    landed; the host puts it in the well, clears rows, and every 4 rows is a floor of your home, drawn beside the well.
    Every second floor is moving day: your pieces wait and a piano comes down that either of you slides, and it only
    turns when you both press ↻ within 0.9 s. Free to floor 3.
  - **Midnight Snack** (`Snack.swift`, `SnackArt.swift`, `SnackViews.swift`): Pac-Man in the dark. Three houses
    (kitchen, living room, attic; five levels with more and faster things in the dark). Your lantern lights the
    hallway you face and freezes whatever's in it; stand within 2.6 squares of each other for one big glow; warm milk
    flares both. Three hearts a house. The host moves the things in the dark (20 times a second); each phone runs its
    own person and says what it ate and when it was caught. Free for two houses.
  - **Meet Me Halfway** (`Halfway.swift`, `HalfwayArt.swift`, `HalfwayViews.swift`): Crossy Road for two. 9 × 13,
    roads and rivers between your two sides; land on the same square to meet. Eight levels, three free. Your own side
    is always at the bottom (your person's screen is the strip upside down).
  - **Guess Which** (`GuessWhich.swift`, `GuessWhichViews.swift`): Guess Who with your wall's photos (twelve, dealt
    again each round) once you have twelve, else pixel people with names. Ask out loud or typed, they answer yes/no,
    flip cards down, guess (a wrong guess flips that card and passes). First to two. Free.
  - **Copy Me** (`CopyMe.swift`, `CopyMeViews.swift`): Simon with the touches. Copy the chain, add one; 10 s a tap; the
    chain's length is your score together. Free.
  - Wired in everywhere a game is (tiles, colours, icons, tunes, the up-next card, results on the shelf), and
    `COOP_GAMES` in `Games.swift` for the ones you play on the same side. CI screenshots: `movein*`, `snack*`,
    `halfway*`, `guesswho`, `copyme`.
- **FaceTime, part of the scene** (`CallWatch.swift`, render C): no more band across the top. While a call's on,
  FaceTime's window gets a place at its usual size in the top right (`CallSize`, about 31% of the width, 1.6 tall),
  given to every screen as `callSlot`, with a frame drawn round it ("Drag Rohan here" until it's in): **Home** puts
  the room right at the top, the place's name on a sign on its wall and the window in a wooden picture frame on the
  wall; **Letters, Watch, Play, Us, the wall**: `DarkHeading` grows to the window's height beside it; **games**: the
  bar stops short of it and your person's card sits under it (`underCall`), framed games start under it, the new
  games' boards start under it, and the climbing games' line along the top stops short of it. The frame can still be
  put away for the call. New screenshots: `facetime-game`, `facetime-halfway`, `facetime-guess`. The window's real
  size is a guess until Vedanth sends a screenshot of FaceTime over the app.
  7 Dec, after CI built it: the new games' level chips sat under the bar (moved down 14), the climbing games' two
  chips got squeezed beside the window on a call (`HudRow` puts one under the other then), and the headings now
  leave room for the name and "hide" under the frame. e59d989's screenshots confirm all three. That run also caught a
  crash in Trap Swap (`crashes/` on native-shots): the floor's edge 1 to 3 pixels under the picture made
  `PlatformArt.closing` draw from below the bottom; fixed, with `testClosingEdgeJustUnderThePicture`.
- **Invite messages** sound like you texting now (`InviteKit.message`, and the website's): "Rohan 🥺 i made us a tiny
  little home online, and there's a seat on the couch with your name on it. come sit with me?", "movie night? 🍿
  found this cute app…", "ok Rohan don't laugh but i made little pixel versions of us 🙈…". The seat page's preview
  text too.

Claude, 6 Dec (last): **holding the couch is gone**, on iPhone and the website: the hold bar under the touches on
Home, the cushion on the seat card and the note when your person held it, sitting side by side while you both held,
the heartbeat, `meta/hold` (`Hold.swift`, `HoldViews.swift`, `HoldTests.swift`, `hold.ts`, `HoldCouch.tsx`) and
the `home-hold` screenshot. The "what you miss most: touch" tip says "Send a touch" now. Hold hands (a touch) and
the escape rooms' hold-together locks stay.

Claude, 6 Dec (later: saving your person a seat, properly):

- **The invite card on iPhone** (`InviteCard` in `UsView.swift`, words and link in `InviteKit.swift`): three ways to
  ask (Sweet, A plan: "Watch something with me tonight?", Playful), the message shown as they'll get it, **Send on
  WhatsApp** (wa.me with the message ready), Other apps (the share sheet) and Copy it, then the code for typing in
  and the doodle. Under the message, how it's going: "Sent on WhatsApp 2 hours ago. Not opened yet." or "Rohan
  opened it 30 minutes ago. Nearly there." Once sent, if notifications were never asked about: "Know the moment
  Rohan sits down? Turn on". A pasted link or whole message works as a code in the app now (`Places.cleanCode`).
- **The link is `soultied.app/seat/?c=CODE`** (`public/seat/index.html`), with its own preview in WhatsApp and
  Messages: `og/seat.png` (the couch at sunset, one of you on it and a pink + over the empty seat, "I saved you a
  seat. Come sit with me.") and "I saved you a seat in Soultied". It goes straight on to `/?join=CODE`. Old
  `?join=` links still work.
- **Who saved the seat, before signing in** (website): the invite is readable by anyone with the code now
  (`firestore.rules`), so the join screen says "Aanya saved you a seat." with them on the couch behind it, before the
  Google button. The website's invite step has Send it on WhatsApp too.
- **Knowing how invites do:** sending notes `spaces/{sid}/meta/seat` (first sent, how); opening the link notes
  `invites/{code}.openedAtMs` (once; the rules allow only that). When your person sits down, their app or the
  website tells you (`joined` in `push.js`: "Rohan took the seat next to you"). **`seatNudges`** (`functions/seat.js`)
  runs hourly from a GitHub Action (`seat-nudges.yml`): up to three nudges to whoever sent the invite while the
  seat's empty (≈2 h, a day, two days after sending; 10am–9pm their time; a different reason each), and the totals
  in Firestore `stats/seat` (invited, shared by way, opened, joined, joined after a nudge, average hours to join).
  Details in `functions/README.md`. It deploys with the other functions; until then the Action just says it's not
  there.

Claude, 6 Dec (free starts for Plus, and each game its own look):

- **Free starts** (`Plus.swift`): the paywall reads each plan's own introductory offer from the App Store
  (`PlusStore.trials`, per product, for an Apple ID that's eligible) and says it: "1 week free" on the month's card,
  "1 month free" on the year's, the button "Start my free week / month", "then ₹149 a month · cancel anytime", and the
  fine print. Nothing is hard-coded, so what's shown is what Apple gives. **Vedanth, in App Store Connect** (Apps ›
  Soultied › Subscriptions › the Plus group): on `app.soultied.plus.month`, Subscription Prices › Introductory
  Offers › set up: all countries, starts today, no end, **Free, 1 week**; on `app.soultied.plus.year`, end the old
  7-day offer and set up **Free, 1 month** the same way. No app review needed; it shows within the hour. (One free
  start per Apple ID across the group, Apple's rule.) The website sells one-off passes (Razorpay, Dodo) that don't
  renew, so a free start there would need card-on-file subscriptions first: not done.
- **Each game its own look** (`PlatformStyles.swift`, a `Style` on `PlatformArt.Theme`): Tied keeps the classic
  one. **Trap Swap is a neon arcade** (`neon`, `neonSunset`, `neonMint`, a round each): dark panels edged in glowing
  tubes, ledges that are bars of light, laser-pink spikes, glowing ? blocks, a neon arch for the door, a striped sun
  over a skyline and a grid floor at the bottom, an aurora going up, scanlines over everything, and the glows drawn
  each frame over the sky. **Trust Fall is a paper storybook** (`paperDawn` levels 1–4, `paperDusk` 5–7, `paperNight`
  8–10): kraft-paper ground under a torn coloured strip, ledges that are paper strips with washi tape at the ends (a
  cracked one torn part way), cardboard boxes for blocks, folded-paper spikes, a paper arch and cardboard door, a
  watercolour wash with cut-paper clouds (star stickers and a paper moon at night), cut-paper hills, soft shadows
  under everything and darker page edges. The HUD and the pads match (`GameChrome`: neon cyan edges; paper cream
  with brown ink). The posters use the new looks.

Claude, 4 Dec (polish after Vedanth tried the three games):

- **Tied:** you pass through each other now (`TIED_RULES.heads = 'none'` / `Tied.rules`: standing on your person's
  head was jumpy, since their place on your screen is always a moment old). Trust Fall the same, for the same
  reason; Trap Swap keeps its head-bounce (a quick knock, not something you stand on). The two stars that needed a
  boost don't: floor 2 has a spring under its corner star (`AB.S...g..PP`), floor 7 a ledge up to its star. **The
  water only rises from floor 7** (`tide` speed 0 on floors 1–6, `Tied.floods(f)`); the floor lines say so, and the
  screen leaves out the water, its warning and its sound on the dry floors.
- **Posters** (`GamePosters.swift` in SoultiedCore, `GamePosterViews.swift` in the app): a scene for each flagship
  game drawn with the kit's own art and the two of you in it (Tied: tied by the thread, one jumping up after the
  other; Trust Fall: the seer's pink eye, the other jumping for a painted-on ledge; Trap Swap: a night race over
  spikes with the floor closing in). **Every live game's start screen** is now `GamePosterCard`: the picture, the
  name, and two or three numbered points (`LiveFrame(points:)` replaces the long `howTo`); the status line only
  shows when there's something to say (waiting, invited). Doodle Guess gets the same card.
- **The games page:** `GameShowcase` along the top (the three flagship posters, moving on by themselves every
  ~5 s, swipeable, tap to play), and the grid is two columns of bigger tiles: a big picture (the flagship games
  show their poster) and a few words on what each game is (`GameBlurbs`).
- **The pixel font's 5** was the same drawing as its S. `scripts/pixel-five.py` redraws it (a flat, square top, a
  straight stem, the middle bar and the bowl, at both weights) in `PixelifySans-Variable.ttf`. AI Studio's sync
  only carries text, so the font in the repo is unchanged and **the builds redraw it** (`native-ios.yml` and
  `pages.yml`, a step before building). To bake it into the repo from a machine with git:
  `python3 scripts/pixel-five.py public/fonts/PixelifySans-Variable.ttf public/fonts/PixelifySans-Variable.ttf`
  (running it again changes nothing), then the build steps can go.
- CI keeps the app's crash reports from the screenshots on `native-shots` (`crashes/`), so a crash shows without
  signing in to GitHub; new shots `rps-poster` and `doodle-poster`. (The `trustfall-poster` shot from `deb71aa` was
  an empty dark screen; the start screen is all new now, so check it again.)

Claude, 3 Dec (Trust Fall, iPhone):

- **The game** (`src/games/trustFall.ts`, `TrustFall.swift`, fixture-checked): co-op on the platformer kit, untied
  (`Rules(rope: 0, heads: .none)` since 4 Dec), ten levels. Six kinds of unfair trap, new tiles in the kit: `f` a ledge that's
  only painted on (air), `v` a ledge that drops away `TrustFall.dropAfter` (0.3 s) after anyone stands on it (it
  goes by `touched` → `Env.gone`), `h` a block that's only there from below (`Platform` stops you going up through
  it; once bumped it's laid over as bricks), `i` a ledge you can't see (landable all along), `p` spikes that spring
  up when someone comes within 11 units of them (laid over as `^` once they have), and `F` a door that isn't (it
  hurts). Only the seer sees them (`seerOf`: a, then b, a level each); the seer can `ping` a tile (a warning on both
  screens, 2.5 s, at most 4). A trap that goes off is `reveal`ed for you both for the rest of the level
  (`TrustFall.sprung` says which a step set off; the fixtures check it step by step). Anyone hurt → `fall`: you
  both start again, and the falls are counted. Both in the door → `clear` → next level after 4 s (`on` / `rest`).
  Levels 1–3 free (`PlusRules.partlyFree` now has `.trustfall`), the rest Plus. In the demo room the pretend partner
  follows your path, and pings the nearest trap above you when it's the seer.
- **Ten levels** (`trustLevels.ts` / `TrustLevels.swift`, written together from the drawings in
  `scripts/trust-levels.py`). `npx tsx scripts/trust-check.ts` climbs each one with the traps doing their worst (fake ledges air,
  drop-aways dropping, pop-up spikes always up, the fake door deadly): a lone runner reaches the door in 3.7 to
  4.6 s; it also checks each level has at least 3 traps and that pop-up spikes stand on something.
- **The screen** (`TrustFallViews.swift`): the climbing games' full screen. The seer sees each trap tinted pink in
  a marching pink box (`PlatformArt.seerMark`) and taps the course to warn; the other sees a yellow ring and a "!"
  (`PlatformArt.ping`) and hears it. Found traps: a painted-on ledge goes see-through, a drop-away shows cracked, a
  hidden block is bricks, an invisible ledge is glass (`PlatformArt.glass`), the fake door is boarded up with a red
  cross (`PlatformArt.boarded`). A HUD chip says who sees the traps; a line says what just went off. Its own tune and
  sounds (`ping`, `whoosh`, `shing`, `glint`, `nope`). `-trustLevel 2` starts on level 2 (screenshots:
  `trustfall-poster`, `trustfall` (the seer's screen in the demo room), `trustfall-runner`).

Claude, 3 Dec (Trap Swap, iPhone):

- **The game** (`src/games/trapSwap.ts`, `TrapSwap.swift`, fixture-checked): best of three rounds on the platformer
  kit, untied (`Rules(rope: 0, heads: .bounce)`). Each round has 20 s to set 3 traps for your person (`place` /
  `unplace` / `ready`; `canTrap` says where: spikes on a free tile above something to stand on, a trapdoor in a
  `=` ledge, a block in mid-air; not near the start, the door or another trap). Then a race: the closing edge
  (`edgeAt`: waits, then rises with a steady speed-up) catches the slower one (`caught`), or the door wins it
  (`door`). Your person's traps are laid over the course for you (`trapOver` → `Env.over`), hidden until they go
  off (`sprung`). Landing on a head bounces you and makes them dizzy (`bonk` → `bonked`); spikes and critters
  knock you back, dizzy. Shared coins and ? blocks. Trap Swap is a Plus game, like the other live games that
  aren't free.
- **Five courses** (`trapCourses.ts` / `TrapCourses.swift`, generated together by the course script with
  `scripts/trap-check.ts --solo`). `npx tsx scripts/trap-check.ts` checks each one: a lone runner's best time is
  4.7 to 6 s, and the edge reaches the door at about 4 times that. The demo partner climbs its solved path at 2.2
  times slower, stops 2.5 s at each of your traps, and sets its own three traps along its way.
- **The screen** (`TrapSwapViews.swift`): full screen; while setting, tap tiles (the ones that take the picked kind
  are marked; tap your trap to take it back), drag to look up and down; then the race count, the pads, a pink
  marker over your person, dizzy stars, and the round card. A sprung trapdoor shows as an open hatch
  (`PlatformArt.trapdoor`); your own traps show faint (`ghosts`). `GamePad` (in `TiedViews.swift`) is shared.
- Screenshots: `trapswap-poster`, `trapswap` (setting traps), `trapswap-race` (`-trapShot`: your traps set by
  themselves, and you start two-thirds up with the edge held below).

Claude, 3 Dec (Tied on the new platformer kit, and the new look):

- **One kit for the climbing games:** `src/games/platform.ts` and `Platform.swift` (same arithmetic, fixture-checked)
  hold the level reader, the runner's physics, moving and crumbling ledges, and new pieces: bricks `X`, ? blocks
  `?` (a coin) and `Q` (a star) bumped from underneath, pipes `P`, loose coins `c`, critters `g` that walk their
  ledge (land on one to squash it, walk into it and you're hurt), and heads (`Rules.heads`: stand on your
  person's head in Tied; `bounce` for the race). `Env` carries the bottom line (Tied's water), squashed
  critters and changed tiles (`over`, for traps later).
- **Tied's floors are 12 tiles wide** (was 20), so the camera is zoomed about 1.7 times. There are nine new
  Mario-style floors (`tiedFloors.ts` / `TiedFloors.swift`, generated together), and
  `scripts/tied-check.ts` still proves every door and star reachable before the water. New acts: `coin`, `bump`
  and `stomp` (the host keeps `coins` / `coinCount`, `bumped` and `stomped`; squashed critters come back when a
  try restarts, while emptied blocks and coins stay taken).
- **The look:** `PlatformArt.swift` (tiles at 16 px: grass-topped ground, bricks, ? blocks, pipes, springs, coins,
  stars, critters, the door, water) and `PlatformScene.swift` (`PlatformArt.Painter`: the sky and parallax
  distance, with clouds and hills by day, towers at dusk and snowy roofs at night, plus bursts like a coin popping
  out of a block). The runners are your own characters made small: your head and hair from the room's
  drawing on a little body in your clothes, with run, jump, fall and hang poses. It's plain Swift, so it renders
  on Linux too: a scratch preview tool drew the frames Vedanth saw.
- **The screen** (`TiedViews.swift`): full screen (`LiveFrame(fullBleed: true)`: the game edge to edge, the bar
  floating over it), a HUD with the floor, stars and coins, round see-through pads, and new sounds (`coin`,
  `bonk`, `sprout`, `stomp`, `boop`, plus `dizzy` / `setTrap` / `trapped` for Trap Swap).
- Swift 6.2.1 for Linux builds `SoultiedCore` and runs its tests in a cloud session (the Letters and Place tests
  fail there for environment reasons, but pass on CI).

Claude, 3 Dec (Tied, redone: the flooding tower):

- **The water:** each floor is now 56 to 72 rows (the camera climbs with you) and water rises from below after a
  few seconds' grace (`tide: { wait, speed }` per floor, `tideAt`); under it, you both start the floor again. It
  stops just under the door. The first try's clock starts when the countdown ends (`tryAt`, the host's time;
  the water and the moving ledges go by `t` = seconds since `tryAt`, so both phones agree).
- **New pieces:** moving ledges (`movers`: sliders and lifts, a smoothed zigzag in time, no sin/cos so web and
  phone match exactly; standing on one carries you, `Climber.on`), cracked ledges (`~`: they go 0.45 s after
  someone lands and come back 3 s later; each phone keeps when each was stood on, `crumbled(touched, t)`), and
  three stars a floor (`*`; `act .star`, kept in `got` / `stars`; the result line says how many).
- **Nine new floors** (the stairwell, mind the gap, the hatch, springs, the lift, crumbling stairs, two plates,
  spike garden, the roof). `npx tsx scripts/tied-check.ts` plays a lone climber through each with the game's own
  arithmetic, water and all: every door and every star can be reached, and gated floors can't be done with the
  gates shut. The water reaches each door at 2 to 4 times a lone climber's best (two of you on a thread are
  slower); the speeds come from `WATER` in the floor designer (kept outside the repo: the floors live in
  `src/games/tied.ts` and `Tied.swift`, generated together).
- **The screen:** water with foam and bubbles (and a splash), cracked ledges that shake then fall away, the
  sliders' rails and the lifts' chains, twinkling stars (a ★ count at the top), the door standing open when one
  of you is there; at the end the two of you walk in, it shuts with a burst of sparkles, then the floor card.
- **Sound:** a hop, landings, footsteps, springs, each pull up the thread a note higher, a twang when the thread
  goes tight, a sparkle for stars (yours and your person's), cracking ledges, a low swell when the water starts and
  a warning hum when it's close (with a soft haptic), a splash, the doorway chime, and the door shutting.
- `-tiedShot` (screenshots): you start two-thirds of the way up with the water held just below, in view.

Claude, 3 Dec (the Christmas icon and App Store screenshots):

- **Icon:** 2.1's home-screen icon is the pixel heart in a Santa hat on a snowy pine green
  (`public/icon-christmas.svg`, a 24 x 24 picture drawn 40 times bigger by `scripts/ios-assets.mjs`). The plain heart
  is an alternate icon (`AppIconClassic`, `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES` in `native/project.yml`):
  Us › The app's look › Home-screen icon switches between them (`IconChoice` in `Looks.swift`). **After the season,**
  swap them back in `ios-assets.mjs` (the classic heart as `AppIcon`) in the January update.
- **App Store screenshots:** CI's App Store set is now the Christmas look (home, Tied, watch, letters, play, wall,
  us, mood), each framed on a snowy night with the heart in its hat and a caption in the pixel font
  (`scripts/appstore-frames.py`, Pillow). On the native-shots branch: `appstore/` (framed, ready to upload) and
  `appstore/raw/` (the plain screenshots).

Claude, 30 Nov (the Christmas look and Tied, iPhone):

- **The Christmas look** (`Looks.swift`): a third look in Us › The app's look. A snowy pine night behind every
  screen (`SnowSky`: dark bands, a line of pine trees on a snowy hill, snowflakes; drawn once, nothing moves),
  snow-white cards, cranberry and pine buttons with snow lying on top (`SnowCap`, on every coloured
  `PixelButtonStyle` button), gold for the little lights, and a sprig of holly by every screen's title
  (`PixelHolly`, where Starlight has its moon).
  - From 1 December to 6 January it's on by itself, unless someone picks a look that season
    (`AppLook.saved()`, using `soultied_look_day` and `Season.christmasStart`); after the 6th a phone that never
    picked goes back to its own look. The Christmas look always decorates the room; in the other looks, in the
    season, the switch is now "Christmas in the room" (tree, lights, stockings, snow outside).
  - The old December recolouring of the Cozy look (`Palette.christmas()`) is gone on iPhone; the website still
    recolours (`[data-festive]`).
  - CI screenshots: `christmas`, `christmas-looks`, `xmas-*` (welcome, letters, watch, play, us) and
    `xmas-cozy-looks` (the room switch in the Cozy look).
- **Tied** (new game, iPhone; `GameKind.tied`, first in the live games):
  - Rules: `native/SoultiedCore/Sources/SoultiedCore/Games/Tied.swift`, with the same arithmetic in
    `src/games/tied.ts` (not on the website yet: nothing there imports it). Nine floors (`FLOORS` /
    `floorDefs`, a grid of tiles 20 wide); the first three are free (`freeFloors`), the rest Plus.
    `PlusRules.partlyFree` lets anyone open it.
  - Each phone runs its own climber 120 steps a second and says where it is about 15 times a second (`act .pos`,
    fast); the thread (56 units) pulls you back when it's stretched: whoever's in the air hangs from whoever's
    standing, both in the air share it. Hanging, JUMP climbs the thread (`reel`). Spikes or falling out of the
    bottom: `.fall`, and the host starts the floor again for both (`tries` + 1). Both at the door: the floor's
    done; the next starts by itself after 4 s, or "Rest here" ends the climb. Without Plus, the climb ends after
    floor 3 (`locked`).
  - The next climb starts from the highest floor reached (the last result's score, or this phone's best,
    `soultied_tied_best_<sid>`); from the top it starts again at floor 1.
  - The demo room's partner follows your path a moment behind (`trail`, `bot`).
  - Screen: `TiedViews.swift` (the tower drawn in pixels, a camera that follows you, ◀ ▶ and JUMP pads).
  - Checks: `npx tsx scripts/tied-check.ts` tries jumps from every ledge with the game's own arithmetic and says
    whether each floor's door can be reached (and that plates matter where there are gates). All nine pass.
    `scripts/native-fixtures.ts` writes floors, 37 climber runs (including hanging and climbing back up) and four
    climbs as the host keeps them; `TiedTests.swift` checks the Swift side against them.
  - CI screenshots: `tied-poster`, `tied`, `tied-hatch` (floor 3), `tied-roof` (floor 9). `-tiedFloor N` starts
    on a floor.
- **Not tested:** none of the Swift was built here (no Mac); CI is its first build. Not played on a real iPhone,
  and not between two phones.


Claude, 24 Nov (live games over the cloud, smoother):

- **Coasters no longer hops on the other person's screen.** Vedanth saw Juju's coaster glitch while his own was
  smooth. Between two iPhones every move goes through Firestore (the iPhone has no direct line), and moves and the
  host's updates went only four times a second.
  - Fast-changing things (a coaster's position, Tug of War's taps) now go about fifteen times a second over the
    cloud: `RELAY_FAST_MS` in `link.ts` and `GameLink.fastMs` in `Live.swift` (220 ms → 66 ms). This costs about
    three times the Firestore writes during those games (roughly 25 writes a second for the two of you in Coasters).
  - Your own coaster follows your finger straight away on your screen, host or not, instead of waiting to hear back
    from the host where it got to.
  - On the screen that isn't hosting, the cap and the other coaster slide over a tenth of a second when an update
    puts them somewhere a little different, instead of jumping. (`TableMemory` in `CoopGamesView.swift`, `mem` in
    `CoastersGame.tsx`.) A simulation of 66 ms updates with 120–300 ms delays: the biggest jump between frames went
    from about a third of the table to under 10 units, with no extra delay.
  - The iPhone redraws live games about 60 times a second (was 50).
  - The iPhone workflow also takes the App Store's screenshots now: 8 screens on the 6.9-inch iPhone, full size,
    kept as PNGs in `appstore/` on the native-shots branch, ready to upload to App Store Connect.
  - Still there: the cloud's own delay (a few tenths of a second each way). The real cure is a direct line between
    the two iPhones, as the website has between browsers (WebRTC); that needs the WebRTC framework in the iPhone
    app and a two-phone test, so it's for a later update.

Claude, 24 Nov (step 2 of the plan, games):

- **Live games fill the screen** (Tug of War, Quick Draw, Paper Scissors Stone, Coasters, Kitchen Rush), on the
  website and on iPhone. Before the game it's the usual page (how to play, the invitation). From the countdown on:
  a thin bar along the top (✕ to leave, your two faces, the house rule, the music), one line on what's happening,
  and the board as big as the screen allows. On iPhone the status bar and home indicator hide too. At the end, who
  won (or how the shift went) sits over the board with Play again and All games, and confetti for a win.
  - Website: `LiveFrame.tsx` (`Stage` measures the room, `useStage` / `WithStage` let a board size itself).
  - iPhone: `LiveFrame` in `LiveGamesView.swift` (`inGame`, `before`); Kitchen Rush scrolls (`scrolls: true`).
- **House rules.** Every live game starts with one twist, the same on both screens (from the match's seed).
  Either of you can swap it once while you're waiting for each other ("Another rule"). It's on the card before the
  game, in the countdown and in the bar. The list is `src/games/live/houseRules.ts` and `HouseRules.swift`:
  - Tug of War: Final stretch (taps count double in the last 5 s), Short rope (a lead of 14 wins), Sprint (10 s).
  - Paper, Scissors, Stone: Quick hands (2 s to pick), Banned hand (one hand a round is crossed out), Fastest wins
    ties.
  - Quick Draw: Fake-outs (the lantern flickers pink first), Long fuse (up to 8 s), First to five.
  - Coasters: Big cap, Turbo cap (faster, hardly slows), Quick match (first to 3).
  - Kitchen Rush: Rush hour (orders come faster), Switch stations (chopper and cook swap at half time), Hungry
    customers (tickets run out sooner).
  - The rule's id goes in the game's state (`rule`); each game's rules read it. The fixtures play two games by
    each rule (one each for Coasters), and `LiveRulesTests.testHouseRules` checks the list and the picks.
  - An older iPhone build hosting a game ignores the rule (it isn't in its state), so the rule shows only when
    both are on this build or newer.

Claude, 24 Nov (step 1 of the plan below):

- **Every menu floats up as a card** (iPhone), the same way the Us tiles do: the room or page blurred behind it,
  the menu on a paper card rising from the bottom with a bar and Done, closed by Done, a tap on the blur or a pull
  down. This replaced a first try with sheets (`frostedSheet`), which Vedanth saw on TestFlight as a flat grey
  behind the menu. How it works (`FloatingCard.swift`):
  - `FloatingCard.shared.show(boxed:fill:) { … }` opens a card; `FloatingCardHost` draws it. Hosts stack: the
    tabs have one, and so do page sheets (Main.swift) and the escape rooms, and the newest one shows the card.
  - Menus close themselves with `@MenuDismiss` (the card, or the sheet when they're not in a card) and scroll with
    `MenuScroll` (in a card, the card scrolls and fits the menu's height).
  - `.floatingMenu(isPresented:)` / `.floatingMenu(item:)` replace `.sheet` for menus. Decorating and Plus use
    `fill: true` (the card is as tall as it can be).
  - Settings moved into its own view (`SettingsMenu` in `UsView.swift`) so it updates while open.
  - A menu in a card uses `EvenGrid` (a plain grid, in `FloatingCard.swift`), never `LazyVGrid`. The first build
    with cards hung on the record player's menu: a lazy grid in a card taller than the screen kept changing the
    card's height and back. The card also stops resizing itself after a few quick changes, keeping the taller one.
  - Website: the panels and pop-ups use one shared frosted backdrop (`.st-frost` in `index.css`).
- **Real songs on the record shelf.** The made-up loops are gone. The five records are now real songs, credited
  while they play and under each sleeve:
  - Lo-fi evening and Retro arcade: HoliznaCC0 (Free Music Archive), CC0.
  - Soft piano, Acoustic morning and Rainy day: Kevin MacLeod (incompetech.com), CC BY 4.0.
  - The list, with where each song comes from, is `src/music/shelf.json`; the credits are in
    `public/audio/CREDITS.txt`.
  - `scripts/shelf-audio.mjs` (run before each build) downloads them, evens their volume out to match the jazz
    record, and makes each one a 96 kbps MP3 exactly as long as `shelf.json` says. The site workflow installs
    ffmpeg and keeps the made songs in the Actions cache, so they're only made again when `shelf.json` changes.
  - The iPhone app no longer carries the songs: it downloads each one from soultied.app the first time it plays.
    The song list is in `Turntable.swift` too; `TurntableTests.testTheShelf` checks it against the website's.
- **Coasters (air hockey):** the table's corners are rounded, so the puck can't wedge in one, and a puck resting
  still against a rail gets a gentle push back into play. Same on web and iPhone.

Claude, 23 Nov, second checkpoint:

- **Onboarding is shorter.** New people see 4 steps, then the room:
  1. Your names: yours and your person's.
  2. Today's character studio, unchanged.
  3. How far apart are you: big tiles that fill the screen, with the next time you'll see each other right under
     your answer.
  4. Plus: the picture now moves (twinkling lights, floating hearts), and the button bar stays pinned at the bottom.
- **The rest of onboarding moved elsewhere:**
  - **Invite first.** In the room, the first card is "Save <name>'s seat".
  - **Tour.** Instead of the 11-step tour, the letter, the record player and the pet glow until they've been opened
    (`RoomHints`). Us › Show me around still has the tour.
  - **The other 3 questions.** They come one a day: on Home on iPhone (`QuickAskCard`), on the Us page on the web
    (`QuickAsk`).
  - **Place name and the day you got together.** These moved to Us › Edit our place.
  - **Joining.** Someone joining their person skips the question, because their person already answered it.
- **Plus picture fix (iPhone).** The picture was loaded with SwiftUI's `Image("plus-popcorn")`. That only looks in the
  asset catalogue, but the picture is a plain bundled file, so it showed nothing. It now loads with `UIImage(named:)`
  (`PopcornPicture` in `Plus.swift`).
- **Plus sheet.** The plans, the button and the links are pinned at the bottom, so nothing gets cut off. The billed
  price is the biggest price on the screen.
- **Us tiles open as floating cards** with the screen blurred behind them.
  - iPhone: `FloatingCard.swift`. The card rises from the bottom, and you close it by dragging, tapping outside it or
    tapping Done.
  - Website: a centred `<dialog>` with a blurred backdrop that closes on a click outside it.
- **Two new home-screen widgets** (`KeepsakeFaces.swift`, `SoultiedWidget.swift`):
  - **Their voice:** your person's newest voice note. A tap opens Soultied and plays it.
  - **Memories:** one memory from your wall each day, with memories from this date in past years first.
- **Clearer words:**
  - "Hot cards" is now "Bolder After dark questions".
  - Stitches are explained the first time they're mentioned.
  - Our song is listed as a Plus feature.
  - The Nudges tile now says "What buzzes your phone".

Claude, 23 Nov, first checkpoint (`95ee153`): PR #1 went onto `main` with these changes:

- The Apple Music crash fix (`NSAppleMusicUsageDescription`).
- Our song stays in step on slow connections.
- The record shelf as designed.

## What was actually tested

- **The 4 Dec polish, in a cloud session:** `tsc` is clean; `tied-check.ts` passes all nine floors without heads
  (floor 2's spring star at 0.7 s; floors 1–6 dry), `trust-check.ts` all ten levels. The core tests pass against
  fresh fixtures (104 on Linux), and the posters were drawn and looked at. The redrawn 5 was rendered at both weights
  beside the other digits. The SwiftUI screens (the poster card, the showcase, the tiles) build only on CI.
- **`deb71aa` (Trust Fall) and `3aaef86` (Trap Swap), iPhone CI:** built first time, all 115 core tests passed.
- **Trust Fall (this checkpoint), in a cloud session:** `tsc` is clean, `trust-check.ts` passes all ten levels
  (and `tied-check.ts` and `trap-check.ts` still pass after the kit's new tiles). `TrustFallTests` (the levels
  and their traps, 178 runs with about 7,600 checked steps and 445 traps going off, four whole climbs) pass against
  fresh fixtures, with the rest of the core tests (104 run on Linux; Letters and Place need a Mac). The SwiftUI
  screen builds only on CI.
- **`cedea6e` (Tied on the Mario-style kit), iPhone CI:** built first time, all 108 core tests passed, and the
  `tied*` screenshots look right.
- **`904660d` (Tied's flooding tower), iPhone CI:** it built the first time, all 108 core tests passed, and it
  reached TestFlight. Vedanth then asked for the bigger, Mario-style rebuild above.
- **Trap Swap (this checkpoint), in a cloud session:** `tsc` is clean, `trap-check.ts` passes all five courses,
  and `TrapSwapTests` (courses, every tile's trap rules, about 2,000 checked steps, the demo partner, two whole
  games) and `TiedTests` pass against fresh fixtures. The SwiftUI screen builds only on CI.
- **The Mario-style kit (`cedea6e`), in a cloud session:** `tsc` is clean, and `tied-check.ts` passes on all
  nine floors (doors at 6 to 12 s alone, the water 2.4 to 4.5 times slower). The Swift core builds, and the
  Tied tests pass against fresh fixtures (20,000 steps match the website's). The SwiftUI screen
  (`TiedViews.swift`, `LiveGamesView.swift`) can only build on CI, so the first CI run is its compile check.

- **`4aaa69b` (the Christmas look and Tied), iPhone CI run #92:** the app built first time with no warnings, and
  106 of 107 core tests passed. `TiedTests` checked every climber step and the floors against the website's
  arithmetic. The one failure (`testTheRulesAreTheWebsites`, the demo game) was the fixture script: for a
  pretend-partner move it wrote down the state from before the move. Fixed in `scripts/native-fixtures.ts`; replaying
  the four scripted climbs through `tiedRules` now gives 0 mismatches over 64 ops (the old script gave 16). The
  failed test stopped TestFlight, so the next push sends it.
  - Screenshots: the Christmas look is right on every screen (`xmas-*`). Fixed after looking: "Christmas" wrapped
    onto two lines in the look picker (the "On" tag now sits on the picture), and the slack thread sagged through
    the floor when you stand close (it now lies on the floor, `TiedArt.thread`). In the demo room the pretend
    partner stands just behind you (2 units), so standing still the two of you overlap; left as it is.
- **`501ce2f` (the fixture fix), iPhone CI run #93:** all 107 core tests passed and the build succeeded; the
  screenshots show "Christmas" on one line in the look picker and no thread through the floor. Sending to
  TestFlight failed: App Store Connect refused version 2.0 ("must contain a higher version than that of the
  previously approved version [2.0]"; "the train version '2.0' is closed"). The first update is now 2.1
  (`MARKETING_VERSION` in `native/project.yml`); every later App Store update needs the next number.
- **`95ee153`, iPhone CI:** the build succeeded and 100 core tests passed. The `record-sheet` screenshot matches the
  design. The website went live and its shelf was checked on soultied.app.
- **This checkpoint, website:**
  - `tsc` and the production build pass.
  - Playwright at 390 × 844 in a local-mode build, with no page errors:
    - Names only, then the studio, then "How far apart". The answers fill the screen, and the date appears under the
      chosen answer. The answer is saved.
    - The Plus step with the moving picture. This was checked in a throwaway build with the offer forced on.
    - The invite screen.
    - Us: the quick question shows the next day and saves the answer. A tile opens as a centred card over a blurred
      page, and a click outside closes it.
- **This checkpoint, iPhone (`1730e48`, CI run #85):**
  - The build succeeded first time and 100 core tests passed. One new warning: `allowBluetooth` is deprecated in
    `VoiceViews.swift` (now `allowBluetoothHFP`, the same option under its new name).
  - The `about`, `about-plus`, `us-list`, `us-apart`, `us-notifications` and `widgets-keepsakes` screenshots look
    right. The Plus picture now shows, and the Us tiles open as floating cards.
  - The App Store build was made, but sending it to TestFlight failed. Xcode reported "The Internet connection
    appears to be offline", then "No profiles for 'app.soultied.ios' were found" (and the same for the widget). The
    run before it (`95ee153`) signed and sent fine, so this looks like a network blip.
  - The first re-send (`16ad648`) never ran: the iPhone workflow only starts when files under `native/` (and a few
    others) change, and that push only touched HANDOFF.md. The Bluetooth rename above touches `native/`, so its push
    builds and sends the app again.
- **The re-send (`b3ef993`, CI run #86)** built, signed and reached TestFlight (build 1086).
- **24 Nov checkpoint (before pushing):**
  - Website: `tsc` and the production build pass. Playwright at 390 × 844 in the demo room, with no page errors:
    the record player opens over a blurred room; each sleeve shows its artist; Lo-fi evening, Soft piano and Retro
    arcade each load `audio/shelf/<song>.mp3` and the card credits the right artist with working links. (This used
    stand-in tones, because this sandbox can't reach incompetech or the Free Music Archive.)
  - `shelf-audio.mjs` was tried against local copies of the jazz MP3s: a song is padded or trimmed to its exact
    length at about -22 LUFS, 96 kbps, 32 kHz; a wrong-length file and a missing one are both refused; songs already
    made are skipped; without ffmpeg it only warns off GitHub. **The real downloads first happen in the site
    workflow on this push.** If a song can't be made there, the build stops and the run page shows a
    "Record shelf" error naming it.
  - Coasters: simulated a puck wedged in each corner (it now comes out) and one resting on a rail (it's pushed back
    into play). The new fixtures cover the shelf on both sides.
  - Not built on a Mac yet: the Swift changes (frosted sheets, the shelf, Coasters) get their first build in CI.
- **24 Nov, step 1 (`babce60`):** the site workflow made all 15 songs, and soultied.app serves them (each exactly
  its listed length, at the jazz record's loudness).
- **24 Nov, step 2 (before pushing), website:** `tsc` and the build pass. Playwright in the demo room at 390 × 844
  and 1280 × 800: each live game fills the screen with the bar on top; the house rule shows on the card before the
  game, in the countdown and in the bar; no page errors. The fixtures play every rule on both sides; the Swift side
  first runs in CI.
- **Floating menus (iPhone):** not built on a Mac before pushing. Check the CI screenshots that open menus (`mood`,
  `record-sheet`, `pet`, `decor`, `plus`, `looks`, `us-*`, `bucket`, `recap-share`, `ranks`): each should be a
  card over the blurred room. In the 19203ef build all of them were, except `record-sheet`, which was blank (the
  app hung; fixed in the next push), and `bucket` and `recap-share`, whose screenshots no longer opened their tile
  first (fixed in the workflow).
- **Not tested:** anything on a real iPhone, two-phone Our song, StoreKit, and the widgets on a real home screen.

## The plan from Vedanth's 24 Nov video

1. Frosted menus, real music, the air hockey corners. **Done (this checkpoint).**
2. Games fill the screen, and house rules for the live games. **Done (24 Nov, second push).** Not done from the
   ideas: turning the phone sideways for action games, and reactions from your person along the edge. Then the
   final review and the App Store submission.
3. **Trust Fall:** a co-op platformer full of unfair traps, in the spirit of Unfair Mario but our own name,
   characters and levels. 10 levels; the first 3 are free, the rest are Plus.
4. **Trap Swap** (you build traps on each other's level, then race through) and **Tied** (two characters tied by a
   thread, climbing a tower). All three share one platformer engine, on web and iPhone. **Tied came first (30 Nov,
   iPhone):** the first three floors free, the rest Plus.

The new games ship as an update after the App Store submission.

## Next unfinished step

0. Check the 7 Dec push on CI (not built on a Mac): it compiles (SharePlay, the YouTube browser, the new looks),
   no `crashes/` on native-shots, and `watch-find`, `trapswap*`, `trustfall*`, `halfway*` and `letters` look right;
   then that TestFlight took the Group Activities entitlement. 01a3585 and e59d989 built fine. Then the new screenshots (`movein*`, `snack*`, `halfway*`, `guesswho`, `copyme`, `facetime*`),
   and two phones on each new game. Then check the earlier 6 Dec pushes on CI (the free starts and looks, then the invite kit): the app builds, `trapswap*` and
   `trustfall*` screenshots show neon and paper, and Deploy to Firebase is green (the invite rule has to be out for
   the website to show who saved the seat). Then send yourself an invite on WhatsApp to see the preview card.
1. Check the 4 Dec push on CI: it compiles, the `*-poster` and `play` screenshots look right (the poster cards,
   the showcase, the tiles), the 5s read as 5s, and `trustfall-poster` isn't empty (if it is, `crashes/` says why).
   Then two phones on a level of Trust Fall, to tune the traps by feel.
2. Vedanth: submit 2.1 for review in App Store Connect once a TestFlight build has the look you want for Tied
   (a new version, 2.1; "What's new": the Christmas look and Tied).
3. Later: Tied on the website (`src/games/tied.ts` has the rules; it needs a screen and `'tied'` in `GameKind`).
4. Vedanth: tick MusicKit under Identifiers › `app.soultied.ios` › App Services.
5. Vedanth: try the TestFlight build. Run the two-phone Our song checklist below, go through onboarding as a new
   person, and add both new widgets.
6. Done: 2.0 (build 1090) with both Plus plans was submitted on 25 Nov and is live on the App Store.
7. Later: a direct line for live games on iPhone (WebRTC), so air hockey between two iPhones skips the cloud.

### Games Vedanth approved (6 Dec: familiar games, the Soultied way). **Built 6 Dec** (above); the website doesn't have them yet

1. **Moving In** (Tetris, for two): one shared well, two pieces falling at once, one each. The pieces are furniture
   (a sofa is the long one, a bed the square). Lines you clear stack up into a little building of rooms beside the
   well, floor by floor. Every so often a moving-day piece comes that's too big for one of you: you each steer one
   end, and it only turns if you both press turn together.
2. **Midnight Snack** (Pac-Man, in the dark): a dark house at midnight, snacks along the halls. Each of you carries
   a lantern that lights a small circle, and whatever's chasing freezes in the light. Stand together and the two
   lights make one big safe glow, but you only clear the house by splitting up. (Not "Lanterns": that name's taken.)
3. **Meet Me Halfway** (Crossy Road / Frogger): you start on opposite sides of busy roads and rivers and hop
   toward each other. Land on the same tile to clear the level; the lanes get faster each time.
4. **Guess Which** (Guess Who): one of you picks a photo from your own wall in Soultied; the other asks yes/no
   questions to find it. Your memories are the board.
5. **Copy Me** (Simon): take turns adding one beat (a hug, a kiss, a boop) to a growing sequence, and repeat the
   whole thing back without slipping. Works one turn at a time.

Offered and not picked: Brick by Brick (Breakout, a paddle each with the wall between you), Two Halves (Wordle,
each sees half the colours), Code Words (Codenames Duet), Tangled (Snake with a head at each end), Milestones
(2048 in turns), Duet (Guitar Hero, a part each), Paper Planes (Angry Birds, window to window).

### Two-iPhone checklist for Our song

Both phones need the new build, the same couple, and their own Apple Music subscription. Pass if the two phones are
within about 1 s of each other by ear.

1. On each phone, go to Record player › Our song › Choose › Connect Apple Music › Allow. It shouldn't crash.
   - If search says "Search couldn't load", MusicKit isn't enabled on the App ID.
2. Phone A picks a song of 3 minutes or more. Phone B starts it within a few seconds.
3. B swipes the app away, waits a minute and reopens it. B joins at A's spot, not at 0:00.
4. B pauses: both stop. A resumes: both carry on from the same spot. B taps +15 sec: both jump.
5. A goes to the home screen for 20 s and comes back. A rejoins at the shared spot.
6. A opens Control Center and changes the volume. The song keeps playing.
7. A taps a shelf record. Apple Music stops on both phones and the record plays on both. Picking "Play …" under Our
   song brings the song back on both.
8. Start a shelf record on soultied.app while the song plays. It stops on both phones.

## Working in this repo

- Never commit `zz-test.config.ts`. New files use LF line endings.
- Keep the TypeScript and Swift versions in step. Shared logic gets fixtures in `scripts/native-fixtures.ts` and
  matching tests in `native/SoultiedCore/Tests`.
- Put `[testflight]` in a commit message to send an iPhone build. The push must change something the iPhone workflow
  watches (`native/**` and the other paths in `native-ios.yml`), or nothing runs. CI screenshots go to the
  `native-shots` branch.
- Words: cosy, but clear about what a feature does. Explain anything Soultied-only (stitches, After dark) the first
  time it comes up.
- Style rules:
  - Pixelify Sans only.
  - Pixel characters only.
  - No service logos.
  - Aanya and Rohan are made up.
