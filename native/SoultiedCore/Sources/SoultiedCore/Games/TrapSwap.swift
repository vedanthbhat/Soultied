import Foundation

/*
 * Trap Swap (src/games/trapSwap.ts, the same arithmetic): a race up a tall course, the two of you, untied.
 *
 * Each round starts with twenty seconds to set three traps on the course for your person: spikes on a ledge, a
 * trapdoor where a ledge was, or a block in mid-air. Your person can't see yours, and yours can't catch you. Then
 * you race: the bottom of the screen closes in from below, faster and faster, and whoever it catches first loses
 * the round; whoever reaches the door at the top first wins it. Land on your person's head and you bounce off it,
 * and they're dizzy for a moment. First to two rounds.
 *
 * Each phone runs its own runner (Platform.swift) and says where it is about fifteen times a second; the traps and
 * the closing edge go by the host's clock. Whoever sent the invitation keeps the game.
 */

public struct TrapSwap: LiveRules {
    public typealias Runner = Platform.Body
    public typealias Other = Platform.Other
    public typealias Input = Platform.Input
    public typealias Env = Platform.Env
    public typealias StepOut = Platform.StepOut

    /// setting traps, then the race's own three-second count, then the round's result on screen
    public static let setMs: Double = 20000
    public static let raceCountMs: Double = 3000
    public static let doneMs: Double = 3500
    /// traps each, a round; rounds to win; rounds at most
    public static let trapsEach = 3
    public static let winsNeeded = 2
    public static let rounds = 3
    /// landed on, spiked or bitten: this long dizzy (no running or jumping), knocked down this fast
    public static let dizzy: Double = 1
    public static let knockV: Double = 90
    /// untied, and landing on a head bounces you off it
    public static let rules = Platform.Rules(rope: 0, heads: .bounce)
    /// the demo room's partner: its path has a point every eight steps; it climbs it this many times slower than
    /// the best way up, and stops this long at each of your traps
    public static let pathDt = 8 * Platform.step
    public static let botPace = 2.2
    public static let botStall = 2.5

    /* ---------- the courses ---------- */

    /// the closing edge: it waits, then rises `speed` units a second, gathering `accel` a second every second
    public struct Closing: Sendable, Equatable {
        public let wait: Double
        public let speed: Double
        public let accel: Double
    }

    public enum TrapKind: String, Sendable, CaseIterable {
        case spikes, drop, block, glove, jam, mirror
        /// the ones a phone from before 2.3 knows
        static let old: [TrapKind] = [.spikes, .drop, .block]
    }
    /// a glove knocks you this hard, off to the side and up; jam slows you to this much for this long; a mirror swaps
    /// left and right for this long
    public static let punch: (x: Double, y: Double) = (190, 150)
    public static let jamSlow = 0.42, jamFor: Double = 2.6, mirrorFor: Double = 4

    public struct Trap: Equatable, Sendable {
        public var key: Int
        public var kind: TrapKind
        public init(key: Int, kind: TrapKind) {
            self.key = key
            self.kind = kind
        }
        init?(_ raw: Any?) {
            guard let d = raw as? Doc, let key = d.int("key"), let kind = d.str("kind").flatMap(TrapKind.init) else { return nil }
            self.key = key
            self.kind = kind
        }
        var doc: Doc { ["key": key, "kind": kind.rawValue] }
        public var c: Int { key % 64 }
        public var r: Int { key / 64 }
    }

    public struct CourseDef: Sendable {
        public let name: String
        public let line: String
        public let closing: Closing
        public let movers: [Platform.MoverDef]
        public let rows: [String]
        public let traps: [Trap]
        public let path: [Double]
        public var zones: [Platform.Zone] = []
        public var hazards: [Platform.Hazard] = []
        public var gravity: Double = 1
    }

    public struct Course: Sendable {
        public let index: Int
        public let level: Platform.Level
        public let closing: Closing
        /// the demo partner's way up: x, y and 1 on the ground (or 0), every `pathDt` seconds
        public let path: [Double]
        public let botTraps: [Trap]

