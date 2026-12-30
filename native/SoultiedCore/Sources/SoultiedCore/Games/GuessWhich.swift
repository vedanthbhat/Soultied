import Foundation

/*
 * Guess Which (Guess Who, with your own photos): twelve cards, the same on both screens. Each of you picks one in
 * secret. Then you take turns: ask a yes-or-no question (out loud on FaceTime, or typed), your person answers, and
 * you flip down the cards it rules out on your own board. When you think you know, guess: right, and the round's
 * yours; wrong, and that card goes down and it's their turn. First to two rounds.
 *
 * The cards are the photos on your wall (twelve of them, shuffled each round) once you have enough of them;
 * until then, little pixel people, each with a name.
 *
 * Whoever sent the invitation keeps the game (the host): the cards, both secrets, who's flipped what down, whose
 * turn, the question and its answer.
 */

public struct GuessWhich: LiveRules {
    public static let cardCount = 12
    public static let toWin = 2
    /// the longest typed question
    public static let questionMax = 80
    /// photos needed to play with them (otherwise it's pixel people)
    public static let photosNeeded = cardCount

    /// the photos on your wall (ids), newest first: the host deals from these
    public let photos: [String]

    public init(photos: [String] = []) { self.photos = photos }

    public struct Guess: Equatable, Sendable {
        public var by: Side
        public var card: Int
        public var right: Bool
        init?(_ v: Any?) {
            guard let d = v as? Doc, let by = d.str("by").flatMap(Side.init), let card = d.int("card") else { return nil }
            self.by = by
            self.card = card
            right = d.bool("right")
        }
        init(by: Side, card: Int, right: Bool) {
            self.by = by
            self.card = card
            self.right = right
        }
        var doc: Doc { ["by": by.rawValue, "card": card, "right": right] }
    }

    public struct State: LiveValue, Equatable {
        public var round: Int
        /// photo ids, or (pixel people) empty: then `faces` and `seed` say who's on each card
        public var cards: [String]
        /// all the photos there were to deal from (each round deals twelve of them again)
        public var pool: [String]
        public var faces: Bool
        public var seed: Int
        /// each of your secret cards (-1: not picked yet)
        public var secret: [Side: Int]
        /// the cards each of you has flipped down on your own board
        public var down: [Side: [Int]]
        /// who started this round, and whose turn it is
        public var starts: Side
        public var turn: Side
        /// "pick", "ask", "answer" (waiting for an answer), "round" (someone found it) or "over"
        public var phase: String
        /// the question asked this turn ("" for one asked out loud), and its answer ("yes", "no", "" before)
        public var q: String
        public var ans: String
        public var asked: Bool
        public var score: [Side: Int]
        public var guess: Guess?
        public var phaseAt: Double

        public init?(_ d: Doc) {
            guard let phase = d.str("phase"), let turn = d.str("turn").flatMap(Side.init) else { return nil }
            round = d.int("round") ?? 1
            cards = d.list("cards").compactMap { $0 as? String }
            pool = d.list("pool").compactMap { $0 as? String }
            faces = d.bool("faces")
            seed = d.int("seed") ?? 0
            let sec = d.map("secret"), dn = d.map("down"), sc = d.map("score")
            secret = [.a: sec.int("a") ?? -1, .b: sec.int("b") ?? -1]
            down = [.a: dn.list("a").compactMap { ($0 as? NSNumber)?.intValue }, .b: dn.list("b").compactMap { ($0 as? NSNumber)?.intValue }]
            score = [.a: sc.int("a") ?? 0, .b: sc.int("b") ?? 0]
            starts = d.str("starts").flatMap(Side.init) ?? turn
            self.turn = turn
            self.phase = phase
            q = d.str("q") ?? ""
            ans = d.str("ans") ?? ""
            asked = d.bool("asked")
            guess = Guess(d["guess"])
            phaseAt = d.num("phaseAt") ?? 0
        }

