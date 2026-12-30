import Foundation

/*
 * Midnight Snack (Pac-Man, in the dark, for two): a house at midnight, a snack along every hallway, and things
 * in the dark that come after you. You each carry a lantern: its beam goes down the hallway you're facing, and
 * whatever's caught in it freezes. Behind you, though, it's dark. Stand close together and your two lanterns make
 * one big glow all round you, where nothing can touch you; but you'll only clear the house by splitting up. Warm
 * milk (the big ones in the corners) makes both lanterns flare for a few seconds. Three hearts a house between you:
 * get caught and you drop one and go back to the door. Five houses; the first two are free.
 *
 * Each of you runs round on your own screen and says where you are about fifteen times a second; what you eat,
 * and when you're caught, you say too. Whoever sent the invitation keeps the game (the host): the house, the snacks
 * left, the hearts, and the things in the dark, which it moves.
 */

public struct Snack: LiveRules {
    public static let cols = 15
    public static let rows = 17
    /// hallway squares a second: yours, and theirs at the first house
    public static let speed: Double = 4.6
    /// how far the beam reaches, and the glow round you both when you're together
    public static let beam = 6
    public static let together: Double = 2.6
    public static let glow: Double = 3.4
    /// warm milk: how long the lanterns flare, and how far
    public static let flareMs: Double = 6000
    public static let flareGlow: Double = 2.6
    public static let hearts = 3
    /// after you're caught, nothing can catch you again for this long
    public static let safeMs: Double = 2200
    public static let clearMs: Double = 3500
    public static let freeHouses = 2

    public let plus: Bool
    public let startHouse: Int
    public init(plus: Bool = true, start: Int = 0) {
        self.plus = plus
        startHouse = max(0, start)
    }

    /* ---------- the houses ---------- */

    public struct House: Sendable {
        public let index: Int
        public let name: String
        public let walls: [Bool]
        /// every snack's square (its number is its place in here), and which are warm milk
        public let snacks: [Int]
        public let milk: Set<Int>
        public let starts: [Side: Int]
        public let homes: [Int]
        /// things in the dark, and how fast they go
        public let chasers: Int
        public let chaserSpeed: Double

        public func wall(_ c: Int, _ r: Int) -> Bool { c < 0 || r < 0 || c >= Snack.cols || r >= Snack.rows || walls[r * Snack.cols + c] }
    }

    static let layouts: [(name: String, rows: [String])] = [
        ("The kitchen", ["###############", "#o....#.#....o#", "#.###.#.#.###.#", "#.............#", "#.#.###.###.#.#", "#.#...#.#...#.#", "#.###.#.#.###.#", "#......c......#", "###.#.#c#.#.###", "#...#..c..#...#", "#.#####.#####.#", "#.............#", "#.###.###.###.#", "#...#.....#...#", "###.#.#.#.#.###", "#o....#A#B...o#", "###############"]),
        ("The living room", ["###############", "#.....o.o.....#", "#.###.#.#.###.#", "#.#.........#.#", "#.#.##.#.##.#.#", "#......#......#", "##.###.c.###.##", "#...#.ccc.#...#", "#.#.#.###.#.#.#", "#.#.........#.#", "#.###.#.#.###.#", "#o....#.#....o#", "####.##.##.####", "#.............#", "#.##.#.#.#.##.#", "#....#A.B#....#", "###############"]),
        ("The attic", ["###############", "#o...........o#", "#.#.#######.#.#", "#.#....#....#.#", "#.####.#.####.#", "#......c......#", "###.##.#.##.###", "#...#.ccc.#...#", "#.#.#.###.#.#.#", "#.#...#.#...#.#", "#.###.#.#.###.#", "#.............#", "#.#.###.###.#.#", "#o#...#.#...#o#", "#.###.#.#.###.#", "#.....#A#B....#", "###############"]),
    ]
    /// the five houses: the three layouts, then the first two again, darker and busier
    static let plan: [(layout: Int, chasers: Int, speed: Double)] = [(0, 2, 2.6), (1, 3, 2.8), (2, 3, 3.1), (0, 4, 3.4), (1, 4, 3.6)]
    static let names = ["The kitchen", "The living room", "The attic", "The kitchen, later", "The living room, later"]
    public static var houseCount: Int { plan.count }

