import Foundation

/* The new escape rooms' stories (Quest.swift). In what's said, {them} is the other one's name. */
enum QuestRooms {
    typealias T = QuestThing
    typealias U = QuestUse

    static let coin = QuestItem(id: "coin", name: "Coin", line: "Old, but it still spends.", rows: ["..kkkk..", ".kyyyyk.", "kyyddyyk", "kydyyyyk", "kydyyyyk", "kyyddyyk", ".kyyyyk.", "..kkkk.."], pal: ["k": "#4a2a12", "y": "#ffce3a", "d": "#c07a10"])
    static let torch = QuestItem(id: "torch", name: "Torch", line: "Nothing happens when you press it. No batteries.", rows: ["kkkkk.......", "kwwwkkkkkkk.", "kwwwkrrrrrk.", "kwwwkrrrrrk.", "kwwwkkkkkkk.", "kkkkk......."], pal: ["k": "#1c1420", "w": "#8c94a8", "r": "#d84c50"])
    static let battery = QuestItem(id: "battery", name: "Batteries", line: "Two of them, and they’re fresh.", rows: [".kk..kk.", "kggkkggk", "kyykkyyk", "kbbkkbbk", "kbbkkbbk", "kbbkkbbk", "kkkkkkkk"], pal: ["k": "#1c1420", "g": "#c8d0e0", "y": "#ffce3a", "b": "#3c4c70"])
    static let lit = QuestItem(id: "lit", name: "Torch, lit", line: "Bright enough to reach the other platform.", rows: ["kkkkk......y", "kYYYkkkkkkk.", "kYYYkrrrrrk.", "kYYYkrrrrrk.", "kYYYkkkkkkk.", "kkkkk......y"], pal: ["k": "#1c1420", "Y": "#fff4a0", "y": "#ffe060", "r": "#d84c50"])
    static let lever = QuestItem(id: "lever", name: "Signal lever", line: "Heavy. “Platform 2” is stamped on the handle.", rows: ["......kk", ".....krk", "....krk.", "...kgk..", "..kgk...", ".kgk....", "kgk.....", "kk......"], pal: ["k": "#1c1420", "r": "#e8455a", "g": "#c8d0e0"])

