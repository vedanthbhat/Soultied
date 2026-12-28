import Foundation

/*
 * Meet Me Halfway (Crossy Road / Frogger, for two): you start on opposite sides of a strip of roads and rivers,
 * nine squares across and thirteen rows deep, and hop toward each other. Cars on the roads; logs on the rivers (stand
 * on one and it carries you; miss and it's a splash). Get hit or fall in and you're back at your own side. Land on
 * the same square as your person and the level's done. Twelve levels, faster and wetter as they go, with trains on the
 * last four (since 28 Dec; an app from before then only knows the first eight, so with one of those on the other end
 * the game stops there); the first three are free. A level's worth up to three stars: one for meeting, one for getting
 * there in good time, one for hardly being sent back.
 *
 * Each of you sees your own side at the bottom (your person's screen is the same strip upside down). The cars and
 * logs go by the time since the level began (the host's clock), so both screens agree on them; each of you hops your
 * own way and tells the other where you are. Whoever sent the invitation keeps the game (the host): the level, where
 * you each last were, and when you met.
 */

public struct Halfway: LiveRules {
    public static let cols = 9
    public static let rows = 13
    /// the lane's loop is this long: a car or a log goes off one side and comes back on the other
    public static let loop: Double = 13
    /// cars and logs are drawn this far off the left edge at the loop's start
    public static let off: Double = 2
    public static let freeLevels = 3
    /// the levels an app from before the trains knows
    public static let oldLevels = 8
    /// how long the bells ring and the lights flash before a train
    public static let bellSecs = 1.3
    /// after you meet, the next level starts after this long
    public static let clearMs: Double = 3500
    /// how long you're dizzy (and can't hop) after a fall
    public static let hurtMs: Double = 900

    public let plus: Bool
    /// the level to start on (the screenshots start further up)
    public let startLevel: Int
    public init(plus: Bool = true, start: Int = 0) {
        self.plus = plus
        startLevel = max(0, start)
    }

    /* ---------- the levels ---------- */

    public enum Kind: Character, Sendable { case grass = "G", road = "R", water = "W", rail = "T" }

    public struct Thing: Sendable, Equatable {
        /// where along the loop it starts, and how many squares long
        public var x0: Double
        public var len: Double
        /// what it looks like (a car's colour, a truck)
        public var look: Int
    }

    public struct Lane: Sendable {
        public var kind: Kind
        /// squares a second, and which way (1 right, -1 left)
        public var speed: Double
        public var dir: Double
        public var things: [Thing]
        /// how long the loop is (the railway's is much longer than the strip: a train now and then)
        public var loop = Halfway.loop

        /// a train's on its way: the bells are ringing
        public func bells(_ t: Double) -> Bool {
            guard kind == .rail else { return false }
            return stride(from: 0, through: Halfway.bellSecs, by: 0.1).contains { k in [0.5, 4.5, 8.5].contains { on($0, t + k, slack: 0) != nil } }
        }

        /// where a thing's left end is at `t` seconds (from -off to loop - off)
        public func x(_ th: Thing, _ t: Double) -> Double {
            let p = (th.x0 + dir * speed * t).truncatingRemainder(dividingBy: loop)
            return (p < 0 ? p + loop : p) - Halfway.off
        }

        /// whether a spot (a column's middle) is on a thing at `t` (a log under you, or a car on you)
        public func on(_ cx: Double, _ t: Double, slack: Double) -> Thing? {
            for th in things {
                let x = self.x(th, t)
                // (twice, for one that's partly round the loop)
                for base in [x, x - loop, x + loop] where cx >= base + slack && cx <= base + th.len - slack { return th }
            }
            return nil
        }
    }

    public struct Level: Sendable {
        public let index: Int
        public let name: String
        /// rows 0 to 12: 0 is your side if you made the place, 12 your person's
        public let lanes: [Lane]
    }

    static let layouts: [(name: String, rows: String)] = [
        ("The quiet street", "GRRGGGGGRRG"),
        ("Two roads", "RGRRGGGRRGR"),
        ("The stream", "GRRGWWWGRRG"),
        ("Rush hour", "RRRGRGRGRRR"),
        ("Across the river", "RWWGRRRGWWR"),
        ("Islands", "WWGRRWRRGWW"),
        ("The wide river", "RRWWWGWWWRR"),
        ("All of it", "RWRWRGRWRWR"),
        ("The level crossing", "GTGRRGRRGTG"),
        ("Night train", "RTRWWGWWRTR"),
        ("Rush hour, by the river", "WRTRWGWRTRW"),
        ("The long way round", "TWRTWGWTRWT"),
    ]
    public static var levelCount: Int { layouts.count }

