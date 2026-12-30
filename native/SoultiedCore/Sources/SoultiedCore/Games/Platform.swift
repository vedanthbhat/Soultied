import Foundation

/*
 * The little platformer the climbing games share (src/games/platform.ts, the same arithmetic): a level of tiles, a
 * runner's physics, ledges that move or crumble, ? blocks to bump, critters to stomp, coins and stars.
 *
 * Everything that moves on its own (the sliding ledges, the critters) goes by the time since the try began, so both
 * screens see it in the same place without saying so. Nothing the website shares uses sin or cos.
 *
 * Since 2.3 (Vedanth, 29 Dec: the floors were all one staircase) a level can also have wind, steam and moving floors
 * (`Zone`), things that swoop, fall and swipe across it (`Hazard`), rockets that go off when you're both aboard
 * (`Rocket`), weak gravity, and ledges that go round like a big wheel or by like a train (`MoverKind`).
 */

public enum Platform {
    /* ---------- sizes and feel ---------- */

    public static let tile: Double = 8
    /// a runner's box
    public static let cw: Double = 6
    public static let ch: Double = 12
    static let gravity: Double = 760
    static let maxFall: Double = 330
    public static let run: Double = 64
    static let accel: Double = 900
    static let airAccel: Double = 600
    /// how quickly you stop when you let go, on the ground
    static let stop: Double = 1100
    public static let jumpV: Double = 212
    public static let springV: Double = 330
    /// bouncing off a critter's back (or someone's head)
    public static let bounceV: Double = 190
    /// you can still jump this long after running off a ledge, and a jump pressed this long before landing counts
    static let coyote: Double = 0.08
    static let buffer: Double = 0.1
    /// steps a second
    public static let hz: Double = 120
    public static let step: Double = 1.0 / 120
    static let eps: Double = 0.001
    /// a crumbling ledge goes this long after someone lands on it, and comes back this long after that
    public static let crumbleAfter: Double = 0.45
    public static let crumbleBack: Double = 3
    /// a critter's box, and how fast it walks
    public static let kw: Double = 8
    public static let kh: Double = 7
    public static let kSpeed: Double = 16
    /// a thread between two runners: tapping jump while you hang from it climbs you this far up it, with a little hop
    public static let reelStep: Double = 14
    static let reelHop: Double = 120
    /// the one holding the thread gets pulled towards the edge this fast, unless they walk away
    static let drag: Double = 14
    /// the thread pulls you back at most this far each step
    static let maxPull: Double = 2.5
    /// standing on the other one's head
    public static let head = -2

    /* ---------- the tiles ---------- */

    public static let ground = UInt8(ascii: "#")
    public static let bricks = UInt8(ascii: "X")
    public static let coinBlock = UInt8(ascii: "?")
    public static let starBlock = UInt8(ascii: "Q")
    public static let pipe = UInt8(ascii: "P")
    public static let ledge = UInt8(ascii: "=")
    public static let crumble = UInt8(ascii: "~")
    /// a ledge that drops away under you (Trust Fall), a hidden block (there only from below, until it's found),
    /// a fake ledge (just air), an invisible ledge (a ledge all the same), pop-up spikes (air until someone's near),
    /// a fake door
    public static let dropAway = UInt8(ascii: "v")
    public static let hidden = UInt8(ascii: "h")
    public static let fakeLedge = UInt8(ascii: "f")
    public static let invisible = UInt8(ascii: "i")
    public static let popSpikes = UInt8(ascii: "p")
    public static let fakeDoor = UInt8(ascii: "F")
    public static let spikes = UInt8(ascii: "^")
    public static let spring = UInt8(ascii: "S")
    public static let coin = UInt8(ascii: "c")
    public static let star = UInt8(ascii: "*")
    public static let critter = UInt8(ascii: "g")
    public static let plate = UInt8(ascii: "o")
    public static let gate = UInt8(ascii: "G")
    public static let startA = UInt8(ascii: "A")
    public static let startB = UInt8(ascii: "B")
    public static let door = UInt8(ascii: "D")
    /// a rocket's deck: stand on it together and it goes off
    public static let deck = UInt8(ascii: "N")
    public static let air = UInt8(ascii: ".")
    /// Trap Swap's traps that aren't part of the course (they work on whoever steps on them): a boxing glove, a
    /// puddle of jam, and a mirror
    public static let glove = UInt8(ascii: "1")
    public static let jam = UInt8(ascii: "2")
    public static let mirror = UInt8(ascii: "3")

    /// whether a tile is solid all round
    public static func solid(_ t: UInt8) -> Bool { t == ground || t == bricks || t == coinBlock || t == starBlock || t == pipe }
    /// whether bumping a tile from underneath does something
    public static func bumpable(_ t: UInt8) -> Bool { t == bricks || t == coinBlock || t == starBlock || t == hidden }
    /// a tile's number, for the crumbled ledges and the bumped blocks
    public static func tileKey(_ c: Int, _ r: Int) -> Int { r * 64 + c }

