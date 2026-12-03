import Foundation

/*
 * Tied (src/games/tied.ts, the same arithmetic): the two of you, tied together by a red thread, climbing a
 * flooding tower floor by floor.
 *
 * Each floor is a grid of tiles, cols wide and taller than the screen, climbed from the bottom to the door at the
 * top while the water rises behind you. Each of you runs and jumps your own climber on your own screen and tells
 * the other screen where you are, about fifteen times a second. The thread is `rope` long: stretch it and it pulls
 * you back. Slip off a ledge while your person is standing and the thread holds you; tap jump to climb back up it.
 * Some ledges slide or lift, some crumble a moment after you land, and each floor hides three stars. If either of
 * you lands on the spikes or goes under the water, you both start the floor again. When you're both at the door,
 * the floor's done.
 *
 * The moving ledges and the water go by the time since the try began (`tryAt`, the host's clock), so both screens
 * see them in the same place. Nothing here uses sin or cos: the same numbers come out on the website and the phone.
 *
 * Whoever sent the invitation keeps the game (the host): which floor you're on, how many tries, where each of you
 * last said you were, the stars found, and when you've both reached the door.
 */

public struct Tied: LiveRules {
    /* ---------- the tower ---------- */

    public static let tile: Double = 8
    public static let cols = 20
    /// a climber's box
    public static let cw: Double = 6
    public static let ch: Double = 12
    static let gravity: Double = 760
    static let maxFall: Double = 330
    public static let run: Double = 64
    static let accel: Double = 900
    static let airAccel: Double = 600
    /// how quickly you stop when you let go, on the ground
    static let stop: Double = 1100
    static let jumpV: Double = 212
    static let springV: Double = 330
    /// the thread's length, between your middles
    public static let rope: Double = 56
    /// you can still jump this long after running off a ledge, and a jump pressed this long before landing counts
    static let coyote: Double = 0.08
    static let buffer: Double = 0.1
    /// tapping jump while you hang from the thread climbs you this far up it, with a little hop
    public static let reelStep: Double = 14
    static let reelHop: Double = 120
    /// the one holding the thread gets pulled towards the edge this fast, unless they walk away
    static let drag: Double = 14
    /// the thread pulls you back at most this far each step
    static let maxPull: Double = 2.5
    /// steps a second
    public static let hz: Double = 120
    public static let step: Double = 1.0 / 120
    static let eps: Double = 0.001
    /// the water starts this far below the floor's bottom edge
    public static let tideBelow: Double = 12
    /// a crumbling ledge goes this long after someone lands on it, and comes back this long after that
    public static let crumbleAfter: Double = 0.45
    public static let crumbleBack: Double = 3

    /// the first floors anyone can climb; the rest are Plus
    public static let freeFloors = 3
    /// after you've both reached the door, the next floor starts on its own after this long
    public static let clearMs: Double = 4000

    /// the water: it waits this many seconds, then rises this many units a second
    public struct Tide: Sendable {
        public let wait: Double
        public let speed: Double
    }

    /// a ledge that moves: `w` tiles wide, from column c, row r, out by dx, dy tiles and back every `period` seconds
    public struct MoverDef: Sendable {
        public let c: Int
        public let r: Int
        public let w: Int
        public let dx: Double
        public let dy: Double
        public let period: Double
        /// how far through its trip it starts (0 to 1)
        public let phase: Double
    }

    /// '#' wall, '=' a ledge you can jump up through, '~' a ledge that crumbles, '^' spikes, 'S' a spring, 'o' a
    /// plate, 'G' a gate (shut until someone stands on a plate), '*' a star, 'A' and 'B' where each of you starts,
    /// 'D' the door, '.' air
    public struct FloorDef: Sendable {
        public let name: String
        public let line: String
        public let tide: Tide
        public let movers: [MoverDef]
        public let rows: [String]
    }

