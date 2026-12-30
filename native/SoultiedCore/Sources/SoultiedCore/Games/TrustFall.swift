import Foundation

/*
 * Trust Fall (src/games/trustFall.ts, the same arithmetic): the two of you climb a course full of unfair traps,
 * together.
 *
 * The traps are the mean kind: a ledge that's only air, one that drops away the moment you land, a block that isn't
 * there until you hit your head on it, a ledge you can't see (it's there: jump), spikes that spring up as you walk
 * past, and a door that isn't the door. Only one of you can see them (the seer: you take turns, a level each), so
 * the seer talks the other one up, and can tap a tile to flash a warning on their screen. A trap that goes off shows
 * for both of you for the rest of the level. If either of you falls or gets hurt, you both start the level again;
 * the falls are counted. Reach the door together to clear a level. The first three levels are free; the rest are
 * Plus.
 *
 * Each phone runs its own runner (Platform.swift) and says where it is about fifteen times a second. Whoever sent the
 * invitation keeps the game: the level, the tries, the falls, the traps found and the seer's warnings.
 */

public struct TrustFall: LiveRules {
    public typealias Runner = Platform.Body
    public typealias Other = Platform.Other
    public typealias Input = Platform.Input
    public typealias Env = Platform.Env
    public typealias StepOut = Platform.StepOut

    public static let freeLevels = 3
    /// after you've both reached the door, the next level starts on its own after this long
    public static let clearMs: Double = 4000
    /// a drop-away ledge goes this long after someone lands on it (and stays gone for the try)
    public static let dropAfter: Double = 0.3
    /// pop-up spikes come up when someone's middle is this close (sideways), standing at their foot
    public static let popNear: Double = 11
    /// the seer's warnings last this long, and there are at most this many at once
    public static let pingMs: Double = 2500
    public static let pingsMax = 4
    /// no thread, and you pass through each other (heads to stand on were too jumpy over the network)
    public static let rules = Platform.Rules(rope: 0, heads: .none)

    /* ---------- the levels ---------- */

    public struct LevelDef: Sendable {
        public let name: String
        public let line: String
        public let movers: [Platform.MoverDef]
        public let rows: [String]
        public var zones: [Platform.Zone] = []
        public var hazards: [Platform.Hazard] = []
        public var gravity: Double = 1
        /// only the seer can see anything at all
        public var dark = false
        /// the lava: it waits this long, then rises this many units a second (0: there isn't any)
        public var wait: Double = 0
        public var rise: Double = 0
    }

    public enum Kind: String, Sendable, CaseIterable {
        case hidden, fake, drop, pop, door, invisible
    }

    public struct Trap: Equatable, Sendable {
        public let key: Int
        public let kind: Kind
        public var c: Int { key % 64 }
        public var r: Int { key / 64 }
    }

    public struct Level: Sendable {
        public let index: Int
        public let level: Platform.Level
        public let traps: [Trap]
        public let dark: Bool
        public let wait: Double, rise: Double
        /// the fake door, in units (all zero if there isn't one)
        public let fakeDoor: (x0: Double, y0: Double, x1: Double, y1: Double)

        init(_ index: Int, _ def: LevelDef) {
            self.index = index
            level = Platform.Level(name: def.name, line: def.line, rows: def.rows, movers: def.movers, zones: def.zones, hazards: def.hazards, gravity: def.gravity)
            dark = def.dark
            wait = def.wait
            rise = def.rise
            var traps: [Trap] = []
            var fx0 = Double.infinity, fy0 = Double.infinity, fx1 = -Double.infinity, fy1 = -Double.infinity
            let rows = def.rows.map { Array($0.utf8) }
            for (r, row) in rows.enumerated() {
                for (c, ch) in row.enumerated() {
                    let key = Platform.tileKey(c, r)
                    if ch == Platform.fakeDoor {
                        fx0 = Swift.min(fx0, Double(c) * Platform.tile)
                        fy0 = Swift.min(fy0, Double(r) * Platform.tile)
                        fx1 = Swift.max(fx1, Double(c + 1) * Platform.tile)
                        fy1 = Swift.max(fy1, Double(r + 1) * Platform.tile)
                        let left = c > 0 ? row[c - 1] : 0
                        let up = r > 0 ? rows[r - 1][c] : 0
                        if left != Platform.fakeDoor && up != Platform.fakeDoor { traps.append(Trap(key: key, kind: .door)) }
                    } else if let k = TrustFall.kindOf(ch) {
                        traps.append(Trap(key: key, kind: k))
                    }
                }
            }
            self.traps = traps
            fakeDoor = fx0 == .infinity ? (0, 0, 0, 0) : (fx0, fy0, fx1, fy1)
        }