    /* ---------- a level ---------- */

    /// a ledge that moves: `w` tiles wide, from column c, row r, out by dx, dy tiles and back every `period` seconds
    /// how a ledge moves: out and back; by, off one side and in again at the other (dx: which way, 1 or -1); round a
    /// circle dx tiles across from its middle; or once, up and away, after `phase` seconds
    public enum MoverKind: Sendable { case slide, train, wheel, once }

    public struct MoverDef: Sendable {
        public let c: Int
        public let r: Int
        public let w: Int
        public let dx: Double
        public let dy: Double
        public let period: Double
        /// how far through its trip it starts (0 to 1)
        public let phase: Double
        public var kind: MoverKind = .slide
        public init(_ kind: MoverKind, c: Int, r: Int, w: Int, dx: Double = 0, dy: Double = 0, period: Double, phase: Double = 0) {
            self.init(c: c, r: r, w: w, dx: dx, dy: dy, period: period, phase: phase)
            self.kind = kind
        }
        public init(c: Int, r: Int, w: Int, dx: Double, dy: Double, period: Double, phase: Double) {
            self.c = c
            self.r = r
            self.w = w
            self.dx = dx
            self.dy = dy
            self.period = period
            self.phase = phase
        }
    }

    public struct Mover: Sendable {
        /// where its left end and top are at the start of its trip, in units
        public let x: Double
        public let y: Double
        /// wide, in units
        public let w: Double
        public let dx: Double
        public let dy: Double
        public let period: Double
        public let phase: Double
        public var kind: MoverKind = .slide
        /// how far a train goes before it comes round again
        public var span: Double = 0
    }

    /// Air (or a floor) with a will of its own, in tiles. `push`: carried sideways this fast (units a second), on your
    /// feet or not. `lift`: held up at this speed, in the air. It's on for `on` seconds out of every `period`
    public struct Zone: Sendable {
        public enum Kind: Sendable { case wind, steam, bubbles, belt }
        public let kind: Kind
        public let c: Int, r: Int, w: Int, h: Int
        public let push: Double, lift: Double
        public let on: Double, period: Double, phase: Double
        public init(_ kind: Kind, c: Int, r: Int, w: Int, h: Int, push: Double = 0, lift: Double = 0, on: Double = 1, period: Double = 1, phase: Double = 0) {
            self.kind = kind; self.c = c; self.r = r; self.w = w; self.h = h; self.push = push; self.lift = lift; self.on = on; self.period = period; self.phase = phase
        }
        /// how strongly it's going, 0 to 1: it comes on over a fifth of a second, with a breath beforehand as a warning
        public func power(_ t: Double) -> Double {
            if on >= period { return 1 }
            let u = (t + phase) / period, k = (u - u.rounded(.down)) * period
            return k < on ? Swift.max(0, Swift.min(1, k / 0.2, (on - k) / 0.2)) : 0
        }
        /// it's about to come on
        public func soon(_ t: Double) -> Bool { on < period && power(t) == 0 && power(t + 0.7) > 0 }
        func holds(_ x: Double, _ y: Double) -> Bool { x >= Double(c) * tile && x < Double(c + w) * tile && y >= Double(r) * tile && y < Double(r + h) * tile }
    }

    /// Something that comes through and hurts, `w` by `h` units: from (x0, y0) to (x1, y1) in `takes` seconds (and
    /// back, if it's `back`), once every `period`. It gives fair warning for `warn` seconds first, where it'll be
    public struct Hazard: Sendable {
        public enum Kind: Sendable { case paw, meteor, pot, bird, bolt, dart }
        public let kind: Kind
        public let x0: Double, y0: Double, x1: Double, y1: Double
        public let w: Double, h: Double
        public let takes: Double, warn: Double, period: Double, phase: Double
        public let back: Bool
        public init(_ kind: Kind, from: (Double, Double), to: (Double, Double), w: Double, h: Double, takes: Double, warn: Double, period: Double, phase: Double = 0, back: Bool = false) {
            self.kind = kind
            x0 = from.0 * tile; y0 = from.1 * tile; x1 = to.0 * tile; y1 = to.1 * tile
            self.w = w; self.h = h; self.takes = takes; self.warn = warn; self.period = period; self.phase = phase; self.back = back
        }
        /// where it is (nil: not about), and how far through its warning (0 to 1, nil: not warning)
        public func at(_ t: Double) -> (x: Double, y: Double)? {
            let u = (t + phase) / period, k = (u - u.rounded(.down)) * period - warn
            guard k >= 0, k < takes else { return nil }
            var q = k / takes
            if back { q = q < 0.5 ? 2 * q : 2 - 2 * q; q = q * q * (3 - 2 * q) }
            return (x0 + (x1 - x0) * q, y0 + (y1 - y0) * q)
        }
        /// how long ago it got to the end of its trip (0 to 1, over a third of a second; nil: a while ago)
        public func landed(_ t: Double) -> Double? {
            let u = (t + phase) / period, k = ((u - u.rounded(.down)) * period - warn - takes) / 0.34
            return k >= 0 && k < 1 ? k : nil
        }
        public func warning(_ t: Double) -> Double? {
            let u = (t + phase) / period, k = (u - u.rounded(.down)) * period
            return k < warn ? k / warn : nil
        }
    }

