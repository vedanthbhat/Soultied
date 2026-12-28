import Foundation

/*
 * Copy Me (Simon, for two): one chain of beats (a hug, a kiss, a forehead kiss, a high five, a hand to hold, a boop:
 * the touches), built between you. On your turn you copy the whole chain from the start, from memory, then add one
 * beat of your own, and it's your person's turn. You see each other's taps as they happen (that's how you learn the
 * chain), so it's best on FaceTime, saying them out loud. You've two spare hearts between you: slip, or leave it too
 * long, and one's gone (every tenth beat brings one back); with none left it's over, and the chain's length is your
 * score together. The longer the chain, the less time you've got for each tap.
 *
 * Whoever sent the invitation keeps the game (the host): the chain, whose turn, how far into it they've got.
 */

public struct CopyMe: LiveRules {
    /// the beats, in the order the buttons show them
    public static let beats: [TouchKind] = TouchKind.allCases
    /// how long you can take over each tap before the chain breaks
    public static let tapMs: Double = 10_000
    /// the beats a chain can grow to (far more than anyone will reach)
    public static let maxChain = 99
    /// the slips you're forgiven, between you (and the most you can have)
    public static let spares = 2
    /// how long each tap can take with a chain this long: ten seconds at first, down to four
    public static func tapMs(_ chain: Int) -> Double { max(4000, tapMs - Double(chain) * 400) }
    /// taps this soon after a slip don't count (you'll have been going fast)
    static let ouchMs: Double = 700

    public init() {}

    public struct Tap: Equatable, Sendable {
        public var by: Side
        public var beat: Int
        /// which tap this is in the whole game (so each one plays once)
        public var n: Int
        /// it matched (or it was the new beat on the end)
        public var ok: Bool
        /// it was the new beat on the end
        public var added: Bool

        init?(_ v: Any?) {
            guard let d = v as? Doc, let by = d.str("by").flatMap(Side.init), let beat = d.int("beat"), let n = d.int("n") else { return nil }
            self.by = by
            self.beat = beat
            self.n = n
            ok = d.bool("ok")
            added = d.bool("added")
        }

        init(by: Side, beat: Int, n: Int, ok: Bool, added: Bool) {
            self.by = by
            self.beat = beat
            self.n = n
            self.ok = ok
            self.added = added
        }

        var doc: Doc { ["by": by.rawValue, "beat": beat, "n": n, "ok": ok, "added": added] }
    }

    public struct State: LiveValue, Equatable {
        /// the chain so far (indices into `beats`)
        public var chain: [Int]
        public var turn: Side
        /// how far into the chain the one whose turn it is has copied
        public var pos: Int
        /// "play", or "over" (someone slipped, or ran out of time)
        public var phase: String
        /// the last tap (for the screens to show and play)
        public var last: Tap?
        /// taps so far, in the whole game
        public var taps: Int
        /// when the next tap is due by (the host's clock)
        public var dueAt: Double
        /// how it ended: "slip" (the wrong beat: `want` was right) or "time"
        public var how: String
        public var want: Int
        /// slips you're still forgiven (an older app's game has none)
        public var lives: Int
        /// when the last slip was (the host's clock)
        public var slipAt: Double

        public init?(_ d: Doc) {
            guard let turn = d.str("turn").flatMap(Side.init), let phase = d.str("phase") else { return nil }
            chain = d.list("chain").compactMap { ($0 as? NSNumber)?.intValue }
            self.turn = turn
            pos = d.int("pos") ?? 0
            self.phase = phase
            last = Tap(d["last"])
            taps = d.int("taps") ?? 0
            dueAt = d.num("dueAt") ?? 0
            how = d.str("how") ?? ""
            want = d.int("want") ?? -1
            lives = d.int("lives") ?? 0
            slipAt = d.num("slipAt") ?? 0
        }

        init(turn: Side, now: Double) {
            chain = []
            self.turn = turn
            pos = 0
            phase = "play"
            last = nil
            taps = 0
            // (the first tap's clock starts after the countdown)
            dueAt = now + Play.countdownMs + CopyMe.tapMs
            how = ""
            want = -1
            lives = CopyMe.spares
            slipAt = 0
        }

        public var doc: Doc {
            ["chain": chain, "turn": turn.rawValue, "pos": pos, "phase": phase, "last": last?.doc ?? NSNull(), "taps": taps,
             "dueAt": dueAt, "how": how, "want": want, "lives": lives, "slipAt": slipAt]
        }