    static let train = Quest(
        id: .train, title: "The Last Train", kind: "Runaway romance", blurb: "One platform each, and the tracks in between. The last train won’t stop unless you make it.", minutes: "About 20 minutes",
        places: [.a: "Platform 1", .b: "Platform 2"],
        opens: [.a: "Ten to midnight. You’re on Platform 1. {them}’s on Platform 2, and there’s no way across.",
                .b: "Ten to midnight. You’re on Platform 2. {them}’s on Platform 1, and there’s no way across."],
        things: [
            // ---- platform 1
            T(id: "board", side: .a, label: "Departures", x: 62, low: 92, high: 122, w: 78, uses: [
                U(needs: ["clock"], say: "“23:50. LAST TRAIN. STOPPING.” It’s stopping!"),
                U(say: "Half the letters have dropped off, and somebody’s stuck a note on it.", clue: "board")]),
            T(id: "coat", side: .a, label: "Coat", x: 26, low: 6, high: 36, w: 30, uses: [
                U(not: ["coat"], say: "Somebody’s left a coat. There’s a torch in the pocket. Dead, of course.", sets: ["coat"], gives: ["torch"]),
                U(say: "The coat’s pockets are empty now. It smells of rain.")]),
            T(id: "machine", side: .a, label: "Snack machine", x: 106, low: 0, high: 58, w: 32, uses: [
                U(needs: ["vend"], say: "Sold out of everything else. Even the raisins."),
                U(needs: ["paid"], say: "It’s humming at you. Pick something.", lock: "vend"),
                U(not: ["paid"], item: "coin", say: "Clunk. The machine wakes up.", lock: "vend", sets: ["paid"]),
                U(say: "“Insert coin.” You haven’t got one. The labels have all faded, too.")]),
            T(id: "across", side: .a, label: "The tracks", x: 66, low: 38, high: 66, w: 40, uses: [
                U(not: ["beam"], item: "lit", say: "You point the torch across the tracks. On the dark wall over there, something lights up. {them} should be able to see it.", sets: ["beam"], keeps: true),
                U(needs: ["beam"], item: "lit", say: "You give {them} another flash. Hello.", keeps: true),
                U(needs: ["beam"], say: "Your torch is lighting up {them}’s wall."),
                U(say: "It’s dark over there. You can just about make out {them}.")]),
            T(id: "cabinet", side: .a, label: "Signal cabinet", x: 74, low: 0, high: 32, w: 24, uses: [
                U(needs: ["cabinet"], say: "The signalman’s rota’s still pinned inside the door.", clue: "rota"),
                U(say: "“SIGNALS. Staff only.” It’s got a lock with pictures on it.", lock: "cabinet")]),
            T(id: "clock", side: .a, label: "Station clock", x: 24, low: 66, high: 90, w: 24, uses: [
                U(needs: ["clock"], say: "Ticking again. Ten to midnight."),
                U(needs: ["power"], say: "The hands are loose. You could set it, if you knew what to set it to.", lock: "clock"),
                U(say: "Stopped at ten past four. There’s no power to it.")]),
            T(id: "flagA", side: .a, label: "Green lamp", x: 8, low: 0, high: 40, w: 16, uses: [
                U(needs: ["ready:a"], say: "You’re waving it. Come on, come on."),
                U(needs: ["clock"], say: "You hold the green lamp up as high as you can. It needs {them}’s as well.", sets: ["ready:a"]),
                U(say: "A green lamp, for waving trains in. There’s no train to wave at yet.")]),
            // ---- platform 2
            T(id: "lockers", side: .b, label: "Lost property", x: 102, low: 0, high: 48, w: 38, uses: [
                U(needs: ["locker"], say: "An umbrella, one glove, and a trombone. You leave those."),
                U(say: "Lost property. One locker’s got something in it, and a three-number lock.", lock: "locker")]),
            T(id: "poster", side: .b, label: "Poster", x: 24, low: 50, high: 88, w: 28, uses: [
                U(say: "An advert for the snack machine on the other platform.", clue: "poster")]),
            T(id: "wall", side: .b, label: "Dark wall", x: 64, low: 44, high: 78, w: 36, uses: [
                U(needs: ["beam"], say: "In {them}’s light you can see it: somebody’s chalked four little pictures.", clue: "chalk"),
                U(say: "There’s something chalked up here, but it’s much too dark to see what.")]),
            T(id: "signal", side: .b, label: "Signal box", x: 44, low: 0, high: 34, w: 28, uses: [
                U(needs: ["power"], say: "Six levers, all where they should be. The lights are on."),
                U(needs: ["levered"], say: "Six levers now. Up or down?", lock: "power"),
                U(not: ["levered"], item: "lever", say: "It slots in with a clang. That’s all six.", lock: "power", sets: ["levered"]),
                U(say: "Six slots, and five levers. One’s been taken.")]),
            T(id: "phone", side: .b, label: "Telephone", x: 74, low: 0, high: 42, w: 18, uses: [
                U(needs: ["power"], say: "It’s ringing! You pick it up.", clue: "phone"),
                U(say: "Dead. You try the coin slot. Nothing but fluff.")]),
            T(id: "stall", side: .b, label: "Flower stall", x: 10, low: 0, high: 30, w: 20, uses: [
                U(say: "Shut for the night. One rose has been left out in a jam jar, with a note: “for whoever makes it.”")]),
            T(id: "flagB", side: .b, label: "Green lamp", x: 121, low: 0, high: 40, w: 14, uses: [
                U(needs: ["ready:b"], say: "You’re waving it. Come on, come on."),
                U(needs: ["clock"], say: "You hold the green lamp up as high as you can. It needs {them}’s as well.", sets: ["ready:b"]),
                U(say: "A green lamp, for waving trains in. There’s no train to wave at yet.")]),
        ],
        items: [coin, torch, battery, lit, lever],
        clues: [
            QuestClue(id: "board", clue: .note(title: "Stuck on the departures board", text: "Found: one purse. Put it in lost property on Platform 2, locker code 317. The coin in it’s for whoever needs it most.", sign: "Night cleaner")),
            QuestClue(id: "poster", clue: .note(title: "New in the machine!", text: "Not just crisps. FRESH BATTERIES now in slot B4. (Platform 1 only.)", sign: "Snax-o-Matic")),
            QuestClue(id: "chalk", clue: .glyphs(title: "Chalked on the wall", text: "From left to right:", glyphs: [.moon, .bird, .rose, .crown])),
            QuestClue(id: "rota", clue: .glyphs(title: "The signalman’s rota", text: "“Levers for the last train, left to right. Don’t get it wrong again, Colin.”", glyphs: [.up, .down, .down, .up, .down, .up])),
            QuestClue(id: "phone", clue: .note(title: "The voice on the phone", text: "“Control here. He can’t stop at a station with the wrong time on its clock. It’s ten to midnight. Ten. To. Midnight. Tell whoever’s nearest the clock.”", sign: "click")),
        ],
        locks: [
            QuestLock(puzzle: Puzzle("locker", .b, "The locker", "Three numbers.", .digits(length: 3), answer: "317", solved: "The locker swings open. A purse, and in the purse, a coin."), sets: ["locker"], gives: ["coin"]),
            QuestLock(puzzle: Puzzle("vend", .a, "The snack machine", "The labels have faded. Which slot?", .choice(options: [("A1", "Something square"), ("A2", "Something round"), ("B3", "Might be raisins"), ("B4", "Rattles"), ("C1", "Definitely crisps"), ("C5", "Moving slightly")].map { Lock.ChoiceOption(id: $0.0, label: $0.0, lines: [$0.1]) }), answer: "B4", solved: "Whirr. Clunk. Batteries!"), sets: ["vend"], gives: ["battery"]),
            QuestLock(puzzle: Puzzle("cabinet", .a, "The signal cabinet", "Four pictures, in the right order.", .glyphs(slots: 4, set: [.moon, .star, .rose, .bird, .crown, .key]), answer: "moon,bird,rose,crown", solved: "The cabinet’s open. There’s a lever in here, and a rota pinned to the door."), sets: ["cabinet"], gives: ["lever"]),
            QuestLock(puzzle: Puzzle("power", .b, "The signal levers", "Six levers. Up or down?", .switches(count: 6), answer: "UDDUDU", solved: "Every light in the station comes on. And the telephone’s ringing."), sets: ["power"], gives: []),
            QuestLock(puzzle: Puzzle("clock", .a, "The station clock", "What time is it, really?", .clock(minuteStep: 5), answer: "11:50", solved: "Tick. Far off down the line, a whistle. It’s coming. Wave it in, both of you!"), sets: ["clock"], gives: []),
        ],
        pairs: [QuestPair(a: "torch", b: "battery", makes: "lit", say: "Click. Light!")],
        hints: [
            QuestHint(until: "locker", side: .b, lines: ["There’s a locker on Platform 2 with something in it, and a note about it on Platform 1.", "Platform 1: read the departures board, and show it to them.", "The locker’s 317."]),
            QuestHint(until: "coat", side: .a, lines: ["Platform 1: have you been through the coat?", "Tap the coat on the bench."]),
            QuestHint(until: "vend", side: .a, lines: ["The snack machine’s on Platform 1. The coin isn’t. Send it across.", "The poster on Platform 2 says which slot.", "Use the coin on the machine and pick B4."]),
            QuestHint(until: "lit", side: .a, lines: ["The torch needs something the machine’s just sold you.", "Pick up the torch, then tap the batteries."]),
            QuestHint(until: "beam", side: .a, lines: ["It’s very dark on Platform 2.", "Platform 1: hold the lit torch and tap the tracks."]),
            QuestHint(until: "cabinet", side: .a, lines: ["The signal cabinet’s lock has pictures on it. Who can see pictures?", "Platform 2: look at the wall while they’re shining the torch on it.", "Moon, bird, rose, crown."]),
            QuestHint(until: "levered", side: .b, lines: ["The signal box on Platform 2 is one lever short.", "Platform 1: send the lever from the cabinet across. Platform 2: put it in the signal box."]),
            QuestHint(until: "power", side: .b, lines: ["The rota in the cabinet on Platform 1 says how the levers go.", "Up, down, down, up, down, up."]),
            QuestHint(until: "clock", side: .a, lines: ["Somebody ought to answer that phone.", "Control says what time it is. The station clock’s on Platform 1.", "Set it to 11:50."]),
            QuestHint(until: "ready:a", side: .a, lines: ["Both of you: wave your green lamp."]),
            QuestHint(until: "ready:b", side: .b, lines: ["Both of you: wave your green lamp."]),
        ],
        send: "Throw it across", ending: "The last train stops, both doors open, and for once you’re in the same carriage.")