    static func h(_ a: Int, _ b: Int) -> Double {
        var x = UInt32(truncatingIfNeeded: a &* 374_761_393 &+ b &* 668_265_263 &+ 1_442_695_040)
        x = (x ^ (x >> 13)) &* 1_274_126_177
        x ^= x >> 16
        return Double(x % 10_000) / 10_000
    }

    /// how hard each level is: the roads get busier (more cars, more vans) and faster, and the rivers get faster with
    /// fewer, shorter logs. Tuned with two pretend players (HalfwayTuning in the tests): the first level takes a few
    /// seconds, the last one a good half a minute and a few splashes.
    struct Tune {
        var cars: Int
        var vans: Double
        var roadSpeed: Double
        var logs: Int
        var longLogs: Double
        var riverSpeed: Double
    }

    static func tune(_ k: Int) -> Tune {
        // (by level: the gap between cars at your square shrinks from about two seconds to about two thirds of one)
        let cars = [3, 3, 3, 4, 4, 4, 4, 4]
        let speed = [1.2, 1.45, 1.6, 1.75, 1.85, 2.0, 2.15, 2.3]
        let vans = [0.1, 0.15, 0.2, 0.25, 0.3, 0.3, 0.35, 0.4]
        let i = max(0, min(cars.count - 1, k < oldLevels ? k : k - 4))
        // (the trains are hard enough: past the eighth, the roads and rivers ease off a little, then build again)
        let kk = Double(k < oldLevels ? k : k - 4)
        return Tune(cars: cars[i], vans: vans[i], roadSpeed: speed[i],
                    logs: 3, longLogs: max(0.35, 0.85 - 0.07 * kk), riverSpeed: 0.55 + 0.07 * kk)
    }

    public static func level(_ i: Int) -> Level {
        let k = max(0, min(levelCount - 1, i))
        let def = layouts[k]
        let tn = tune(k)
        var lanes: [Lane] = [Lane(kind: .grass, speed: 0, dir: 1, things: [])]
        for (j, ch) in def.rows.enumerated() {
            let row = j + 1
            let kind = Kind(rawValue: ch) ?? .grass
            let dir: Double = row % 2 == 0 ? 1 : -1
            var things: [Thing] = []
            switch kind {
            case .grass:
                lanes.append(Lane(kind: .grass, speed: 0, dir: dir, things: []))
                continue
            case .road:
                // a lane gets its share of the level's cars, give or take one, spread round the loop
                let n = max(2, tn.cars + (h(k, row) < 0.25 ? -1 : h(k, row) > 0.85 ? 1 : 0))
                let gap = loop / Double(n)
                for c in 0..<n {
                    let len: Double = h(k * 7 + c, row) < tn.vans ? 2 : 1
                    let jiggle = h(c, row * 3 + k) * max(0, gap - len - 1.2)
                    things.append(Thing(x0: gap * Double(c) + jiggle, len: len, look: Int(h(c + 11, row + k) * 5)))
                }
                lanes.append(Lane(kind: .road, speed: tn.roadSpeed * (0.85 + 0.35 * h(row, k + 5)), dir: dir, things: things))
            case .rail:
                // one long train, every few seconds
                let speed = 13.0, every = 4.6 + 1.4 * h(k, row)
                var lane = Lane(kind: .rail, speed: speed, dir: dir, things: [Thing(x0: h(row, k) * speed * every, len: 9, look: row)])
                lane.loop = speed * every
                lanes.append(lane)
            case .water:
                // logs: long enough and close enough to cross on, if you pick your moment
                let n = tn.logs
                let gap = loop / Double(n)
                for c in 0..<n {
                    let len = h(c + k, row * 5) < tn.longLogs ? 3.0 : 2.0
                    things.append(Thing(x0: gap * Double(c) + h(c * 3, row + k) * max(0, gap - len - 1.5), len: len, look: c))
                }
                lanes.append(Lane(kind: .water, speed: tn.riverSpeed * (0.8 + 0.45 * h(row + 2, k)), dir: dir, things: things))
            }
        }
        lanes.append(Lane(kind: .grass, speed: 0, dir: 1, things: []))
        return Level(index: k, name: def.name, lanes: lanes)
    }