        public var name: String { level.name }
        public var line: String { level.line }
        public var cols: Int { level.cols }
        public var height: Int { level.height }
        public var door: (x0: Double, y0: Double, x1: Double, y1: Double) { level.door }
        public func at(_ c: Int, _ r: Int) -> UInt8 { level.at(c, r) }
        /// where the lava's got to, t seconds into the try (it stops under the door)
        public func lava(_ t: Double) -> Double { rise <= 0 ? .infinity : Swift.max(door.y1 + 6, Double(height) * Platform.tile + 12 - Swift.max(0, t - wait) * rise) }
        public func trap(_ key: Int) -> Trap? { traps.first { $0.key == key } }
    }

    static func kindOf(_ ch: UInt8) -> Kind? {
        switch ch {
        case Platform.hidden: return .hidden
        case Platform.fakeLedge: return .fake
        case Platform.dropAway: return .drop
        case Platform.popSpikes: return .pop
        case Platform.invisible: return .invisible
        default: return nil
        }
    }

    public static let allLevels: [Level] = roomDefs.enumerated().map { Level($0.offset, $0.element) }
    /// the levels from before 2.3, for climbing with a phone that hasn't updated (`levels` 1)
    static let oldLevels: [Level] = levelDefs.enumerated().map { Level($0.offset, $0.element) }
    public static func count(_ levels: Int) -> Int { levels < 2 ? oldLevels.count : allLevels.count }
    public static var levelCount: Int { allLevels.count }
    public static func level(_ index: Int, levels: Int = 2) -> Level {
        let all = levels < 2 ? oldLevels : allLevels
        return all[Swift.max(0, Swift.min(all.count - 1, index))]
    }

    /// who can see the traps on a level: you take turns
    public static func seerOf(_ level: Int) -> Side { level % 2 == 0 ? .a : .b }

    /// what the course is for your runner: the traps found so far, laid over it (a hidden block is a block, pop-up
    /// spikes are spikes); a fake ledge is air and a drop-away ledge stands until it drops, on their own
    public static func over(_ L: Level, _ revealed: [Int]) -> [Int: UInt8]? {
        var o: [Int: UInt8]?
        for t in L.traps where revealed.contains(t.key) {
            if t.kind == .hidden { o = o ?? [:]; o![t.key] = Platform.bricks }
            if t.kind == .pop { o = o ?? [:]; o![t.key] = Platform.spikes }
        }
        return o
    }

    /// the pop-up spikes that someone's runner sets off: standing (or landing) at their foot, close by
    public static func popsNear(_ L: Level, _ x: Double, _ y: Double) -> [Int] {
        let mx = x + Platform.cw / 2, feet = y + Platform.ch
        var out: [Int] = []
        for t in L.traps where t.kind == .pop {
            if abs(mx - (Double(t.c) * Platform.tile + Platform.tile / 2)) < popNear && feet > Double(t.r) * Platform.tile && feet <= Double(t.r + 1) * Platform.tile + 1 {
                out.append(t.key)
            }
        }
        return out
    }