    /* ---------- */

    static let seed = QuestItem(id: "seed", name: "A pressed seed", line: "It’s been in that book a very long time. It wants planting a very long time ago.", rows: ["..kkkk..", ".kbbbbk.", "kbbwbbbk", "kbwbbbbk", "kbbbbbbk", ".kbbbbk.", "..kkkk.."], pal: ["k": "#3a2418", "b": "#a8743c", "w": "#e0b070"])
    static let key = QuestItem(id: "key", name: "Brass key", line: "A tag on it says “desk”. It’s been up a tree for a hundred years.", rows: [".kkk......", "kyyykkkkkk", "kykyyyyyyk", "kyyykkykyk", ".kkk..k.k."], pal: ["k": "#4a2a12", "y": "#f0b840"])
    static let hammer = QuestItem(id: "hammer", name: "Hammer", line: "New. There’s a price on it: two shillings.", rows: ["kkkkkkk..", "kgggggkk.", "kkkkkkk..", "...kbk...", "...kbk...", "...kbk...", "...kbk...", "...kkk..."], pal: ["k": "#1c1420", "g": "#b0b8c8", "b": "#b87c4c"])
    static let rusty = QuestItem(id: "rusty", name: "Rusty hammer", line: "The same hammer, a hundred years older. It’ll do.", rows: ["kkkkkkk..", "krrgrrkk.", "kkkkkkk..", "...kbk...", "...kbk...", "...kbk...", "...kbk...", "...kkk..."], pal: ["k": "#1c1420", "g": "#a89080", "r": "#a85c34", "b": "#806048"])
    static let score = QuestItem(id: "score", name: "Sheet music", line: "A waltz. The first five notes are inked in, in colours.", rows: ["kkkkkkkk", "kwwwwwwk", "kwrwwgwk", "kwwbwwwk", "kwwwwywk", "kwkkkkwk", "kwwwwwwk", "kkkkkkkk"], pal: ["k": "#3a2a26", "w": "#fff4dc", "r": "#d84c50", "g": "#5c9c50", "b": "#4c78b8", "y": "#e8b040"])
    static let winder = QuestItem(id: "winder", name: "Clock winder", line: "For a big clock. Somebody shut it in a safe so nobody could wind it.", rows: ["kk...kk", "kykkkyk", "kkyyykk", "..kyk..", "..kyk..", "..kyk..", "..kkk.."], pal: ["k": "#4a2a12", "y": "#f0b840"])