        init(_ index: Int, _ def: CourseDef) {
            self.index = index
            level = Platform.Level(name: def.name, line: def.line, rows: def.rows, movers: def.movers, zones: def.zones, hazards: def.hazards, gravity: def.gravity)
            closing = def.closing
            path = def.path
            botTraps = def.traps
        }

        public var name: String { level.name }
        public var line: String { level.line }
        public var cols: Int { level.cols }
        public var height: Int { level.height }
        public var door: (x0: Double, y0: Double, x1: Double, y1: Double) { level.door }
        public func at(_ c: Int, _ r: Int) -> UInt8 { level.at(c, r) }
    }

    public static let allCourses: [Course] = machineDefs.enumerated().map { Course($0.offset, $0.element) }
    public static var courseCount: Int { allCourses.count }
    /// the courses from before 2.3, for racing a phone that hasn't updated (`levels` 1)
    static let oldCourses: [Course] = courseDefs.enumerated().map { Course($0.offset, $0.element) }
    public static func count(_ levels: Int) -> Int { levels < 2 ? oldCourses.count : allCourses.count }

    public static func course(_ index: Int, levels: Int = 2) -> Course {
        let all = levels < 2 ? oldCourses : allCourses
        return all[Swift.max(0, Swift.min(all.count - 1, index))]
    }

    /* ---------- traps ---------- */

    /// what a trap puts in its tile, for whoever it's for: spikes, nothing (the ledge is gone), or a brick
    public static func tile(_ k: TrapKind) -> UInt8 {
        switch k {
        case .spikes: return Platform.spikes
        case .drop: return Platform.air
        case .block: return Platform.bricks
        case .glove: return Platform.glove
        case .jam: return Platform.jam
        case .mirror: return Platform.mirror
        }
    }

    public static func trapOver(_ traps: [Trap]) -> [Int: UInt8]? {
        if traps.isEmpty { return nil }
        var o: [Int: UInt8] = [:]
        for t in traps { o[t.key] = tile(t.kind) }
        return o
    }

    /// whether a trap can go in a tile: not in the bottom four rows or the top three, not by the door, not next to
    /// another trap; spikes on a free tile with something to stand on under it, a trapdoor in a ledge you can jump
    /// through, a block in the air with air above and below it
    public static func canTrap(_ L: Course, _ kind: TrapKind, _ key: Int, _ all: [Trap]) -> Bool {
        let c = key % 64, r = key / 64
        if key < 0 || c < 0 || c >= L.cols || r < 3 || r >= L.height - 4 { return false }
        let d = L.door
        let dc0 = Int((d.x0 / Platform.tile).rounded(.down)), dc1 = Int(((d.x1 - 1) / Platform.tile).rounded(.down))
        let dr0 = Int((d.y0 / Platform.tile).rounded(.down)), dr1 = Int(((d.y1 - 1) / Platform.tile).rounded(.down))
        if r >= dr0 - 1 && r <= dr1 + 2 && c >= dc0 - 1 && c <= dc1 + 1 { return false }
        for t in all where abs(t.c - c) + abs(t.r - r) <= 1 { return false }
        let here = L.at(c, r), below = L.at(c, r + 1)
        switch kind {
        case .drop: return here == Platform.ledge
        case .spikes, .glove, .jam, .mirror: return here == Platform.air && (Platform.solid(below) || below == Platform.ledge)
        case .block: return here == Platform.air && below == Platform.air && L.at(c, r - 1) == Platform.air
        }
    }