    public static func house(_ i: Int) -> House {
        let k = max(0, min(houseCount - 1, i))
        let p = plan[k]
        let rows = layouts[p.layout].rows
        var walls: [Bool] = [], snacks: [Int] = [], milk = Set<Int>(), starts: [Side: Int] = [:], homes: [Int] = []
        for (r, line) in rows.enumerated() {
            for (c, ch) in line.enumerated() {
                let at = r * cols + c
                walls.append(ch == "#")
                switch ch {
                case ".": snacks.append(at)
                case "o":
                    milk.insert(snacks.count)
                    snacks.append(at)
                case "A": starts[.a] = at
                case "B": starts[.b] = at
                case "c": homes.append(at)
                default: break
                }
            }
        }
        return House(index: k, name: names[k], walls: walls, snacks: snacks, milk: milk, starts: starts, homes: homes, chasers: p.chasers, chaserSpeed: p.speed)
    }

    /* ---------- moving about ---------- */

    /// right, down, left, up (in squares)
    public static let dirs: [(dx: Int, dy: Int)] = [(1, 0), (0, 1), (-1, 0), (0, -1)]

    public struct Body: Equatable, Sendable {
        /// your middle, in squares (a square's middle is at .5)
        public var x: Double
        public var y: Double
        /// the way you're going (-1: stopped), and the way you're facing (your lantern)
        public var d: Int
        public var face: Int
        public init(x: Double, y: Double, d: Int = -1, face: Int = 3) {
            self.x = x
            self.y = y
            self.d = d
            self.face = face
        }
        public var col: Int { Int(x.rounded(.down)) }
        public var row: Int { Int(y.rounded(.down)) }
    }

    public static func spawn(_ H: House, _ seat: Side) -> Body {
        let at = H.starts[seat] ?? 0
        return Body(x: Double(at % cols) + 0.5, y: Double(at / cols) + 0.5, d: -1, face: 3)
    }

    /// one step of moving: turn when you're at a square's middle and the way you want is open; stop at walls
    public static func step(_ H: House, _ b: Body, want: Int, dt: Double, speed: Double = Snack.speed) -> Body {
        var n = b
        var left = speed * dt
        var guardN = 0
        while left > 1e-6 && guardN < 8 {
            guardN += 1
            let cx = Double(n.col) + 0.5, cy = Double(n.row) + 0.5
            let atMid = abs(n.x - cx) < 1e-6 && abs(n.y - cy) < 1e-6
            if atMid {
                if want >= 0, !H.wall(n.col + dirs[want].dx, n.row + dirs[want].dy) { n.d = want }
                if n.d >= 0, H.wall(n.col + dirs[n.d].dx, n.row + dirs[n.d].dy) { n.d = -1 }
                if n.d < 0 { break }
                n.face = n.d
                // move toward the next square's middle
                let go = min(left, 1)
                n.x += Double(dirs[n.d].dx) * go
                n.y += Double(dirs[n.d].dy) * go
                left -= go
                n.x = snap(n.x)
                n.y = snap(n.y)
                continue
            }
            // between two middles: turning back is allowed any time
            if want >= 0, n.d >= 0, want == (n.d + 2) % 4 { n.d = want; n.face = want }
            if n.d < 0 { n.x = cx; n.y = cy; continue }
            // distance to the middle we're heading for
            let dx = Double(dirs[n.d].dx), dy = Double(dirs[n.d].dy)
            let targetX = dx > 0 ? (n.x < cx ? cx : cx + 1) : dx < 0 ? (n.x > cx ? cx : cx - 1) : n.x
            let targetY = dy > 0 ? (n.y < cy ? cy : cy + 1) : dy < 0 ? (n.y > cy ? cy : cy - 1) : n.y
            let dist = abs(targetX - n.x) + abs(targetY - n.y)
            let go = min(left, dist)
            n.x += dx * go
            n.y += dy * go
            left -= go
            n.x = snap(n.x)
            n.y = snap(n.y)
            n.face = n.d
        }
        return n
    }