    public static let floorDefs: [FloorDef] = [
        FloorDef(
            name: "The stairwell",
            line: "Up the ledges to the door before the water reaches you. Jump up through a ledge from underneath.",
            tide: Tide(wait: 4, speed: 20),
            movers: [],
            rows: [
                "####################",
                "#..................#",
                "#..................#",
                "#..................#",
                "#.*................#",
                "#..........DD......#",
                "#..........DD......#",
                "#====....======....#",
                "#..................#",
                "#..................#",
                "#.............=====#",
                "#..................#",
                "#..................#",
                "#.........=====....#",
                "#..................#",
                "#..................#",
                "#....=====.........#",
                "#..................#",
                "#..................#",
                "#====..............#",
                "#..................#",
                "#................*.#",
                "#....====......====#",
                "#..................#",
                "#..................#",
                "#.........====.....#",
                "#..................#",
                "#..................#",
                "#..............====#",
                "#..................#",
                "#..................#",
                "#..........====....#",
                "#..................#",
                "#..................#",
                "#.....=====........#",
                "#..................#",
                "#..................#",
                "#====..............#",
                "#..................#",
                "#..................#",
                "#..=====.........*.#",
                "#...............===#",
                "#..................#",
                "#.......=====......#",
                "#..................#",
                "#..................#",
                "#.............=====#",
                "#..................#",
                "#..................#",
                "#..........=====...#",
                "#..................#",
                "#..................#",
                "#.....=====........#",
                "#..................#",
                "#..AB..............#",
                "####################",
            ]
        ),
        FloorDef(
            name: "Mind the gap",
            line: "Little stones over long drops. Miss one and the thread holds you: tap jump to climb back up it.",
            tide: Tide(wait: 3, speed: 19.3),
            movers: [],
            rows: [
                "####################",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..DD..............#",
                "#..DD..............#",
                "#======............#",
                "#..................#",
                "#..................#",
                "#==................#",
                "#............*.....#",
                "#..................#",
                "#....==............#",
                "#..................#",
                "#..................#",
                "#........==........#",
                "#..................#",
                "#..................#",
                "#............==....#",
                "#..................#",
                "#..................#",
                "#................==#",
                "#..................#",
                "#..................#",
                "#............==....#",
                "#..................#",
                "#..................#",
                "#........==........#",
                "#..................#",
                "#*.................#",
                "#....==............#",
                "#..................#",
                "#..................#",
                "#==................#",
                "#..................#",
                "#..................#",
                "#....==............#",
                "#..................#",
                "#..................#",
                "#........==........#",
                "#..................#",
                "#..................#",
                "#............==....#",
                "#..................#",
                "#........^^^^......#",
                "#........####....==#",
                "#..................#",
                "#..................#",
                "#.............==...#",
                "#..................#",
                "#.................*#",
                "#.........==.......#",
                "#..................#",
                "#..................#",
                "#.....==...........#",
                "#..................#",
                "#.AB.....^^^^^^^^^^#",
                "####################",
            ]
        ),
        FloorDef(
            name: "The hatch",
            line: "A hatch blocks the way up. One of you stands on a plate to open it; the other climbs through and opens it from above.",
            tide: Tide(wait: 4, speed: 15.1),
            movers: [],
            rows: [
                "####################",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#.........DD.......#",
                "#.........DD.......#",
                "#.......======.....#",
                "#..................#",
                "#..................#",
                "#..=====...........#",
                "#..................#",
                "#.................*#",
                "#.......====.......#",
                "#..................#",
                "#..................#",
                "#............=====.#",
                "#..................#",
                "#..................#",
                "#.......=====......#",
                "#..................#",
                "#........o.........#",
                "##########GGGG######",
                "#..................#",
                "#.............o....#",
                "#====....======....#",
                "#..................#",
                "#..................#",
                "#..=====...........#",
                "#..................#",
                "#..................#",
                "#.......=====......#",
                "#..................#",
                "#..................#",
                "#............=====.#",
                "#..................#",
                "#*.................#",
                "#........=====.....#",
                "#..................#",
                "#...........o......#",
                "########GGGG########",
                "#..................#",
                "#.....o............#",
                "#.....=====........#",
                "#..................#",
                "#..................#",
                "#=====.............#",
                "#..................#",
                "#.................*#",
                "#.....=====........#",
                "#..................#",
                "#..................#",
                "#...........=====..#",
                "#..................#",
                "#..................#",
                "#......=====.......#",
                "#..................#",
                "#..AB..............#",
                "####################",
            ]
        ),
        FloorDef(
            name: "Springs",
            line: "Bounce on the springs. The sliding ledges carry you over the spikes: hop on, ride, hop off.",
            tide: Tide(wait: 3, speed: 21.1),
            movers: [
                MoverDef(c: 10, r: 54, w: 3, dx: 5, dy: 0, period: 3.2, phase: 0),
                MoverDef(c: 9, r: 36, w: 3, dx: 6, dy: 0, period: 3.6, phase: 0.5),
            ],
            rows: [
                "####################",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#.......DD.........#",
                "#.......DD.......*.#",
                "#.....======.......#",
                "#..................#",
                "#..................#",
                "#...........=====..#",
                "#..................#",
                "#..................#",
                "#.......=====......#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#.....==S==........#",
                "#..................#",
                "#..................#",
                "#====..............#",
                "#..................#",
                "#..................#",
                "#....====..........#",
                "#..................#",
                "#..................#",
                "#.........====.....#",
                "#..................#",
                "#..................#",
                "#..............====#",
                "#...........*......#",
                "#..................#",
                "#.======...........#",
                "#..................#",
                "#........^^^^^^^^^^#",
                "#........###########",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#...=S===..........#",
                "#..................#",
                "#..................#",
                "#.........====.....#",
                "#..................#",
                "#..................#",
                "#............*.====#",
                "#..................#",
                "#..................#",
                "#...======.........#",
                "#..................#",
                "#..................#",
                "#.........^^^^^^^^^#",
                "#.........##########",
                "#..................#",
                "#..................#",
                "#..................#",
                "#.AB..S.^^^^^^^^^^^#",
                "####################",
            ]
        ),
        FloorDef(
            name: "The lift",
            line: "Ledges that rise and fall. Step on at the bottom, ride up, step off at the top.",
            tide: Tide(wait: 3, speed: 13.1),
            movers: [
                MoverDef(c: 11, r: 58, w: 3, dx: 0, dy: -10, period: 5, phase: 0),
                MoverDef(c: 12, r: 42, w: 3, dx: 0, dy: -12, period: 6, phase: 0),
                MoverDef(c: 1, r: 24, w: 3, dx: 0, dy: -10, period: 5, phase: 0.5),
            ],
            rows: [
                "####################",
                "#..................#",
                "#.*................#",
                "#.........DD.......#",
                "#.........DD.......#",
                "#====...======.....#",
                "#..................#",
                "#..................#",
                "#.............=====#",
                "#..................#",
                "#..................#",
                "#.........=====....#",
                "#..................#",
                "#..................#",
                "#....=====.........#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#...=====..........#",
                "#..................#",
                "#..................#",
                "#.........====.....#",
                "#..................#",
                "#..................#",
                "#..............====#",
                "#..................#",
                "#..................#",
                "#...*..............#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#.....====.........#",
                "#..................#",
                "#..................#",
                "#=====.............#",
                "#..................#",
                "#..................#",
                "#.....=====........#",
                "#..................#",
                "#.................*#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..............====#",
                "#..................#",
                "#..................#",
                "#.........=====....#",
                "#..................#",
                "#..................#",
                "#....=====.........#",
                "#..................#",
                "#.AB....^^^^^^^^^^^#",
                "####################",
            ]
        ),
        FloorDef(
            name: "Crumbling stairs",
            line: "The cracked ledges fall a moment after you land, and come back a little later. Keep moving.",
            tide: Tide(wait: 3, speed: 21.5),
            movers: [],
            rows: [
                "####################",
                "#..................#",
                "#..................#",
                "#..................#",
                "#...DD.............#",
                "#...DD.............#",
                "#.======...........#",
                "#................*.#",
                "#..................#",
                "#......~~~~~.......#",
                "#..............~~~~#",
                "#..................#",
                "#...........~~~~~..#",
                "#..................#",
                "#..................#",
                "#.......~~~~.......#",
                "#..................#",
                "#..................#",
                "#..=====...........#",
                "#..................#",
                "#..................#",
                "#.......~~~~~......#",
                "#..................#",
                "#..................#",
                "#............~~~~~.#",
                "#..................#",
                "#..................#",
                "#........~~~~......#",
                "#*.................#",
                "#..................#",
                "#~~.~~~~~..........#",
                "#..................#",
                "#..................#",
                "#........=====.....#",
                "#..................#",
                "#..................#",
                "#.............~~~~~#",
                "#..................#",
                "#..................#",
                "#.........~~~~~....#",
                "#..................#",
                "#..................#",
                "#....~~~~~.........#",
                "#..................#",
                "#..................#",
                "#====..............#",
                "#..................#",
                "#..................#",
                "#...~~~~~........*.#",
                "#..................#",
                "#...............~~~#",
                "#........~~~~~.....#",
                "#..................#",
                "#..................#",
                "#.............=====#",
                "#..................#",
                "#..................#",
                "#..........~~~~~...#",
                "#..................#",
                "#..................#",
                "#.....~~~~~........#",
                "#..................#",
                "#.AB.....^^^^^^^^^^#",
                "####################",
            ]
        ),
        FloorDef(
            name: "Two plates",
            line: "A gate in the wall and a hatch in the floor: one of you holds a plate, the other gets through and holds the next.",
            tide: Tide(wait: 4, speed: 15.2),
            movers: [
                MoverDef(c: 7, r: 39, w: 3, dx: 7, dy: 0, period: 3.5, phase: 0),
            ],
            rows: [
                "####################",
                "#..................#",
                "#..................#",
                "#..................#",
                "#.....DD...........#",
                "#.....DD...........#",
                "#...======.........#",
                "#..................#",
                "#.*................#",
                "#........=====.....#",
                "#..................#",
                "#..................#",
                "#.............=====#",
                "#..................#",
                "#..................#",
                "#.........=====....#",
                "#..................#",
                "#..................#",
                "#....=====.........#",
                "#..................#",
                "#..................#",
                "#=====.............#",
                "#..................#",
                "#..................#",
                "#.....=====........#",
                "#..................#",
                "#..................#",
                "#...........=====..#",
                "#..................#",
                "#......o...........#",
                "########GGGG########",
                "#..................#",
                "#............o.....#",
                "#........======....#",
                "#..................#",
                "#..................#",
                "#..............====#",
                "#..................#",
                "#................*.#",
                "#.=====............#",
                "#.........#........#",
                "#.........#^^^^^^^^#",
                "#...======##########",
                "#.........#........#",
                "#.........#........#",
                "#====.....#........#",
                "#.........#........#",
                "#.........#........#",
                "#....=====#........#",
                "#.........#........#",
                "#.........#........#",
                "#=====....#........#",
                "#.........G........#",
                "#......o..G..o.....#",
                "#...=============..#",
                "#..................#",
                "#.................*#",
                "#..........=====...#",
                "#..................#",
                "#..................#",
                "#.....=====........#",
                "#..................#",
                "#.AB...............#",
                "####################",
            ]
        ),
        FloorDef(
            name: "Spike garden",
            line: "Spikes below, springs, slides and cracked ledges. Pick your moment.",
            tide: Tide(wait: 3, speed: 16.5),
            movers: [
                MoverDef(c: 7, r: 58, w: 3, dx: 8, dy: 0, period: 4, phase: 0),
                MoverDef(c: 5, r: 46, w: 3, dx: 0, dy: -9, period: 4.5, phase: 0),
                MoverDef(c: 2, r: 14, w: 3, dx: 7, dy: 0, period: 3.4, phase: 0.25),
            ],
            rows: [
                "####################",
                "#..................#",
                "#..................#",
                "#..........DD......#",
                "#..........DD....*.#",
                "#........======....#",
                "#..............====#",
                "#..................#",
                "#....~~~~~.........#",
                "#..................#",
                "#..................#",
                "#=====.............#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#.......=====......#",
                "#..................#",
                "#..................#",
                "#............~~~~~.#",
                "#..................#",
                "#..................#",
                "#.......======.....#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#.............^^^^^#",
                "#.............######",
                "#..................#",
                "#..................#",
                "#........=S==......#",
                "#..................#",
                "#..................#",
                "#.............~~~~~#",
                "#..................#",
                "#..................#",
                "#........=====.....#",
                "#..................#",
                "#..................#",
                "#.....*..^^^^^^^^^^#",
                "#........###########",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#====..............#",
                "#..................#",
                "#..................#",
                "#....~~~~..........#",
                "#..................#",
                "#..................#",
                "#.........~~~~...*.#",
                "#..................#",
                "#..................#",
                "#..............====#",
                "#..................#",
                "#..................#",
                "#.=====............#",
                "#..................#",
                "#......^^^^^^^^^^^^#",
                "#......#############",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#.ABS.^^^^^^^^^^^^^#",
                "####################",
            ]
        ),
        FloorDef(
            name: "The roof",
            line: "Everything at once, all the way to the roof. Hold on to each other.",
            tide: Tide(wait: 3, speed: 13.8),
            movers: [
                MoverDef(c: 2, r: 56, w: 3, dx: 6, dy: 0, period: 3.2, phase: 0),
                MoverDef(c: 1, r: 35, w: 3, dx: 0, dy: -10, period: 5, phase: 0),
                MoverDef(c: 2, r: 16, w: 3, dx: 7, dy: 0, period: 3, phase: 0.5),
            ],
            rows: [
                "####################",
                "#..................#",
                "#.....DD.........*.#",
                "#.....DD...........#",
                "#...======....=====#",
                "#..................#",
                "#..................#",
                "#..........=====...#",
                "#..................#",
                "#..................#",
                "#.....~~~~~........#",
                "#..................#",
                "#..................#",
                "#=====.............#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..............====#",
                "#..................#",
                "#..................#",
                "#.........~~~~~....#",
                "#..................#",
                "#..................#",
                "#....=====.........#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#................*.#",
                "#..................#",
                "#..........o.......#",
                "#############GGGG###",
                "#..................#",
                "#............o.....#",
                "#...........=====..#",
                "#..................#",
                "#..................#",
                "#......~~~~~.......#",
                "#..................#",
                "#..................#",
                "#======............#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#=S==..............#",
                "#..................#",
                "#...........*......#",
                "#..................#",
                "#..................#",
                "#..................#",
                "#^^^^^^^^.====.....#",
                "#########..........#",
                "#..................#",
                "#..............====#",
                "#..................#",
                "#..................#",
                "#.........~~~~~....#",
                "#..................#",
                "#..................#",
                "#....=====.........#",
                "#..................#",
                "#.AB...^^^^^^^^^^^^#",
                "####################",
            ]
        ),
    ]