    /// a rocket under a stretch of deck: with both of you on it the fuse burns, then you both go up like this
    public struct Rocket: Sendable {
        public let c: Int, r: Int, w: Int
        public let vx: Double, vy: Double
        /// this long before the thread and the wind count again
        public let fly: Double
        public init(c: Int, r: Int, w: Int, vx: Double, vy: Double, fly: Double) { self.c = c; self.r = r; self.w = w; self.vx = vx; self.vy = vy; self.fly = fly }
    }
    public static let fuse: Double = 0.7

    /// a critter walks to and fro along its ledge, from x0 to x1 (its left edge), its top at y
    public struct Critter: Sendable {
        public let c: Int
        public let r: Int
        public let x0: Double
        public let x1: Double
        public let y: Double
        public let period: Double
        public let phase: Double
    }

    /// a coin or a star: where it is, and the block it's in (its tileKey), or -1
    public struct Item: Sendable, Equatable {
        public let c: Int
        public let r: Int
        public let block: Int
    }

    public struct Level: Sendable {
        public let name: String
        public let line: String
        public let tiles: [[UInt8]]
        /// in tiles
        public let cols: Int
        public let height: Int
        public let spawn: [Side: (x: Double, y: Double)]
        /// the door, in units (all zero if there isn't one)
        public let door: (x0: Double, y0: Double, x1: Double, y1: Double)
        public let plates: [(c: Int, r: Int)]
        public let gates: [(c: Int, r: Int)]
        public let stars: [Item]
        public let coins: [Item]
        public let critters: [Critter]
        public let movers: [Mover]
        public let zones: [Zone]
        public let hazards: [Hazard]
        public let rockets: [Rocket]
        /// how hard it pulls: 1 at home, less on the moon
        public let gravity: Double

        public init(name: String, line: String, rows: [String], movers defs: [MoverDef], zones: [Zone] = [], hazards: [Hazard] = [], rockets: [Rocket] = [], gravity: Double = 1) {
            self.zones = zones
            self.hazards = hazards
            self.rockets = rockets
            self.gravity = gravity
            let tiles = rows.map { Array($0.utf8) }
            let cols = tiles.first?.count ?? 0
            func raw(_ c: Int, _ r: Int) -> UInt8 {
                if c < 0 || c >= cols || r < 0 { return ground }
                if r >= tiles.count { return air }
                let row = tiles[r]
                return c < row.count ? row[c] : air
            }
            var spawn: [Side: (x: Double, y: Double)] = [.a: (0, 0), .b: (0, 0)]
            var dx0 = Double.infinity, dy0 = Double.infinity, dx1 = -Double.infinity, dy1 = -Double.infinity
            var plates: [(c: Int, r: Int)] = [], gates: [(c: Int, r: Int)] = []
            var stars: [Item] = [], coins: [Item] = [], critters: [Critter] = []
            for r in 0..<tiles.count {
                for c in 0..<cols {
                    let ch = raw(c, r)
                    if ch == startA || ch == startB {
                        spawn[ch == startA ? .a : .b] = (Double(c) * tile + (tile - cw) / 2, Double(r + 1) * tile - Platform.ch)
                    }
                    if ch == Platform.door {
                        dx0 = Swift.min(dx0, Double(c) * tile)
                        dy0 = Swift.min(dy0, Double(r) * tile)
                        dx1 = Swift.max(dx1, Double(c + 1) * tile)
                        dy1 = Swift.max(dy1, Double(r + 1) * tile)
                    }
                    if ch == plate { plates.append((c, r)) }
                    if ch == gate { gates.append((c, r)) }
                    if ch == star { stars.append(Item(c: c, r: r, block: -1)) }
                    if ch == starBlock { stars.append(Item(c: c, r: r - 1, block: tileKey(c, r))) }
                    if ch == coin { coins.append(Item(c: c, r: r, block: -1)) }
                    if ch == coinBlock { coins.append(Item(c: c, r: r - 1, block: tileKey(c, r))) }
                    if ch == critter {
                        // where it can walk: along its row, as far as there's ground under it and nothing in its way
                        func walk(_ cc: Int) -> Bool {
                            let t = raw(cc, r), below = raw(cc, r + 1)
                            return !solid(t) && t != spikes && (solid(below) || below == ledge)
                        }
                        var l = c, h = c
                        while l - 1 >= 0 && walk(l - 1) { l -= 1 }
                        while h + 1 < cols && walk(h + 1) { h += 1 }
                        let x0 = Double(l) * tile, x1 = Double(h + 1) * tile - kw
                        let span = x1 - x0
                        let z0 = span > 0 ? Swift.max(0, Swift.min(1, (Double(c) * tile - x0) / span)) : 0
                        critters.append(Critter(c: c, r: r, x0: x0, x1: x1, y: Double(r + 1) * tile - kh, period: span > 0 ? 2 * span / kSpeed : 1, phase: z0 / 2))
                    }
                }
            }
            self.name = name
            self.line = line
            self.tiles = tiles
            self.cols = cols
            height = tiles.count
            self.spawn = spawn
            door = dx0 == .infinity ? (0, 0, 0, 0) : (dx0, dy0, dx1, dy1)
            self.plates = plates
            self.gates = gates
            self.stars = stars
            self.coins = coins
            self.critters = critters
            self.movers = defs.map {
                Mover(x: Double($0.c) * tile, y: Double($0.r) * tile, w: Double($0.w) * tile, dx: $0.dx * tile, dy: $0.dy * tile, period: $0.period, phase: $0.phase,
                      kind: $0.kind, span: Double(cols + $0.w + 2) * tile)
            }
        }