        init(pool: [String], seed: Int, starts: Side, now: Double) {
            round = 1
            self.pool = pool
            self.seed = seed
            faces = pool.count < GuessWhich.photosNeeded
            cards = []
            secret = [.a: -1, .b: -1]
            down = [.a: [], .b: []]
            score = [.a: 0, .b: 0]
            self.starts = starts
            turn = starts
            phase = "pick"
            q = ""
            ans = ""
            asked = false
            guess = nil
            phaseAt = now
            deal()
        }

        /// twelve cards for this round
        mutating func deal() {
            if faces {
                cards = []
            } else {
                let rng = seeded(seed &+ round &* 7919)
                var p = pool
                for i in stride(from: p.count - 1, to: 0, by: -1) {
                    let j = Int(rng() * Double(i + 1))
                    p.swapAt(i, j)
                }
                cards = Array(p.prefix(GuessWhich.cardCount))
            }
        }

        public var doc: Doc {
            ["round": round, "cards": cards, "pool": pool, "faces": faces, "seed": seed,
             "secret": ["a": secret[.a] ?? -1, "b": secret[.b] ?? -1] as Doc,
             "down": ["a": down[.a] ?? [], "b": down[.b] ?? []] as Doc,
             "score": ["a": score[.a] ?? 0, "b": score[.b] ?? 0] as Doc,
             "starts": starts.rawValue, "turn": turn.rawValue, "phase": phase, "q": q, "ans": ans, "asked": asked,
             "guess": guess?.doc ?? NSNull(), "phaseAt": phaseAt]
        }

        /// the seed for this round's pixel people
        public var faceSeed: Int { seed &+ round &* 104_729 }
        public func picked(_ s: Side) -> Bool { (secret[s] ?? -1) >= 0 }
        public func isDown(_ s: Side, _ i: Int) -> Bool { down[s]?.contains(i) ?? false }
        /// cards still up on someone's board
        public func left(_ s: Side) -> Int { GuessWhich.cardCount - (down[s]?.count ?? 0) }
    }

    public enum Act: LiveValue, Equatable {
        case pick(Int)
        case ask(String)
        case answer(Bool)
        case flip(Int)
        /// done for this turn: over to them
        case done
        case guess(Int)
        /// the next round
        case next

        public init?(_ d: Doc) {
            switch d.str("k") {
            case "pick": self = .pick(d.int("i") ?? -1)
            case "ask": self = .ask(d.str("q") ?? "")
            case "answer": self = .answer(d.bool("yes"))
            case "flip": self = .flip(d.int("i") ?? -1)
            case "done": self = .done
            case "guess": self = .guess(d.int("i") ?? -1)
            case "next": self = .next
            default: return nil
            }
        }

        public var doc: Doc {
            switch self {
            case .pick(let i): return ["k": "pick", "i": i]
            case .ask(let q): return ["k": "ask", "q": q]
            case .answer(let y): return ["k": "answer", "yes": y]
            case .flip(let i): return ["k": "flip", "i": i]
            case .done: return ["k": "done"]
            case .guess(let i): return ["k": "guess", "i": i]
            case .next: return ["k": "next"]
            }
        }
    }

    public func initial(_ rng: @escaping Random, now: Double) -> State {
        let seed = Int(rng() * 2_000_000_000)
        return State(pool: Array(photos.prefix(60)), seed: seed, starts: rng() < 0.5 ? .a : .b, now: now)
    }

    public var hasTick: Bool { false }