        /// the one whose turn it is is adding a beat (they've copied the whole chain)
        public var adding: Bool { pos >= chain.count }
        /// the chain the two of you made (how long it got before it broke)
        public var length: Int { chain.count }
    }

    public struct Act: LiveValue, Equatable {
        public var beat: Int
        /// where in the chain the tap was meant for, and how long the chain was (an old tap that arrives late is ignored)
        public var pos: Int
        public var len: Int

        public init(beat: Int, pos: Int, len: Int) {
            self.beat = beat
            self.pos = pos
            self.len = len
        }

        public init?(_ d: Doc) {
            guard let beat = d.int("beat"), let pos = d.int("pos"), let len = d.int("len") else { return nil }
            self.init(beat: beat, pos: pos, len: len)
        }

        public var doc: Doc { ["beat": beat, "pos": pos, "len": len] }
    }

    public func initial(_ rng: @escaping Random, now: Double) -> State {
        State(turn: rng() < 0.5 ? .a : .b, now: now)
    }

    public func act(_ s: State, _ seat: Side, _ a: Act, now: Double) -> State? {
        guard s.phase == "play", seat == s.turn, a.pos == s.pos, a.len == s.chain.count, a.beat >= 0, a.beat < Self.beats.count else { return nil }
        if s.slipAt > 0 && now < s.slipAt + Self.ouchMs { return nil }
        var n = s
        n.taps += 1
        if s.pos < s.chain.count {
            let right = s.chain[s.pos] == a.beat
            n.last = Tap(by: seat, beat: a.beat, n: n.taps, ok: right, added: false)
            if right {
                n.pos += 1
                n.dueAt = now + Self.tapMs(s.chain.count)
            } else if s.lives > 0 {
                // a spare heart: try that one again
                n.lives -= 1
                n.slipAt = now
                n.dueAt = now + Self.tapMs(s.chain.count) + 1000
            } else {
                n.phase = "over"
                n.how = "slip"
                n.want = s.chain[s.pos]
            }
            return n
        }
        // copied it all: this one's the new beat on the end, and it's their turn
        n.chain.append(a.beat)
        n.last = Tap(by: seat, beat: a.beat, n: n.taps, ok: true, added: true)
        n.turn = seat.other
        n.pos = 0
        // (a moment longer for the first tap of a turn: they've just watched the new one go on)
        n.dueAt = now + Self.tapMs(n.chain.count) + 1500
        if n.chain.count % 10 == 0 { n.lives = min(Self.spares, n.lives + 1) }
        if n.chain.count >= Self.maxChain { n.phase = "over"; n.how = "full" }
        return n
    }

    public func tick(_ s: State, now: Double) -> State? {
        guard s.phase == "play", now > s.dueAt else { return nil }
        var n = s
        if s.lives > 0 {
            n.lives -= 1
            n.slipAt = now
            n.dueAt = now + Self.tapMs(s.chain.count) + 1000
            return n
        }
        n.phase = "over"
        n.how = "time"
        n.want = s.pos < s.chain.count ? s.chain[s.pos] : -1
        return n
    }

    public var tickMs: Double { 250 }

    public func result(_ s: State) -> LiveResult? {
        guard s.phase == "over" else { return nil }
        let k = s.length
        let line = k == 0 ? "didn’t get a chain going" : "made a chain of \(k) \(k == 1 ? "beat" : "beats") together"
        return LiveResult(winner: "draw", line: line, score: [.a: k, .b: k])
    }

    /// the demo room's partner: a beat every so often, and now and then (more as the chain grows) the wrong one
    public func bot(_ s: State, _ seat: Side, now: Double) -> Act? {
        guard s.phase == "play", s.turn == seat else { return nil }
        // wait a moment after the last tap (so you can watch)
        if s.dueAt - now > Self.tapMs(s.chain.count) - 700 { return nil }
        if s.pos < s.chain.count {
            let slip = Double(s.chain.count) * 0.012
            let r = Double.random(in: 0..<1)
            let beat = r < slip ? (s.chain[s.pos] + 1) % Self.beats.count : s.chain[s.pos]
            return Act(beat: beat, pos: s.pos, len: s.chain.count)
        }
        return Act(beat: Int.random(in: 0..<Self.beats.count), pos: s.pos, len: s.chain.count)
    }

    public var botMs: Double { 750 }
    public func phase(_ s: State) -> String { "\(s.phase):\(s.taps)" }
}