    public static var floorCount: Int { floorDefs.count }

    /// a moving ledge, in units: where its left end and top are at the start of its trip
    public struct Mover: Sendable {
        public let x: Double
        public let y: Double
        public let w: Double
        public let dx: Double
        public let dy: Double
        public let period: Double
        public let phase: Double
    }

    public struct Floor: Sendable {
        public let index: Int
        public let name: String
        public let line: String
        /// each row's tiles, as their characters' codes
        public let tiles: [[UInt8]]
        /// in tiles
        public let height: Int
        public let spawn: [Side: (x: Double, y: Double)]
        /// the door, in units
        public let door: (x0: Double, y0: Double, x1: Double, y1: Double)
        public let plates: [(c: Int, r: Int)]
        public let gates: [(c: Int, r: Int)]
        public let stars: [(c: Int, r: Int)]
        public let movers: [Mover]
        public let tide: Tide

        init(_ index: Int, _ def: FloorDef) {
            let rows = def.rows.map { Array($0.utf8) }
            var spawn: [Side: (x: Double, y: Double)] = [.a: (0, 0), .b: (0, 0)]
            var dx0 = Double.infinity, dy0 = Double.infinity, dx1 = -Double.infinity, dy1 = -Double.infinity
            var plates: [(c: Int, r: Int)] = []
            var gates: [(c: Int, r: Int)] = []
            var stars: [(c: Int, r: Int)] = []
            for (r, row) in rows.enumerated() {
                for c in 0..<Tied.cols {
                    let ch = c < row.count ? row[c] : Tied.air
                    if ch == Tied.startA || ch == Tied.startB {
                        spawn[ch == Tied.startA ? .a : .b] = (Double(c) * Tied.tile + (Tied.tile - Tied.cw) / 2, Double(r + 1) * Tied.tile - Tied.ch)
                    }
                    if ch == Tied.doorTile {
                        dx0 = Swift.min(dx0, Double(c) * Tied.tile)
                        dy0 = Swift.min(dy0, Double(r) * Tied.tile)
                        dx1 = Swift.max(dx1, Double(c + 1) * Tied.tile)
                        dy1 = Swift.max(dy1, Double(r + 1) * Tied.tile)
                    }
                    if ch == Tied.plate { plates.append((c, r)) }
                    if ch == Tied.gate { gates.append((c, r)) }
                    if ch == Tied.star { stars.append((c, r)) }
                }
            }
            self.index = index
            name = def.name
            line = def.line
            tiles = rows
            height = rows.count
            self.spawn = spawn
            door = (dx0, dy0, dx1, dy1)
            self.plates = plates
            self.gates = gates
            self.stars = stars
            movers = def.movers.map {
                Mover(x: Double($0.c) * Tied.tile, y: Double($0.r) * Tied.tile, w: Double($0.w) * Tied.tile, dx: $0.dx * Tied.tile, dy: $0.dy * Tied.tile, period: $0.period, phase: $0.phase)
            }
            tide = def.tide
        }