        /// the tile at a column and row: walls past the sides and the top, air past the bottom; `over` lays tiles
        /// over the level
        public func at(_ c: Int, _ r: Int, _ over: [Int: UInt8]? = nil) -> UInt8 {
            if let over, c >= 0, c < cols, r >= 0, let o = over[tileKey(c, r)] { return o }
            if c < 0 || c >= cols || r < 0 { return ground }
            if r >= height { return air }
            let row = tiles[r]
            return c < row.count ? row[c] : air
        }
    }

    /// how far through its trip a moving ledge is (0 to 1 and back): a smoothed zigzag
    public static func moverOut(_ m: Mover, _ t: Double) -> Double {
        let u = t / m.period + m.phase
        let p = u - u.rounded(.down)
        let z = 1 - abs(2 * p - 1)
        return z * z * (3 - 2 * z)
    }

    /// where a moving ledge's left end and top are, t seconds into the try
    public static func moverAt(_ m: Mover, _ t: Double) -> (x: Double, y: Double) {
        switch m.kind {
        case .slide: break
        case .train:
            let u = (t / m.period + m.phase), k = u - u.rounded(.down)
            return (m.dx > 0 ? -m.w - tile + m.span * k : m.span - m.w - tile - m.span * k, m.y)
        case .wheel:
            let a = (t / m.period + m.phase) * 2 * .pi
            return (m.x + abs(m.dx) * cos(a), m.y + abs(m.dx) * sin(a) * (m.dx < 0 ? -1 : 1))
        case .once:
            let k = Swift.max(0, Swift.min(1, (t - m.phase) / m.period))
            return (m.x + m.dx * k, m.y + m.dy * k)
        }
        let o = moverOut(m, t)
        return (m.x + m.dx * o, m.y + m.dy * o)
    }

    /// Where to draw someone who was at (x, y) a moment ago, if it's a moving ledge they're stood on: on it, where it is
    /// now. (What their phone says gets here a little late, and by then the ledge has moved on: they'd sink into it on the
    /// way up and float over it on the way down.)
    public static func riding(_ L: Level, x: Double, y: Double, g: Bool, t: Double) -> Double {
        guard g else { return y }
        let feet = y + ch, r = Int((feet / tile).rounded())
        // (on something that doesn't move)
        if abs(feet - Double(r) * tile) < 1, (0...1).contains(where: { let k = L.at(Int(((x + Double($0) * (cw - 0.01)) / tile).rounded(.down)), r); return solid(k) || k == ledge || k == spring }) { return y }
        var best: Double?
        for m in L.movers {
            let p = moverAt(m, t)
            if x + cw > p.x, x < p.x + m.w, abs(p.y - feet) < 9, abs(p.y - feet) < abs((best ?? 1e9) - feet) { best = p.y }
        }
        return best.map { $0 - ch } ?? y
    }

    /// where a critter is, t seconds into the try, and which way it's walking
    public static func critterAt(_ k: Critter, _ t: Double) -> (x: Double, y: Double, dir: Double) {
        if k.x1 <= k.x0 { return (k.x0, k.y, 1) }
        let u = t / k.period + k.phase
        let p = u - u.rounded(.down)
        let z = 1 - abs(2 * p - 1)
        return (k.x0 + (k.x1 - k.x0) * z, k.y, p < 0.5 ? 1 : -1)
    }

    /// the crumbling ledges that are gone at time t, given when each was first stood on (tileKey → seconds)
    public static func crumbled(_ touched: [Int: Double], _ t: Double) -> Set<Int> {
        var out = Set<Int>()
        for (k, at) in touched where t - at >= crumbleAfter && t - at < crumbleAfter + crumbleBack { out.insert(k) }
        return out
    }

    /* ---------- a runner ---------- */

