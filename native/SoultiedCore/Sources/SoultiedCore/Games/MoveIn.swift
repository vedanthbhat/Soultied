import Foundation

/*
 * Moving In (Tetris, for two): one well, twelve squares wide, and two pieces falling at once, one each, both of you
 * fitting furniture into your new place. Fill a row right across and it clears; every four rows you clear builds a
 * floor of your home, drawn beside the well, and makes things fall a little faster. Every second floor it's moving
 * day: your own pieces wait while a big piano comes down that you carry together (either of you can slide it, and it
 * only turns when you both press turn). Stack up to the top and that's as far as you got. The first three floors are
 * free; Plus builds as high as you can go.
 *
 * Each of you moves your own piece on your own screen (bumping into your person's as they last said it was) and
 * says where it is; when it lands, you say where. Whoever sent the invitation keeps the game (the host): the well,
 * the rows and floors, the piano, and which piece each of you is on.
 */

public struct MoveIn: LiveRules {
    public static let cols = 12
    public static let rows = 20
    public static let linesPerFloor = 4
    /// moving day comes every this many floors
    public static let movingEvery = 2
    public static let freeFloors = 3
    /// how long a piece rests on something before it lands for good
    public static let lockMs: Double = 450
    /// the piano: how long you have to both press turn
    public static let bothMs: Double = 900

    public let plus: Bool
    public init(plus: Bool = true) { self.plus = plus }

    /* ---------- the furniture ---------- */

    public enum Kind: Int, CaseIterable, Sendable {
        case sofa = 1, bed, table, plant, shelf, wardrobe, lamp, piano
        public var name: String {
            switch self {
            case .sofa: return "sofa"
            case .bed: return "bed"
            case .table: return "table"
            case .plant: return "plant stand"
            case .shelf: return "shelf"
            case .wardrobe: return "wardrobe"
            case .lamp: return "lamp"
            case .piano: return "piano"
            }
        }
    }

    /// each piece's squares in its first turn (column, row); turning goes round them
    static let shapes: [Kind: [(Int, Int)]] = [
        .sofa: [(0, 1), (1, 1), (2, 1), (3, 1)],
        .bed: [(0, 0), (1, 0), (0, 1), (1, 1)],
        .table: [(0, 1), (1, 1), (2, 1), (1, 0)],
        .plant: [(1, 0), (2, 0), (0, 1), (1, 1)],
        .shelf: [(0, 0), (1, 0), (1, 1), (2, 1)],
        .wardrobe: [(0, 0), (0, 1), (1, 1), (2, 1)],
        .lamp: [(2, 0), (0, 1), (1, 1), (2, 1)],
        .piano: [(0, 0), (1, 0), (2, 0), (0, 1), (2, 1)],
    ]
    /// the box each piece turns in
    static func box(_ k: Kind) -> Int { k == .sofa ? 4 : k == .bed ? 2 : 3 }

    /// a piece's squares, turned `rot` quarter-turns clockwise, at (x, y)
    public static func cells(_ k: Kind, rot: Int, x: Int, y: Int) -> [(Int, Int)] {
        let n = box(k)
        return (shapes[k] ?? []).map { c, r in
            var cc = c, rr = r
            for _ in 0..<((rot % 4 + 4) % 4) { (cc, rr) = (n - 1 - rr, cc) }
            return (x + cc, y + rr)
        }
    }

    /// which piece someone's nth is: each of you gets the seven in a shuffled bag, bag after bag
    public static func piece(seed: Int, seat: Side, n: Int) -> Kind {
        let bag = n / 7
        let rng = seeded(seed &+ (seat == .a ? 17 : 9_001) &+ bag &* 7_919)
        var order: [Kind] = [.sofa, .bed, .table, .plant, .shelf, .wardrobe, .lamp]
        for i in stride(from: order.count - 1, to: 0, by: -1) {
            let j = Int(rng() * Double(i + 1))
            order.swapAt(i, j)
        }
        return order[n % 7]
    }

