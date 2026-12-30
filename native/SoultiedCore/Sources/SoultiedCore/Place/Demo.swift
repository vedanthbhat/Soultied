import Foundation

/*
 * The demo room: Aanya and Rohan's place (two made-up people), kept in memory, so you can look around
 * Soultied without signing in. You're Aanya; Rohan answers back.
 */

public enum Demo {
    public static let sid = "space-demo"
    public static let me = "user-aanya"
    public static let them = "user-rohan"

    /// a place full of history, in memory
    public static func backend(now: Date = Date()) -> MemoryBackend {
        let db = MemoryBackend()
        let today = Day.today(now)
        let nowMs = (now.timeIntervalSince1970 * 1000).rounded()
        let createdAt = Values.iso(now.addingTimeInterval(-21 * 86400))
        let p = "spaces/\(sid)"
        db.seed(p, [
            "id": sid, "name": "Our Little Place", "inviteCode": Places.makeCode(), "inviteExpiresAt": Values.iso(now.addingTimeInterval(7 * 86400)),
            "inviteExpiresAtMs": nowMs + Places.week, "creatorId": me, "partnerId": them, "partnerPlaceholderName": "Rohan",
            "togetherSince": "2025-06-14", "timezone": TimeZone.current.identifier, "createdAt": createdAt, "members": [me, them],
        ])
        var rohan = Wardrobe.defaultB
        rohan.facialHair = "stubble"
        db.seed("\(p)/members/\(me)", MemberDoc(name: "Aanya", avatar: Wardrobe.defaultA, lastActive: Values.iso(now)).doc)
        db.seed("\(p)/members/\(them)", MemberDoc(name: "Rohan", avatar: rohan, lastActive: Values.iso(now)).doc)

        let st = letters(coupleId: sid, startKey: String(createdAt.prefix(10)), a: me, b: them, today: today)
        for kind in LetterKind.allCases {
            for d in st[kind].values { db.seed("\(p)/letters/\(LetterDay.docId(kind, d.dateKey))", d.doc(kind)) }
        }
        db.seed("\(p)/meta/letters", ["afterDarkOn": [them: true], "journeyStart": st.journeyStart ?? today, "repairs": [String](), "afterDarkHeat": [them: 2]])
        db.seed("\(p)/meta/couch", [
            "seen": [me: Day.add(today, -1), them: Day.add(today, -1)],
            // four days together so far, the last three in a row (a steady fire)
            "together": [-6, -3, -2, -1].map { Day.add(today, $0) },
            "shown": [me: 4, them: 4],
        ])
        db.seed("\(p)/meta/decor", ["earned": ["welcome": 240], "bought": Doc(), "placed": Doc(), "petNames": ["ginger": "Biscuit"]])
        // Biscuit: nine days looked after together, and Rohan's fed Biscuit this morning
        db.seed("\(p)/meta/pet", PetDoc.demo(today: today, now: nowMs).doc)
        // part way through a YouTube video (Rohan carried on with it), an episode of Dark and one of Good Omens
        db.seed("\(p)/meta/stream", Tapes.demo(now: nowMs, them: them))
        db.seed("\(p)/meta/moods", ["by": [them: ["mood": "missing", "text": "counting the days", "at": nowMs - 2 * 3600e3]], "seen": Doc()])
        db.seed("\(p)/meta/touch", ["items": Doc(), "seen": Doc()])
        // a little texting (the last of it not read yet)
        let said: [(String, String, Double)] = [
            (them, "did you eat", 200), (me, "yes. maggi counts", 197), (them, "it does not", 196), (me, "it had an egg in it", 195), (them, "okay it counts", 190),
            (me, "text me when you land", 62), (them, "landed! call you from the cab?", 4),
        ]
        var days: [String: Doc] = [:]
        for (i, m) in said.enumerated() {
            let at = nowMs - m.2 * 60e3
            days[Chat.docName(at), default: Doc()]["m-demo-\(i)"] = ["by": m.0, "text": m.1, "at": at] as Doc
        }
        for (name, m) in days { db.seed("\(p)/meta/\(name)", ["m": m]) }
        db.seed("\(p)/meta/chat", [
            "last": [them: ["id": "m-demo-6", "text": said[6].1, "at": nowMs - 4 * 60e3] as Doc, me: ["id": "m-demo-5", "text": said[5].1, "at": nowMs - 62 * 60e3] as Doc] as Doc,
            "seen": [me: nowMs - 62 * 60e3, them: nowMs - 62 * 60e3] as Doc,
        ])
        // Rohan's taken today's photo (the view from his window)
        db.seed("\(p)/meta/\(snapDocName(today))", ["by": [them: ["photo": DEMO_SNAP_PHOTO, "w": 384, "h": 288, "caption": "from my window, just now", "at": nowMs - 50 * 60e3] as Doc]])
        // Rohan hummed you a little tune
        db.seed("\(p)/meta/voice-demo-1", ["by": them, "at": nowMs - 5 * 3600e3, "secs": 6.1, "mime": "audio/mp4", "audio": DEMO_VOICE_AUDIO, "peaks": peaksFrom(DEMO_VOICE_LEVELS), "heard": Doc(), "gone": false])
        // their list, with three things planned for Goa
        db.seed("\(p)/meta/bucket", demoBucket(now: nowMs))
        // the couples board: Rohan has asked to go on it, and the other couples on it (made up)
        db.seed("\(p)/meta/ranks", Ranks.demoRanks(them: them))
        db.seed("\(p)/meta/bests", Ranks.demoBests(now: nowMs))
        for r in Ranks.demoBoards(today: today, now: nowMs) { db.seed("leaderboard/\(r.id)", r.data) }
        // Aanya in Bengaluru, Rohan in London
        db.seed("\(p)/meta/where", demoWhere(now: nowMs))
        // Goa, in twelve days
        db.seed("\(p)/meta/visit", ["date": Day.add(today, 12), "what": "Goa", "by": them, "at": nowMs - 26 * 3600e3])
        db.seed("\(p)/meta/board", ["last": [them: ["at": nowMs - 3 * 3600e3, "kind": "doodle"]], "seen": Doc(), "art": Doodle.art(Doodle.demo, ref: "note-demo-2", by: them, at: nowMs).doc, "drew": [them: ["id": "note-demo-2", "at": nowMs - 3 * 3600e3]]])
        db.seed("\(p)/meta/note-demo-0", ["by": me, "kind": "text", "text": "Left you a playlist for the train. Track 4 is us.", "paper": 1, "at": nowMs - 2 * 86400e3, "loved": [them: nowMs - 2 * 86400e3 + 600e3], "kept": false])
        db.seed("\(p)/meta/note-demo-1", ["by": them, "kind": "text", "text": "Twelve days. I’ve started packing in my head.", "paper": 0, "at": nowMs - 26 * 3600e3, "loved": Doc(), "kept": true])
        db.seed("\(p)/meta/note-demo-2", ["by": them, "kind": "doodle", "doodle": Doodle.demo, "paper": 0, "at": nowMs - 3 * 3600e3, "loved": Doc(), "kept": false])
        db.seed("\(p)/meta/memories", ["items": [
            "mem-demo-0": ["id": "mem-demo-0", "by": me, "title": "First date: the bookshop café", "day": "2023-02-11", "text": "You spilled the hot chocolate and laughed so hard the owner gave us cookies.", "photo": "", "at": 0],
            "mem-demo-1": ["id": "mem-demo-1", "by": them, "title": "The rainy city trip", "day": "2024-07-19", "text": "Two umbrellas, one of them broken. Best weekend.", "photo": "", "at": 0],
        ]])
        db.seed("\(p)/meta/asks", ["items": [
            "ask-demo-1": ["id": "ask-demo-1", "by": them, "prompt": "What’s the first thing you want to do when I land?", "options": [String](), "at": nowMs - 2 * 3600e3,
                           "answers": [them: ["text": "Hug you at arrivals for an embarrassingly long time.", "at": nowMs - 2 * 3600e3]], "seen": Doc()],
            "ask-demo-0": ["id": "ask-demo-0", "by": me, "prompt": "Which of our trips would you do again tomorrow?",
                           "options": ["The beach weekend", "The rainy city one", "The mountain cabin", "The one we haven’t had yet"], "at": nowMs - 3 * 86400e3,
                           "answers": [me: ["pick": 2, "at": nowMs - 3 * 86400e3], them: ["pick": 2, "at": nowMs - 3 * 86400e3 + 5400e3]],
                           "seen": [me: nowMs - 2 * 86400e3, them: nowMs - 2 * 86400e3]],
        ]])
        // Rohan started a game of Fireflies and dropped the first one: your move
        if var ff = Play.fireflies(Play.newFireflies(.b), .b, col: 3) {
            ff.seq = 1
            ff.updatedAt = nowMs - 40 * 60e3
            ff.updatedBy = .b
            db.seed("\(p)/meta/game-fireflies", ff.doc)
        }
        // halfway through a game of Ludo: you've just rolled a 5, and one of Rohan's is five squares ahead
        var ludo = Play.newLudo(.b, town: true)
        var lst = Ludo.State(count: 4, town: true)
        lst.tokens = [.a: [12, -1, 30, 56], .b: [43, 20, -1, -1]]
        lst.phase = "move"
        lst.dice = 5
        ludo.state = lst.doc
        ludo.turn = .a
        ludo.seq = 38
        ludo.updatedBy = .a
        ludo.updatedAt = nowMs - 3 * 60e3
        ludo.last = "rolled a 5"
        db.seed("\(p)/meta/game-ludo", ludo.doc)
        // a few moves into a game of chess, Rohan's white: your move
        var chess = Play.newChess(.b)
        for (s, f, t) in [(Side.b, 52, 36), (.a, 12, 28), (.b, 62, 45), (.a, 1, 18), (.b, 61, 34)] {
            if let n = Play.chess(chess, s, move: Chess.Move(f, t)) { chess = n }
        }
        chess.seq = 5
        chess.updatedBy = .b
        chess.updatedAt = nowMs - 25 * 60e3
        db.seed("\(p)/meta/game-chess", chess.doc)
        // Rohan broke at carrom (he's white): your shot
        for x in [50.0, 44, 56, 38, 62, 47, 53] {
            guard var c = Play.carrom(Play.newCarrom(.b), .b, x: x, dx: 0, dy: 1, power: 0.9), c.turn == .a else { continue }
            c.seq = 1
            c.updatedBy = .b
            c.updatedAt = nowMs - 12 * 60e3
            db.seed("\(p)/meta/game-carrom", c.doc)
            break
        }
        let acts: [(String, String, String, Double)] = [
            ("question_revealed", "Letter opened together", "In sync on 4 of 5.", 86400),
            ("avatar_updated", "Wardrobe refresh", "Rohan put on a terracotta cardigan and round glasses.", 3 * 86400),
            ("partner_joined", "Moved in", "Rohan joined Our Little Place with the invite link.", 21 * 86400),
        ]
        for (i, a) in acts.enumerated() {
            db.seed("\(p)/activities/act-\(i + 1)", ["id": "act-\(i + 1)", "type": a.0, "title": a.1, "description": a.2, "timestamp": "", "at": Values.iso(now.addingTimeInterval(-a.3))])
        }
        return db
    }