    /// where each of you starts: your own side, a little off the middle
    public static func start(_ seat: Side) -> Pos { seat == .a ? Pos(col: 2, row: 0, tries: 0) : Pos(col: 6, row: rows - 1, tries: 0) }

    /// the way "up" (toward your person) is, in rows
    public static func ahead(_ seat: Side) -> Int { seat == .a ? 1 : -1 }

    public enum Fate: Sendable, Equatable { case fine, hit, splash }

    /// what's happening to someone at (col, row) at `t` seconds into the level: and where a log carries them
    public static func check(_ L: Level, col: Double, row: Int, t: Double) -> (fate: Fate, carry: Double) {
        guard row >= 0, row < rows else { return (.fine, 0) }
        let lane = L.lanes[row]
        let cx = col + 0.5
        switch lane.kind {
        case .grass: return (.fine, 0)
        case .rail: return (lane.on(cx, t, slack: 0) != nil ? .hit : .fine, 0)
        case .road: return (lane.on(cx, t, slack: 0.18) != nil ? .hit : .fine, 0)
        case .water:
            if lane.on(cx, t, slack: 0.05) != nil { return (.fine, lane.dir * lane.speed) }
            return (.splash, 0)
        }
    }

    /// whether hopping onto (col, row) at `t` is safe for the next `look` seconds: no car coming on a road, and on
    /// a river a log under you that keeps you on the strip
    public static func safe(_ L: Level, col: Double, row: Int, t: Double, look: Double) -> Bool {
        guard row >= 0, row < rows, col >= 0, col <= Double(cols - 1) else { return false }
        let first = check(L, col: col, row: row, t: t)
        guard first.fate == .fine else { return false }
        if L.lanes[row].kind == .water {
            let c2 = col + first.carry * look
            return c2 > -0.3 && c2 < Double(cols) - 0.7 && check(L, col: c2, row: row, t: t + look).fate == .fine
        }
        return check(L, col: col, row: row, t: t + look / 2).fate == .fine && check(L, col: col, row: row, t: t + look).fate == .fine
    }

    /* ---------- the game ---------- */

    public struct Pos: Equatable, Sendable {
        /// the column (fractional on a log) and the row
        public var col: Double
        public var row: Int
        /// which try of the level (so a position from before a restart is ignored)
        public var tries: Int
        /// the times you've been sent back this level
        public var falls: Int = 0
        /// facing: 1 right, -1 left
        public var f: Double = 1
        /// 2: this app knows about the trains
        public var v: Int? = 2

        public init(col: Double, row: Int, tries: Int, falls: Int = 0, f: Double = 1) {
            self.col = col
            self.row = row
            self.tries = tries
            self.falls = falls
            self.f = f
        }

        public init?(_ v: Any?) {
            guard let d = v as? Doc, let c = d.num("c"), let r = d.int("r") else { return nil }
            col = c
            row = r
            tries = d.int("t") ?? 0
            falls = d.int("x") ?? 0
            f = d.num("f") ?? 1
            self.v = d.int("v")
        }

        public var doc: Doc {
            var d: Doc = ["c": (col * 100).rounded() / 100, "r": row, "t": tries, "x": falls, "f": f]
            if let v { d["v"] = v }
            return d
        }
    }

    public struct State: LiveValue, Equatable {
        public var level: Int
        public var from: Int
        /// "play", "clear" (you've met), "rest", "top" (every level) or "locked" (the next one's Plus)
        public var phase: String
        public var phaseAt: Double
        /// when this level's cars and logs started (the host's clock)
        public var levelAt: Double
        public var tries: Int
        public var at: [Side: Pos]
        public var clears: Int
        public var plus: Bool
        /// where you met (column, row)
        public var met: [Double]
        /// someone's app is from before the trains: only the first eight levels
        public var old = false