    static func snap(_ v: Double) -> Double {
        let r = (v - 0.5).rounded() + 0.5
        return abs(v - r) < 1e-6 ? r : v
    }

    /// the squares your lantern lights: down the hallway you're facing, until a wall
    public static func beamSquares(_ H: House, _ b: Body, reach: Int = Snack.beam) -> [Int] {
        var out = [b.row * cols + b.col]
        let d = dirs[max(0, b.face)]
        var c = b.col, r = b.row
        for _ in 0..<reach {
            c += d.dx
            r += d.dy
            if H.wall(c, r) { break }
            out.append(r * cols + c)
        }
        return out
    }

    /// whether something at (x, y) is held still: in a beam, in the glow round you both, or in a flare
    public static func frozen(_ H: House, _ x: Double, _ y: Double, people: [Body], flare: Bool) -> Bool {
        let sq = Int(y.rounded(.down)) * cols + Int(x.rounded(.down))
        for p in people where beamSquares(H, p).contains(sq) { return true }
        if people.count == 2, close(people[0], people[1]) {
            let mx = (people[0].x + people[1].x) / 2, my = (people[0].y + people[1].y) / 2
            if hypot(x - mx, y - my) <= glow { return true }
        }
        if flare { for p in people where hypot(x - p.x, y - p.y) <= flareGlow { return true } }
        return false
    }

    /// the two of you close enough for one big glow
    public static func close(_ a: Body, _ b: Body) -> Bool { hypot(a.x - b.x, a.y - b.y) <= together }

    /* ---------- the game ---------- */

    public struct Pos: Equatable, Sendable {
        public var b: Body
        public var tries: Int
        public init(_ b: Body, tries: Int) {
            self.b = b
            self.tries = tries
        }
        public init?(_ v: Any?) {
            guard let d = v as? Doc, let x = d.num("x"), let y = d.num("y") else { return nil }
            b = Body(x: x, y: y, d: d.int("d") ?? -1, face: d.int("f") ?? 3)
            tries = d.int("t") ?? 0
        }
        public var doc: Doc { ["x": (b.x * 100).rounded() / 100, "y": (b.y * 100).rounded() / 100, "d": b.d, "f": b.face, "t": tries] }
    }

