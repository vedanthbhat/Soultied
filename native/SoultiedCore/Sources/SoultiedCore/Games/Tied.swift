import Foundation

/*
 * Tied (src/games/tied.ts, the same arithmetic): the two of you, tied together by a red thread, climbing a tower
 * floor by floor.
 *
 * Each floor is a level of the little platformer in Platform.swift, taller than the screen, climbed from the bottom
 * to the door at the top (from floor 7 the water rises behind you). Each of you runs and jumps your own climber on
 * your own screen and tells the other screen where you are, about fifteen times a second. The thread is `rope`
 * long: stretch it and it pulls you back. Slip off a ledge while your person is standing and the thread holds you;
 * tap jump to climb back up it. You pass through each other (standing on heads was too jumpy over the network).
 * Bump the blocks from underneath for coins and stars, squash the critters by jumping on them. If either of you lands on the spikes, walks into a critter or
 * goes under the water, you both start the floor again. When you're both at the door, the floor's done.
 *
 * Whoever sent the invitation keeps the game (the host): which floor you're on, how many tries, where each of you
 * last said you were, the stars and coins found, and when you've both reached the door.
 */

public struct Tied: LiveRules {
    public typealias Climber = Platform.Body
    public typealias Other = Platform.Other
    public typealias Input = Platform.Input
    public typealias Env = Platform.Env
    public typealias StepOut = Platform.StepOut
    public typealias MoverDef = Platform.MoverDef

    public static let tile = Platform.tile
    public static let cw = Platform.cw
    public static let ch = Platform.ch
    public static let step = Platform.step
    /// the thread's length, between your middles
    public static let rope: Double = 56
    /// the water starts this far below the floor's bottom edge
    public static let tideBelow: Double = 12
    /// the first floors anyone can climb; the rest are Plus
    public static let freeFloors = 3
    /// after you've both reached the door, the next floor starts on its own after this long
    public static let clearMs: Double = 4000

    public static let rules = Platform.Rules(rope: rope, heads: .none)

    /// the water: it waits this many seconds, then rises this many units a second (speed 0: no water)
    public struct Tide: Sendable {
        public let wait: Double
        public let speed: Double
    }

    public struct FloorDef: Sendable {
        public let name: String
        public let line: String
        public let tide: Tide
        public let movers: [MoverDef]
        public let rows: [String]
        public var place: Place = .tower
        public var keepsake: Keepsake = .none
        public var zones: [Platform.Zone] = []
        public var hazards: [Platform.Hazard] = []
        public var rockets: [Platform.Rocket] = []
        public var gravity: Double = 1
        public var dark = false
    }

    /// where a floor is (what it looks like: TiedPlacesArt.swift)
    public enum Place: String, Sendable, CaseIterable { case tower, balcony, laundry, station, kitchen, moon, fair, cat, bath, dark, newyear }

    /// what's at the top of each floor, to bring home
    public enum Keepsake: String, Sendable, CaseIterable {
        case none, marigold, sock, tickets, mug, moonrock, whale, bell, duck, fireflies, sparkler
        public var name: String {
            switch self {
            case .none: return ""
            case .marigold: return "a marigold in a pot"
            case .sock: return "the missing sock"
            case .tickets: return "two tickets for the 9:40"
            case .mug: return "the good mug"
            case .moonrock: return "a bit of the moon"
            case .whale: return "a whale from the hoopla"
            case .bell: return "the cat’s bell"
            case .duck: return "a very brave duck"
            case .fireflies: return "a jar of fireflies"
            case .sparkler: return "the last sparkler of the year"
            }
        }
    }

    public struct Floor: Sendable {
        public let index: Int
        public let level: Platform.Level
        public let tide: Tide
        public let place: Place
        public let keepsake: Keepsake
        public let dark: Bool

        init(_ index: Int, _ def: FloorDef) {
            place = def.place
            keepsake = def.keepsake
            dark = def.dark
            self.index = index
            level = Platform.Level(name: def.name, line: def.line, rows: def.rows, movers: def.movers, zones: def.zones, hazards: def.hazards, rockets: def.rockets, gravity: def.gravity)
            tide = def.tide
        }

        public var name: String { level.name }
        public var line: String { level.line }
        public var cols: Int { level.cols }
        public var height: Int { level.height }
        public var door: (x0: Double, y0: Double, x1: Double, y1: Double) { level.door }
        public func at(_ c: Int, _ r: Int) -> UInt8 { level.at(c, r) }
    }

    public static let allFloors: [Floor] = placeDefs.enumerated().map { Floor($0.offset, $0.element) }
    public static var floorCount: Int { allFloors.count }
    /// the tower from before 2.3, for climbing with a phone that hasn't updated (`levels` 1)
    static let oldFloors: [Floor] = floorDefs.enumerated().map { Floor($0.offset, $0.element) }
    public static func count(_ levels: Int) -> Int { levels < 2 ? oldFloors.count : allFloors.count }
    /// the floors' width, in tiles
    public static let cols = 12