        /// the tile at a column and row: walls past the sides and the top, air past the bottom
        public func at(_ c: Int, _ r: Int) -> UInt8 {
            if c < 0 || c >= Tied.cols || r < 0 { return Tied.wall }
            if r >= height { return Tied.air }
            let row = tiles[r]
            return c < row.count ? row[c] : Tied.air
        }
    }

    public static let wall = UInt8(ascii: "#")
    public static let ledge = UInt8(ascii: "=")
    public static let crumble = UInt8(ascii: "~")
    public static let spikes = UInt8(ascii: "^")
    public static let spring = UInt8(ascii: "S")
    public static let plate = UInt8(ascii: "o")
    public static let gate = UInt8(ascii: "G")
    public static let star = UInt8(ascii: "*")
    public static let startA = UInt8(ascii: "A")
    public static let startB = UInt8(ascii: "B")
    public static let doorTile = UInt8(ascii: "D")
    public static let air = UInt8(ascii: ".")

    public static let allFloors: [Floor] = floorDefs.enumerated().map { Floor($0.offset, $0.element) }

    /// a floor, read from its rows
    public static func floor(_ index: Int) -> Floor { allFloors[Swift.max(0, Swift.min(allFloors.count - 1, index))] }

    /// a tile's number, for the crumbled ledges
    public static func tileKey(_ c: Int, _ r: Int) -> Int { r * cols + c }