    /// where the demo partner puts its traps: along the way up, a third of the way apart, a different kind each time
    static func meanest(_ L: Course, _ all: [Trap]) -> [Trap] {
        let kinds: [TrapKind] = [.glove, .jam, .mirror, .drop], k = all.count
        let up = stride(from: 0, to: L.path.count - 2, by: 3).filter { L.path[$0 + 2] == 1 }.map { (x: L.path[$0], y: L.path[$0 + 1]) }
        guard !up.isEmpty else { return [] }
        let from = up.count * (k % 3 + 1) / 4
        return (from..<up.count).flatMap { i -> [Trap] in
            let c = Int((up[i].x + Platform.cw / 2) / Platform.tile), r = Int((up[i].y + Platform.ch - 1) / Platform.tile)
            return [c, 11 - c, c + 1, c - 1].filter { $0 >= 0 }.map { Trap(key: Platform.tileKey($0, r), kind: kinds[(k + L.index) % 3]) }
        }
    }

    /* ---------- the closing edge ---------- */

    /// where the closing edge is, t seconds into the race (below it, you're caught)
    public static func edgeAt(_ L: Course, _ t: Double) -> Double {
        let u = Swift.max(0, t - L.closing.wait)
        return Double(L.height) * Platform.tile + 8 - (L.closing.speed * u + 0.5 * L.closing.accel * u * u)
    }

    /// what's going on around your runner, t seconds into the race: your person's traps, the edge, the critters
    /// you've squashed and the cracked ledges you've broken
    public static func env(_ L: Course, _ t: Double, theirs: [Trap], gone: Set<Int> = [], stomped: Set<Int> = []) -> Env {
        Env(t: t, gone: gone, stomped: stomped, over: trapOver(theirs), bottom: edgeAt(L, t))
    }

    public static func spawn(_ L: Course, _ seat: Side) -> Runner { Platform.spawn(L.level, seat) }

    /// one step of your own runner
    public static func step(_ L: Course, _ me: Runner, _ input: Input, _ other: Other?, env: Env) -> StepOut {
        Platform.stepBody(L.level, me, input, other, open: true, env: env, rules: rules)
    }

    /* ---------- the game, as the host keeps it ---------- */

    public struct Pos: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var vx: Double
        public var vy: Double
        public var g: Bool
        public var f: Double
        /// the round this belongs to
        public var round: Int
        /// dizzy for this many seconds more
        public var dz: Double

        public init(x: Double, y: Double, vx: Double, vy: Double, g: Bool, f: Double, round: Int, dz: Double) {
            self.x = x
            self.y = y
            self.vx = vx
            self.vy = vy
            self.g = g
            self.f = f
            self.round = round
            self.dz = dz
        }

        public init(_ c: Runner, round: Int, dz: Double) {
            self.init(x: c.x, y: c.y, vx: c.vx, vy: c.vy, g: c.g, f: c.f, round: round, dz: dz)
        }

        public init?(_ raw: Any?) {
            guard let d = raw as? Doc, let x = d.num("x"), let y = d.num("y") else { return nil }
            self.x = x
            self.y = y
            vx = d.num("vx") ?? 0
            vy = d.num("vy") ?? 0
            g = d.bool("g")
            f = d.num("f") ?? 1
            round = d.int("round") ?? 0
            dz = d.num("dz") ?? 0
        }