    /// a floor, read from its rows
    public static func floor(_ index: Int, levels: Int = 2) -> Floor {
        let all = levels < 2 ? oldFloors : allFloors
        return all[Swift.max(0, Swift.min(all.count - 1, index))]
    }

    /// whether the water rises on a floor (from floor 7)
    public static func floods(_ f: Floor) -> Bool { f.tide.speed > 0 }

    /// the water's surface, t seconds into the try (it stops just under the door; on a dry floor it stays below)
    public static func tideAt(_ f: Floor, _ t: Double) -> Double {
        let y = Double(f.height) * tile + tideBelow - Swift.max(0, t - f.tide.wait) * f.tide.speed
        return Swift.max(f.door.y1 + 4, y)
    }

    /// what's going on around a climber, t seconds into the try
    public static func env(_ f: Floor, _ t: Double, gone: Set<Int> = [], stomped: Set<Int> = []) -> Env {
        Env(t: t, gone: gone, stomped: stomped, over: nil, bottom: tideAt(f, t))
    }

    public static func spawn(_ f: Floor, _ seat: Side) -> Climber { Platform.spawn(f.level, seat) }

    /// one step of your own climber (the water is in env.bottom)
    public static func stepClimber(_ f: Floor, _ me: Climber, _ input: Input, _ other: Other?, open: Bool, env: Env) -> StepOut {
        Platform.stepBody(f.level, me, input, other, open: open, env: env, rules: rules)
    }

    /* ---------- the game, as the host keeps it ---------- */

    public struct Pos: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var vx: Double
        public var vy: Double
        public var g: Bool
        public var f: Double
        /// the try this belongs to (a position from before a restart is ignored)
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