    public func act(_ s: State, _ seat: Side, _ a: Act, now: Double) -> State? {
        let ok = { (i: Int) in i >= 0 && i < Self.cardCount }
        var n = s
        switch a {
        case .pick(let i):
            guard s.phase == "pick", ok(i), !s.picked(seat) else { return nil }
            n.secret[seat] = i
            if n.picked(.a) && n.picked(.b) {
                n.phase = "ask"
                n.turn = s.starts
                n.phaseAt = now
            }
        case .ask(let raw):
            guard s.phase == "ask", seat == s.turn, !s.asked else { return nil }
            n.q = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.questionMax))
            n.ans = ""
            n.phase = "answer"
            n.phaseAt = now
        case .answer(let yes):
            guard s.phase == "answer", seat == s.turn.other else { return nil }
            n.ans = yes ? "yes" : "no"
            n.asked = true
            n.phase = "ask"
            n.phaseAt = now
        case .flip(let i):
            guard s.phase == "ask" || s.phase == "answer", ok(i) else { return nil }
            var d = s.down[seat] ?? []
            if let at = d.firstIndex(of: i) { d.remove(at: at) } else { d.append(i) }
            n.down[seat] = d
        case .done:
            guard s.phase == "ask", seat == s.turn else { return nil }
            Self.pass(&n, now)
        case .guess(let i):
            guard s.phase == "ask", seat == s.turn, ok(i) else { return nil }
            let right = s.secret[seat.other] == i
            n.guess = Guess(by: seat, card: i, right: right)
            if right {
                n.score[seat, default: 0] += 1
                n.phase = (n.score[seat] ?? 0) >= Self.toWin ? "over" : "round"
                n.phaseAt = now
            } else {
                if !(n.down[seat] ?? []).contains(i) { n.down[seat, default: []].append(i) }
                Self.pass(&n, now)
            }
        case .next:
            guard s.phase == "round" else { return nil }
            n.round += 1
            n.starts = s.starts.other
            n.turn = n.starts
            n.secret = [.a: -1, .b: -1]
            n.down = [.a: [], .b: []]
            n.q = ""
            n.ans = ""
            n.asked = false
            n.guess = nil
            n.phase = "pick"
            n.phaseAt = now
            n.deal()
        }
        return n
    }

    static func pass(_ n: inout State, _ now: Double) {
        n.turn = n.turn.other
        n.asked = false
        n.q = ""
        n.ans = ""
        n.phase = "ask"
        n.phaseAt = now
    }

    public func result(_ s: State) -> LiveResult? {
        guard s.phase == "over" else { return nil }
        let a = s.score[.a] ?? 0, b = s.score[.b] ?? 0
        let w: Side = a > b ? .a : .b
        return LiveResult(winner: w.rawValue, line: "won \(max(a, b))–\(min(a, b))", score: [.a: a, .b: b])
    }

    /// the demo room's partner: picks, answers, and has a go
    public func bot(_ s: State, _ seat: Side, now: Double) -> Act? {
        if now - s.phaseAt < 1600 { return nil }
        switch s.phase {
        case "pick": return s.picked(seat) ? nil : .pick(Int.random(in: 0..<Self.cardCount))
        case "answer": return seat == s.turn.other ? .answer(Bool.random()) : nil
        case "round": return now - s.phaseAt > 4000 ? .next : nil
        case "ask":
            guard seat == s.turn else { return nil }
            if !s.asked { return .ask("") }
            // flip a couple down, then guess at one of the rest
            let up = (0..<Self.cardCount).filter { !s.isDown(seat, $0) }
            if up.count > 5, let i = up.randomElement() { return .flip(i) }
            return up.randomElement().map { .guess($0) } ?? .done
        default: return nil
        }
    }

    public var botMs: Double { 900 }
    /// thinking takes as long as it takes, and most people pop out to a call to ask
    public var patienceMs: Double { 20 * 60_000 }
    public func phase(_ s: State) -> String { "\(s.phase):\(s.round):\(s.turn.rawValue)" }

    /* ---------- the pixel people ---------- */

    public static let names = ["Asha", "Ben", "Chitra", "Dev", "Ema", "Farid", "Gia", "Hari", "Isha", "Jon", "Kavya", "Leo",
                               "Mira", "Neel", "Ola", "Parth", "Rhea", "Sam", "Tara", "Uday", "Vera", "Wes", "Yara", "Zain"]

    /// who's on card `i` this round (pixel people): a look and a name
    public static func face(_ s: State, _ i: Int) -> (look: AvatarConfig, name: String) {
        let rng = seeded(s.faceSeed &+ i &* 977)
        let look = Wardrobe.random(rng)
        // twelve different names a round
        let order = seeded(s.faceSeed)
        var ns = names
        for k in stride(from: ns.count - 1, to: 0, by: -1) {
            let j = Int(order() * Double(k + 1))
            ns.swapAt(k, j)
        }
        return (look, ns[i % ns.count])
    }
}