    static let hotel = Quest(
        id: .hotel, title: "Room 13, Twice", kind: "A hundred years apart", blurb: "The same hotel room, in two different centuries. What one of you does in 1926, the other finds in 2026.", minutes: "About 25 minutes",
        places: [.a: "Room 13, 2026", .b: "Room 13, 1926"],
        opens: [.a: "The door’s locked behind you, and the room’s falling to bits. You can hear {them}, very faintly. They’re in here too. A hundred years ago.",
                .b: "The door’s locked behind you. Fresh paint, fresh flowers, and the date on the newspaper is 1926. You can hear {them}, very faintly, from a hundred years away."],
        things: [
            // ---- now
            T(id: "books", side: .a, label: "Bookcase", x: 18, low: 0, high: 62, w: 30, uses: [
                U(not: ["books"], say: "A book falls open in your hands. There’s a seed pressed between the pages.", sets: ["books"], gives: ["seed"]),
                U(say: "“Gardening for the Patient.” Mostly dust.")]),
            T(id: "potA", side: .a, label: "Window", x: 98, low: 20, high: 88, w: 34, uses: [
                U(needs: ["planted"], not: ["key"], say: "There’s a TREE in here. It’s grown right out of the pot and through the window, and there’s a key hanging in it.", sets: ["key"], gives: ["key"]),
                U(needs: ["planted"], say: "A hundred years of tree. {them} planted that."),
                U(say: "A pot of very, very old soil. Nobody ever planted anything in it.")]),
            T(id: "safe", side: .a, label: "Safe", x: 56, low: 58, high: 80, w: 22, uses: [
                U(needs: ["safe"], say: "Empty now, apart from the smell."),
                U(say: "A wall safe. It’d have been behind a picture, once. Four numbers. The wallpaper round it’s long gone.", lock: "safe")]),
            T(id: "music", side: .a, label: "Music box", x: 50, low: 0, high: 34, w: 22, uses: [
                U(needs: ["music"], say: "There’s a photograph in the lid.", clue: "photo"),
                U(say: "It still winds up. Five notes, and it wants them in the right order.", lock: "music")]),
            T(id: "clockA", side: .a, label: "Tall clock", x: 76, low: 0, high: 66, w: 18, uses: [
                U(needs: ["hid", "tookrusty"], say: "Empty. Thank you, {them}."),
                U(needs: ["hid"], say: "You pull the case open. There’s a hammer in the bottom, orange with rust. {them} left that for you, a hundred years ago.", sets: ["tookrusty"], gives: ["rusty"]),
                U(say: "The hands fell off decades ago. The case opens, but it’s empty.")]),
            T(id: "plaster", side: .a, label: "Cracked wall", x: 34, low: 36, high: 66, w: 18, uses: [
                U(needs: ["hole"], say: "Behind the plaster, the old floor plan.", clue: "plan"),
                U(item: "rusty", say: "Three good whacks. Behind the plaster, somebody’s drawn a plan of the floor.", clue: "plan", sets: ["hole"]),
                U(say: "The plaster’s cracked, and it sounds hollow. If you had something to hit it with…")]),
            T(id: "flagA", side: .a, label: "Door", x: 120, low: 0, high: 58, w: 16, uses: [
                U(needs: ["ready:a"], say: "Your hand’s on the handle. Waiting for {them}."),
                U(needs: ["tiles"], say: "It’s not locked any more, but it won’t open for one. You hold the handle.", sets: ["ready:a"]),
                U(say: "Locked. There’s no keyhole. There’s a sign: “Both guests must leave together.”")]),
            // ---- then
            T(id: "potB", side: .b, label: "Window", x: 98, low: 20, high: 88, w: 34, uses: [
                U(needs: ["planted"], say: "You’ve watered it. Give it a hundred years."),
                U(item: "seed", say: "You push the seed into the soil. Grow, please. Take your time.", sets: ["planted"]),
                U(say: "A pot of good fresh soil on the sill, and nothing planted in it.")]),
            T(id: "paper", side: .b, label: "Wallpaper", x: 56, low: 58, high: 84, w: 24, uses: [
                U(say: "Freshly hung. The paperhanger’s scribbled something on it in pencil.", clue: "paper")]),
            T(id: "desk", side: .b, label: "Writing desk", x: 22, low: 0, high: 38, w: 34, uses: [
                U(needs: ["desk"], say: "The drawer’s empty now. The ink’s still wet."),
                U(item: "key", say: "The key turns. There’s sheet music in the drawer.", sets: ["desk"], gives: ["score"]),
                U(say: "Locked. Brass keyhole. Whoever had the key’s hidden it somewhere clever.")]),
            T(id: "piano", side: .b, label: "Piano", x: 50, low: 0, high: 36, w: 24, uses: [
                U(needs: ["played"], say: "You play it again. It’s lovely.", clue: "tune"),
                U(item: "score", say: "You prop up the music and play the first five notes.", clue: "tune", sets: ["played"]),
                U(say: "Beautifully in tune. You only know Chopsticks, and this isn’t the time.")]),
            T(id: "tools", side: .b, label: "Toolbox", x: 6, low: 0, high: 14, w: 14, uses: [
                U(not: ["tools"], say: "The carpenter’s gone to lunch. You borrow his hammer.", sets: ["tools"], gives: ["hammer"]),
                U(say: "He’ll notice. In about 1927.")]),
            T(id: "clockB", side: .b, label: "Tall clock", x: 76, low: 0, high: 66, w: 18, uses: [
                U(needs: ["hid"], say: "The hammer’s in there. It’ll wait."),
                U(needs: ["clockB"], item: "hammer", say: "You lay the hammer in the bottom of the case and shut it. See you in 2026.", sets: ["hid"]),
                U(needs: ["clockB"], say: "The case is open. It’s deep enough to hide something in, for somebody."),
                U(needs: ["wound"], say: "It’s going, but it’s wrong. What time should it say?", lock: "clockB"),
                U(item: "winder", say: "You wind it up. It starts to tick, but it’s telling the wrong time.", lock: "clockB", sets: ["wound"]),
                U(say: "Brand new, and not wound. The winder’s missing, and the case won’t open.")]),
            T(id: "floor", side: .b, label: "Floor tiles", x: 92, low: -14, high: 6, w: 30, uses: [
                U(needs: ["tiles"], say: "Click. Click. Click. They’re all down."),
                U(say: "Nine loose tiles. They go down when you step on them.", lock: "tiles")]),
            T(id: "flagB", side: .b, label: "Door", x: 120, low: 0, high: 58, w: 16, uses: [
                U(needs: ["ready:b"], say: "Your hand’s on the handle. Waiting for {them}."),
                U(needs: ["tiles"], say: "It’s not locked any more, but it won’t open for one. You hold the handle.", sets: ["ready:b"]),
                U(say: "Locked. There’s no keyhole. There’s a sign, freshly painted: “Both guests must leave together.”")]),
        ],
        items: [seed, key, hammer, rusty, score, winder],
        clues: [
            QuestClue(id: "paper", clue: .note(title: "Pencilled on the wallpaper", text: "Rolls used behind the picture: 4 of roses, 1 of birds, 8 of leaves, 2 of moons. In that order, or she’ll have me do it again.", sign: "the paperhanger, 1926")),
            QuestClue(id: "tune", clue: .colors(title: "The first five notes", text: "In the order you play them:", colors: [.blue, .gold, .gold, .red, .green], style: "notes")),
            QuestClue(id: "photo", clue: .note(title: "The photograph in the music box", text: "Two people in this room, dancing. The tall clock’s behind them. On the back: “Twenty-five past seven. I’d have stayed there for ever.”", sign: "no names")),
            QuestClue(id: "plan", clue: .pattern(title: "The plan behind the plaster", text: "Nine tiles. The dark ones are pressed down.", rows: ["#.#", ".#.", "##."])),
        ],
        locks: [
            QuestLock(puzzle: Puzzle("safe", .a, "The safe", "Four numbers.", .digits(length: 4), answer: "4182", solved: "The safe creaks open. There’s a clock winder in it."), sets: ["safe"], gives: ["winder"]),
            QuestLock(puzzle: Puzzle("music", .a, "The music box", "Five notes.", .sequence(length: 5, colors: [.red, .gold, .blue, .green, .white], noun: "note"), answer: "blue,gold,gold,red,green", solved: "It plays the whole waltz, a hundred years late. There’s a photograph in the lid."), sets: ["music"], gives: []),
            QuestLock(puzzle: Puzzle("clockB", .b, "The tall clock", "What time should it say?", .clock(minuteStep: 5), answer: "7:25", solved: "It strikes, and the case swings open. It’s deep enough to hide something in."), sets: ["clockB"], gives: []),
            QuestLock(puzzle: Puzzle("tiles", .b, "The loose tiles", "Which ones go down?", .grid(size: 3), answer: "#.#/.#./##.", solved: "Something clunks inside both doors, a hundred years apart."), sets: ["tiles"], gives: []),
        ],
        pairs: [],
        hints: [
            QuestHint(until: "books", side: .a, lines: ["2026: somebody liked gardening. Try the bookcase."]),
            QuestHint(until: "planted", side: .b, lines: ["Seeds take a long time to grow. One of you has got a long time.", "2026: send the seed back. 1926: plant it in the pot by the window."]),
            QuestHint(until: "key", side: .a, lines: ["2026: look at the window now."]),
            QuestHint(until: "desk", side: .b, lines: ["The key’s for a desk, and the desk’s in 1926.", "Send the key back, and use it on the writing desk."]),
            QuestHint(until: "played", side: .b, lines: ["1926: sheet music goes on a piano."]),
            QuestHint(until: "music", side: .a, lines: ["The music box in 2026 plays the same tune. Show them the notes.", "Blue, gold, gold, red, green."]),
            QuestHint(until: "safe", side: .a, lines: ["The wallpaper round the safe’s gone in 2026. It hasn’t gone in 1926.", "Count the rolls: roses, birds, leaves, moons.", "4182."]),
            QuestHint(until: "wound", side: .b, lines: ["The winder’s for the tall clock in 1926. Send it back."]),
            QuestHint(until: "clockB", side: .b, lines: ["There’s a time on the back of the photograph in the music box.", "Set the clock to 7:25."]),
            QuestHint(until: "tools", side: .b, lines: ["1926: there’s a carpenter’s toolbox on the floor."]),
            QuestHint(until: "hid", side: .b, lines: ["2026 needs a hammer. You could post it… or you could just leave it somewhere safe for a hundred years.", "1926: put the hammer in the tall clock."]),
            QuestHint(until: "tookrusty", side: .a, lines: ["2026: open the tall clock."]),
            QuestHint(until: "hole", side: .a, lines: ["2026: use the rusty hammer on the cracked wall."]),
            QuestHint(until: "tiles", side: .b, lines: ["The plan behind the plaster is of the floor in 1926.", "Top row: first and last. Middle row: the middle. Bottom row: the first two."]),
            QuestHint(until: "ready:a", side: .a, lines: ["Both of you: take hold of the door."]),
            QuestHint(until: "ready:b", side: .b, lines: ["Both of you: take hold of the door."]),
        ],
        send: "Send it through time", ending: "Two doors open at the same moment, a hundred years apart, onto the same corridor.")
}