    /// where your pieces come in: your own side of the well
    public static func spawnX(_ seat: Side, _ k: Kind) -> Int { seat == .a ? 2 : cols - 2 - box(k) }

    /* ---------- a piece in the well ---------- */

    public struct Piece: Equatable, Sendable {
        public var kind: Kind
        public var rot: Int
        public var x: Int
        /// rows from the top (fractional while falling)
        public var y: Double
        /// which of yours it is
        public var n: Int

        public init(kind: Kind, rot: Int = 0, x: Int, y: Double = 0, n: Int) {
            self.kind = kind
            self.rot = rot
            self.x = x
            self.y = y
            self.n = n
        }

        public init?(_ v: Any?) {
            guard let d = v as? Doc, let k = d.int("k").flatMap(Kind.init), let x = d.int("x"), let n = d.int("n") else { return nil }
            kind = k
            rot = d.int("r") ?? 0
            self.x = x
            y = d.num("y") ?? 0
            self.n = n
        }

        public var doc: Doc { ["k": kind.rawValue, "r": rot, "x": x, "y": (y * 100).rounded() / 100, "n": n] }
        public var row: Int { Int(y.rounded(.down)) }
        public var squares: [(Int, Int)] { MoveIn.cells(kind, rot: rot, x: x, y: row) }
    }

    /// whether a piece fits: inside the well, on empty squares, and not on `others`
    public static func fits(_ board: [Int], _ cells: [(Int, Int)], others: Set<Int> = []) -> Bool {
        for (c, r) in cells {
            if c < 0 || c >= cols || r >= rows { return false }
            if r < 0 { continue }
            let i = r * cols + c
            if board[i] != 0 || others.contains(i) { return false }
        }
        return true
    }

    public static func keys(_ cells: [(Int, Int)]) -> Set<Int> {
        Set(cells.filter { $0.1 >= 0 && $0.0 >= 0 && $0.0 < cols && $0.1 < rows }.map { $0.1 * cols + $0.0 })
    }

    /// the well with a piece put down in it, full rows taken out: the new well and how many rows went
    public static func land(_ board: [Int], _ cells: [(Int, Int)], kind: Kind) -> (board: [Int], cleared: Int, top: Bool) {
        var b = board
        var top = false
        for (c, r) in cells where c >= 0 && c < cols && r < rows {
            if r < 0 { top = true; continue }
            if r == 0 { top = true }
            b[r * cols + c] = kind.rawValue
        }
        var kept: [[Int]] = []
        var cleared = 0
        for r in 0..<rows {
            let row = Array(b[(r * cols)..<((r + 1) * cols)])
            if row.allSatisfy({ $0 != 0 }) { cleared += 1 } else { kept.append(row) }
        }
        let empty = [[Int]](repeating: [Int](repeating: 0, count: cols), count: cleared)
        return ((empty + kept).flatMap { $0 }, cleared, top)
    }

    /* ---------- the game ---------- */

    public struct State: LiveValue, Equatable {
        public var board: [Int]
        public var seed: Int
        /// pieces each of you has put down (so your next is number `locks[you]`)
        public var locks: [Side: Int]
        /// where each of your pieces last was
        public var at: [Side: Piece]
        public var lines: Int
        public var floors: Int
        /// "play", "rest", "locked" (the next floor's Plus) or "out" (stacked to the top)
        public var phase: String
        public var phaseAt: Double
        /// moving day: "" (no), "wait" (your own pieces are landing), "carry" (the piano's coming down)
        public var moving: String
        public var movingAt: Double
        public var piano: Piece?
        /// when each of you last pressed turn on the piano
        public var turnAt: [Side: Double]
        public var pianos: Int
        public var plus: Bool
        /// the pieces each of you had landed when moving day was called
        public var waitFrom: [Side: Int]