    public struct Chaser: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var d: Int
        public var still: Bool
        public init(x: Double, y: Double, d: Int, still: Bool) {
            self.x = x
            self.y = y
            self.d = d
            self.still = still
        }
        init?(_ v: Any?) {
            guard let e = v as? Doc, let x = e.num("x"), let y = e.num("y") else { return nil }
            self.x = x
            self.y = y
            d = e.int("d") ?? 0
            still = e.bool("s")
        }
        /// (never a list: `chasers` is one already, and Firestore closes the app over a list inside a list)
        var doc: Doc { ["x": (x * 100).rounded() / 100, "y": (y * 100).rounded() / 100, "d": d, "s": still] }
    }

    public struct State: LiveValue, Equatable {
        public var house: Int
        public var from: Int
        /// "play", "clear", "rest", "top", "locked" or "out" (no hearts left)
        public var phase: String
        public var phaseAt: Double
        /// when this house's things woke up (the host's clock)
        public var houseAt: Double
        public var tries: Int
        public var at: [Side: Pos]
        public var chasers: [Chaser]
        public var eaten: [Int]
        public var hearts: Int
        public var flareUntil: Double
        /// nothing can catch each of you until (the host's clock)
        public var safe: [Side: Double]
        /// how many times each of you has been caught this house (so each catch counts once)
        public var caught: [Side: Int]
        public var clears: Int
        public var plus: Bool

        public init?(_ d: Doc) {
            guard let house = d.int("house"), let phase = d.str("phase") else { return nil }
            self.house = house
            from = d.int("from") ?? house
            self.phase = phase
            phaseAt = d.num("phaseAt") ?? 0
            houseAt = d.num("houseAt") ?? phaseAt
            tries = d.int("tries") ?? 0
            let a = d.map("at")
            var at: [Side: Pos] = [:]
            if let p = Pos(a["a"]) { at[.a] = p }
            if let p = Pos(a["b"]) { at[.b] = p }
            self.at = at
            chasers = d.list("chasers").compactMap { Chaser($0) }
            eaten = d.list("eaten").compactMap { ($0 as? NSNumber)?.intValue }
            hearts = d.int("hearts") ?? Snack.hearts
            flareUntil = d.num("flare") ?? 0
            let sf = d.map("safe"), cg = d.map("caught")
            safe = [.a: sf.num("a") ?? 0, .b: sf.num("b") ?? 0]
            caught = [.a: cg.int("a") ?? 0, .b: cg.int("b") ?? 0]
            clears = d.int("clears") ?? 0
            plus = d.bool("plus")
        }

        init(house: Int, plus: Bool, now: Double) {
            self.house = house
            from = house
            phase = "play"
            phaseAt = now
            houseAt = now + Play.countdownMs
            tries = 0
            at = [:]
            chasers = []
            eaten = []
            hearts = Snack.hearts
            flareUntil = 0
            safe = [.a: 0, .b: 0]
            caught = [.a: 0, .b: 0]
            clears = 0
            self.plus = plus
            wake()
        }

        /// the house's things, at home
        mutating func wake() {
            let H = Snack.house(house)
            chasers = (0..<H.chasers).map { i in
                let at = H.homes[i % H.homes.count]
                return Chaser(x: Double(at % Snack.cols) + 0.5, y: Double(at / Snack.cols) + 0.5, d: i % 4, still: false)
            }
        }

        public var doc: Doc {
            ["house": house, "from": from, "phase": phase, "phaseAt": phaseAt, "houseAt": houseAt, "tries": tries,
             "at": ["a": at[.a]?.doc ?? NSNull(), "b": at[.b]?.doc ?? NSNull()] as Doc,
             "chasers": chasers.map(\.doc), "eaten": eaten, "hearts": hearts, "flare": flareUntil,
             "safe": ["a": safe[.a] ?? 0, "b": safe[.b] ?? 0] as Doc, "caught": ["a": caught[.a] ?? 0, "b": caught[.b] ?? 0] as Doc,
             "clears": clears, "plus": plus]
        }

        public var reached: Int { min(Snack.houseCount, house + (phase == "play" || phase == "out" ? 0 : 1)) }
        public var line: String {
            if phase == "top" { return "cleared every house" }
            return clears == 0 ? "got a few snacks in" : "cleared \(clears) \(clears == 1 ? "house" : "houses") together"
        }
        public func flaring(_ now: Double) -> Bool { now < flareUntil }
    }

    public enum Act: LiveValue, Equatable {
        case pos(Pos)
        case eat(Int, tries: Int)
        case caught(count: Int, tries: Int)
        case rest

        public init?(_ d: Doc) {
            switch d.str("k") {
            case "pos": guard let p = Pos(d["p"]) else { return nil }; self = .pos(p)
            case "eat": self = .eat(d.int("i") ?? -1, tries: d.int("t") ?? 0)
            case "caught": self = .caught(count: d.int("n") ?? 0, tries: d.int("t") ?? 0)
            case "rest": self = .rest
            default: return nil
            }
        }

        public var doc: Doc {
            switch self {
            case .pos(let p): return ["k": "pos", "p": p.doc]
            case .eat(let i, let t): return ["k": "eat", "i": i, "t": t]
            case .caught(let n, let t): return ["k": "caught", "n": n, "t": t]
            case .rest: return ["k": "rest"]
            }
        }
    }

    public func initial(_ rng: @escaping Random, now: Double) -> State { State(house: startHouse, plus: plus, now: now) }

    public func act(_ s: State, _ seat: Side, _ a: Act, now: Double) -> State? {
        var n = s
        switch a {
        case .pos(let p):
            guard s.phase == "play", p.tries == s.tries else { return nil }
            n.at[seat] = p
        case .eat(let i, let t):
            let H = Self.house(s.house)
            guard s.phase == "play", t == s.tries, i >= 0, i < H.snacks.count, !s.eaten.contains(i) else { return nil }
            n.eaten.append(i)
            if H.milk.contains(i) { n.flareUntil = now + Self.flareMs }
            if n.eaten.count >= H.snacks.count {
                n.phase = "clear"
                n.phaseAt = now
                n.clears += 1
            }
        case .caught(let count, let t):
            // (each catch once: `count` is how many times you'd been caught before this one)
            guard s.phase == "play", t == s.tries, count == (s.caught[seat] ?? 0), now >= (s.safe[seat] ?? 0) else { return nil }
            n.caught[seat] = count + 1
            n.safe[seat] = now + Self.safeMs
            n.hearts -= 1
            if n.hearts <= 0 {
                n.phase = "out"
                n.phaseAt = now
            }
        case .rest:
            guard s.phase == "clear" else { return nil }
            n.phase = "rest"
            n.phaseAt = now
        }
        return n
    }

    /// the things in the dark: each heads for whichever of you is nearer (along the hallways), unless it's held still
    public func tick(_ s: State, now: Double) -> State? {
        if s.phase == "clear" {
            guard now - s.phaseAt >= Self.clearMs else { return nil }
            var n = s
            let next = s.house + 1
            if next >= Self.houseCount {
                n.phase = "top"
            } else if next >= Self.freeHouses && !s.plus {
                n.phase = "locked"
            } else {
                n.house = next
                n.phase = "play"
                n.houseAt = now + 800
                n.tries += 1
                n.at = [:]
                n.eaten = []
                n.hearts = Self.hearts
                n.flareUntil = 0
                n.safe = [.a: 0, .b: 0]
                n.caught = [.a: 0, .b: 0]
                n.wake()
            }
            n.phaseAt = now
            return n
        }
        guard s.phase == "play", now >= s.houseAt else { return nil }
        let H = Self.house(s.house)
        let people: [Body] = [Side.a, Side.b].compactMap { side in s.at[side].flatMap { $0.tries == s.tries ? $0.b : nil } ?? Self.spawn(H, side) }
        let flare = s.flaring(now)
        let dist = Self.distances(H, from: people)
        var n = s
        let dt = tickMs / 1000
        for i in n.chasers.indices {
            var c = n.chasers[i]
            c.still = Self.frozen(H, c.x, c.y, people: people, flare: flare)
            if !c.still {
                // (they wake slowly: the first couple of seconds they only shuffle)
                let wake = min(1, max(0.25, (now - s.houseAt) / 3000))
                c = Self.chase(H, c, dist: dist, dt: dt, speed: H.chaserSpeed * wake, seed: i &+ Int(now / 1000))
            }
            n.chasers[i] = c
        }
        return n
    }

    /// how far every square is from the nearer of you, along the hallways
    static func distances(_ H: House, from people: [Body]) -> [Int] {
        var d = [Int](repeating: Int.max, count: cols * rows)
        var q: [Int] = []
        for p in people {
            let at = p.row * cols + p.col
            if at >= 0, at < d.count { d[at] = 0; q.append(at) }
        }
        var head = 0
        while head < q.count {
            let at = q[head]
            head += 1
            let c = at % cols, r = at / cols
            for dir in dirs where !H.wall(c + dir.dx, r + dir.dy) {
                let nx = (r + dir.dy) * cols + c + dir.dx
                if d[nx] == Int.max {
                    d[nx] = d[at] + 1
                    q.append(nx)
                }
            }
        }
        return d
    }

    static func chase(_ H: House, _ c: Chaser, dist: [Int], dt: Double, speed: Double, seed: Int) -> Chaser {
        var n = c
        var left = speed * dt
        var guardN = 0
        while left > 1e-6 && guardN < 6 {
            guardN += 1
            let col = Int(n.x.rounded(.down)), row = Int(n.y.rounded(.down))
            let cx = Double(col) + 0.5, cy = Double(row) + 0.5
            if abs(n.x - cx) < 1e-6 && abs(n.y - cy) < 1e-6 {
                // at a square's middle: the way that gets closer (not straight back, unless it's a dead end)
                var best = -1, bestD = Int.max
                for k in 0..<4 {
                    let dir = (n.d + k) % 4
                    if dir == (n.d + 2) % 4 { continue }
                    let tc = col + dirs[dir].dx, tr = row + dirs[dir].dy
                    if H.wall(tc, tr) { continue }
                    var dd = dist[tr * cols + tc]
                    // now and then a wrong turn, so they don't all move as one
                    if Halfway.h(seed, tr * cols + tc) < 0.12 { dd = dd == Int.max ? dd : dd + 3 }
                    if dd < bestD { bestD = dd; best = dir }
                }
                if best < 0 { best = (n.d + 2) % 4 }
                n.d = best
            }
            let dx = Double(dirs[n.d].dx), dy = Double(dirs[n.d].dy)
            let tx = dx > 0 ? (n.x < cx ? cx : cx + 1) : dx < 0 ? (n.x > cx ? cx : cx - 1) : n.x
            let ty = dy > 0 ? (n.y < cy ? cy : cy + 1) : dy < 0 ? (n.y > cy ? cy : cy - 1) : n.y
            let go = min(left, abs(tx - n.x) + abs(ty - n.y))
            if go <= 1e-9 { break }
            n.x = snap(n.x + dx * go)
            n.y = snap(n.y + dy * go)
            left -= go
        }
        return n
    }

    public var tickMs: Double { 50 }
    public var continuous: Bool { true }

    /// whether something in the dark has you (and isn't held still)
    public static func caughtBy(_ chasers: [Chaser], _ me: Body) -> Bool {
        chasers.contains { !$0.still && hypot($0.x - me.x, $0.y - me.y) < 0.62 }
    }

    public func result(_ s: State) -> LiveResult? {
        guard ["rest", "top", "locked", "out"].contains(s.phase) else { return nil }
        return LiveResult(winner: "draw", line: s.line, score: [.a: s.reached, .b: s.reached])
    }

    /// the demo room's partner: off after the nearest snack
    public func bot(_ s: State, _ seat: Side, now: Double) -> Act? {
        guard s.phase == "play", now >= s.houseAt else { return nil }
        let H = Self.house(s.house)
        let me = s.at[seat].flatMap { $0.tries == s.tries ? $0.b : nil } ?? Self.spawn(H, seat)
        let at = me.row * Self.cols + me.col
        // standing on one: eat it
        if let i = H.snacks.firstIndex(of: at), !s.eaten.contains(i), abs(me.x - Double(me.col) - 0.5) < 0.3, abs(me.y - Double(me.row) - 0.5) < 0.3 {
            return .eat(i, tries: s.tries)
        }
        if Self.caughtBy(s.chasers, me), now >= (s.safe[seat] ?? 0) { return .caught(count: s.caught[seat] ?? 0, tries: s.tries) }
        // the way to the nearest snack left
        let left = H.snacks.enumerated().filter { !s.eaten.contains($0.offset) }.map(\.element)
        let d = Self.distances(H, from: left.map { Body(x: Double($0 % Self.cols) + 0.5, y: Double($0 / Self.cols) + 0.5) })
        var want = -1, best = Int.max
        for k in 0..<4 {
            let c = me.col + Self.dirs[k].dx, r = me.row + Self.dirs[k].dy
            if H.wall(c, r) { continue }
            if d[r * Self.cols + c] < best { best = d[r * Self.cols + c]; want = k }
        }
        let n = Self.step(H, me, want: want, dt: botMs / 1000, speed: Self.speed * 0.8)
        return .pos(Pos(n, tries: s.tries))
    }

    public var botMs: Double { 90 }
    public func phase(_ s: State) -> String { "\(s.phase):\(s.house):\(s.tries):\(s.hearts):\(s.eaten.count)" }
}