    /// how far through its trip a moving ledge is (0 to 1 and back): a smoothed zigzag, no sin or cos
    public static func moverOut(_ m: Mover, _ t: Double) -> Double {
        let u = t / m.period + m.phase
        let p = u - u.rounded(.down)
        let z = 1 - abs(2 * p - 1)
        return z * z * (3 - 2 * z)
    }

    /// where a moving ledge's left end and top are, t seconds into the try
    public static func moverAt(_ m: Mover, _ t: Double) -> (x: Double, y: Double) {
        let o = moverOut(m, t)
        return (m.x + m.dx * o, m.y + m.dy * o)
    }

    /// the water's surface, t seconds into the try (it stops just under the door)
    public static func tideAt(_ f: Floor, _ t: Double) -> Double {
        let y = Double(f.height) * tile + tideBelow - Swift.max(0, t - f.tide.wait) * f.tide.speed
        return Swift.max(f.door.y1 + 4, y)
    }

    /// the crumbling ledges that are gone at time t, given when each was first stood on (tileKey → seconds)
    public static func crumbled(_ touched: [Int: Double], _ t: Double) -> Set<Int> {
        var out = Set<Int>()
        for (k, at) in touched where t - at >= crumbleAfter && t - at < crumbleAfter + crumbleBack { out.insert(k) }
        return out
    }

    /* ---------- a climber ---------- */