        public init(_ c: Climber, tries: Int) {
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

    static func docOrNull(_ p: Pos?) -> Any {
        if let p { return p.doc }
        return NSNull()
    }

    public struct TrailStep: Equatable, Sendable {
        public var s: Side
        public var p: Pos
        var doc: Doc { ["s": s.rawValue, "p": p.doc] }
    }

    static func ints(_ v: Any?) -> [Int] { ((v as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.intValue } }

    public struct State: LiveValue, Equatable {
        /// which floors these are: 2 the ten places, 1 the tower from before
        public var levels = 2
        public var floor: Int
        /// the floor this climb started on
        public var from: Int
        /// goes up by one every time the floor starts again (someone fell, or a new floor)
        public var tries: Int
        /// when this try began (the host's clock): the water, the moving ledges and the critters go by it
        public var tryAt: Double
        /// floors cleared this climb
        public var clears: Int
        public var at: [Side: Pos]
        /// "climb", "clear" (you're both at the door), "top", "rest" or "locked" (the next floor's Plus)
        public var phase: String
        public var phaseAt: Double
        public var plus: Bool
        /// the stars found on this floor (their numbers), and on the whole climb
        public var got: [Int]
        public var stars: Int
        /// the coins found on this floor (their numbers), and on the whole climb
        public var coins: [Int]
        public var coinCount: Int
        /// the ? blocks bumped on this floor (tileKey): they stay empty
        public var bumped: [Int]
        /// the critters squashed this try (they're back when the floor starts again)
        public var stomped: [Int]
        /// in the demo room: where each of you has been, for the pretend partner to follow
        public var trail: [TrailStep]

        public init?(_ d: Doc) {
            guard let floor = d.int("floor"), let phase = d.str("phase") else { return nil }
            levels = d.int("levels") ?? 1
            self.floor = floor
            from = d.int("from") ?? floor
            tries = d.int("tries") ?? 0
            phaseAt = d.num("phaseAt") ?? 0
            tryAt = d.num("tryAt") ?? phaseAt
            clears = d.int("clears") ?? 0
            let a = d.map("at")
            var at: [Side: Pos] = [:]
            if let p = Pos(a["a"]) { at[.a] = p }
            if let p = Pos(a["b"]) { at[.b] = p }
            self.at = at
            self.phase = phase
            plus = d.bool("plus")
            got = Tied.ints(d["got"])
            stars = d.int("stars") ?? 0
            coins = Tied.ints(d["coins"])
            coinCount = d.int("coinCount") ?? 0
            bumped = Tied.ints(d["bumped"])
            stomped = Tied.ints(d["stomped"])
            trail = ((d["trail"] as? [Any]) ?? []).compactMap { raw in
                guard let t = raw as? Doc, let s = t.str("s").flatMap(Side.init), let p = Pos(t["p"]) else { return nil }
                return TrailStep(s: s, p: p)
            }
        }

        init(floor: Int, plus: Bool, levels: Int, now: Double) {
            self.levels = levels
            self.floor = floor
            from = floor
            tries = 0
            // (the first try starts when the countdown ends)
            tryAt = now + Play.countdownMs
            clears = 0
            at = [:]
            phase = "climb"
            phaseAt = now
            self.plus = plus
            got = []
            stars = 0
            coins = []
            coinCount = 0
            bumped = []
            stomped = []
            trail = []
        }

        public var doc: Doc {
            var d: Doc = ["floor": floor, "from": from, "tries": tries, "tryAt": tryAt, "clears": clears,
             "at": ["a": Tied.docOrNull(at[.a]), "b": Tied.docOrNull(at[.b])] as Doc,
             "phase": phase, "phaseAt": phaseAt, "plus": plus, "got": got, "stars": stars, "coins": coins, "coinCount": coinCount,
             "bumped": bumped, "stomped": stomped, "trail": trail.map(\.doc)]
            if levels > 1 { d["levels"] = levels }
            return d
        }

        /// the floor you're on
        public var here: Floor { Tied.floor(floor, levels: levels) }
        public var count: Int { Tied.count(levels) }
        public var climbing: Bool { phase == "climb" }
        /// the highest floor this climb reached (1 for the first)
        public var reached: Int { Swift.min(count, floor + (phase == "climb" ? 0 : 1)) }
        /// the line under the result: how high, and the stars
        public var line: String {
            let where_ = phase == "top" ? levels < 2 ? "reached the top of the tower together" : "climbed all \(count) floors together" : "climbed to floor \(reached) together"
            return stars > 0 ? "\(where_), with \(stars) \(stars == 1 ? "star" : "stars")" : where_
        }
    }

    public enum Act: LiveValue, Equatable {
        case pos(Pos)
        case fall(tries: Int)
        /// a loose star found (its number on the floor)
        case star(Int, tries: Int)
        /// a loose coin found (its number on the floor)
        case coin(Int, tries: Int)
        /// a block bumped from underneath (its tileKey)
        case bump(Int, tries: Int)
        /// a critter squashed (its number on the floor)
        case stomp(Int, tries: Int)
        /// keep climbing (after a floor's done)
        case on
        /// stop here (after a floor's done)
        case rest

        public init?(_ d: Doc) {
            switch d.str("k") {
            case "pos":
                guard let p = Pos(d["p"]) else { return nil }
                self = .pos(p)
            case "fall": self = .fall(tries: d.int("tries") ?? 0)
            case "star": self = .star(d.int("i") ?? -1, tries: d.int("tries") ?? 0)
            case "coin": self = .coin(d.int("i") ?? -1, tries: d.int("tries") ?? 0)
            case "bump": self = .bump(d.int("key") ?? -1, tries: d.int("tries") ?? 0)
            case "stomp": self = .stomp(d.int("i") ?? -1, tries: d.int("tries") ?? 0)
            case "on": self = .on
            case "rest": self = .rest
            default: return nil
            }
        }

        public var doc: Doc {
            switch self {
            case .pos(let p): return ["k": "pos", "p": p.doc]
            case .fall(let t): return ["k": "fall", "tries": t]
            case .star(let i, let t): return ["k": "star", "i": i, "tries": t]
            case .coin(let i, let t): return ["k": "coin", "i": i, "tries": t]
            case .bump(let k, let t): return ["k": "bump", "key": k, "tries": t]
            case .stomp(let i, let t): return ["k": "stomp", "i": i, "tries": t]
            case .on: return ["k": "on"]
            case .rest: return ["k": "rest"]
            }
        }
    }

    /// the demo room's partner follows your path this many of your updates behind
    static let trailLag = 10
    static let trailMax = 60

    public static func inDoor(_ f: Floor, _ p: Pos?) -> Bool {
        guard let p else { return false }
        let mx = p.x + cw / 2, my = p.y + ch / 2
        return mx >= f.door.x0 && mx < f.door.x1 && my >= f.door.y0 && my < f.door.y1
    }

    /// where the next climb starts: the floor after the last one you reached (from the top, back to the bottom)
    public static func nextFrom(_ best: Int, plus: Bool) -> Int {
        if best >= floorCount { return 0 }
        let top = plus ? floorCount - 1 : freeFloors - 1
        return Swift.max(0, Swift.min(best, top))
    }

    /* ---------- the rules ---------- */

    /// Plus is on for the place (the host's say)
    public let plus: Bool
    /// the floor to start on (asked when each climb starts: after a climb, the next one carries on from it)
    public let from: () -> Int
    /// the demo room: keep a trail for the pretend partner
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
        State(floor: Swift.max(0, Swift.min(Tied.count(levels) - 1, from())), plus: plus, levels: levels, now: now)
    }

    func advance(_ s: State, now: Double) -> State {
        var n = s
        let next = s.floor + 1
        if next >= s.count {
            n.phase = "top"
            n.phaseAt = now
            return n
        }
        if next >= Tied.freeFloors && !s.plus {
            n.phase = "locked"
            n.phaseAt = now
            return n
        }
        n.floor = next
        n.tries += 1
        n.tryAt = now
        n.at = [:]
        n.phase = "climb"
        n.phaseAt = now
        n.got = []
        n.coins = []
        n.bumped = []
        n.stomped = []
        n.trail = []
        return n
    }

    public func act(_ s: State, _ seat: Side, _ a: Act, now: Double) -> State? {
        switch a {
        case .pos(let p):
            guard s.phase == "climb", p.tries == s.tries else { return nil }
            var n = s
            n.at[seat] = p
            if demo {
                n.trail.append(TrailStep(s: seat, p: p))
                if n.trail.count > Tied.trailMax * 2 { n.trail.removeFirst(n.trail.count - Tied.trailMax * 2) }
            }
            return n
        case .on:
            return s.phase == "clear" ? advance(s, now: now) : nil
        case .rest:
            guard s.phase == "clear" else { return nil }
            var n = s
            n.phase = "rest"
            n.phaseAt = now
            return n
        case .fall(let tries):
            guard s.phase == "climb", tries == s.tries else { return nil }
            var n = s
            n.tries += 1
            n.tryAt = now
            n.at = [:]
            n.stomped = []
            n.trail = []
            return n
        case .star(let i, let tries):
            let L = s.here.level
            guard s.phase == "climb", tries == s.tries, i >= 0, i < L.stars.count, L.stars[i].block < 0, !s.got.contains(i) else { return nil }
            var n = s
            n.got = (s.got + [i]).sorted()
            n.stars += 1
            return n
        case .coin(let i, let tries):
            let L = s.here.level
            guard s.phase == "climb", tries == s.tries, i >= 0, i < L.coins.count, L.coins[i].block < 0, !s.coins.contains(i) else { return nil }
            var n = s
            n.coins = (s.coins + [i]).sorted()
            n.coinCount += 1
            return n
        case .bump(let key, let tries):
            guard s.phase == "climb", tries == s.tries, !s.bumped.contains(key) else { return nil }
            let L = s.here.level
            let star = L.stars.firstIndex { $0.block == key }
            let coin = L.coins.firstIndex { $0.block == key }
            if star == nil && coin == nil { return nil }
            var n = s
            n.bumped = (s.bumped + [key]).sorted()
            if let star {
                n.got = (s.got + [star]).sorted()
                n.stars += 1
            } else if let coin {
                n.coins = (s.coins + [coin]).sorted()
                n.coinCount += 1
            }
            return n
        case .stomp(let i, let tries):
            let L = s.here.level
            guard s.phase == "climb", tries == s.tries, i >= 0, i < L.critters.count, !s.stomped.contains(i) else { return nil }
            var n = s
            n.stomped = (s.stomped + [i]).sorted()
            return n
        }
    }

    public func tick(_ s: State, now: Double) -> State? {
        if s.phase == "climb" {
            let f = s.here
            guard let a = s.at[.a], let b = s.at[.b], a.tries == s.tries, b.tries == s.tries, Tied.inDoor(f, a), Tied.inDoor(f, b) else { return nil }
            var n = s
            n.clears += 1
            n.phase = s.floor + 1 >= s.count ? "top" : "clear"
            n.phaseAt = now
            return n
        }
        if s.phase == "clear" && now - s.phaseAt >= Tied.clearMs { return advance(s, now: now) }
        return nil
    }

    public func result(_ s: State) -> LiveResult? {
        guard s.phase == "top" || s.phase == "rest" || s.phase == "locked" else { return nil }
        let n = s.reached
        return LiveResult(winner: "draw", line: s.line, score: [.a: n, .b: n])
    }

    /// the demo room's partner follows the path you took, a moment behind
    public func bot(_ s: State, _ seat: Side, now: Double) -> Act? {
        guard s.phase == "climb" else { return nil }
        let yours = s.trail.filter { $0.s != seat }
        guard !yours.isEmpty else { return nil }
        var p = yours[Swift.max(0, yours.count - 1 - Tied.trailLag)].p
        p.x -= 2
        p.tries = s.tries
        return .pos(p)
    }

    public var botMs: Double { 66 }
    public var tickMs: Double { 100 }
    public var continuous: Bool { true }
    public func phase(_ s: State) -> String { "\(s.phase):\(s.floor):\(s.tries)" }
}