    /// whether someone's middle is in the fake door
    public static func inFakeDoor(_ L: Level, _ x: Double, _ y: Double) -> Bool {
        let d = L.fakeDoor
        let mx = x + Platform.cw / 2, my = y + Platform.ch / 2
        return mx >= d.x0 && mx < d.x1 && my >= d.y0 && my < d.y1
    }

    /// the fake ledges someone has fallen through this step (from above their row to below it)
    public static func fakesPassed(_ L: Level, _ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double) -> [Int] {
        var out: [Int] = []
        for t in L.traps where t.kind == .fake {
            let across = x1 + Platform.cw > Double(t.c) * Platform.tile && x1 < Double(t.c + 1) * Platform.tile
            if across && y0 + Platform.ch <= Double(t.r) * Platform.tile + 1 && y1 + Platform.ch > Double(t.r) * Platform.tile + 1 { out.append(t.key) }
        }
        return out
    }

    /// the drop-away ledges gone at time t, given when each was first stood on
    public static func dropped(_ touched: [Int: Double], _ t: Double) -> Set<Int> {
        var out = Set<Int>()
        for (k, at) in touched where t - at >= dropAfter { out.insert(k) }
        return out
    }

    /// the traps one step of your runner set off, for the host to show you both: a hidden block you bumped, an
    /// invisible ledge you stood on, a drop-away ledge that's gone (time t, by when each ledge was first stood on),
    /// pop-up spikes you came up to, fake ledges you fell through, and the fake door. (Sorted; some may have gone off
    /// already.)
    public static func sprung(_ L: Level, _ before: Runner, _ o: StepOut, touched: [Int: Double], t: Double) -> [Int] {
        var out = Set<Int>()
        func kind(_ k: Int) -> Kind? { L.trap(k)?.kind }
        if o.bump >= 0 && kind(o.bump) == .hidden { out.insert(o.bump) }
        for k in o.stand where kind(k) == .invisible { out.insert(k) }
        for k in dropped(touched, t) where kind(k) == .drop { out.insert(k) }
        for k in popsNear(L, o.c.x, o.c.y) { out.insert(k) }
        for k in fakesPassed(L, before.x, before.y, o.c.x, o.c.y) { out.insert(k) }
        if inFakeDoor(L, o.c.x, o.c.y) { for x in L.traps where x.kind == .door { out.insert(x.key) } }
        return out.sorted()
    }

    /// the ledges first stood on this step go down in `touched` with the time (they start to drop)
    public static func touch(_ touched: inout [Int: Double], _ stand: [Int], t: Double) {
        for k in stand where touched[k] == nil { touched[k] = t }
    }

    public static func spawn(_ L: Level, _ seat: Side) -> Runner { Platform.spawn(L.level, seat) }

    /// one step of your own runner (your person to stand on)
    public static func step(_ L: Level, _ me: Runner, _ input: Input, _ other: Other?, t: Double, touched: [Int: Double], revealed: [Int]) -> StepOut {
        let env = Env(t: t, gone: dropped(touched, t), stomped: [], over: over(L, revealed), bottom: L.lava(t))
        return Platform.stepBody(L.level, me, input, other, open: true, env: env, rules: rules)
    }

    /* ---------- the game, as the host keeps it ---------- */

    public struct Pos: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var vx: Double
        public var vy: Double
        public var g: Bool
        public var f: Double
        public var tries: Int

        public init(x: Double, y: Double, vx: Double, vy: Double, g: Bool, f: Double, tries: Int) {
            self.x = x
            self.y = y
            self.vx = vx
            self.vy = vy
            self.g = g
            self.f = f
            self.tries = tries
        }

        public init(_ c: Runner, tries: Int) {
            self.init(x: c.x, y: c.y, vx: c.vx, vy: c.vy, g: c.g, f: c.f, tries: tries)
        }

        public init?(_ raw: Any?) {
            guard let d = raw as? Doc, let x = d.num("x"), let y = d.num("y") else { return nil }
            self.x = x
            self.y = y
            vx = d.num("vx") ?? 0
            vy = d.num("vy") ?? 0
            g = d.bool("g")
            f = d.num("f") ?? 1
            tries = d.int("tries") ?? 0
        }