    private static let NOTES = [
        "Can’t wait for December.", "You make the distance feel smaller.", "Call me tonight?",
        "Still thinking about our last trip.", "Proud of you, always.", "Save me a seat on the couch.",
    ]
    private static let WORDS = [
        "Honestly? The way you laugh at your own jokes before you finish them.",
        "A slow Sunday: pancakes, a long walk, and a film we both fall asleep to.",
        "When you stayed on the call until I fell asleep, even though it was 3 am for you.",
        "Probably something about whose turn it is to do the dishes.",
        "That you’re braver than you think. I see it every week.",
        "Fairy lights, a big sofa, and too many plants.",
        "The first time we met, I couldn’t stop smiling for the whole train home.",
        "Our next visit. I’ve already planned the first day.",
    ]

    /// the demo room's made-up letters (src/letters/cards.ts demoLetters, the same answers)
    public static func letters(coupleId: String, startKey: String, a: String, b: String, today: String) -> LettersState {
        var r = Shuffle.Rng(Shuffle.hashStr(coupleId + today))
        func rnd() -> Double { r.next() }
        func fl(_ x: Double) -> Int { Int(x.rounded(.down)) }
        var st = LettersState()
        func answer(_ c: Card, _ other: CardAnswer? = nil) -> CardAnswer {
            if c.style == .open { return CardAnswer(pick: 0, text: WORDS[fl(rnd() * Double(WORDS.count))]) }
            let n = c.options.count
            if c.style == .likely {
                if let o = other, rnd() < 0.6 { return CardAnswer(pick: 1 - o.pick) }
                return CardAnswer(pick: fl(rnd() * 2))
            }
            if let o = other, rnd() < 0.6 { return CardAnswer(pick: o.pick) }
            return CardAnswer(pick: fl(rnd() * Double(n)))
        }
        // (the website's `other && r() < 0.6` only draws when there's an other; so do these)
        func build(_ key: String, _ who: String, _ note: String? = nil) {
            let ids = Shuffle.cardsFor(.daily, coupleId: coupleId, dateKey: key, startKey: startKey)
            var A = UserLetter(), B = UserLetter()
            for c in Cards.of(ids) {
                var x = answer(c)
                var y = answer(c, x)
                if c.guess {
                    x.guess = rnd() < 0.55 ? y.pick : fl(rnd() * Double(c.options.count))
                    y.guess = rnd() < 0.65 ? x.pick : fl(rnd() * Double(c.options.count))
                }
                if c.note {
                    if rnd() < 0.5 { x.note = NOTES[fl(rnd() * Double(NOTES.count))] }
                    y.note = note ?? (rnd() < 0.6 ? NOTES[fl(rnd() * Double(NOTES.count))] : nil)
                }
                A.cards[c.id] = x
                B.cards[c.id] = y
            }
            let at = "\(key)T21:\(Day.pad(10 + fl(rnd() * 40))):00"
            var day = LetterDay(dateKey: key, cardIds: ids)
            if who != "b" {
                A.sealedAt = at
                A.seenAt = who == "both" ? at : nil
                day.by[a] = A
            }
            if who != "a" {
                B.sealedAt = at
                B.seenAt = who == "both" ? at : nil
                day.by[b] = B
            }
            if who == "both" { day.revealedAt = at }
            st.daily[key] = day
        }
        for back in [1, 2, 3, 4, 6, 7, 8, 9, 10, 11, 12, 14, 16, 17] { build(Day.add(today, -back), "both") }
        build(Day.add(today, -5), "a")
        build(today, "b", "Miss your laugh. Call tonight?")
        st.afterDarkOn[b] = true

        // three days into the 30 days; Rohan has already answered day 4
        st.journeyStart = Day.add(today, -3)
        let JNOTES = ["Same, always.", "Okay this one made me smile.", "Tell you the story on our call."]
        for n in 1...4 {
            let key = Journey.key(n)
            guard let card = Cards.card("jr-\(n - 1)") else { continue }
            var x = answer(card)
            var y = answer(card, x)
            x.guess = rnd() < 0.6 ? y.pick : fl(rnd() * 4)
            y.guess = rnd() < 0.6 ? x.pick : fl(rnd() * 4)
            if n % 2 == 1 { y.note = JNOTES[(n - 1) / 2] }
            let at = "\(Day.add(today, n - 4))T22:\(Day.pad(10 + n)):00"
            var day = LetterDay(dateKey: key, cardIds: [card.id], by: [b: UserLetter(cards: [card.id: y], sealedAt: at, seenAt: n < 4 ? at : nil)])
            if n < 4 {
                day.by[a] = UserLetter(cards: [card.id: x], sealedAt: at, seenAt: at)
                day.revealedAt = at
            }
            st.journey[key] = day
        }
        return st
    }
}