        public init?(_ d: Doc) {
            guard let level = d.int("level"), let phase = d.str("phase") else { return nil }
            self.level = level
            from = d.int("from") ?? level
            self.phase = phase
            phaseAt = d.num("phaseAt") ?? 0
            levelAt = d.num("levelAt") ?? phaseAt
            tries = d.int("tries") ?? 0
            let a = d.map("at")
            var at: [Side: Pos] = [:]
            if let p = Pos(a["a"]) { at[.a] = p }
            if let p = Pos(a["b"]) { at[.b] = p }
            self.at = at
            clears = d.int("clears") ?? 0
            plus = d.bool("plus")
            met = d.list("met").compactMap { ($0 as? NSNumber)?.doubleValue }
            old = d.bool("old")
        }

        init(level: Int, plus: Bool, now: Double) {
            self.level = level
            from = level
            phase = "play"
            phaseAt = now
            levelAt = now + Play.countdownMs
            tries = 0
            at = [:]
            clears = 0
            self.plus = plus
            met = []
        }

        public var doc: Doc {
            ["level": level, "from": from, "phase": phase, "phaseAt": phaseAt, "levelAt": levelAt, "tries": tries,
             "at": ["a": at[.a]?.doc ?? NSNull(), "b": at[.b]?.doc ?? NSNull()] as Doc, "clears": clears, "plus": plus, "met": met, "old": old]
        }

        /// how many levels there are for the two of you
        public var count: Int { old ? Halfway.oldLevels : Halfway.levelCount }
        /// how long it took to meet, in seconds, and how many times you were sent back between you
        public var secs: Double { max(0, (phaseAt - levelAt) / 1000) }
        public var falls: Int { (at[.a]?.falls ?? 0) + (at[.b]?.falls ?? 0) }
        /// the stars for the level you've just done: one for meeting, one for good time, one for hardly being sent back
        public var stars: Int { phase == "play" ? 0 : 1 + (secs <= Halfway.par(level) ? 1 : 0) + (falls <= Halfway.allowed(level) ? 1 : 0) }

        public var reached: Int { min(Halfway.levelCount, level + (phase == "play" ? 0 : 1)) }
        public var line: String {
            if phase == "top" { return "met halfway on every level" }
            return clears == 0 ? "didn’t quite meet" : "met halfway \(clears) \(clears == 1 ? "time" : "times")"
        }
    }

    public enum Act: LiveValue, Equatable {
        case pos(Pos)
        /// stop here, after meeting
        case rest

        public init?(_ d: Doc) {
            switch d.str("k") {
            case "pos": guard let p = Pos(d["p"]) else { return nil }; self = .pos(p)
            case "rest": self = .rest
            default: return nil
            }
        }

        public var doc: Doc {
            switch self {
            case .pos(let p): return ["k": "pos", "p": p.doc]
            case .rest: return ["k": "rest"]
            }
        }
    }

    /// good time for a level, in seconds, and how often you can be sent back and still have its third star
    public static func par(_ k: Int) -> Double { [9, 11, 15, 16, 20, 24, 30, 34, 20, 28, 32, 34][max(0, min(levelCount - 1, k))] }
    public static func allowed(_ k: Int) -> Int { k < 3 ? 0 : k < 6 ? 1 : 2 }

    /// which level to start on, when it's asked for as the game begins (the picker on the poster)
    public var from: (() -> Int)?

    public func initial(_ rng: @escaping Random, now: Double) -> State {
        State(level: max(0, min(Self.levelCount - 1, from?() ?? startLevel)), plus: plus, now: now)
    }

    /// where someone is this try: where they last said, or their own side if they haven't hopped yet (so you can
    /// wait at home while your person comes to you)
    public static func spot(_ s: State, _ seat: Side) -> Pos {
        if let p = s.at[seat], p.tries == s.tries { return p }
        var p = start(seat)
        p.tries = s.tries
        return p
    }

    /// you've met: on the same row, close enough to be on the same square (on a log, a little looser: you're both
    /// drifting, and two of you overlapping on one log is plainly meeting)
    public static func meeting(_ a: Pos?, _ b: Pos?, tries: Int, water: Bool = false) -> Bool {
        guard let a, let b, a.tries == tries, b.tries == tries else { return false }
        return a.row == b.row && abs(a.col - b.col) < (water ? 0.8 : 0.6)
    }