        public init?(_ d: Doc) {
            guard let phase = d.str("phase") else { return nil }
            board = d.list("board").compactMap { ($0 as? NSNumber)?.intValue }
            if board.count != MoveIn.cols * MoveIn.rows { board = [Int](repeating: 0, count: MoveIn.cols * MoveIn.rows) }
            seed = d.int("seed") ?? 0
            let l = d.map("locks"), a = d.map("at"), t = d.map("turnAt"), w = d.map("waitFrom")
            locks = [.a: l.int("a") ?? 0, .b: l.int("b") ?? 0]
            var at: [Side: Piece] = [:]
            if let p = Piece(a["a"]) { at[.a] = p }
            if let p = Piece(a["b"]) { at[.b] = p }
            self.at = at
            lines = d.int("lines") ?? 0
            floors = d.int("floors") ?? 0
            self.phase = phase
            phaseAt = d.num("phaseAt") ?? 0
            moving = d.str("moving") ?? ""
            movingAt = d.num("movingAt") ?? 0
            piano = Piece(d["piano"])
            turnAt = [.a: t.num("a") ?? 0, .b: t.num("b") ?? 0]
            pianos = d.int("pianos") ?? 0
            plus = d.bool("plus")
            waitFrom = [.a: w.int("a") ?? 0, .b: w.int("b") ?? 0]
        }

        init(seed: Int, plus: Bool, now: Double) {
            board = [Int](repeating: 0, count: MoveIn.cols * MoveIn.rows)
            self.seed = seed
            locks = [.a: 0, .b: 0]
            at = [:]
            lines = 0
            floors = 0
            phase = "play"
            phaseAt = now + Play.countdownMs
            moving = ""
            movingAt = 0
            piano = nil
            turnAt = [.a: 0, .b: 0]
            pianos = 0
            self.plus = plus
            waitFrom = [.a: 0, .b: 0]
        }

        public var doc: Doc {
            ["board": board, "seed": seed, "locks": ["a": locks[.a] ?? 0, "b": locks[.b] ?? 0] as Doc,
             "at": ["a": at[.a]?.doc ?? NSNull(), "b": at[.b]?.doc ?? NSNull()] as Doc,
             "lines": lines, "floors": floors, "phase": phase, "phaseAt": phaseAt, "moving": moving, "movingAt": movingAt,
             "piano": piano?.doc ?? NSNull(), "turnAt": ["a": turnAt[.a] ?? 0, "b": turnAt[.b] ?? 0] as Doc, "pianos": pianos,
             "plus": plus, "waitFrom": ["a": waitFrom[.a] ?? 0, "b": waitFrom[.b] ?? 0] as Doc]
        }

        /// rows a second your piece falls on its own
        public var fall: Double { min(7, 1.1 + 0.32 * Double(floors)) }
        /// your next piece (nil while you're waiting for moving day)
        public func next(_ seat: Side) -> Kind { MoveIn.piece(seed: seed, seat: seat, n: locks[seat] ?? 0) }
        /// your own pieces wait (moving day)
        public var holding: Bool { moving != "" }
        public var line: String {
            floors == 0 ? "cleared \(lines) \(lines == 1 ? "row" : "rows")" : "built \(floors) \(floors == 1 ? "floor" : "floors") together"
        }
    }

    public enum Act: LiveValue, Equatable {
        case pos(Piece)
        /// your piece `n` landed here
        case land(Piece)
        /// the piano: slide it, ask to turn it, or bring it down a row
        case slide(Int)
        case turn
        case down

        public init?(_ d: Doc) {
            switch d.str("k") {
            case "pos": guard let p = Piece(d["p"]) else { return nil }; self = .pos(p)
            case "land": guard let p = Piece(d["p"]) else { return nil }; self = .land(p)
            case "slide": self = .slide(d.int("dx") ?? 0)
            case "turn": self = .turn
            case "down": self = .down
            default: return nil
            }
        }

        public var doc: Doc {
            switch self {
            case .pos(let p): return ["k": "pos", "p": p.doc]
            case .land(let p): return ["k": "land", "p": p.doc]
            case .slide(let dx): return ["k": "slide", "dx": dx]
            case .turn: return ["k": "turn"]
            case .down: return ["k": "down"]
            }
        }
    }