    public struct Body: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var vx: Double
        public var vy: Double
        /// standing on something
        public var g: Bool
        /// facing: 1 right, -1 left
        public var f: Double
        /// coyote time and the jump buffer, in seconds
        public var coy: Double
        public var buf: Double
        /// how far up the thread you've climbed (your end of it is this much shorter, until you land)
        public var reel: Double
        /// what you're standing on: a moving ledge (its number), `head` (the other one's head), or -1
        public var on: Int
        /// standing on the other one's head: where they were, to move with them
        public var rx: Double
        /// the rocket's fuse, burning under you, and how much longer you're flying on it (seconds)
        public var fuse: Double = 0
        public var fly: Double = 0

        public init(x: Double, y: Double, vx: Double = 0, vy: Double = 0, g: Bool = true, f: Double = 1, coy: Double = 0, buf: Double = 0, reel: Double = 0, on: Int = -1, rx: Double = 0) {
            self.x = x
            self.y = y
            self.vx = vx
            self.vy = vy
            self.g = g
            self.f = f
            self.coy = coy
            self.buf = buf
            self.reel = reel
            self.on = on
            self.rx = rx
        }
    }

    /// the other runner, as you last heard
    public struct Other: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var g: Bool
        public init(x: Double, y: Double, g: Bool) {
            self.x = x
            self.y = y
            self.g = g
        }
    }

    public struct Input: Sendable {
        /// -1 left, 0, 1 right
        public var dir: Int
        /// jump pressed (since the last step)
        public var jump: Bool
        public init(dir: Int, jump: Bool) {
            self.dir = dir
            self.jump = jump
        }
    }

    /// what's going on around you this step
    public struct Env: Sendable {
        /// the time into the try at the end of this step
        public var t: Double
        /// crumbled ledges (tileKey)
        public var gone: Set<Int>
        /// critters already stomped
        public var stomped: Set<Int>
        /// tiles laid over the level, for you (tileKey → tile)
        public var over: [Int: UInt8]?
        /// below this line (water, or the edge of the screen) you're done
        public var bottom: Double
        public init(t: Double, gone: Set<Int> = [], stomped: Set<Int> = [], over: [Int: UInt8]? = nil, bottom: Double = .infinity) {
            self.t = t
            self.gone = gone
            self.stomped = stomped
            self.over = over
            self.bottom = bottom
        }
    }

    /// what landing on someone's head does
    public enum Heads: Sendable { case stand, bounce, none }

    /// how the two of you meet: a thread between you (0 for none), and what landing on their head does
    public struct Rules: Sendable {
        public let rope: Double
        public let heads: Heads
        public init(rope: Double, heads: Heads) {
            self.rope = rope
            self.heads = heads
        }
    }

    public static func spawn(_ L: Level, _ seat: Side) -> Body {
        let s = L.spawn[seat] ?? (x: 0, y: 0)
        return Body(x: s.x, y: s.y, f: seat == .a ? 1 : -1)
    }

    /// whether a tile stops you, moving sideways or up
    static func blocks(_ t: UInt8, _ open: Bool) -> Bool { solid(t) || (t == gate && !open) }

    /// whether you can land on a tile from above
    static func landable(_ t: UInt8, _ key: Int, _ env: Env) -> Bool {
        t == ledge || t == spring || t == invisible || t == deck || ((t == crumble || t == dropAway) && !env.gone.contains(key))
    }

    static func cell(_ v: Double) -> Int { Int((v / tile).rounded(.down)) }

    /// whether you're standing on a plate (your feet on its floor, your middle over it)
    public static func onPlate(_ L: Level, _ c: Other) -> Bool {
        guard c.g else { return false }
        let mid = c.x + cw / 2
        let feet = c.y + ch
        for p in L.plates where mid >= Double(p.c) * tile && mid < Double(p.c + 1) * tile && abs(feet - Double(p.r + 1) * tile) < 1.5 { return true }
        return false
    }

    /// the gates are open while either of you stands on a plate
    public static func gatesOpen(_ L: Level, _ a: Other?, _ b: Other?) -> Bool {
        if L.plates.isEmpty { return false }
        if let a, onPlate(L, a) { return true }
        if let b, onPlate(L, b) { return true }
        return false
    }

    /// whether a box overlaps a gate (a gate shutting on you lets you out)
    static func inGate(_ L: Level, _ x: Double, _ y: Double, _ over: [Int: UInt8]?) -> Bool {
        let c0 = cell(x), c1 = cell(x + cw - eps)
        let r0 = cell(y), r1 = cell(y + ch - eps)
        if r0 > r1 || c0 > c1 { return false }
        for r in r0...r1 { for c in c0...c1 where L.at(c, r, over) == gate { return true } }
        return false
    }

    /// whether anything solid overlaps a box
    static func boxHits(_ L: Level, _ x: Double, _ y: Double, _ open: Bool, _ over: [Int: UInt8]?) -> Bool {
        let c0 = cell(x), c1 = cell(x + cw - eps)
        let r0 = cell(y), r1 = cell(y + ch - eps)
        if r0 > r1 || c0 > c1 { return false }
        for r in r0...r1 { for c in c0...c1 where blocks(L.at(c, r, over), open) { return true } }
        return false
    }

    /// the item (its number) your box touches, or -1 (only the loose ones: those in blocks come out when bumped)
    public static func itemAt(_ items: [Item], _ x: Double, _ y: Double) -> Int {
        for (i, s) in items.enumerated() where s.block < 0 {
            let sx = Double(s.c) * tile + tile / 2
            let sy = Double(s.r) * tile + tile / 2
            if sx >= x - 2 && sx <= x + cw + 2 && sy >= y - 2 && sy <= y + ch + 2 { return i }
        }
        return -1
    }

    public struct Strand: Sendable {
        /// between your middles
        public var d: Double
        /// from them to you
        public var nx: Double
        public var ny: Double
        /// how far past its length it's stretched
        public var excess: Double
    }

    public static func thread(_ x: Double, _ y: Double, _ o: Other, len: Double) -> Strand {
        let dx = x + cw / 2 - (o.x + cw / 2)
        let dy = y + ch / 2 - (o.y + ch / 2)
        let d = (dx * dx + dy * dy).squareRoot()
        if d < eps { return Strand(d: d, nx: 0, ny: 0, excess: 0) }
        return Strand(d: d, nx: dx / d, ny: dy / d, excess: Swift.max(0, d - len))
    }

    /// hanging from the thread: in the air, stretched tight, with your person standing above you
    public static func hanging(_ c: Body, _ o: Other?, rope: Double) -> Bool {
        guard let o, rope > 0, !c.g, o.g else { return false }
        let t = thread(c.x, c.y, o, len: rope - c.reel)
        return t.d >= rope - c.reel - 0.75 && o.y < c.y
    }

    /// whether two boxes side by side overlap (with a little give)
    static func across(_ ax: Double, _ bx: Double, _ w: Double) -> Bool { ax + cw > bx + 1 && ax < bx + w - 1 }

    public struct StepOut: Sendable {
        public var c: Body
        /// on the spikes, caught by a critter, past the bottom line, or fallen out of the level
        public var hurt: Bool
        /// (it was the bottom line: the water, or the edge)
        public var under: Bool
        /// your middle's in the doorway
        public var door: Bool
        /// the loose star or coin you're touching, or -1
        public var star: Int
        public var coin: Int
        /// the block you bumped your head on (its tileKey), or -1
        public var bump: Int
        /// the critter you stomped, or -1
        public var stomp: Int
        /// you landed on the other one's head (to stand on it, or bounce off it)
        public var head: Bool
        /// the crumbling ledges under your feet (by tileKey)
        public var stand: [Int]
        /// what happened this step, for sounds
        public var jumped: Bool
        public var reeled: Bool
        public var landed: Bool
        public var sprang: Bool
        /// the rocket's just gone off
        public var launched = false
    }

    /// which rocket's deck someone's standing on, or nil
    public static func deckUnder(_ L: Level, _ o: Other) -> Int? {
        guard o.g else { return nil }
        let mid = o.x + cw / 2, feet = o.y + ch
        return L.rockets.firstIndex { mid >= Double($0.c) * tile && mid < Double($0.c + $0.w) * tile && abs(feet - Double($0.r) * tile) < 1.5 }
    }

    static func toward(_ v: Double, _ target: Double, _ by: Double) -> Double {
        if v < target { return Swift.min(target, v + by) }
        if v > target { return Swift.max(target, v - by) }
        return v
    }

    static func clampPull(_ v: Double) -> Double { Swift.max(-maxPull, Swift.min(maxPull, v)) }

    /// one step (`step` seconds) of your own runner
    public static func stepBody(_ L: Level, _ me: Body, _ input: Input, _ other: Other?, open: Bool, env: Env, rules: Rules) -> StepOut {
        var c = me
        let dt = step
        let t0 = env.t - dt
        let over = env.over
        var jumped = false, reeled = false, landed = false, sprang = false, head = false
        var stomp = -1, bump = -1
        let wasGround = c.g
        // a gate shutting on you doesn't trap you
        let gateOpen = open || inGate(L, c.x, c.y, over)
        let rope = other != nil && c.fly <= 0 ? rules.rope : 0
        var launched = false
        if c.fly > 0 { c.fly = Swift.max(0, c.fly - dt) }

        // riding a moving ledge, or someone's head: it carries you
        var rideX = 0.0
        if c.g && c.on >= 0 && c.on < L.movers.count {
            let m = L.movers[c.on]
            let a = moverAt(m, t0), b = moverAt(m, env.t)
            rideX = b.x - a.x
            c.y += b.y - a.y
        } else if c.g && c.on == Platform.head {
            // (riding them up into a ceiling: you slide off instead)
            if let o = other, rules.heads == .stand, across(c.x, o.x, cw), !boxHits(L, c.x, o.y - ch, gateOpen, over) {
                rideX = o.x - c.rx
                c.y = o.y - ch
                c.rx = o.x
            } else {
                c.g = false
                c.on = -1
            }
        }

        c.coy = c.g ? coyote : Swift.max(0, c.coy - dt)
        c.buf = input.jump ? buffer : Swift.max(0, c.buf - dt)

        // running
        if input.dir != 0 { c.f = input.dir > 0 ? 1 : -1 }
        if input.dir == 0 && c.g { c.vx = toward(c.vx, 0, stop * dt) }
        else if c.fly > 0 { c.vx = toward(c.vx, Double(input.dir) * run, 120 * dt) }
        else { c.vx = toward(c.vx, Double(input.dir) * run, (c.g ? accel : airAccel) * dt) }

        // jumping, or climbing the thread you're hanging from
        if c.buf > 0 {
            if c.coy > 0 {
                c.vy = -jumpV
                c.buf = 0
                c.coy = 0
                c.g = false
                c.on = -1
                jumped = true
            } else if let o = other, hanging(c, o, rope: rope) {
                c.reel = Swift.min(rope - 8, c.reel + reelStep)
                c.vy = Swift.min(c.vy, -reelHop)
                c.buf = 0
                jumped = true
                reeled = true
            }
        }
        let t: Strand? = other.flatMap { o in rope > 0 ? thread(c.x, c.y, o, len: rope - c.reel) : nil }

        c.vy = Swift.min(maxFall * (L.gravity < 1 ? L.gravity : 1), c.vy + gravity * L.gravity * dt)

        // the wind, the steam and the moving floors
        var blown = 0.0
        for z in L.zones where c.fly <= 0 && z.holds(c.x + cw / 2, c.y + ch / 2) {
            let p = z.power(env.t)
            if p <= 0 { continue }
            if z.kind != .belt || c.g { blown += z.push * p * dt }
            if z.lift > 0 { c.vy = toward(c.vy, -z.lift, 2600 * p * dt); if c.vy < 0 { c.g = false; c.on = -1 } }
        }

        // the rocket: with both of you on its deck the fuse burns (and once it's lit it goes)
        if !L.rockets.isEmpty {
            if let i = deckUnder(L, Other(x: c.x, y: c.y, g: c.g)) {
                if c.fuse > 0.15 || (other.flatMap { deckUnder(L, $0) } == i) { c.fuse += dt } else { c.fuse = 0 }
                if c.fuse >= fuse {
                    let k = L.rockets[i]
                    c.fuse = 0; c.fly = k.fly; c.vx = k.vx; c.vy = -k.vy; c.g = false; c.on = -1; c.coy = 0; launched = true
                }
            } else { c.fuse = 0 }
        }

        // the thread
        var px = 0.0, py = 0.0
        if let o = other, let t, t.excess > 0 {
            // who gives: whoever's in the air hangs from whoever's standing; both in the air, half each
            let share: Double = wasGround && !o.g ? 0 : (!wasGround && o.g ? 1 : 0.5)
            px = -t.nx * t.excess * share
            py = -t.ny * t.excess * share
            // both standing: it only stops you walking further apart
            if wasGround && o.g { py = 0 }
            if share > 0 {
                let vr = c.vx * t.nx + c.vy * t.ny
                if vr > 0 {
                    c.vx -= t.nx * vr * share
                    c.vy -= t.ny * vr * share
                }
            }
            // holding someone up: you're pulled towards the edge, unless you walk away
            if wasGround && !o.g && o.y > c.y {
                let towards = t.nx > 0 ? -1 : 1
                if input.dir != -towards { px += Double(towards) * drag * dt }
            }
            px = clampPull(px)
            py = clampPull(py)
        }

        // sideways
        let dx = c.vx * dt + px + rideX + blown
        if dx != 0 {
            let nx = c.x + dx
            let r0 = cell(c.y), r1 = cell(c.y + ch - eps)
            if dx > 0 {
                let col = cell(nx + cw - eps)
                var hit = false
                for r in r0...r1 where blocks(L.at(col, r, over), gateOpen) { hit = true }
                if hit {
                    c.x = Double(col) * tile - cw
                    c.vx = 0
                } else { c.x = nx }
            } else {
                let col = cell(nx)
                var hit = false
                for r in r0...r1 where blocks(L.at(col, r, over), gateOpen) { hit = true }
                if hit {
                    c.x = Double(col + 1) * tile
                    c.vx = 0
                } else { c.x = nx }
            }
        }

        // up and down
        let dy = c.vy * dt + py
        let c0 = cell(c.x), c1 = cell(c.x + cw - eps)
        var stand: [Int] = []
        if dy > 0 {
            let oldFeet = c.y + ch
            let ny = c.y + dy
            let row = cell(ny + ch - eps)
            var land = false, spring_ = false
            for col in c0...c1 {
                let tile_ = L.at(col, row, over)
                if blocks(tile_, gateOpen) || (landable(tile_, tileKey(col, row), env) && oldFeet <= Double(row) * tile + eps) {
                    land = true
                    if tile_ == spring { spring_ = true }
                    if tile_ == crumble || tile_ == dropAway || tile_ == invisible { stand.append(tileKey(col, row)) }
                }
            }
            // whatever you'd meet first: the tiles, a moving ledge, a critter's back, someone's head
            var what = land ? 0 : -1
            var top = land ? Double(row) * tile : .infinity
            var mover = -1
            for (i, m) in L.movers.enumerated() {
                let b = moverAt(m, env.t), a = moverAt(m, t0)
                if c.x + cw <= b.x + eps || c.x >= b.x + m.w - eps { continue }
                if oldFeet <= Swift.max(a.y, b.y) + eps && ny + ch >= b.y && b.y < top {
                    top = b.y
                    mover = i
                    what = 1
                }
            }
            for (i, k) in L.critters.enumerated() where !env.stomped.contains(i) {
                let p = critterAt(k, env.t)
                if !across(c.x, p.x, kw) { continue }
                if oldFeet <= p.y + 3 && ny + ch >= p.y && p.y < top {
                    top = p.y
                    stomp = i
                    what = 2
                }
            }
            if let o = other, rules.heads != .none, across(c.x, o.x, cw), oldFeet <= o.y + 2, ny + ch >= o.y, o.y < top {
                top = o.y
                what = 3
            }
            if what != 2 { stomp = -1 }
            if what == 1 {
                c.y = top - ch
                if !wasGround { landed = true }
                c.vy = 0
                c.g = true
                c.reel = 0
                c.on = mover
            } else if what == 2 || (what == 3 && rules.heads == .bounce) {
                // (never lifted up past where you were: under a low ceiling that would put you in it)
                c.y = Swift.max(c.y, top - ch)
                c.vy = -bounceV
                c.g = false
                c.on = -1
                head = what == 3
                sprang = true
            } else if what == 3 {
                c.y = Swift.max(c.y, top - ch)
                if !wasGround { landed = true }
                c.vy = 0
                c.g = true
                c.reel = 0
                c.on = Platform.head
                c.rx = other?.x ?? 0
                head = true
            } else if what == 0 {
                c.y = Double(row) * tile - ch
                c.on = -1
                if spring_ {
                    c.vy = -springV
                    c.g = false
                    sprang = true
                } else {
                    if !wasGround { landed = true }
                    c.vy = 0
                    c.g = true
                    c.reel = 0
                }
            } else {
                c.y = ny
                c.g = false
                c.on = -1
            }
            if what != 0 { stand = [] }
        } else if dy < 0 {
            let ny = c.y + dy
            let row = cell(ny)
            var hit = false
            // (a hidden block stops you only from below: that's how it's found)
            for col in c0...c1 {
                let t = L.at(col, row, over)
                if blocks(t, gateOpen) || t == hidden { hit = true }
            }
            if hit {
                c.y = Double(row + 1) * tile
                c.vy = 0
                // the block over your middle takes the bump (or, if that one doesn't care, the other one)
                let mid = cell(c.x + cw / 2)
                if bumpable(L.at(mid, row, over)) { bump = tileKey(mid, row) }
                else {
                    for col in c0...c1 where bump < 0 && bumpable(L.at(col, row, over)) { bump = tileKey(col, row) }
                }
            } else { c.y = ny }
            c.g = false
            c.on = -1
        }

        // spikes, critters, the bottom line, the door
        let under = c.y + ch / 2 > env.bottom
        var hurt = under || c.y > Double(L.height) * tile + 24
        let hr0 = cell(c.y + 1), hr1 = cell(c.y + ch - 1)
        let hc0 = cell(c.x + 1), hc1 = cell(c.x + cw - 1)
        if !hurt && hr0 <= hr1 && hc0 <= hc1 {
            outer: for r in hr0...hr1 {
                for col in hc0...hc1 where L.at(col, r, over) == spikes {
                    // the spikes fill the bottom half of their tile
                    if c.y + ch - 1 > Double(r) * tile + 4 && c.x + cw - 1 > Double(col) * tile + 1 && c.x + 1 < Double(col + 1) * tile - 1 {
                        hurt = true
                        break outer
                    }
                }
            }
        }
        if !hurt {
            for z in L.hazards {
                if let p = z.at(env.t), c.x + cw - 1 > p.x, c.x + 1 < p.x + z.w, c.y + ch - 1 > p.y, c.y + 1 < p.y + z.h { hurt = true; break }
            }
        }
        if !hurt {
            for (i, k) in L.critters.enumerated() where i != stomp && !env.stomped.contains(i) {
                let p = critterAt(k, env.t)
                if across(c.x, p.x, kw) && c.y + ch > p.y + 2 && c.y < p.y + kh - 1 {
                    hurt = true
                    break
                }
            }
        }
        let mx = c.x + cw / 2, my = c.y + ch / 2
        let door_ = mx >= L.door.x0 && mx < L.door.x1 && my >= L.door.y0 && my < L.door.y1
        return StepOut(c: c, hurt: hurt, under: under, door: door_, star: itemAt(L.stars, c.x, c.y), coin: itemAt(L.coins, c.x, c.y),
                       bump: bump, stomp: stomp, head: head, stand: stand, jumped: jumped, reeled: reeled, landed: landed, sprang: sprang, launched: launched)
    }
}