        public var doc: Doc { ["x": x, "y": y, "vx": vx, "vy": vy, "g": g, "f": f, "tries": tries] }
        public var other: Other { Other(x: x, y: y, g: g) }
    }

    public struct Ping: Equatable, Sendable {
        public var key: Int
        public var at: Double
    }

    public struct TrailStep: Equatable, Sendable {
        public var s: Side
        public var p: Pos
    }

    static func ints(_ v: Any?) -> [Int] { ((v as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.intValue } }

    public struct State: LiveValue, Equatable {
        /// which levels these are: 2 the ten rooms, 1 the ones from before
        public var levels = 2
        public var level: Int
        public var from: Int
        public var tries: Int
        public var tryAt: Double
        /// falls on this level, and on the whole climb
        public var falls: Int
        public var totalFalls: Int
        public var clears: Int
        public var at: [Side: Pos]
        /// "climb", "clear", "top", "rest" or "locked"
        public var phase: String
        public var phaseAt: Double
        public var plus: Bool
        /// the traps that have gone off on this level (their keys): both of you see them now
        public var revealed: [Int]
        /// the seer's warnings (the host's clock)
        public var pings: [Ping]
        public var trail: [TrailStep]

        public init?(_ d: Doc) {
            guard let level = d.int("level"), let phase = d.str("phase") else { return nil }
            levels = d.int("levels") ?? 1
            self.level = level
            from = d.int("from") ?? level
            tries = d.int("tries") ?? 0
            phaseAt = d.num("phaseAt") ?? 0
            tryAt = d.num("tryAt") ?? phaseAt
            falls = d.int("falls") ?? 0
            totalFalls = d.int("totalFalls") ?? 0
            clears = d.int("clears") ?? 0
            let a = d.map("at")
            var at: [Side: Pos] = [:]
            if let p = Pos(a["a"]) { at[.a] = p }
            if let p = Pos(a["b"]) { at[.b] = p }
            self.at = at
            self.phase = phase
            plus = d.bool("plus")
            revealed = TrustFall.ints(d["revealed"])
            pings = ((d["pings"] as? [Any]) ?? []).compactMap { raw in
                guard let p = raw as? Doc, let key = p.int("key"), let at = p.num("at") else { return nil }
                return Ping(key: key, at: at)
            }
            trail = ((d["trail"] as? [Any]) ?? []).compactMap { raw in
                guard let t = raw as? Doc, let s = t.str("s").flatMap(Side.init), let p = Pos(t["p"]) else { return nil }
                return TrailStep(s: s, p: p)
            }
        }

        init(level: Int, plus: Bool, levels: Int, now: Double) {
            self.levels = levels
            self.level = level
            from = level
            tries = 0
            tryAt = now + Play.countdownMs
            falls = 0
            totalFalls = 0
            clears = 0
            at = [:]
            phase = "climb"
            phaseAt = now
            self.plus = plus
            revealed = []
            pings = []
            trail = []
        }

        static func pos(_ p: Pos?) -> Any { p.map { $0.doc as Any } ?? NSNull() }

        public var doc: Doc {
            var d: Doc = ["level": level, "from": from, "tries": tries, "tryAt": tryAt, "falls": falls, "totalFalls": totalFalls, "clears": clears,
             "at": ["a": State.pos(at[.a]), "b": State.pos(at[.b])] as Doc,
             "phase": phase, "phaseAt": phaseAt, "plus": plus, "revealed": revealed,
             "pings": pings.map { ["key": $0.key, "at": $0.at] as Doc },
             "trail": trail.map { ["s": $0.s.rawValue, "p": $0.p.doc] as Doc }]
            if levels > 1 { d["levels"] = levels }
            return d
        }

        /// the level you're on
        public var here: Level { TrustFall.level(level, levels: levels) }
        public var count: Int { TrustFall.count(levels) }
        public var climbing: Bool { phase == "climb" }
        /// the highest level a climb reached (1 for the first)
        public var reached: Int { Swift.min(count, level + (phase == "climb" ? 0 : 1)) }
        public var seer: Side { TrustFall.seerOf(level) }
        public var line: String {
            let where_ = phase == "top" ? "cleared every level together" : "got to level \(reached) together"
            return "\(where_), with \(totalFalls) \(totalFalls == 1 ? "fall" : "falls")"
        }
    }

    public enum Act: LiveValue, Equatable {
        case pos(Pos)
        case fall(tries: Int)
        /// a trap went off (its key)
        case reveal(Int, tries: Int)
        /// the seer's warning on a tile
        case ping(Int)
        case on
        case rest

        public init?(_ d: Doc) {
            switch d.str("k") {
            case "pos":
                guard let p = Pos(d["p"]) else { return nil }
                self = .pos(p)
            case "fall": self = .fall(tries: d.int("tries") ?? 0)
            case "reveal": self = .reveal(d.int("key") ?? -1, tries: d.int("tries") ?? 0)
            case "ping": self = .ping(d.int("key") ?? -1)
            case "on": self = .on
            case "rest": self = .rest
            default: return nil
            }
        }

        public var doc: Doc {
            switch self {
            case .pos(let p): return ["k": "pos", "p": p.doc]
            case .fall(let t): return ["k": "fall", "tries": t]
            case .reveal(let key, let t): return ["k": "reveal", "key": key, "tries": t]
            case .ping(let key): return ["k": "ping", "key": key]
            case .on: return ["k": "on"]
            case .rest: return ["k": "rest"]
            }
        }
    }

    static let trailLag = 10
    static let trailMax = 60

    public static func inDoor(_ L: Level, _ p: Pos?) -> Bool {
        guard let p else { return false }
        let mx = p.x + Platform.cw / 2, my = p.y + Platform.ch / 2
        return mx >= L.door.x0 && mx < L.door.x1 && my >= L.door.y0 && my < L.door.y1
    }

    /// where the next climb starts: the level after the last one you reached
    public static func nextFrom(_ best: Int, plus: Bool) -> Int {
        if best >= levelCount { return 0 }
        let top = plus ? levelCount - 1 : freeLevels - 1
        return Swift.max(0, Swift.min(best, top))
    }

    /* ---------- the rules ---------- */

    public let plus: Bool
    public let from: () -> Int
    public var demo: Bool { pretend() }
    private let pretend: () -> Bool

    public init(plus: Bool, from: Int, demo: Bool) {
        self.init(plus: plus, demo: { demo }, from: { from })
    }

    public init(plus: Bool, demo: @escaping () -> Bool, from: @escaping () -> Int) {
        self.plus = plus
        self.from = from
        pretend = demo
    }

    public func initial(_ rng: @escaping Random, now: Double) -> State {
        initial(rng, now: now, levels: 2)
    }

    public func initial(_ rng: @escaping Random, now: Double, levels: Int) -> State {
        State(level: Swift.max(0, Swift.min(TrustFall.count(levels) - 1, from())), plus: plus, levels: levels, now: now)
    }

    func advance(_ s: State, now: Double) -> State {
        var n = s
        let next = s.level + 1
        if next >= s.count {
            n.phase = "top"
            n.phaseAt = now
            return n
        }
        if next >= TrustFall.freeLevels && !s.plus {
            n.phase = "locked"
            n.phaseAt = now
            return n
        }
        n.level = next
        n.tries += 1
        n.tryAt = now
        n.falls = 0
        n.at = [:]
        n.phase = "climb"
        n.phaseAt = now
        n.revealed = []
        n.pings = []
        n.trail = []
        return n
    }

    public func act(_ s: State, _ seat: Side, _ a: Act, now: Double) -> State? {
        let L = s.here
        switch a {
        case .pos(let p):
            guard s.phase == "climb", p.tries == s.tries else { return nil }
            var n = s
            n.at[seat] = p
            if demo {
                n.trail.append(TrailStep(s: seat, p: p))
                if n.trail.count > TrustFall.trailMax * 2 { n.trail.removeFirst(n.trail.count - TrustFall.trailMax * 2) }
            }
            return n
        case .fall(let tries):
            guard s.phase == "climb", tries == s.tries else { return nil }
            var n = s
            n.tries += 1
            n.tryAt = now
            n.falls += 1
            n.totalFalls += 1
            n.at = [:]
            n.trail = []
            return n
        case .reveal(let key, let tries):
            guard s.phase == "climb", tries == s.tries, !s.revealed.contains(key), L.trap(key) != nil else { return nil }
            var n = s
            n.revealed = (s.revealed + [key]).sorted()
            return n
        case .ping(let key):
            let c = key % 64, r = key / 64
            guard s.phase == "climb", seat == TrustFall.seerOf(s.level), key >= 0, c < L.cols, r < L.height else { return nil }
            var n = s
            n.pings = Array((s.pings.filter { now - $0.at < TrustFall.pingMs && $0.key != key } + [Ping(key: key, at: now)]).suffix(TrustFall.pingsMax))
            return n
        case .on:
            return s.phase == "clear" ? advance(s, now: now) : nil
        case .rest:
            guard s.phase == "clear" else { return nil }
            var n = s
            n.phase = "rest"
            n.phaseAt = now
            return n
        }
    }

    public func tick(_ s: State, now: Double) -> State? {
        if s.phase == "climb" {
            let L = s.here
            guard let a = s.at[.a], let b = s.at[.b], a.tries == s.tries, b.tries == s.tries, TrustFall.inDoor(L, a), TrustFall.inDoor(L, b) else { return nil }
            var n = s
            n.clears += 1
            n.phase = s.level + 1 >= s.count ? "top" : "clear"
            n.phaseAt = now
            return n
        }
        if s.phase == "clear" && now - s.phaseAt >= TrustFall.clearMs { return advance(s, now: now) }
        return nil
    }

    public func result(_ s: State) -> LiveResult? {
        guard s.phase == "top" || s.phase == "rest" || s.phase == "locked" else { return nil }
        let n = s.reached
        return LiveResult(winner: "draw", line: s.line, score: [.a: n, .b: n])
    }

    /// the demo room's partner: follows your path a moment behind, and (when it's the seer) warns you of the next
    /// trap above you that hasn't gone off
    public func bot(_ s: State, _ seat: Side, now: Double) -> Act? {
        guard s.phase == "climb" else { return nil }
        let L = s.here
        let yours = s.trail.filter { $0.s != seat }
        if TrustFall.seerOf(s.level) == seat, let me = yours.last?.p {
            let last = s.pings.last?.at ?? 0
            if now - last >= TrustFall.pingMs {
                var best: Trap?
                for t in L.traps where !s.revealed.contains(t.key) {
                    let ty = Double(t.r) * Platform.tile
                    if ty > me.y + Platform.ch + Platform.tile || ty < me.y - 6 * Platform.tile { continue }
                    if best == nil || abs(ty - me.y) < abs(Double(best!.r) * Platform.tile - me.y) { best = t }
                }
                if let best, !s.pings.contains(where: { $0.key == best.key && now - $0.at < TrustFall.pingMs }) { return .ping(best.key) }
            }
        }
        guard !yours.isEmpty else { return nil }
        var p = yours[Swift.max(0, yours.count - 1 - TrustFall.trailLag)].p
        p.x -= 2
        p.tries = s.tries
        return .pos(p)
    }

    public var botMs: Double { 66 }
    public var tickMs: Double { 100 }
    public var continuous: Bool { true }
    public func phase(_ s: State) -> String { "\(s.phase):\(s.level):\(s.tries):\(s.revealed.count):\(s.pings.map { String($0.key) }.joined(separator: ","))" }
}