    public struct Climber: Equatable, Sendable {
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
        /// the moving ledge you're standing on (its number), or -1
        public var on: Int

        public init(x: Double, y: Double, vx: Double = 0, vy: Double = 0, g: Bool = true, f: Double = 1, coy: Double = 0, buf: Double = 0, reel: Double = 0, on: Int = -1) {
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
        }
    }

    /// your person's climber, as you last heard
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

    /// what's moving: the time into the try at the end of this step, and the crumbled ledges (by tileKey)
    public struct Env: Sendable {
        public var t: Double
        public var gone: Set<Int>
        public init(t: Double, gone: Set<Int> = []) {
            self.t = t
            self.gone = gone
        }
    }

    public static func spawn(_ f: Floor, _ seat: Side) -> Climber {
        let s = f.spawn[seat] ?? (x: 0, y: 0)
        return Climber(x: s.x, y: s.y, f: seat == .a ? 1 : -1)
    }

    /// whether a tile stops you, moving sideways or up
    static func blocks(_ t: UInt8, _ open: Bool) -> Bool { t == wall || (t == gate && !open) }

    /// whether you can land on a tile from above
    static func landable(_ t: UInt8, _ key: Int, _ env: Env) -> Bool {
        t == ledge || t == spring || (t == crumble && !env.gone.contains(key))
    }

    static func cell(_ v: Double) -> Int { Int((v / tile).rounded(.down)) }

    /// whether you're standing on a plate (your feet on its floor, your middle over it)
    public static func onPlate(_ f: Floor, x: Double, y: Double, g: Bool) -> Bool {
        guard g else { return false }
        let mid = x + cw / 2
        let feet = y + ch
        for p in f.plates where mid >= Double(p.c) * tile && mid < Double(p.c + 1) * tile && abs(feet - Double(p.r + 1) * tile) < 1.5 { return true }
        return false
    }

    /// the gates are open while either of you stands on a plate
    public static func gatesOpen(_ f: Floor, _ a: Other?, _ b: Other?) -> Bool {
        if f.plates.isEmpty { return false }
        if let a, onPlate(f, x: a.x, y: a.y, g: a.g) { return true }
        if let b, onPlate(f, x: b.x, y: b.y, g: b.g) { return true }
        return false
    }

    /// whether your box overlaps a gate (a gate shutting on you lets you out)
    static func inGate(_ f: Floor, _ x: Double, _ y: Double) -> Bool {
        let c0 = cell(x), c1 = cell(x + cw - eps)
        let r0 = cell(y), r1 = cell(y + ch - eps)
        if r0 > r1 || c0 > c1 { return false }
        for r in r0...r1 { for c in c0...c1 where f.at(c, r) == gate { return true } }
        return false
    }