    public func initial(_ rng: @escaping Random, now: Double) -> State {
        State(seed: Int(rng() * 2_000_000_000), plus: plus, now: now)
    }

    /// what your person's piece is covering (so yours bumps into it)
    public static func theirs(_ s: State, _ seat: Side) -> Set<Int> {
        guard let p = s.at[seat.other], p.n == (s.locks[seat.other] ?? 0) else { return [] }
        return keys(p.squares)
    }

    public func act(_ s: State, _ seat: Side, _ a: Act, now: Double) -> State? {
        guard s.phase == "play", now >= s.phaseAt else { return nil }
        var n = s
        switch a {
        case .pos(let p):
            guard p.n == (s.locks[seat] ?? 0) else { return nil }
            n.at[seat] = p
        case .land(let p):
            guard p.n == (s.locks[seat] ?? 0), s.moving != "carry" else { return nil }
            var cells = p.squares
            // (if it landed where something already is, nudge it up until it fits)
            var lift = 0
            while !Self.fits(s.board, cells) && lift < 4 {
                lift += 1
                cells = cells.map { ($0.0, $0.1 - 1) }
            }
            let out = Self.land(s.board, cells, kind: p.kind)
            n.board = out.board
            n.locks[seat] = p.n + 1
            n.at[seat] = nil
            Self.count(&n, cleared: out.cleared, now: now)
            if out.top { n.phase = "out"; n.phaseAt = now }
        case .slide(let dx):
            guard s.moving == "carry", var pi = s.piano else { return nil }
            pi.x += dx > 0 ? 1 : -1
            if Self.fits(s.board, pi.squares) { n.piano = pi }
        case .turn:
            guard s.moving == "carry", var pi = s.piano else { return nil }
            n.turnAt[seat] = now
            if now - (s.turnAt[seat.other] ?? 0) <= Self.bothMs {
                pi.rot = (pi.rot + 1) % 4
                for kick in [0, -1, 1] {
                    var q = pi
                    q.x += kick
                    if Self.fits(s.board, q.squares) {
                        n.piano = q
                        break
                    }
                }
                n.turnAt = [.a: 0, .b: 0]
            }
        case .down:
            guard s.moving == "carry", var pi = s.piano else { return nil }
            pi.y = Double(pi.row + 1)
            if Self.fits(s.board, pi.squares) { n.piano = pi }
        }
        return n
    }

    /// rows cleared: lines, floors, moving day, and the free floors
    static func count(_ n: inout State, cleared: Int, now: Double) {
        guard cleared > 0 else { return }
        let before = n.floors
        n.lines += cleared
        n.floors = n.lines / linesPerFloor
        if n.floors > before {
            if n.floors >= freeFloors && !n.plus {
                n.phase = "locked"
                n.phaseAt = now
                return
            }
            if n.floors % movingEvery == 0 && n.moving == "" {
                n.moving = "wait"
                n.movingAt = now
                n.waitFrom = [.a: n.locks[.a] ?? 0, .b: n.locks[.b] ?? 0]
            }
        }
    }

    public func tick(_ s: State, now: Double) -> State? {
        guard s.phase == "play" else { return nil }
        var n = s
        switch s.moving {
        case "wait":
            // the piano comes once you've both put your piece down (or after a few seconds)
            let done = { (side: Side) in (s.locks[side] ?? 0) > (s.waitFrom[side] ?? 0) || s.at[side] == nil }
            guard (done(.a) && done(.b)) || now - s.movingAt > 6000 else { return nil }
            n.moving = "carry"
            n.movingAt = now
            n.at = [:]
            n.piano = Piece(kind: .piano, x: Self.cols / 2 - 2, y: 0, n: s.pianos)
            if !Self.fits(s.board, n.piano!.squares) { n.phase = "out"; n.phaseAt = now }
            return n
        case "carry":
            guard var pi = s.piano else { return nil }
            // (slower than your own pieces: it's heavy, and there are two of you steering)
            pi.y += tickMs / 1000 * 1.4
            if Self.fits(s.board, pi.squares) {
                n.piano = pi
                return n
            }
            // it's down: put it in
            let out = Self.land(s.board, s.piano!.squares, kind: .piano)
            n.board = out.board
            n.piano = nil
            n.pianos += 1
            n.moving = ""
            n.movingAt = now
            Self.count(&n, cleared: out.cleared, now: now)
            if out.top { n.phase = "out"; n.phaseAt = now }
            return n
        default:
            return nil
        }
    }

