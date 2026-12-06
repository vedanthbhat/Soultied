import Foundation

/*
 * Meet Me Halfway (Crossy Road / Frogger, for two): you start on opposite sides of a strip of roads and rivers,
 * nine squares across and thirteen rows deep, and hop toward each other. Cars on the roads; logs on the rivers (stand
 * on one and it carries you; miss and it's a splash). Get hit or fall in and you're back at your own side. Land on
 * the same square as your person and the level's done. Eight levels, faster and wetter as they go; the first three
 * are free.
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

    public enum Kind: Character, Sendable { case grass = "G", road = "R", water = "W" }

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

        /// where a thing's left end is at `t` seconds (from -off to loop - off)
        public func x(_ th: Thing, _ t: Double) -> Double {
            let p = (th.x0 + dir * speed * t).truncatingRemainder(dividingBy: Halfway.loop)
            return (p < 0 ? p + Halfway.loop : p) - Halfway.off
        }

        /// whether a spot (a column's middle) is on a thing at `t` (a log under you, or a car on you)
        public func on(_ cx: Double, _ t: Double, slack: Double) -> Thing? {
            for th in things {
                let x = self.x(th, t)
                // (twice, for one that's partly round the loop)
                for base in [x, x - Halfway.loop, x + Halfway.loop] where cx >= base + slack && cx <= base + th.len - slack { return th }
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
        ("Rush hour", "RRRGGWGGRRR"),
        ("Across the river", "RWWGRRRGWWR"),
        ("Islands", "WWGRRGRRGWW"),
        ("The wide river", "RRWWWGWWWRR"),
        ("All of it", "RWRWRGRWRWR"),
    ]
    public static var levelCount: Int { layouts.count }

    static func h(_ a: Int, _ b: Int) -> Double {
        var x = UInt32(truncatingIfNeeded: a &* 374_761_393 &+ b &* 668_265_263 &+ 1_442_695_040)
        x = (x ^ (x >> 13)) &* 1_274_126_177
        x ^= x >> 16
        return Double(x % 10_000) / 10_000
    }

    public static func level(_ i: Int) -> Level {
        let k = max(0, min(levelCount - 1, i))
        let def = layouts[k]
        var lanes: [Lane] = [Lane(kind: .grass, speed: 0, dir: 1, things: [])]
        for (j, ch) in def.rows.enumerated() {
            let row = j + 1
            let kind = Kind(rawValue: ch) ?? .grass
            let dir: Double = row % 2 == 0 ? 1 : -1
            let base = 1.0 + 0.16 * Double(k)
            var things: [Thing] = []
            switch kind {
            case .grass:
                lanes.append(Lane(kind: .grass, speed: 0, dir: dir, things: []))
                continue
            case .road:
                let n = 2 + Int(h(k, row) * 2)
                for c in 0..<n {
                    let len: Double = h(k * 7 + c, row) < 0.25 ? 2 : 1
                    things.append(Thing(x0: (loop / Double(n)) * Double(c) + h(c, row * 3 + k) * 1.5, len: len, look: Int(h(c + 11, row + k) * 5)))
                }
                lanes.append(Lane(kind: .road, speed: base * (0.8 + 0.6 * h(row, k + 5)), dir: dir, things: things))
            case .water:
                // logs: long enough and close enough to cross on
                let n = 3
                for c in 0..<n {
                    let len = 2 + (h(c + k, row * 5) < 0.5 - 0.04 * Double(k) ? 1 : 0)
                    things.append(Thing(x0: (loop / Double(n)) * Double(c) + h(c * 3, row + k) * 0.8, len: Double(len), look: c))
                }
                lanes.append(Lane(kind: .water, speed: base * (0.55 + 0.35 * h(row + 2, k)), dir: dir, things: things))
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
        case .road: return (lane.on(cx, t, slack: 0.18) != nil ? .hit : .fine, 0)
        case .water:
            if lane.on(cx, t, slack: 0.05) != nil { return (.fine, lane.dir * lane.speed) }
            return (.splash, 0)
        }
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
        }

        public var doc: Doc { ["c": (col * 100).rounded() / 100, "r": row, "t": tries, "x": falls, "f": f] }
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
             "at": ["a": at[.a]?.doc ?? NSNull(), "b": at[.b]?.doc ?? NSNull()] as Doc, "clears": clears, "plus": plus, "met": met]
        }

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

    public func initial(_ rng: @escaping Random, now: Double) -> State {
        State(level: startLevel, plus: plus, now: now)
    }

    /// you've met: on the same row, close enough to be on the same square
    public static func meeting(_ a: Pos?, _ b: Pos?, tries: Int) -> Bool {
        guard let a, let b, a.tries == tries, b.tries == tries else { return false }
        return a.row == b.row && abs(a.col - b.col) < 0.6
    }

    public func act(_ s: State, _ seat: Side, _ a: Act, now: Double) -> State? {
        var n = s
        switch a {
        case .pos(let p):
            guard s.phase == "play", p.tries == s.tries, now >= s.levelAt else { return nil }
            n.at[seat] = p
            if Self.meeting(n.at[.a], n.at[.b], tries: s.tries) {
                n.phase = "clear"
                n.phaseAt = now
                n.clears += 1
                let a = n.at[.a]!, b = n.at[.b]!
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
        if next >= Self.levelCount {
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
        var p = s.at[seat].flatMap { $0.tries == s.tries ? $0 : nil } ?? Self.start(seat)
        // carried along on a log
        let here = Self.check(L, col: p.col, row: p.row, t: t)
        if here.fate != .fine {
            var back = Self.start(seat)
            back.tries = s.tries
            back.falls = p.falls + 1
            return .pos(back)
        }
        p.col += here.carry * botMs / 1000
        let you = s.at[seat.other]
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
        if past, let you, (seat == .a ? you.row > p.row : you.row < p.row) { return .pos(p) }
        let next = p.row + up
        if next >= 0, next < Self.rows {
            let col = L.lanes[next].kind == .water ? p.col : p.col.rounded()
            let soon = Self.check(L, col: col, row: next, t: t + 0.35)
            let now0 = Self.check(L, col: col, row: next, t: t)
            if soon.fate == .fine, now0.fate == .fine {
                p.row = next
                p.col = col
            }
        }
        return .pos(p)
    }

    public var botMs: Double { 420 }
    public func phase(_ s: State) -> String { "\(s.phase):\(s.level):\(s.tries)" }
}