    /// the star (its number) your box touches, or -1
    public static func starAt(_ f: Floor, _ x: Double, _ y: Double) -> Int {
        for (i, s) in f.stars.enumerated() {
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

    public static func thread(_ x: Double, _ y: Double, _ o: Other, len: Double = rope) -> Strand {
        let dx = x + cw / 2 - (o.x + cw / 2)
        let dy = y + ch / 2 - (o.y + ch / 2)
        let d = (dx * dx + dy * dy).squareRoot()
        if d < eps { return Strand(d: d, nx: 0, ny: 0, excess: 0) }
        return Strand(d: d, nx: dx / d, ny: dy / d, excess: Swift.max(0, d - len))
    }

    /// hanging from the thread: in the air, stretched tight, with your person standing above you
    public static func hanging(_ c: Climber, _ o: Other?) -> Bool {
        guard let o, !c.g, o.g else { return false }
        let t = thread(c.x, c.y, o, len: rope - c.reel)
        return t.d >= rope - c.reel - 0.75 && o.y < c.y
    }

    public struct StepOut: Sendable {
        public var c: Climber
        /// on the spikes, under the water, or fallen out of the bottom
        public var hurt: Bool
        /// (it was the water)
        public var drowned: Bool
        /// your middle's in the doorway
        public var door: Bool
        /// the star you're touching, or -1
        public var star: Int
        /// the crumbling ledges under your feet (by tileKey)
        public var stand: [Int]
        /// what happened this step, for sounds
        public var jumped: Bool
        public var reeled: Bool
        public var landed: Bool
        public var sprang: Bool
    }

    static func toward(_ v: Double, _ target: Double, _ by: Double) -> Double {
        if v < target { return Swift.min(target, v + by) }
        if v > target { return Swift.max(target, v - by) }
        return v
    }

    static func clampPull(_ v: Double) -> Double { Swift.max(-maxPull, Swift.min(maxPull, v)) }

    /// one step (`step` seconds) of your own climber
    public static func stepClimber(_ f: Floor, _ me: Climber, _ input: Input, _ other: Other?, open: Bool, env: Env) -> StepOut {
        var c = me
        let dt = step
        let t0 = env.t - dt
        var jumped = false, reeled = false, landed = false, sprang = false
        let wasGround = c.g
        // a gate shutting on you doesn't trap you
        let gateOpen = open || inGate(f, c.x, c.y)

        // riding a moving ledge: it carries you
        var rideX: Double = 0
        if c.g && c.on >= 0 && c.on < f.movers.count {
            let m = f.movers[c.on]
            let a = moverAt(m, t0)
            let b = moverAt(m, env.t)
            rideX = b.x - a.x
            c.y += b.y - a.y
        }

        c.coy = c.g ? coyote : Swift.max(0, c.coy - dt)
        c.buf = input.jump ? buffer : Swift.max(0, c.buf - dt)

        // running
        if input.dir != 0 { c.f = input.dir > 0 ? 1 : -1 }
        if input.dir == 0 && c.g {
            c.vx = toward(c.vx, 0, stop * dt)
        } else {
            c.vx = toward(c.vx, Double(input.dir) * run, (c.g ? accel : airAccel) * dt)
        }

        // jumping, or climbing the thread you're hanging from
        if c.buf > 0 {
            if c.coy > 0 {
                c.vy = -jumpV
                c.buf = 0
                c.coy = 0
                c.g = false
                jumped = true
            } else if let other, hanging(c, other) {
                c.reel = Swift.min(rope - 8, c.reel + reelStep)
                c.vy = Swift.min(c.vy, -reelHop)
                c.buf = 0
                jumped = true
                reeled = true
            }
        }
        let t = other.map { thread(c.x, c.y, $0, len: rope - c.reel) }

        c.vy = Swift.min(maxFall, c.vy + gravity * dt)

        // the thread
        var px: Double = 0
        var py: Double = 0
        if let other, let t, t.excess > 0 {
            // who gives: whoever's in the air hangs from whoever's standing; both in the air, half each
            let share: Double = wasGround && !other.g ? 0 : !wasGround && other.g ? 1 : 0.5
            px = -t.nx * t.excess * share
            py = -t.ny * t.excess * share
            // both standing: it only stops you walking further apart
            if wasGround && other.g { py = 0 }
            if share > 0 {
                let vr = c.vx * t.nx + c.vy * t.ny
                if vr > 0 {
                    c.vx -= t.nx * vr * share
                    c.vy -= t.ny * vr * share
                }
            }
            // holding someone up: you're pulled towards the edge, unless you walk away
            if wasGround && !other.g && other.y > c.y {
                let towards: Double = t.nx > 0 ? -1 : 1
                if Double(input.dir) != -towards { px += towards * drag * dt }
            }
            px = clampPull(px)
            py = clampPull(py)
        }

        // sideways
        let dx = c.vx * dt + px + rideX
        if dx != 0 {
            let nx = c.x + dx
            let r0 = cell(c.y), r1 = cell(c.y + ch - eps)
            if dx > 0 {
                let col = cell(nx + cw - eps)
                var hit = false
                if r0 <= r1 { for r in r0...r1 where blocks(f.at(col, r), gateOpen) { hit = true } }
                if hit {
                    c.x = Double(col) * tile - cw
                    c.vx = 0
                } else {
                    c.x = nx
                }
            } else {
                let col = cell(nx)
                var hit = false
                if r0 <= r1 { for r in r0...r1 where blocks(f.at(col, r), gateOpen) { hit = true } }
                if hit {
                    c.x = Double(col + 1) * tile
                    c.vx = 0
                } else {
                    c.x = nx
                }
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
            var land = false, springy = false
            if c0 <= c1 {
                for col in c0...c1 {
                    let tl = f.at(col, row)
                    if blocks(tl, gateOpen) || (landable(tl, tileKey(col, row), env) && oldFeet <= Double(row) * tile + eps) {
                        land = true
                        if tl == spring { springy = true }
                        if tl == crumble { stand.append(tileKey(col, row)) }
                    }
                }
            }
            // a moving ledge, if you'd meet it first
            var mover = -1
            var top = land ? Double(row) * tile : Double.infinity
            for (i, m) in f.movers.enumerated() {
                let b = moverAt(m, env.t)
                let a = moverAt(m, t0)
                if c.x + cw <= b.x + eps || c.x >= b.x + m.w - eps { continue }
                if oldFeet <= Swift.max(a.y, b.y) + eps && ny + ch >= b.y && b.y < top {
                    top = b.y
                    mover = i
                }
            }
            if mover >= 0 {
                c.y = top - ch
                if !wasGround { landed = true }
                c.vy = 0
                c.g = true
                c.reel = 0
                c.on = mover
                stand = []
            } else if land {
                c.y = Double(row) * tile - ch
                c.on = -1
                if springy {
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
        } else if dy < 0 {
            let ny = c.y + dy
            let row = cell(ny)
            var hit = false
            if c0 <= c1 { for col in c0...c1 where blocks(f.at(col, row), gateOpen) { hit = true } }
            if hit {
                c.y = Double(row + 1) * tile
                c.vy = 0
            } else {
                c.y = ny
            }
            c.g = false
            c.on = -1
        }

        // spikes, the water, the bottom, the door
        let drowned = c.y + ch / 2 > tideAt(f, env.t)
        var hurt = drowned || c.y > Double(f.height) * tile + 24
        let hr0 = cell(c.y + 1), hr1 = cell(c.y + ch - 1)
        let hc0 = cell(c.x + 1), hc1 = cell(c.x + cw - 1)
        if !hurt && hr0 <= hr1 && hc0 <= hc1 {
            outer: for r in hr0...hr1 {
                for col in hc0...hc1 where f.at(col, r) == spikes {
                    // the spikes fill the bottom half of their tile
                    if c.y + ch - 1 > Double(r) * tile + 4 && c.x + cw - 1 > Double(col) * tile + 1 && c.x + 1 < Double(col + 1) * tile - 1 {
                        hurt = true
                        break outer
                    }
                }
            }
        }
        let mx = c.x + cw / 2
        let my = c.y + ch / 2
        let door = mx >= f.door.x0 && mx < f.door.x1 && my >= f.door.y0 && my < f.door.y1
        return StepOut(c: c, hurt: hurt, drowned: drowned, door: door, star: starAt(f, c.x, c.y), stand: stand,
                       jumped: jumped, reeled: reeled, landed: landed, sprang: sprang)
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

    public struct State: LiveValue, Equatable {
        public var floor: Int
        /// the floor this climb started on
        public var from: Int
        /// goes up by one every time the floor starts again (someone fell, or a new floor)
        public var tries: Int
        /// when this try began (the host's clock): the water and the moving ledges go by it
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
        /// in the demo room: where each of you has been, for the pretend partner to follow
        public var trail: [TrailStep]

        public init?(_ d: Doc) {
            guard let floor = d.int("floor"), let phase = d.str("phase") else { return nil }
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
            got = ((d["got"] as? [Any]) ?? []).compactMap { ($0 as? NSNumber)?.intValue }
            stars = d.int("stars") ?? 0
            trail = ((d["trail"] as? [Any]) ?? []).compactMap { raw in
                guard let t = raw as? Doc, let s = t.str("s").flatMap(Side.init), let p = Pos(t["p"]) else { return nil }
                return TrailStep(s: s, p: p)
            }
        }

        init(floor: Int, plus: Bool, now: Double) {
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
            trail = []
        }

        public var doc: Doc {
            ["floor": floor, "from": from, "tries": tries, "tryAt": tryAt, "clears": clears,
             "at": ["a": Tied.docOrNull(at[.a]), "b": Tied.docOrNull(at[.b])] as Doc,
             "phase": phase, "phaseAt": phaseAt, "plus": plus, "got": got, "stars": stars, "trail": trail.map(\.doc)]
        }

        public var climbing: Bool { phase == "climb" }
        /// the highest floor this climb reached (1 for the first)
        public var reached: Int { Swift.min(Tied.floorCount, floor + (phase == "climb" ? 0 : 1)) }
        /// the line under the result: how high, and the stars
        public var line: String {
            let where_ = phase == "top" ? "reached the top of the tower together" : "climbed to floor \(reached) together"
            return stars > 0 ? "\(where_), with \(stars) \(stars == 1 ? "star" : "stars")" : where_
        }
    }

    public enum Act: LiveValue, Equatable {
        case pos(Pos)
        case fall(tries: Int)
        /// a star found (its number on the floor)
        case star(Int, tries: Int)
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
    public let demo: Bool

    public init(plus: Bool, from: Int, demo: Bool) {
        self.init(plus: plus, demo: demo, from: { from })
    }

    public init(plus: Bool, demo: Bool, from: @escaping () -> Int) {
        self.plus = plus
        self.from = from
        self.demo = demo
    }

    public func initial(_ rng: @escaping Random, now: Double) -> State {
        State(floor: Swift.max(0, Swift.min(Tied.floorCount - 1, from())), plus: plus, now: now)
    }

    func advance(_ s: State, now: Double) -> State {
        var n = s
        let next = s.floor + 1
        if next >= Tied.floorCount {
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
        case .fall(let tries):
            guard s.phase == "climb", tries == s.tries else { return nil }
            var n = s
            n.tries += 1
            n.tryAt = now
            n.at = [:]
            n.trail = []
            return n
        case .star(let i, let tries):
            let count = Tied.floor(s.floor).stars.count
            guard s.phase == "climb", tries == s.tries, i >= 0, i < count, !s.got.contains(i) else { return nil }
            var n = s
            n.got = (s.got + [i]).sorted()
            n.stars += 1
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
            let f = Tied.floor(s.floor)
            guard let a = s.at[.a], let b = s.at[.b], a.tries == s.tries, b.tries == s.tries, Tied.inDoor(f, a), Tied.inDoor(f, b) else { return nil }
            var n = s
            n.clears += 1
            n.phase = s.floor + 1 >= Tied.floorCount ? "top" : "clear"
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