    public var tickMs: Double { 200 }
    public var continuous: Bool { true }

    public func result(_ s: State) -> LiveResult? {
        guard s.phase == "out" || s.phase == "locked" || s.phase == "rest" else { return nil }
        return LiveResult(winner: "draw", line: s.line, score: [.a: s.floors, .b: s.floors])
    }

    /* ---------- the demo room's partner ---------- */

    /// where a piece would do least harm: few holes, low, and on their own side
    public static func bestSpot(_ board: [Int], _ k: Kind, seat: Side, others: Set<Int>) -> (x: Int, rot: Int)? {
        var best: (x: Int, rot: Int)?
        var bestScore = Double.infinity
        for rot in 0..<4 {
            for x in -2..<cols {
                var y = 0
                if !fits(board, cells(k, rot: rot, x: x, y: y), others: others) { continue }
                while fits(board, cells(k, rot: rot, x: x, y: y + 1), others: others) { y += 1 }
                let out = land(board, cells(k, rot: rot, x: x, y: y), kind: k)
                var holes = 0, height = 0
                for c in 0..<cols {
                    var seen = false
                    for r in 0..<rows {
                        if out.board[r * cols + c] != 0 {
                            if !seen { height = max(height, rows - r) }
                            seen = true
                        } else if seen { holes += 1 }
                    }
                }
                let mid = Double(x) + Double(box(k)) / 2
                let side = seat == .a ? mid : Double(cols) - mid
                let score = Double(holes) * 8 + Double(height) * 1.2 - Double(out.cleared) * 10 + side * 0.6
                if score < bestScore { bestScore = score; best = (x, rot) }
            }
        }
        return best
    }

    public func bot(_ s: State, _ seat: Side, now: Double) -> Act? {
        guard s.phase == "play", now >= s.phaseAt else { return nil }
        if s.moving == "carry" { return Double.random(in: 0..<1) < 0.3 ? .turn : nil }
        let nth = s.locks[seat] ?? 0
        if s.moving == "wait" && (s.at[seat] == nil || nth > (s.waitFrom[seat] ?? 0)) { return nil }
        let k = s.next(seat)
        let others = Self.theirs(s, seat)
        var p = s.at[seat].flatMap { $0.n == nth ? $0 : nil } ?? Piece(kind: k, x: Self.spawnX(seat, k), y: 0, n: nth)
        guard let spot = Self.bestSpot(s.board, k, seat: seat, others: others) else { return .land(p) }
        if p.rot != spot.rot {
            var q = p
            q.rot = (q.rot + 1) % 4
            if Self.fits(s.board, q.squares, others: others) { return .pos(q) }
        }
        if p.x != spot.x {
            var q = p
            q.x += spot.x > p.x ? 1 : -1
            if Self.fits(s.board, q.squares, others: others) { return .pos(q) }
        }
        var q = p
        q.y = Double(p.row + 1)
        if Self.fits(s.board, q.squares, others: others) { return .pos(q) }
        // (held up by your person's piece, not the furniture: wait for it to move)
        if Self.fits(s.board, q.squares) { return nil }
        p.y = Double(p.row)
        return .land(p)
    }

    public var botMs: Double { 160 }
    public func phase(_ s: State) -> String { "\(s.phase):\(s.lines):\(s.locks[.a] ?? 0):\(s.locks[.b] ?? 0):\(s.moving):\(s.pianos)" }
}