        public var doc: Doc { ["x": x, "y": y, "vx": vx, "vy": vy, "g": g, "f": f, "round": round, "dz": dz] }
        public var other: Other { Other(x: x, y: y, g: g) }
    }

    public struct RoundEnd: Equatable, Sendable {
        /// "a", "b" or "draw"
        public var winner: String
        /// "door" or "caught"
        public var how: String
    }

    static func ints(_ v: Any?) -> [Int] { ((v as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.intValue } }
    static func seats<T>(_ raw: Any?, _ f: (Any?) -> T) -> [Side: T] {
        let d = (raw as? Doc) ?? [:]
        return [.a: f(d["a"]), .b: f(d["b"])]
    }

    public struct State: LiveValue, Equatable {
        /// which courses these are: 2 the machines, 1 the ones from before
        public var levels = 2
        /// 0, 1 or 2
        public var round: Int
        /// the course for each round
        public var order: [Int]
        /// "set", "race", "done" or "over"
        public var phase: String
        public var phaseAt: Double
        /// when the race starts (the host's clock): the closing edge and the moving ledges go by it
        public var raceAt: Double
        public var traps: [Side: [Trap]]
        public var ready: [Side: Bool]
        /// traps that have gone off (their tileKeys): both of you see those
        public var sprung: [Int]
        public var at: [Side: Pos]
        /// when each of you was last landed on (the host's clock; 0 for never)
        public var bonked: [Side: Double]
        /// coins taken this round (their numbers), ? blocks bumped (tileKeys), and each of you's coins over the game
        public var coins: [Int]
        public var bumped: [Int]
        public var coinCount: [Side: Int]
        public var wins: [Side: Int]
        public var last: RoundEnd?

        public init?(_ d: Doc) {
            guard let round = d.int("round"), let phase = d.str("phase") else { return nil }
            self.round = round
            levels = d.int("levels") ?? 1
            order = TrapSwap.ints(d["order"])
            self.phase = phase
            phaseAt = d.num("phaseAt") ?? 0
            raceAt = d.num("raceAt") ?? 0
            traps = TrapSwap.seats(d["traps"]) { raw in ((raw as? [Any]) ?? []).compactMap { Trap($0) } }
            ready = TrapSwap.seats(d["ready"]) { ($0 as? Bool) ?? false }
            sprung = TrapSwap.ints(d["sprung"])
            let a = d.map("at")
            var at: [Side: Pos] = [:]
            if let p = Pos(a["a"]) { at[.a] = p }
            if let p = Pos(a["b"]) { at[.b] = p }
            self.at = at
            bonked = TrapSwap.seats(d["bonked"]) { Values.num($0) ?? 0 }
            coins = TrapSwap.ints(d["coins"])
            bumped = TrapSwap.ints(d["bumped"])
            coinCount = TrapSwap.seats(d["coinCount"]) { Values.num($0).map { Int($0) } ?? 0 }
            wins = TrapSwap.seats(d["wins"]) { Values.num($0).map { Int($0) } ?? 0 }
            if let l = d["last"] as? Doc, let w = l.str("winner"), let h = l.str("how") { last = RoundEnd(winner: w, how: h) } else { last = nil }
        }

        init(order: [Int], levels: Int, now: Double) {
            self.levels = levels
            round = 0
            self.order = order
            phase = "set"
            // (setting traps starts when the countdown ends)
            phaseAt = now + Play.countdownMs
            raceAt = 0
            traps = [.a: [], .b: []]
            ready = [.a: false, .b: false]
            sprung = []
            at = [:]
            bonked = [.a: 0, .b: 0]
            coins = []
            bumped = []
            coinCount = [.a: 0, .b: 0]
            wins = [.a: 0, .b: 0]
            last = nil
        }

        static func pos(_ p: Pos?) -> Any { p.map { $0.doc as Any } ?? NSNull() }

        public var doc: Doc {
            var d: Doc = ["round": round, "order": order, "phase": phase, "phaseAt": phaseAt, "raceAt": raceAt,
             "traps": ["a": (traps[.a] ?? []).map(\.doc), "b": (traps[.b] ?? []).map(\.doc)] as Doc,
             "ready": ["a": ready[.a] ?? false, "b": ready[.b] ?? false] as Doc,
             "sprung": sprung,
             "at": ["a": State.pos(at[.a]), "b": State.pos(at[.b])] as Doc,
             "bonked": ["a": bonked[.a] ?? 0, "b": bonked[.b] ?? 0] as Doc,
             "coins": coins, "bumped": bumped,
             "coinCount": ["a": coinCount[.a] ?? 0, "b": coinCount[.b] ?? 0] as Doc,
             "wins": ["a": wins[.a] ?? 0, "b": wins[.b] ?? 0] as Doc,
             "last": last.map { ["winner": $0.winner, "how": $0.how] as Doc as Any } ?? NSNull()]
            if levels > 1 { d["levels"] = levels }
            return d
        }

        public var course: Course { TrapSwap.course(order.isEmpty ? 0 : order[Swift.min(round, order.count - 1)], levels: levels) }
        public func trapsOf(_ s: Side) -> [Trap] { traps[s] ?? [] }
        public func winsOf(_ s: Side) -> Int { wins[s] ?? 0 }
        /// the line under the result
        public var line: String { "\(winsOf(.a)) to \(winsOf(.b))" }
    }

    public enum Act: LiveValue, Equatable {
        case place(Int, TrapKind)
        case unplace(Int)
        case ready
        case pos(Pos)
        case sprung(Int, round: Int)
        /// you landed on their head
        case bonk(round: Int)
        case coin(Int, round: Int)
        case bump(Int, round: Int)
        /// the edge caught you
        case caught(round: Int)
        /// you're in the doorway
        case door(round: Int)

        public init?(_ d: Doc) {
            let round = d.int("round") ?? 0
            switch d.str("k") {
            case "place":
                guard let key = d.int("key"), let kind = d.str("kind").flatMap(TrapKind.init) else { return nil }
                self = .place(key, kind)
            case "unplace": self = .unplace(d.int("key") ?? -1)
            case "ready": self = .ready
            case "pos":
                guard let p = Pos(d["p"]) else { return nil }
                self = .pos(p)
            case "sprung": self = .sprung(d.int("key") ?? -1, round: round)
            case "bonk": self = .bonk(round: round)
            case "coin": self = .coin(d.int("i") ?? -1, round: round)
            case "bump": self = .bump(d.int("key") ?? -1, round: round)
            case "caught": self = .caught(round: round)
            case "door": self = .door(round: round)
            default: return nil
            }
        }

        public var doc: Doc {
            switch self {
            case .place(let key, let kind): return ["k": "place", "key": key, "kind": kind.rawValue]
            case .unplace(let key): return ["k": "unplace", "key": key]
            case .ready: return ["k": "ready"]
            case .pos(let p): return ["k": "pos", "p": p.doc]
            case .sprung(let key, let r): return ["k": "sprung", "key": key, "round": r]
            case .bonk(let r): return ["k": "bonk", "round": r]
            case .coin(let i, let r): return ["k": "coin", "i": i, "round": r]
            case .bump(let key, let r): return ["k": "bump", "key": key, "round": r]
            case .caught(let r): return ["k": "caught", "round": r]
            case .door(let r): return ["k": "door", "round": r]
            }
        }
    }

    /// the demo room's partner, t seconds into the race: where it is on its path (stopping at your traps), the first
    /// of your traps it has reached that hasn't gone off yet, and whether it's at the end of its path
    public static func botAt(_ L: Course, _ theirs: [Trap], _ sprung: [Int], _ t: Double) -> (x: Double, y: Double, vx: Double, g: Bool, hit: Int, done: Bool) {
        let p = L.path
        let n = p.count / 3
        let per = pathDt * botPace
        var clock: Double = 0
        var hit = -1
        var met = Set<Int>()
        for i in 0..<n {
            let x = p[i * 3], y = p[i * 3 + 1]
            for tr in theirs where !met.contains(tr.key) {
                let tx = Double(tr.c) * Platform.tile + Platform.tile / 2
                let ty = Double(tr.r) * Platform.tile + Platform.tile / 2
                if abs(tx - (x + Platform.cw / 2)) < 7 && abs(ty - (y + Platform.ch / 2)) < 10 {
                    met.insert(tr.key)
                    if clock <= t {
                        clock += botStall
                        if hit < 0 && !sprung.contains(tr.key) { hit = tr.key }
                    }
                }
            }
            if i + 1 >= n { return (x, y, 0, p[i * 3 + 2] == 1, hit, clock <= t) }
            if clock + per > t {
                let k = Swift.max(0, Swift.min(1, (t - clock) / per))
                let x1 = p[i * 3 + 3], y1 = p[i * 3 + 4]
                return (x + (x1 - x) * k, y + (y1 - y) * k, (x1 - x) / per, p[i * 3 + 2] == 1, hit, false)
            }
            clock += per
        }
        return (0, 0, 0, true, hit, true)
    }

    /* ---------- the rules ---------- */

    public init() {}

    public func initial(_ rng: @escaping Random, now: Double) -> State { initial(rng, now: now, levels: 2) }

    public func initial(_ rng: @escaping Random, now: Double, levels: Int) -> State {
        // three different courses, in a shuffled order
        var all = Array(0..<TrapSwap.count(levels))
        var i = all.count - 1
        while i > 0 {
            let j = Int((rng() * Double(i + 1)).rounded(.down))
            all.swapAt(i, j)
            i -= 1
        }
        return State(order: Array(all.prefix(TrapSwap.rounds)), levels: levels, now: now)
    }

    func startRace(_ s: State, now: Double) -> State {
        var n = s
        n.phase = "race"
        n.phaseAt = now
        n.raceAt = now + TrapSwap.raceCountMs
        return n
    }

    func endRound(_ s: State, winner: Side?, how: String, now: Double) -> State {
        var n = s
        if let w = winner { n.wins[w] = s.winsOf(w) + 1 }
        n.phase = "done"
        n.phaseAt = now
        n.last = RoundEnd(winner: winner?.rawValue ?? "draw", how: how)
        return n
    }

    func nextRound(_ s: State, now: Double) -> State {
        var n = s
        if s.winsOf(.a) >= TrapSwap.winsNeeded || s.winsOf(.b) >= TrapSwap.winsNeeded || s.round + 1 >= TrapSwap.rounds {
            n.phase = "over"
            n.phaseAt = now
            return n
        }
        n.round = s.round + 1
        n.phase = "set"
        n.phaseAt = now
        n.raceAt = 0
        n.traps = [.a: [], .b: []]
        n.ready = [.a: false, .b: false]
        n.sprung = []
        n.at = [:]
        n.bonked = [.a: 0, .b: 0]
        n.coins = []
        n.bumped = []
        n.last = nil
        return n
    }

    public func act(_ s: State, _ seat: Side, _ a: Act, now: Double) -> State? {
        let L = s.course
        let other = seat.other
        switch a {
        case .place(let key, let kind):
            guard s.phase == "set", s.levels > 1 || TrapKind.old.contains(kind), !(s.ready[seat] ?? false), s.trapsOf(seat).count < TrapSwap.trapsEach,
                  TrapSwap.canTrap(L, kind, key, s.trapsOf(.a) + s.trapsOf(.b)) else { return nil }
            var n = s
            n.traps[seat] = s.trapsOf(seat) + [Trap(key: key, kind: kind)]
            return n
        case .unplace(let key):
            guard s.phase == "set", !(s.ready[seat] ?? false), s.trapsOf(seat).contains(where: { $0.key == key }) else { return nil }
            var n = s
            n.traps[seat] = s.trapsOf(seat).filter { $0.key != key }
            return n
        case .ready:
            guard s.phase == "set", now >= s.phaseAt, !(s.ready[seat] ?? false) else { return nil }
            var n = s
            n.ready[seat] = true
            return (n.ready[.a] ?? false) && (n.ready[.b] ?? false) ? startRace(n, now: now) : n
        case .pos(let p):
            guard s.phase == "race" || s.phase == "done", p.round == s.round else { return nil }
            var n = s
            n.at[seat] = p
            return n
        case .sprung(let key, let r):
            guard s.phase == "race", r == s.round, !s.sprung.contains(key), s.trapsOf(other).contains(where: { $0.key == key }) else { return nil }
            var n = s
            n.sprung = (s.sprung + [key]).sorted()
            return n
        case .bonk(let r):
            guard s.phase == "race", r == s.round, now - (s.bonked[other] ?? 0) >= TrapSwap.dizzy * 1000 else { return nil }
            var n = s
            n.bonked[other] = now
            return n
        case .coin(let i, let r):
            guard s.phase == "race", r == s.round, i >= 0, i < L.level.coins.count, L.level.coins[i].block < 0, !s.coins.contains(i) else { return nil }
            var n = s
            n.coins = (s.coins + [i]).sorted()
            n.coinCount[seat] = (s.coinCount[seat] ?? 0) + 1
            return n
        case .bump(let key, let r):
            guard s.phase == "race", r == s.round, !s.bumped.contains(key), let coin = L.level.coins.firstIndex(where: { $0.block == key }) else { return nil }
            var n = s
            n.bumped = (s.bumped + [key]).sorted()
            n.coins = (s.coins + [coin]).sorted()
            n.coinCount[seat] = (s.coinCount[seat] ?? 0) + 1
            return n
        case .caught(let r):
            guard s.phase == "race", r == s.round, now >= s.raceAt else { return nil }
            return endRound(s, winner: other, how: "caught", now: now)
        case .door(let r):
            guard s.phase == "race", r == s.round, now >= s.raceAt else { return nil }
            return endRound(s, winner: seat, how: "door", now: now)
        }
    }

    public func tick(_ s: State, now: Double) -> State? {
        if s.phase == "set" && now - s.phaseAt >= TrapSwap.setMs { return startRace(s, now: now) }
        if s.phase == "done" && now - s.phaseAt >= TrapSwap.doneMs { return nextRound(s, now: now) }
        return nil
    }

    public func result(_ s: State) -> LiveResult? {
        guard s.phase == "over" else { return nil }
        let a = s.winsOf(.a), b = s.winsOf(.b)
        return LiveResult(winner: a > b ? "a" : b > a ? "b" : "draw", line: a == b ? "tied \(a) to \(b)" : "won \(Swift.max(a, b)) to \(Swift.min(a, b))", score: [.a: a, .b: b])
    }

    /// the demo room's partner: sets its traps, says it's ready, then climbs its path (and gets caught if it's slow)
    public func bot(_ s: State, _ seat: Side, now: Double) -> Act? {
        let L = s.course
        if s.phase == "set" {
            if now < s.phaseAt { return nil }
            if !(s.ready[seat] ?? false) && s.trapsOf(seat).count < TrapSwap.trapsEach {
                let all = s.trapsOf(.a) + s.trapsOf(.b)
                if let t = (s.levels < 2 ? L.botTraps : TrapSwap.meanest(L, all)).first(where: { TrapSwap.canTrap(L, $0.kind, $0.key, all) }) { return .place(t.key, t.kind) }
            }
            return (s.ready[seat] ?? false) ? nil : .ready
        }
        guard s.phase == "race" else { return nil }
        let t = (now - s.raceAt) / 1000
        if t < 0 { return nil }
        let b = TrapSwap.botAt(L, s.trapsOf(seat.other), s.sprung, t)
        if b.hit >= 0 { return .sprung(b.hit, round: s.round) }
        if b.y + Platform.ch / 2 > TrapSwap.edgeAt(L, t) { return .caught(round: s.round) }
        if b.done { return .door(round: s.round) }
        return .pos(Pos(x: b.x, y: b.y, vx: b.vx, vy: 0, g: b.g, f: b.vx < 0 ? -1 : 1, round: s.round, dz: 0))
    }

    public var botMs: Double { 66 }
    public var tickMs: Double { 100 }
    public var continuous: Bool { true }
    public func phase(_ s: State) -> String {
        [s.phase, "\(s.round)", "\(s.trapsOf(.a).count)", "\(s.trapsOf(.b).count)", "\(s.ready[.a] ?? false)", "\(s.ready[.b] ?? false)",
         "\(s.sprung.count)", "\(s.coins.count)", "\(Int(s.bonked[.a] ?? 0))", "\(Int(s.bonked[.b] ?? 0))"].joined(separator: ":")
    }
}