extension LetterDay {
    /// as it's kept in the database
    func doc(_ kind: LetterKind) -> Doc {
        var by: Doc = [:]
        for (uid, l) in self.by {
            var m: Doc = ["cards": l.cards.mapValues { $0.doc } as Doc]
            if let s = l.sealedAt { m["sealedAt"] = s }
            if let s = l.seenAt { m["seenAt"] = s }
            by[uid] = m
        }
        var d: Doc = kind.fields
        d["dateKey"] = dateKey
        d["cardIds"] = cardIds
        d["by"] = by
        if let r = revealedAt { d["revealedAt"] = r }
        return d
    }
}

/// Rohan, in the demo room: sends a touch back, and answers today's letter once you've sealed yours.
final class DemoPartner {
    weak var place: PlaceModel?
    init(place: PlaceModel) { self.place = place }

    func asked(_ id: String, options: [String]) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in
            guard let p = self?.place, let db = p.db as? MemoryBackend else { return }
            let reply: Doc = options.isEmpty ? ["text": DEMO_REPLIES.randomElement()!, "at": Values.nowMs()] : ["pick": Int.random(in: 0..<options.count), "at": Values.nowMs()]
            db.apply(Write("spaces/\(p.sid)/meta/asks", ["items": [id: ["answers": [Demo.them: reply]]]], merge: true))
        }
    }

    /// says yes to going on the couples board, a moment after you ask
    func ranks() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let p = self?.place, let db = p.db as? MemoryBackend, p.rankStage == .asked else { return }
            db.apply(Write("spaces/\(p.sid)/meta/ranks", ["yes": [Demo.them: Int(Values.nowMs())]], merge: true))
        }
    }

    /// takes its turn in any game that's waiting on it, after a moment's thought
    private var thinking: Set<String> = []
    func games() {
        guard let p = place else { return }
        let bot = p.mySeat.other
        for (kind, m) in p.games where Play.botTurn(m, bot) {
            let key = "\(kind.rawValue):\(m.id):\(m.seq)"
            if thinking.contains(key) { continue }
            thinking.insert(key)
            think(key, kind, m)
        }
    }

    private func think(_ key: String, _ kind: GameKind, _ m: Match) {
        // nothing on the page yet in Doodle Guess: nobody can guess that, so they wait for you to draw
        let blank = kind == .doodle && place.map { blankPage($0, m) } == true
        DispatchQueue.main.asyncAfter(deadline: .now() + (blank ? 1.5 : Play.botDelay(m))) { [weak self] in
            guard let self else { return }
            guard let p = self.place, let cur = p.games[kind], cur.id == m.id, cur.seq == m.seq else { self.thinking.remove(key); return }
            if blank { return self.think(key, kind, m) }
            self.thinking.remove(key)
            guard let next = Play.botAct(cur, p.mySeat.other) else { return }
            p.commitGame(next, by: p.mySeat.other)
        }
    }

    /// whether you're drawing in Doodle Guess and haven't started
    private func blankPage(_ p: PlaceModel, _ m: Match) -> Bool {
        let st = DoodleGuess.State(m.state)
        guard st.phase == "drawing", st.drawer == p.mySeat else { return false }
        let d = (p.db as? MemoryBackend)?.snapshot("spaces/\(p.sid)/meta/doodle-canvas")
        guard let d, d.str("mid") == m.id, d.int("r") == st.round else { return true }
        return d.str("pixels").map { !$0.contains { $0 != "." } } ?? true
    }

    /// says something back, once, a few seconds after you do
    private var replied = 0
    func told() {
        let lines = ["haha okay okay", "I was just about to text you", "tell me everything later?", "miss your face"]
        let line = lines[replied % lines.count]
        replied += 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
            guard let p = self?.place, let db = p.db as? MemoryBackend else { return }
            let at = Values.nowMs(), id = Values.newKey("m-")
            db.apply(Write("spaces/\(p.sid)/meta/\(Chat.docName(at))", ["m": [id: ["by": Demo.them, "text": line, "at": at]]], merge: true))
            db.apply(Write("spaces/\(p.sid)/meta/chat", ["seen": [Demo.them: at], "last": [Demo.them: ["id": id, "text": line, "at": at]]], merge: true))
        }
    }

    func touched(_ kind: TouchKind) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { [weak self] in
            guard let p = self?.place, let db = p.db as? MemoryBackend else { return }
            let t = Touch(id: Values.newKey("t-"), by: Demo.them, kind: kind, at: Values.nowMs())
            db.apply(Write("spaces/\(p.sid)/meta/touch", ["items": [t.id: t.doc]], merge: true))
        }
    }
}