    public func act(_ s: State, _ seat: Side, _ a: Act, now: Double) -> State? {
        var n = s
        switch a {
        case .pos(let p):
            // (a hop in the moment before the level's clock starts still counts: dropping it left the host thinking
            // you were somewhere you weren't, and then meeting didn't count)
            guard s.phase == "play", p.tries == s.tries else { return nil }
            n.at[seat] = p
            if p.v == nil && !s.old {
                // (they can't see trains: back to the last level you both have, if you'd started further on)
                n.old = true
                if s.level >= Self.oldLevels {
                    n.level = Self.oldLevels - 1
                    n.levelAt = now + 600
                    n.tries += 1
                    n.at = [:]
                    return n
                }
            }
            let a = Self.spot(n, .a), b = Self.spot(n, .b)
            let water = Self.level(s.level).lanes[max(0, min(Self.rows - 1, a.row))].kind == .water
            if now >= s.levelAt, Self.meeting(a, b, tries: s.tries, water: water) {
                n.phase = "clear"
                n.phaseAt = now
                n.clears += 1
                n.at[.a] = a
                n.at[.b] = b
                n.met = [(a.col + b.col) / 2, Double(a.row)]
            }
            return n
        case .rest:
            guard s.phase == "clear" else { return nil }
            n.phase = "rest"
            n.phaseAt = now
            return n
        }
    }

    public func tick(_ s: State, now: Double) -> State? {
        guard s.phase == "clear", now - s.phaseAt >= Self.clearMs else { return nil }
        var n = s
        let next = s.level + 1
        if next >= s.count {
            n.phase = "top"
        } else if next >= Self.freeLevels && !s.plus {
            n.phase = "locked"
        } else {
            n.level = next
            n.phase = "play"
            n.levelAt = now + 600
            n.tries += 1
            n.at = [:]
            n.met = []
        }
        n.phaseAt = now
        return n
    }

    public var tickMs: Double { 200 }

    public func result(_ s: State) -> LiveResult? {
        guard s.phase == "rest" || s.phase == "top" || s.phase == "locked" else { return nil }
        return LiveResult(winner: "draw", line: s.line, score: [.a: s.reached, .b: s.reached])
    }

    /// the demo room's partner: hops toward you when the way ahead is clear
    public func bot(_ s: State, _ seat: Side, now: Double) -> Act? {
        guard s.phase == "play", now >= s.levelAt else { return nil }
        let L = Self.level(s.level)
        let t = (now - s.levelAt) / 1000
        var p = Self.spot(s, seat)
        // carried along on a log
        let here = Self.check(L, col: p.col, row: p.row, t: t)
        if here.fate != .fine {
            var back = Self.start(seat)
            back.tries = s.tries
            back.falls = p.falls + 1
            return .pos(back)
        }
        p.col += here.carry * botMs / 1000
        let you: Pos? = Self.spot(s, seat.other)
        let up = Self.ahead(seat)
        // on your row: walk over to you
        if let you, you.row == p.row {
            let dc = you.col - p.col
            if abs(dc) >= 0.6 { p.col += dc > 0 ? 1 : -1 }
            if p.row == 0 || p.row == Self.rows - 1 || L.lanes[p.row].kind != .water { p.col = p.col.rounded() }
            return .pos(p)
        }
        // stop once past the middle and wait for you, unless you're further back
        let mid = (Self.rows - 1) / 2
        let past = seat == .a ? p.row >= mid : p.row <= mid
        // (for a little while: then it carries on to you, so waiting at home works too)
        if past, t < 6, let you, (seat == .a ? you.row > p.row : you.row < p.row) { return .pos(p) }
        let next = p.row + up
        var ways: [Pos] = []
        // drifting toward an edge on a log: step back the other way first
        if L.lanes[p.row].kind == .water, p.col < 1 || p.col > Double(Self.cols) - 2 {
            var q = p
            q.col += p.col < 1 ? 1 : -1
            ways.append(q)
        }
        if next >= 0, next < Self.rows {
            var q = p
            q.row = next
            if L.lanes[next].kind != .water { q.col = q.col.rounded() }
            ways.append(q)
        }
        if let q = ways.first(where: { Self.safe(L, col: $0.col, row: $0.row, t: t, look: 0.4) }) {
            p.row = q.row
            p.col = q.col
        }
        return .pos(p)
    }

    public var botMs: Double { 420 }
    public func phase(_ s: State) -> String { "\(s.phase):\(s.level):\(s.tries)" }
}
