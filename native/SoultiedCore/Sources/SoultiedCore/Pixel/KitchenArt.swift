import Foundation

/*
 * How Kitchen Rush looks (the rules are in Kitchen.swift): one picture of the whole kitchen, drawn from the game's
 * state. Along the top, the customers at the hatch with what they want over their heads; in the middle, the two of
 * you at your benches; under you the pass, where chopped vegetables wait; and at the bottom your own station, large:
 * the board and the crates if you're chopping, the pot and the stove if you're cooking.
 *
 * KitchenStage remembers what the last picture showed, so it can animate what changed: a vegetable flying onto the
 * pass or into the pot, a bowl going out to a customer, someone giving up and leaving, the knife, the spoon, a fire.
 * The app shows the picture with no smoothing and asks `hit` what a tap landed on.
 */

public enum KitchenArt {
    /// the picture's width; its height is the screen's
    public static let W = 180

    /// where everything goes, for a picture this tall with a bar over its first `top` rows and nothing to tap in its
    /// last `bottom`
    public struct Layout: Equatable, Sendable {
        public let H: Int
        public let top: Int
        public let bottom: Int
        /// the bubbles over the customers' heads
        public let bubble: Int
        /// the hatch's counter
        public let hatch: Int
        /// the floor of the room the two of you are in (the top of your benches)
        public let bench: Int
        /// the pass
        public let pass: Int
        /// your station
        public let station: Int
        /// the crates (chopping) or the bin (cooking)
        public let crates: Int

        public init(height: Int, top: Int, bottom: Int) {
            H = height
            self.top = top
            self.bottom = bottom
            let short = height < 350
            bubble = top + (short ? 13 : 15)
            hatch = bubble + (short ? 50 : 58)
            bench = hatch + (short ? 40 : 54)
            pass = bench + (short ? 9 : 17)
            station = pass + 31
            crates = height - bottom - 38
        }

        /// the middle of a spot on the pass
        func slot(_ k: Int) -> (x: Int, y: Int) { (24 + k * 44, pass + 14) }
        /// a crate's left edge
        func crate(_ k: Int) -> Int { 4 + k * 35 }
        /// the middle of the big board, and of the big pot's mouth
        var board: (x: Int, y: Int) { (90, (station + crates) / 2 - 3) }
        var mouth: (x: Int, y: Int) { (90, max(station + 20, crates - 72)) }
    }

    /// what a tap landed on
    public enum Spot: Equatable, Sendable { case crate(Kitchen.Ing), board, pass(Int), pot, bin }

    /* ---------- colours ---------- */

    static let ink = RGB("#2a1b18")
    static let paper = RGB("#fbf3e2")
    static let wood = RGB("#b57c49"), woodLight = RGB("#cf9a62"), woodDark = RGB("#8a5a34"), woodDeep = RGB("#5e3a25")
    static let steel = RGB("#8d979f"), steelLight = RGB("#c3ccd0"), steelDark = RGB("#5c656e"), steelDeep = RGB("#3a4149")
    static let gold = RGB("#f3c04f"), goldDark = RGB("#b9822a")

    /// a vegetable's skin: middle, light, dark; and its inside
    static func skin(_ i: Kitchen.Ing) -> (RGB, RGB, RGB, RGB) {
        switch i {
        case .tomato: return (RGB("#d2473f"), RGB("#f2857a"), RGB("#93272c"), RGB("#f4a08f"))
        case .onion: return (RGB("#a5557a"), RGB("#d394b0"), RGB("#6d3150"), RGB("#f3e2ea"))
        case .carrot: return (RGB("#e8833c"), RGB("#ffb876"), RGB("#ad5420"), RGB("#ffce8f"))
        case .mushroom: return (RGB("#a06a45"), RGB("#cf9a6d"), RGB("#6b4229"), RGB("#f6ead2"))
        case .potato: return (RGB("#cba268"), RGB("#ead0a0"), RGB("#8f6a3a"), RGB("#fbeebf"))
        }
    }

    static func soup(_ pot: [Kitchen.Ing]) -> RGB {
        guard let f = pot.first else { return RGB("#7fa9b8") }
        var c = skin(f).0
        for (k, i) in pot.dropFirst().enumerated() { c = mix(c, skin(i).0, 1 / Double(k + 2)) }
        return mix(c, RGB("#e9b45c"), 0.38)
    }

    /* ---------- shapes ---------- */

    /// a rounded thing lit from the top left, in four tones, with a dark edge
    static func blob(_ b: PixelBuffer, _ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ c: (RGB, RGB, RGB), edge: Bool = true) {
        let line = mix(c.2, ink, 0.55)
        for y in Int((cy - ry - 1).rounded(.down))...Int((cy + ry + 1).rounded(.up)) {
            for x in Int((cx - rx - 1).rounded(.down))...Int((cx + rx + 1).rounded(.up)) {
                let u = (Double(x) + 0.5 - cx) / rx, v = (Double(y) + 0.5 - cy) / ry
                let d = u * u + v * v
                if d > 1 { continue }
                let e1 = (abs(Double(x) + 0.5 - cx) + 1) / rx, e2 = (abs(Double(y) + 0.5 - cy) + 1) / ry
                if edge, e1 * e1 + v * v > 1 || u * u + e2 * e2 > 1 {
                    b.set(x, y, line)
                    continue
                }
                let l = (u + 0.38) * (u + 0.38) + (v + 0.45) * (v + 0.45)
                b.set(x, y, l < 0.09 ? mix(c.1, paper, 0.45) : l < 0.34 ? c.1 : l > 1.35 ? c.2 : c.0)
            }
        }
    }

    static func ellipse(_ b: PixelBuffer, _ cx: Int, _ cy: Int, _ rx: Double, _ ry: Double, _ c: RGB, _ alpha: Double = 255) {
        if rx <= 0 || ry <= 0 { return }
        for y in Int(-ry)...Int(ry) {
            let w = Int((rx * (1 - Double(y * y) / (ry * ry)).squareRoot()).rounded())
            if w > 0 { b.rect(cx - w, cy + y, w * 2, 1, c, alpha) }
        }
    }

    /// a box with a dark edge and its corners knocked off
    static func box(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ fill: RGB, _ edge: RGB = ink) {
        b.rect(x + 1, y, w - 2, h, edge)
        b.rect(x, y + 1, w, h - 2, edge)
        b.rect(x + 1, y + 1, w - 2, h - 2, fill)
    }

    /// a whole vegetable, 84 × 60, for the big board
    static func big(_ i: Kitchen.Ing) -> PixelBuffer {
        let b = PixelBuffer(84, 60)
        let k = 1.5
        // (drawn on a 56 × 40 grid, half as big again)
        func at(_ v: Int) -> Int { Int((Double(v) * k).rounded()) }
        func bit(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB) { b.rect(at(x), at(y), max(1, at(x + w) - at(x)), max(1, at(y + h) - at(y)), c) }
        let c = skin(i), t = (c.0, c.1, c.2)
        let leaf = RGB("#5f8f4e"), leafDark = RGB("#3c6337"), leafLight = RGB("#8fbf6b")
        switch i {
        case .tomato:
            blob(b, 28 * k, 22 * k, 20 * k, 17 * k, t)
            for (dx, dy) in [(-9, 1), (-6, 0), (-3, -1), (0, -2), (3, -1), (6, 0), (9, 1), (-7, 2), (7, 2), (-2, 1), (2, 1), (0, 2)] { bit(27 + dx, 6 + dy, 3, 2, leaf) }
            for dx in [-9, -3, 5] { bit(27 + dx, 6, 2, 1, leafLight) }
            bit(27, 1, 3, 5, leafDark)
        case .onion:
            bit(26, 1, 4, 7, RGB("#c9a46a"))
            bit(25, 0, 2, 4, RGB("#a8813f"))
            bit(30, 1, 2, 4, RGB("#a8813f"))
            blob(b, 28 * k, 22 * k, 20 * k, 16 * k, t)
            for q in [-11, -4, 4, 11] {
                for y in 12...54 {
                    let v = (Double(y) + 0.5 - 33) / 22.5
                    let x = 42 + Int((Double(q) * 1.5 * (1 - v * v).squareRoot()).rounded())
                    b.set(x, y, q < 0 ? mix(c.1, c.0, 0.35) : c.2)
                }
            }
            for dx in [-3, 0, 3] { bit(28 + dx, 37, 1, 3, RGB("#d9c49a")) }
        case .carrot:
            for (x, y, w) in [(0, 13, 9), (1, 18, 9), (0, 23, 9), (4, 9, 5), (4, 27, 5)] {
                bit(x, y, w, 3, leaf)
                bit(x, y, w, 1, leafLight)
                bit(x, y + 2, 3, 1, leafDark)
            }
            for x in 12..<81 {
                let r = 17.5 * (1 - pow(Double(x - 12) / 70, 1.7)) + 2
                let y0 = Int((30 - r).rounded()), y1 = Int((30 + r).rounded())
                for y in y0...y1 {
                    let v = Double(y - y0) / Double(max(1, y1 - y0))
                    b.set(x, y, y == y0 || y == y1 ? mix(c.2, ink, 0.5) : v < 0.2 ? c.1 : v > 0.78 ? c.2 : c.0)
                }
                if x == 12 { for y in y0...y1 { b.set(x, y, mix(c.2, ink, 0.5)) } }
            }
            for (x, y, w) in [(15, 13, 6), (24, 24, 7), (31, 15, 5), (38, 21, 4), (18, 27, 5)] { bit(x, y, w, 1, c.2) }
        case .mushroom:
            let s = (RGB("#efe2c8"), RGB("#fffaf0"), RGB("#c6b08c"))
            blob(b, 28 * k, 29 * k, 8 * k, 10 * k, s)
            for y in 3..<35 {
                let v = (Double(y) + 0.5 - 33.5) / 30.5
                let w = Int((33 * max(0, 1 - v * v).squareRoot()).rounded())
                for x in (42 - w)..<(42 + w) {
                    let u = Double(x - 42) / 33
                    let edge = x == 42 - w || x == 41 + w || y == 3 || y == 34
                    b.set(x, y, edge ? mix(c.2, ink, 0.5) : y > 28 ? c.2 : u < -0.15 && v < -0.35 && v > -0.85 ? c.1 : u > 0.55 ? c.2 : c.0)
                }
            }
            for (x, y, r) in [(20, 9, 2), (34, 7, 2), (39, 15, 1), (26, 14, 1)] { bit(x, y, r + 2, r + 1, RGB("#e6c39b")) }
        case .potato:
            blob(b, 28 * k, 21 * k, 23 * k, 15 * k, t)
            for (x, y) in [(16, 18), (27, 28), (38, 17), (33, 23), (21, 26), (42, 24)] {
                bit(x, y, 2, 1, c.2)
                bit(x + 1, y + 1, 1, 1, c.2)
            }
        }
        return b
    }

    /// a little heap of it, cut up
    static func heap(_ b: PixelBuffer, _ i: Kitchen.Ing, _ cx: Int, _ cy: Int) {
        let c = skin(i)
        for (dx, dy) in [(-7, 1), (6, 2), (0, -4), (-1, 4)] { slice(b, i, cx + dx, cy + dy, c) }
    }

    /// one cut slice
    static func slice(_ b: PixelBuffer, _ i: Kitchen.Ing, _ x: Int, _ y: Int, _ c: (RGB, RGB, RGB, RGB)? = nil) {
        let c = c ?? skin(i)
        let edge = mix(c.2, ink, 0.35)
        let rows = ["..eee..", ".esssE.", "esiiisE", "esiIisE", "esiiisE", ".essSE.", "..EEE.."]
        b.sprite(rows, ["e": edge, "E": edge, "s": c.0, "S": c.2, "i": c.3, "I": i == .tomato ? RGB("#f7dc8a") : i == .carrot ? c.0 : mix(c.3, c.1, 0.5)], x - 3, y - 3)
    }

    /// what an order needs, 10 × 10
    static func icon(_ b: PixelBuffer, _ i: Kitchen.Ing, _ x: Int, _ y: Int) {
        let g = whole(i)
        b.sprite(g.0, g.1.mapValues { RGB($0) }, x, y)
    }

    /// the small whole vegetables, also used on tickets and posters
    public static func whole(_ i: Kitchen.Ing) -> ([String], [Character: String]) {
        switch i {
        case .tomato:
            return (["....gg....", "..gGggGg..", ".rrrrrrrr.", "rrRrrrrrrr", "rRrrrrrrrr", "rrrrrrrrrr", "rrrrrrrrrr", ".rrrrrrrr.", "..rrrrrr..", "...rrrr..."], ["r": "#c4453f", "R": "#f08a80", "g": "#4d6b52", "G": "#8a9a72"])
        case .onion:
            return (["....gg....", "....g.....", "...pPPp...", "..pPppPp..", ".pPpppppp.", ".pppppPpp.", ".pppppppp.", "..pppppp..", "...pppp...", "....ww...."], ["p": "#9c4f6e", "P": "#c98fa6", "g": "#8a9a72", "w": "#e0c9a0"])
        case .carrot:
            return (["....gG.g..", ".....gGg..", "....ooo...", "....oOo...", "...ooOo...", "...oooo...", "..ooOo....", "..ooo.....", ".ooo......", ".o........"], ["o": "#e07a3a", "O": "#f2a65a", "g": "#4d6b52", "G": "#8a9a72"])
        case .mushroom:
            return (["...bbbb...", ".bbBbbbbb.", "bbbbbbBbbb", "bBbbbbbbbb", "bbbbbbbbbb", "...cccc...", "...cccc...", "...cCcc...", "...cccc...", "..cccccc.."], ["b": "#8a5a3c", "B": "#c89a5c", "c": "#efe3cb", "C": "#d6c29c"])
        case .potato:
            return (["..........", "...pppp...", ".ppPpppp..", "ppppppdpp.", "pPpppppppp", "ppppdppppp", "pppppppPpp", ".pppppppp.", "..pppppp..", ".........."], ["p": "#c9a46a", "P": "#e2c48a", "d": "#8a6a36"])
        }
    }

    static func bowl(_ b: PixelBuffer, _ x: Int, _ y: Int, _ c: RGB) {
        b.sprite([".kkkkkkkkkk.", "ksSssssssssk", "kwsssssssswk", "kwwwwwwwwwWk", ".kwwwwwwwWk.", "..kwwwwwWk..", "...kkkkkk..."],
                 ["k": ink, "s": c, "S": mix(c, paper, 0.5), "w": paper, "W": RGB("#d9c7a4")], x - 6, y - 4)
    }

    static func coin(_ b: PixelBuffer, _ x: Int, _ y: Int, turn: Int = 0) {
        let w = [7, 5, 2, 5][((turn % 4) + 4) % 4]
        b.rect(x - w / 2 - 1, y - 2, w + 2, 5, goldDark)
        b.rect(x - w / 2, y - 3, w, 7, goldDark)
        b.rect(x - w / 2, y - 2, w, 5, gold)
        if w > 4 { b.rect(x - w / 2 + 1, y - 1, 1, 3, RGB("#fff0b8")) }
    }

    /// small numbers and a plus sign, 3 × 5
    static func number(_ b: PixelBuffer, _ s: String, _ x: Int, _ y: Int, _ c: RGB, shadow: RGB = ink) {
        let d: [Character: [String]] = ["0": ["xxx", "x.x", "x.x", "x.x", "xxx"], "1": [".x.", "xx.", ".x.", ".x.", "xxx"], "2": ["xxx", "..x", "xxx", "x..", "xxx"], "3": ["xxx", "..x", ".xx", "..x", "xxx"],
                                        "4": ["x.x", "x.x", "xxx", "..x", "..x"], "5": ["xxx", "x..", "xxx", "..x", "xxx"], "6": ["xxx", "x..", "xxx", "x.x", "xxx"], "7": ["xxx", "..x", ".x.", ".x.", ".x."],
                                        "8": ["xxx", "x.x", "xxx", "x.x", "xxx"], "9": ["xxx", "x.x", "xxx", "..x", "xxx"], "+": ["...", ".x.", "xxx", ".x.", "..."]]
        var cx = x
        for ch in s {
            guard let rows = d[ch] else { continue }
            for (ox, oy) in [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1)] { b.sprite(rows, ["x": shadow], cx + ox, y + oy) }
            b.sprite(rows, ["x": c], cx, y)
            cx += 4
        }
    }

    static func star(_ b: PixelBuffer, _ x: Int, _ y: Int, _ c: RGB) {
        b.sprite(["...x...", "...x...", "xxxxxxx", ".xxxxx.", ".xx.xx.", ".x...x."], ["x": c], x, y)
    }

    /// tongues of flame along a line, `h` tall
    static func flames(_ b: PixelBuffer, x: Int, y: Int, w: Int, h: Double, clock: Double, seed: Double = 0) {
        for i in 0..<w {
            let edge = min(1, Double(min(i, w - 1 - i)) / (w > 60 ? 9 : 5) + 0.12)
            let a = sin(Double(i) * 0.55 + clock * 9 + seed) * 0.5 + 0.5, q = sin(Double(i) * 0.23 - clock * 13 + seed * 2) * 0.5 + 0.5
            let t = Int((h * edge * (0.35 + 0.4 * a + 0.25 * q)).rounded())
            for j in 0..<max(0, t) {
                let k = Double(j) / Double(max(1, t))
                b.set(x + i, y - j, k < 0.3 ? RGB("#fff0a8") : k < 0.6 ? RGB("#ffc247") : k < 0.85 ? RGB("#f07f2e") : RGB("#c93f2c"))
            }
        }
    }
}

extension KitchenArt {
    /// the poster (GamePosters): the hatch busy, one of you chopping and the other stirring
    static func poster(_ me: AvatarConfig, _ them: AvatarConfig, _ clock: Double) -> PixelBuffer {
        let l = Layout(height: 390, top: 45, bottom: 8)
        var s = Kitchen.State(chop: .a, shift: 5, startAt: 0, seed: 1)
        for (i, d) in [Kitchen.Dish.curry, .tomatoSoup, .stirFry, .carrotSoup].enumerated() { s.orders.append(Kitchen.Order(id: i + 3, dish: d, at: 0, until: 60_000)) }
        s.nextId = 9
        s.board = (.carrot, Int(clock * 3) % 4)
        s.pot = [.potato, .tomato, .onion]
        s.cookStart = 8_000
        let b = posterStage.paint(s, now: 10_000, clock: clock, layout: l, mine: .a, looks: [.a: me, .b: them])
        let out = PixelBuffer(GamePosters.width, GamePosters.height)
        // (a little wider than the kitchen: its edges carry on)
        for y in 0..<out.h {
            for x in 0..<out.w {
                let i = ((y + l.bench + 4 - out.h) * W + max(0, min(W - 1, x - 6))) * 4
                out.set(x, y, RGB(b.data[i], b.data[i + 1], b.data[i + 2]))
            }
        }
        return out
    }
    private static let posterStage = KitchenStage()
}

/// what the kitchen's doing on this screen, from one picture to the next
public final class KitchenStage {
    typealias A = KitchenArt

    private struct Customer {
        var order: Kitchen.Order
        var look: AvatarConfig
        var x: Double
        /// served or fed up, and when
        var left: (happy: Bool, at: Double)?
    }

    private struct Flight {
        enum What { case cut(Kitchen.Ing), bowl(RGB, coins: Int, to: Int) }
        var what: What
        var from: (Double, Double)
        var to: (Double, Double)
        var at: Double
        var secs: Double
        /// the spot on the pass it's landing on (drawn once it's there)
        var slot: Int?
        var lift: Double
    }

    private struct Bit {
        var x: Double, y: Double, vx: Double, vy: Double, at: Double, c: RGB
    }

    private var customers: [Customer] = []
    private var flights: [Flight] = []
    private var bits: [Bit] = []
    private var pays: [(x: Double, y: Double, coins: Int, at: Double)] = []
    private var last: Kitchen.State?
    private var lastClock: Double = 0
    private var chopAt: Double = -9
    private var stirAt: Double = -9
    private var stirred: Double = 0
    private var dropAt: Double = -9
    private var burntAt: Double = -9
    private var outAt: Double = -9
    private var still: (key: String, buf: PixelBuffer)?
    private var people: [String: PixelBuffer] = [:]
    private var bigs: [Kitchen.Ing: PixelBuffer] = [:]

    public init() {}

    /* ---------- taps ---------- */

    /// what's under a tap at (x, y) in the picture
    public static func hit(_ x: Int, _ y: Int, _ l: KitchenArt.Layout, chopping: Bool) -> KitchenArt.Spot? {
        if y >= l.pass - 4 && y < l.station - 2 { return chopping ? .board : .pass(max(0, min(3, (x - 2) / 44))) }
        if y < l.station - 2 { return chopping ? (y > l.hatch ? .board : nil) : (y > l.hatch ? .pot : nil) }
        if chopping {
            return y >= l.crates - 3 ? .crate(Kitchen.Ing.allCases[max(0, min(4, (x - 2) / 35))]) : .board
        }
        return y >= l.crates + 6 && x < 44 ? .bin : .pot
    }

    /* ---------- what changed ---------- */

    private func shownX(_ k: Int, of n: Int) -> Double { Double(24 + k * 44) }

    private func note(_ s: Kitchen.State, _ l: KitchenArt.Layout, chopping: Bool, clock: Double) {
        defer { last = s }
        // someone new at the hatch, and who's gone
        let ids = Set(s.orders.map(\.id))
        let served = last.map { s.served > $0.served } ?? false
        for i in customers.indices where customers[i].left == nil && !ids.contains(customers[i].order.id) {
            // (served: they wait for the bowl to reach them)
            let happy = served && s.news?.kind == "served" && s.news?.dish == customers[i].order.dish
            customers[i].left = (happy, clock + (happy ? 0.45 : 0))
        }
        for o in s.orders {
            if let i = customers.firstIndex(where: { $0.order.id == o.id }) { customers[i].order = o } else {
                customers.append(Customer(order: o, look: Wardrobe.random(seeded(o.id &* 7919 &+ Int(s.startAt.truncatingRemainder(dividingBy: 100_000)))), x: last == nil ? shownX(customers.count, of: 4) : 210, left: nil))
            }
        }
        guard let p = last, p.startAt == s.startAt else {
            flights = []
            bits = []
            pays = []
            return
        }
        let small = (board: (63.0, Double(l.bench - 4)), pot: (117.0, Double(l.bench - 12)))
        let board = chopping ? (Double(l.board.x), Double(l.board.y)) : small.board
        let pot = chopping ? small.pot : (Double(l.mouth.x), Double(l.mouth.y))
        // a chop
        let was = p.board?.chops ?? 0
        let onPass = s.pass.count > p.pass.count
        if (s.board?.chops ?? 0) > was || (onPass && p.board != nil) {
            chopAt = clock
            if let i = s.board?.ing ?? p.board?.ing {
                let c = A.skin(i)
                for k in 0..<7 {
                    let r = hash(clock * 91 + Double(k)), q = hash(clock * 37 + Double(k) * 3)
                    bits.append(Bit(x: board.0 + (r - 0.5) * 34, y: board.1 - 4, vx: (r - 0.5) * 110, vy: -50 - q * 50, at: clock, c: k % 2 == 0 ? c.3 : c.0))
                }
            }
        }
        // cut up, and over to the pass
        if onPass, let i = s.pass.last {
            let k = s.pass.count - 1, to = l.slot(k)
            flights.append(Flight(what: .cut(i), from: board, to: (Double(to.x), Double(to.y)), at: clock + 0.06, secs: 0.28, slot: k, lift: 14))
        }
        // into the pot
        if s.pot.count > p.pot.count, let i = s.pot.last {
            let k = p.pass.firstIndex(of: i) ?? 0, from = l.slot(k)
            flights.append(Flight(what: .cut(i), from: (Double(from.x), Double(from.y)), to: pot, at: clock, secs: 0.3, slot: nil, lift: 26))
            dropAt = clock + 0.3
        }
        // a stir
        if let a = p.cookStart, let c = s.cookStart, c < a {
            stirAt = clock
            stirred += 1
        }
        // out it goes
        if served, let d = s.news?.dish, let i = customers.firstIndex(where: { $0.left?.happy == true && $0.left!.at > clock }) {
            flights.append(Flight(what: .bowl(A.soup(d.needs), coins: s.news?.coins ?? 0, to: customers[i].order.id), from: pot, to: (customers[i].x, Double(l.hatch - 8)), at: clock, secs: 0.45, slot: nil, lift: 34))
        }
        if s.burnt > p.burnt { burntAt = clock }
        if p.fire > 0 && s.fire == 0 { outAt = clock }
        if s.fire < p.fire {
            for k in 0..<5 {
                let r = hash(clock * 51 + Double(k))
                bits.append(Bit(x: pot.0 + (r - 0.5) * 60, y: pot.1 - 20, vx: (r - 0.5) * 40, vy: -10 - r * 30, at: clock, c: RGB("#cfe6f2")))
            }
        }
    }

    /* ---------- the picture ---------- */

    /// `now` is the host's clock (ms), like the times in the state; `clock` this screen's, in seconds
    public func paint(_ s: Kitchen.State, now: Double, clock: Double, layout l: KitchenArt.Layout, mine: Side, looks: [Side: AvatarConfig]) -> PixelBuffer {
        let chopping = s.chop == mine
        if last != s { note(s, l, chopping: chopping, clock: clock) }
        let dt = max(0, min(0.1, clock - lastClock))
        lastClock = clock
        let b = PixelBuffer(A.W, l.H)
        b.data = backdrop(l, chopping).data

        hatch(b, s, l, now: now, clock: clock, dt: dt, chopping: chopping)
        room(b, s, l, now: now, clock: clock, mine: mine, looks: looks)
        passShelf(b, s, l, clock: clock, chopping: chopping)
        if chopping { boardStation(b, s, l, clock: clock) } else { stove(b, s, l, now: now, clock: clock) }
        flying(b, l, clock: clock)

        // a flash as it catches
        if clock - burntAt < 0.12 { b.rect(0, 0, b.w, b.h, RGB("#ffb347"), 110) }
        return b
    }

    /// everything that never moves
    private func backdrop(_ l: KitchenArt.Layout, _ chopping: Bool) -> PixelBuffer {
        let key = "\(l.H) \(l.top) \(l.bottom) \(chopping)"
        if let s = still, s.key == key { return s.buf }
        let b = PixelBuffer(A.W, l.H)
        // the street outside the hatch, in the evening
        for y in 0..<l.hatch {
            let k = Double(y) / Double(l.hatch)
            for x in 0..<A.W {
                let d = BAYER4[y & 3][x & 3]
                b.set(x, y, mix(RGB("#2c2a4a"), RGB("#c9785a"), (min(1, k * 1.15) * 7 + d - 0.5).rounded(.down) / 7))
            }
        }
        for (x, w, h) in [(0, 26, 46), (26, 20, 34), (46, 30, 54), (76, 18, 38), (94, 34, 48), (128, 22, 60), (150, 30, 40)] {
            let y = l.hatch - h
            b.rect(x, y, w, h, RGB("#3a2f48"))
            b.rect(x, y, w, 1, RGB("#544361"))
            var wy = y + 5
            while wy < l.hatch - 6 {
                var wx = x + 4
                while wx < x + w - 5 {
                    if hash(Double(wx * 31 + wy * 17)) > 0.45 { b.rect(wx, wy, 3, 4, hash(Double(wx + wy * 7)) > 0.5 ? RGB("#f2c46b") : RGB("#8a6a78")) }
                    wx += 7
                }
                wy += 9
            }
        }
        // an awning over it, and a string of lights
        let aw = l.top + 2
        b.rect(0, 0, A.W, aw, RGB("#33211e"))
        for x in 0..<A.W {
            let stripe = (x / 12) % 2 == 0
            let e = x % 12
            let drop = e == 0 || e == 11 ? 6 : e == 1 || e == 10 ? 8 : 9
            b.rect(x, aw, 1, drop, stripe ? RGB("#c0503f") : RGB("#f3e4c6"))
            b.set(x, aw + drop - 1, stripe ? RGB("#8e3330") : RGB("#cdb58c"))
        }
        b.rect(0, aw, A.W, 1, RGB("#1f1412"))
        // the posts either side
        for x in [0, A.W - 4] {
            b.rect(x, aw, 4, l.hatch - aw, A.woodDark)
            b.rect(x + 1, aw, 1, l.hatch - aw, A.wood)
        }
        // the kitchen behind you: tiles, a shelf, pans on hooks
        let top = l.hatch + 7
        for y in top..<l.H {
            for x in 0..<A.W {
                let row = (y - top) / 8, joint = (y - top) % 8 == 0 || (x + (row % 2) * 8) % 16 == 0
                b.set(x, y, joint ? RGB("#c9d0bb") : hash(Double((x + (row % 2) * 8) / 16 * 13 + row * 7)) > 0.8 ? RGB("#dfe5d2") : RGB("#e8ecdc"))
            }
        }
        b.rect(0, top, A.W, 3, RGB("#93a184"), 120)
        // a rail with things on hooks between the two of you
        b.rect(66, top + 5, 48, 1, A.steelDark)
        for (x, r) in [(73, 5), (89, 7), (106, 5)] {
            b.rect(x, top + 5, 1, 4, A.steelDark)
            A.blob(b, Double(x) + 0.5, Double(top + 9 + r), Double(r), Double(r), x == 89 ? (RGB("#c87f4e"), RGB("#eab07e"), RGB("#8c4f2c")) : (A.steel, A.steelLight, A.steelDark))
        }
        // spices on a shelf
        for (x0, n) in [(2, 2), (162, 2)] {
            b.rect(x0, top + 16, 17, 2, A.woodDark)
            for k in 0..<n {
                let c = [RGB("#c0503f"), RGB("#d9a441"), RGB("#6f8f5a")][(k + x0) % 3]
                b.rect(x0 + 2 + k * 7, top + 9, 5, 7, A.ink)
                b.rect(x0 + 3 + k * 7, top + 11, 3, 4, c)
                b.rect(x0 + 3 + k * 7, top + 9, 3, 1, A.paper)
            }
        }
        // the bench you're both behind
        b.rect(0, l.bench, A.W, 3, A.woodLight)
        b.rect(0, l.bench + 3, A.W, 1, A.woodDeep)
        b.rect(0, l.bench + 4, A.W, l.pass - l.bench - 4, A.wood)
        for x in stride(from: 0, to: A.W, by: 30) {
            b.rect(x, l.bench + 4, 1, l.pass - l.bench - 4, A.woodDark)
            b.rect(x + 13, l.bench + 9, 5, 1, A.woodDeep)
        }
        // the pass
        b.rect(0, l.pass - 2, A.W, 31, A.steelDeep)
        b.rect(0, l.pass - 2, A.W, 1, A.steelLight)
        b.rect(0, l.pass - 1, A.W, 2, A.steel)
        b.rect(0, l.pass + 27, A.W, 2, A.steelDark)
        for k in 0..<4 {
            let c = l.slot(k)
            A.ellipse(b, c.x, c.y + 2, 18, 10, RGB("#2b3037"))
            A.ellipse(b, c.x, c.y + 1, 18, 10, RGB("#f1e6cf"))
            A.ellipse(b, c.x, c.y + 1, 14, 7, RGB("#ddcdac"))
            A.ellipse(b, c.x, c.y + 1, 13, 6, RGB("#efe3c8"))
        }
        // your station's worktop
        let st = l.station - 2
        b.rect(0, st, A.W, l.H - st, RGB("#7c5138"))
        for y in stride(from: st, to: l.H, by: 14) {
            b.rect(0, y, A.W, 1, RGB("#5e3a28"))
            b.rect(0, y + 1, A.W, 1, RGB("#90613f"))
            for k in 0..<5 {
                let x = Int(hash(Double(y * 3 + k)) * 170)
                b.rect(x, y + 4 + k * 2 % 8, 8 + k * 3, 1, RGB("#6d4630"))
            }
        }
        if chopping {
            // the big board, with its handle
            let y0 = l.station + 5, h = l.crates - 9 - y0
            b.rect(12, y0 + 3, 158, h, RGB("#4a2c1e"), 150)
            A.box(b, 10, y0, 160, h, RGB("#dcae74"), A.woodDeep)
            b.rect(11, y0 + 1, 158, 2, RGB("#f0cb95"))
            b.rect(11, y0 + h - 5, 158, 4, RGB("#a97845"))
            for k in 0..<9 {
                let y = y0 + 7 + Int(hash(Double(k) * 5.1) * Double(h - 16)), x = 14 + Int(hash(Double(k) * 9.7) * 110)
                b.rect(x, y, 20 + k * 3, 1, RGB("#cc9a60"))
            }
            b.rect(154, y0 + 6, 8, 8, A.woodDeep)
            b.rect(155, y0 + 7, 6, 6, RGB("#7c5138"))
        }
        still = (key, b)
        return b
    }

    private func person(_ look: AvatarConfig, clock: Double, seed: Double, chef: Bool) -> PixelBuffer {
        let bob = Int((clock * 1.7 + seed).rounded(.down)) % 2
        let blink = (clock + seed * 1.3).truncatingRemainder(dividingBy: 3.7) < 0.14
        let key = "\(look.hashValue) \(bob) \(blink) \(chef)"
        if let p = people[key] { return p }
        let r = renderCharacter(look, .stand, CharacterFrame(blink: blink, bob: bob))
        let b = PixelBuffer(24, 58)
        b.blit(r.buf, 0, 10)
        if chef {
            // an apron and a tall white hat
            let t = 10 + r.headTop + 10
            b.rect(9, t + 2, 6, 14, A.paper)
            b.rect(8, t + 5, 8, 11, A.paper)
            b.rect(8, t + 15, 8, 1, RGB("#d3c3a3"))
            b.rect(9, t, 1, 2, A.paper)
            b.rect(14, t, 1, 2, A.paper)
            b.sprite(["..kkkkkkkkk..", ".kwwwkwwwwwk.", "kwwwwwwwwwwwk", "kwWwwwwwWwwwk", ".kwwWwwwwwwk.", "..kwwwwwwwk..", "..kwWwWwWwk..", "..kWWWWWWWk.."], ["k": RGB("#4a3a36"), "w": RGB("#fffdf6"), "W": RGB("#dfd3bb")], 6, 10 + r.headTop - 7)
        }
        if people.count > 80 { people.removeAll() }
        people[key] = b
        return b
    }

    /// only the rows above `y` (the rest is behind a counter)
    private static func upTo(_ y: Int, _ b: PixelBuffer, _ src: PixelBuffer, _ x: Int, _ top: Int) {
        for j in 0..<min(src.h, max(0, y - top)) {
            for i in 0..<src.w {
                let k = (j * src.w + i) * 4
                if src.data[k + 3] != 0 { b.set(x + i, top + j, RGB(src.data[k], src.data[k + 1], src.data[k + 2])) }
            }
        }
    }

    /// the customers, and what they want
    private func hatch(_ b: PixelBuffer, _ s: Kitchen.State, _ l: KitchenArt.Layout, now: Double, clock: Double, dt: Double, chopping: Bool) {
        // the string of lights
        for k in 0..<9 {
            let x = 8 + k * 20, y = l.top + 13 + (k % 2)
            let on = Int(clock * 1.5 + Double(k)) % 5 != 0
            b.rect(x, y, 3, 3, on ? RGB("#ffe08a") : RGB("#c9924a"))
            b.rect(x + 1, y - 1, 1, 1, A.ink)
        }
        var k = 0
        var next: [Customer] = []
        for var c in customers {
            var hop = 0
            if let left = c.left {
                let t = clock - left.at
                if t > 1.1 { continue }
                if t > 0 {
                    if left.happy { hop = t < 0.5 ? Int(abs(sin(t * 12)) * 5) : 0 }
                    if t > (left.happy ? 0.5 : 0.15) { c.x -= dt * 230 }
                }
            } else {
                let want = shownX(k, of: s.orders.count)
                c.x += (want - c.x) * min(1, dt * 9)
                k += 1
            }
            let left = c.order.until - now, frac = max(0, min(1, left / (c.order.until - c.order.at)))
            let cross = c.left == nil && left < 9000
            let x = Int(c.x.rounded()) + (cross && Int(clock * 14) % 2 == 0 ? 1 : 0)
            Self.upTo(l.hatch, b, person(c.look, clock: clock, seed: Double(c.order.id), chef: false), x - 12, l.hatch - 44 - hop)
            if let l2 = c.left, clock > l2.at {
                if l2.happy {
                    b.sprite([".rr.rr.", "rRrrrrr", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."], ["r": RGB("#d9475b"), "R": RGB("#ffc2cb")], x - 3, l.hatch - 46 - Int((clock - l2.at) * 12))
                } else {
                    b.sprite(["r.r", "rr.", ".rr", "r.r"], ["r": RGB("#d9475b")], x + 10, l.hatch - 33)
                }
            } else if c.left == nil {
                bubble(b, c.order, x, l, frac: frac, cross: cross, clock: clock, ready: !chopping && Kitchen.sameDish(c.order.dish.needs, s.pot) && s.orders.first(where: { Kitchen.sameDish($0.dish.needs, s.pot) })?.id == c.order.id)
                if cross { b.sprite(["r.r", "rr.", ".rr", "r.r"], ["r": RGB("#e0485f")], x + 10, l.hatch - 32) }
            }
            next.append(c)
        }
        customers = next
        // the counter in front of them
        b.rect(0, l.hatch, A.W, 3, A.woodLight)
        b.rect(0, l.hatch + 3, A.W, 3, A.wood)
        b.rect(0, l.hatch + 6, A.W, 1, A.woodDeep)
    }

    private func bubble(_ b: PixelBuffer, _ o: Kitchen.Order, _ x: Int, _ l: KitchenArt.Layout, frac: Double, cross: Bool, clock: Double, ready: Bool) {
        let n = o.dish.needs.count, w = 41, x0 = max(1, min(A.W - w - 1, x - w / 2)), y = l.bubble - (ready ? Int(clock * 4) % 2 : 0)
        let edge = ready ? A.gold : cross ? RGB("#c4453f") : A.ink
        A.box(b, x0, y, w, 21, A.paper, edge)
        b.rect(x - 2, y + 20, 5, 1, A.paper)
        b.rect(x - 1, y + 21, 3, 1, A.paper)
        b.set(x, y + 22, edge)
        b.set(x - 2, y + 21, edge)
        b.set(x + 2, y + 21, edge)
        let gap = n == 3 ? 2 : 6, all = n * 10 + (n - 1) * gap
        for (k, i) in o.dish.needs.enumerated() { A.icon(b, i, x0 + (w - all) / 2 + k * (10 + gap), y + 3) }
        // how long they'll wait
        b.rect(x0 + 4, y + 15, w - 8, 3, RGB("#d8c8a6"))
        let c = frac < 0.25 ? RGB("#c4453f") : frac < 0.55 ? RGB("#e2a13c") : RGB("#6f9a5a")
        b.rect(x0 + 4, y + 15, Int((Double(w - 8) * frac).rounded(.up)), 3, c)
    }

    /// the two of you at your benches
    private func room(_ b: PixelBuffer, _ s: Kitchen.State, _ l: KitchenArt.Layout, now: Double, clock: Double, mine: Side, looks: [Side: AvatarConfig]) {
        let y = l.bench - 46
        // (you stand to the outside, with the board and the pot between you)
        let cx = 63, px = 117
        for (seat, x) in [(s.chop, 34), (s.cook, 146)] {
            let look = looks[seat] ?? (seat == .a ? Wardrobe.defaultA : Wardrobe.defaultB)
            let busy = seat == s.chop ? clock - chopAt < 0.12 : clock - stirAt < 0.15
            // (down to the bench and no further: on a short screen it's too thin to hide your legs, which hung over the pass)
            Self.upTo(l.bench, b, person(look, clock: clock, seed: seat == .a ? 0 : 0.9, chef: true), x - 12, y + (busy ? 1 : 0))
            if seat == mine {
                let my = max(l.hatch + 9, y - 3) + Int(clock * 2) % 2
                b.sprite(["kkkkkkk", "kyyyyyk", ".kyyyk.", "..kyk..", "...k..."], ["k": A.ink, "y": A.gold], x - 3, my)
            }
        }
        // the bench again, over your legs
        b.rect(0, l.bench, A.W, 3, A.woodLight)
        b.rect(0, l.bench + 3, A.W, 1, A.woodDeep)
        b.rect(0, l.bench + 4, A.W, l.pass - l.bench - 6, A.wood)
        for x in stride(from: 0, to: A.W, by: 30) {
            b.rect(x, l.bench + 4, 1, l.pass - l.bench - 6, A.woodDark)
            b.rect(x + 13, l.bench + 9, 5, 1, A.woodDeep)
        }
        // the small board, and what's on it
        A.box(b, cx - 15, l.bench - 4, 30, 5, RGB("#e0b57c"), A.woodDeep)
        if let bd = s.board {
            if bd.chops >= Kitchen.chops { A.slice(b, bd.ing, cx, l.bench - 6) } else { A.icon(b, bd.ing, cx - 5, l.bench - 13) }
        }
        let k = clock - chopAt < 0.1 ? 0 : 5
        b.rect(cx - 13, l.bench - 12 - k, 2, 8, A.steelLight)
        b.rect(cx - 13, l.bench - 16 - k, 2, 4, A.ink)
        // the small pot
        let pot = Kitchen.potState(s, now: now)
        if pot == .cooking || pot == .done || pot == .burning { A.flames(b, x: px - 9, y: l.bench - 1, w: 18, h: 4, clock: clock) }
        A.box(b, px - 12, l.bench - 14, 24, 13, A.steel, A.steelDeep)
        b.rect(px - 11, l.bench - 13, 22, 2, s.pot.isEmpty ? A.steelDark : A.soup(s.pot))
        b.rect(px - 9, l.bench - 10, 2, 7, A.steelLight)
        b.rect(px - 15, l.bench - 11, 3, 2, A.steelDeep)
        b.rect(px + 12, l.bench - 11, 3, 2, A.steelDeep)
        if pot != .empty {
            let sx = px + Int((sin(stirred * 1.6 + (pot == .cooking ? clock * 2 : 0)) * 6).rounded())
            b.rect(sx, l.bench - 23, 2, 11, A.woodDark)
        }
        if pot == .cooking || pot == .done { steam(b, px, l.bench - 16, clock: clock, w: 16, h: 12, c: A.paper) }
        if pot == .burning { steam(b, px, l.bench - 16, clock: clock * 1.6, w: 18, h: 16, c: RGB("#4a4040")) }
        if s.fire > 0 { A.flames(b, x: px - 18, y: l.bench - 1, w: 36, h: 14 + Double(s.fire) * 2.2, clock: clock, seed: 2) }
    }

    private func steam(_ b: PixelBuffer, _ cx: Int, _ y: Int, clock: Double, w: Int, h: Int, c: RGB) {
        for k in 0..<5 {
            let t = (clock * 0.7 + Double(k) * 0.21).truncatingRemainder(dividingBy: 1)
            let x = Double(cx) + (hash(Double(k) * 3.7) - 0.5) * Double(w) + sin(t * 7 + Double(k)) * 2.5
            let r = 1 + Int(t * 3)
            b.rect(Int(x) - r / 2, y - Int(t * Double(h)), r + 1, r, c, 190 * (1 - t))
        }
    }

    private func passShelf(_ b: PixelBuffer, _ s: Kitchen.State, _ l: KitchenArt.Layout, clock: Double, chopping: Bool) {
        let coming = Set(flights.compactMap { f in clock < f.at + f.secs ? f.slot : nil })
        // which of these an order still wants, for the cook
        let wanted: [Kitchen.Ing] = chopping || s.cookStart != nil || s.fire > 0 ? [] : s.orders.filter { Kitchen.fitsDish(s.pot, $0.dish) }.first.map { o in
            var w = o.dish.needs
            for i in s.pot { if let k = w.firstIndex(of: i) { w.remove(at: k) } }
            return w
        } ?? []
        var left = wanted
        for (k, i) in s.pass.enumerated() where k < 4 && !coming.contains(k) {
            let c = l.slot(k)
            var up = 0
            if let w = left.firstIndex(of: i) {
                left.remove(at: w)
                up = Int(clock * 3 + Double(k)) % 2
                A.ellipse(b, c.x, c.y + 1, 18, 10, A.gold)
                A.ellipse(b, c.x, c.y + 1, 16, 8, RGB("#fdf3d6"))
            }
            A.heap(b, i, c.x, c.y - 1 - up)
        }
    }

    /* ---------- chopping ---------- */

    private func boardStation(_ b: PixelBuffer, _ s: Kitchen.State, _ l: KitchenArt.Layout, clock: Double) {
        let c = l.board
        // the crates
        let want = Kitchen.stillNeeded(s)
        for (k, i) in Kitchen.Ing.allCases.enumerated() {
            let x = l.crate(k), y = l.crates
            // (you can still swap it for something else until the first chop)
            let dim = (s.board?.chops ?? 0) > 0
            A.box(b, x, y + 6, 32, 30, A.woodDark, A.woodDeep)
            // (full to the top)
            for (dx, dy) in [(1, 0), (11, -2), (20, 0), (5, 5), (15, 5)] { A.icon(b, i, x + dx, y + dy + 2) }
            b.rect(x + 1, y + 17, 30, 18, A.wood)
            for r in [17, 23, 29] {
                b.rect(x + 1, y + r, 30, 1, A.woodLight)
                b.rect(x + 1, y + r + 5, 30, 1, A.woodDeep)
            }
            A.box(b, x + 8, y + 19, 16, 14, A.paper, A.woodDeep)
            A.icon(b, i, x + 11, y + 21)
            if dim { b.rect(x, y, 32, 36, RGB("#3a241b"), 105) } else if want.contains(i) {
                // someone's waiting for it
                let up = Int(clock * 3 + Double(k)) % 2
                b.sprite(["kkkkkkk", "kyyyyyk", ".kyyyk.", "..kyk..", "...k..."], ["k": A.ink, "y": A.gold], x + 13, y - 6 - up)
            }
        }
        // what's on the board
        let since = clock - chopAt
        if let bd = s.board {
            let v = bigs[bd.ing] ?? A.big(bd.ing)
            bigs[bd.ing] = v
            let part = v.w / 5, cut = min(4, bd.chops), jolt = since < 0.08 ? 1 : 0
            let inside = A.skin(bd.ing).3
            // (each chop frees another piece at the right-hand end)
            let x0 = c.x - v.w / 2 - cut * 2, y0 = c.y - v.h / 2 + jolt
            A.ellipse(b, c.x, y0 + v.h - 2, 44, 5, RGB("#b98a54"))
            for x in 0..<v.w {
                let seg = min(4, x / part), free = max(0, seg - (4 - cut))
                let dx = free * 6
                for y in 0..<v.h {
                    let i = (y * v.w + x) * 4
                    if v.data[i + 3] == 0 { continue }
                    let face = free > 0 && x % part == 0 && x / part < 5
                    b.set(x0 + x + dx, y0 + y + (free > 0 ? (free % 2) : 0), face ? inside : RGB(v.data[i], v.data[i + 1], v.data[i + 2]))
                }
            }
            // the knife, over the next cut
            let down = since < 0.07 ? 1.0 : since < 0.2 ? 1 - (since - 0.07) / 0.13 : 0
            knife(b, x0 + (4 - min(3, cut)) * part - 2, y0 - 26 + Int(down * 26))
            // four notches: how many chops are left
            for k in 0..<Kitchen.chops {
                A.box(b, c.x - 29 + k * 15, l.crates - 21, 13, 6, k < bd.chops ? A.gold : RGB("#c79a63"), A.woodDeep)
            }
        } else {
            knife(b, 142, c.y - 20)
        }
    }

    /// 11 × 48: the handle up, the blade down, its tip at the bottom
    private func knife(_ b: PixelBuffer, _ x: Int, _ y: Int) {
        A.box(b, x + 1, y, 8, 18, RGB("#7a3b32"))
        b.rect(x + 3, y + 2, 2, 14, RGB("#a85a4a"))
        for k in [4, 9, 14] { b.rect(x + 5, y + k, 2, 2, A.steelLight) }
        for j in 0..<30 {
            let w = j < 20 ? 11 : 11 - (j - 19)
            b.rect(x, y + 18 + j, w, 1, A.ink)
            if w > 2 && j < 29 {
                b.rect(x + 1, y + 18 + j, w - 2, 1, RGB("#cfd8dc"))
                b.set(x + 1, y + 18 + j, RGB("#f7fafa"))
                b.set(x + 2, y + 18 + j, RGB("#f7fafa"))
                b.set(x + w - 2, y + 18 + j, RGB("#8d9aa2"))
            }
        }
    }

    /* ---------- cooking ---------- */

    private func stove(_ b: PixelBuffer, _ s: Kitchen.State, _ l: KitchenArt.Layout, now: Double, clock: Double) {
        let pot = Kitchen.potState(s, now: now), m = l.mouth
        let rx = 56.0, ry = 11.0
        let base = l.H - l.bottom - 26
        // the stove
        A.box(b, 24, base, 132, l.H - base + 2, A.steelDeep, A.ink)
        b.rect(25, base + 1, 130, 2, A.steel)
        for x in stride(from: 34, to: 150, by: 8) { b.rect(x, base - 2, 5, 3, A.ink) }
        for k in 0..<4 {
            let x = 48 + k * 26
            A.blob(b, Double(x), Double(base + 14), 6, 6, (RGB("#4d565f"), A.steelLight, A.ink))
            b.rect(x - 1, base + 9, 2, 5, pot != .empty && pot != .filling && k < 2 ? RGB("#ff8f3d") : A.paper)
        }
        let hot = pot == .cooking || pot == .done || pot == .burning
        let bodyTop = m.y, bodyBottom = base - (hot ? 9 : 4)
        if hot { A.flames(b, x: 48, y: base - 1, w: 84, h: 13, clock: clock) }
        // the pot's body, lit down its left side
        for x in 0..<Int(rx * 2) {
            let u = (Double(x) + 0.5 - rx) / rx
            let sag = Int(((1 - u * u).squareRoot() * ry).rounded())
            let y0 = bodyTop, y1 = bodyBottom - Int(ry) / 2 + sag / 2
            let c = u < -0.94 || u > 0.94 ? A.ink : u < -0.72 ? A.steelDark : u < -0.42 ? A.steelLight : u < -0.3 ? RGB("#e4ebec") : u < 0.35 ? A.steel : u < 0.7 ? A.steelDark : A.steelDeep
            b.rect(m.x - Int(rx) + x, y0, 1, max(1, y1 - y0), c)
            b.set(m.x - Int(rx) + x, y1, A.ink)
        }
        // its handles
        for (x, w) in [(m.x - 67, 13), (m.x + 54, 13)] {
            A.box(b, x, bodyTop + 9, w, 8, A.steelDeep)
            b.rect(x + 3, bodyTop + 11, w - 6, 3, RGB("#7c5138"))
        }
        // its mouth, and what's in it
        A.ellipse(b, m.x, m.y, rx + 1, ry + 1, A.ink)
        A.ellipse(b, m.x, m.y, rx, ry, A.steelLight)
        A.ellipse(b, m.x, m.y + 1, rx - 3, ry - 2, A.steelDeep)
        let landed = flights.contains { f in if case .cut = f.what, f.slot == nil, clock < f.at + f.secs { return true } else { return false } } ? s.pot.dropLast() : s.pot[...]
        if !landed.isEmpty {
            let c = pot == .burning ? mix(A.soup(s.pot), RGB("#2b1a14"), 0.6) : A.soup(Array(landed))
            A.ellipse(b, m.x, m.y + 2, rx - 5, ry - 3, mix(c, A.ink, 0.25))
            A.ellipse(b, m.x, m.y + 3, rx - 7, ry - 4, c)
            b.rect(m.x - 34, m.y - 2, 16, 1, mix(c, A.paper, 0.45))
            let turn = stirred * 0.9 + (pot == .cooking ? clock * 0.8 : 0)
            for (k, i) in landed.enumerated() {
                for q in 0..<3 {
                    let a = turn + Double(k) * 0.9 + Double(q) * 2.09
                    let bobbing = hot ? Int(clock * 5 + Double(k + q)) % 2 : 0
                    A.slice(b, i, m.x + Int(cos(a) * (18 + Double(q) * 11)), m.y + 2 + Int(sin(a) * 4) - bobbing)
                }
            }
            if hot {
                for k in 0..<8 {
                    let t = (clock * 1.8 + Double(k) * 0.37).truncatingRemainder(dividingBy: 1)
                    let x = m.x - 38 + Int(hash(Double(k) + (clock * 1.8 + Double(k) * 0.37).rounded(.down)) * 76)
                    if t < 0.7 { b.rect(x, m.y + 1 - Int(t * 3), t < 0.4 ? 2 : 3, t < 0.4 ? 2 : 3, mix(c, A.paper, 0.55)) }
                }
            }
        }
        // a splash as something goes in
        let sp = clock - dropAt
        if sp >= 0 && sp < 0.25 { for k in 0..<6 { b.rect(m.x - 15 + k * 6, m.y - Int(sin(sp / 0.25 * Double.pi) * Double(6 + k % 3 * 4)), 2, 2, A.paper) } }
        // the spoon
        if pot != .empty {
            let a = stirred * 1.5 + (clock - stirAt < 0.2 ? (clock - stirAt) * 7 : 1.4)
            let ex = m.x + Int(cos(a) * 24), ey = m.y + 1 + Int(sin(a) * 4)
            for k in 0..<40 {
                let x = ex + k * 14 / 40, y = ey - k
                b.rect(x, y, 5, 1, A.woodDeep)
                b.rect(x + 1, y, 3, 1, A.wood)
                b.set(x + 1, y, A.woodLight)
            }
        }
        // the front of the rim, over the spoon and the soup's edge
        for x in -Int(rx)...Int(rx) {
            let u = Double(x) / rx
            let y = m.y + Int(((1 - u * u).squareRoot() * ry).rounded())
            b.rect(m.x + x, y, 1, 2, abs(u) > 0.9 ? A.steelDark : u < 0 ? RGB("#e4ebec") : A.steelLight)
        }
        // how it's coming along, on the pot's side
        let gy = min(bodyBottom - 14, m.y + 22)
        if pot == .cooking, let c = s.cookStart {
            let k = max(0, min(1, (now - c) / Kitchen.cookMs))
            A.box(b, m.x - 32, gy, 64, 8, RGB("#3a2a26"))
            b.rect(m.x - 30, gy + 2, Int(60 * k), 4, A.gold)
            b.rect(m.x - 30, gy + 2, Int(60 * k), 1, RGB("#fff0b8"))
        } else if pot == .done || pot == .burning, let c = s.cookStart {
            // cooked: the time left before it catches
            let k = 1 - max(0, min(1, (now - c - Kitchen.cookMs) / Kitchen.burnMs))
            A.box(b, m.x - 32, gy, 64, 8, RGB("#3a2a26"))
            b.rect(m.x - 30, gy + 2, Int(60 * k), 4, pot == .done ? RGB("#7fb069") : RGB("#d9402f"))
            if pot == .done {
                for k in 0..<4 {
                    let t = (clock * 1.3 + Double(k) * 0.25).truncatingRemainder(dividingBy: 1)
                    let x = m.x + [-50, 46, -30, 34][k], y = m.y - 6 - [6, 10, 18, 20][k]
                    if t < 0.5 {
                        b.rect(x, y - 2, 1, 5, RGB("#fff3c4"))
                        b.rect(x - 2, y, 5, 1, RGB("#fff3c4"))
                    }
                }
            }
        }
        if pot == .cooking || pot == .done { steam(b, m.x, m.y - 6, clock: clock, w: 70, h: 24, c: A.paper) }
        if pot == .burning { for k in 0..<2 { steam(b, m.x - 14 + k * 28, m.y - 4, clock: clock * 1.5 + Double(k), w: 50, h: 34, c: RGB("#3d3434")) } }
        // the bin
        let y = l.crates + 8, can = s.fire == 0 && pot != .empty
        A.box(b, 3, y, 20, 28, can ? RGB("#6d7f6a") : RGB("#5b5850"), A.ink)
        A.box(b, 1, y - 3, 24, 6, can ? RGB("#8fa389") : RGB("#77736a"), A.ink)
        b.rect(10, y - 5, 6, 2, A.ink)
        for k in 0..<3 { b.rect(7 + k * 5, y + 7, 2, 16, A.ink, 120) }
        // on fire
        if s.fire > 0 {
            let h = 30 + Double(s.fire) * 7
            A.flames(b, x: 8, y: base + 6, w: 164, h: h, clock: clock, seed: 1)
            A.flames(b, x: 24, y: base + 6, w: 132, h: h * 0.7, clock: clock * 1.2, seed: 4)
            steam(b, m.x, m.y - 30, clock: clock * 1.3, w: 120, h: 40, c: RGB("#3d3434"))
        } else if clock - outAt < 1.2 {
            for k in 0..<3 { steam(b, 40 + k * 50, m.y + 10, clock: clock * 1.2 + Double(k), w: 50, h: 50, c: RGB("#e7ecef")) }
        }
    }

    /* ---------- things in the air ---------- */

    private func flying(_ b: PixelBuffer, _ l: KitchenArt.Layout, clock: Double) {
        for f in flights {
            let t = (clock - f.at) / f.secs
            if t < 0 || t > 1 { continue }
            let e = t * t * (3 - 2 * t)
            let x = f.from.0 + (f.to.0 - f.from.0) * e, y = f.from.1 + (f.to.1 - f.from.1) * e - sin(t * Double.pi) * f.lift
            switch f.what {
            case .cut(let i): A.heap(b, i, Int(x), Int(y))
            case .bowl(let c, _, _):
                A.bowl(b, Int(x), Int(y), c)
                steam(b, Int(x), Int(y) - 6, clock: clock * 2, w: 6, h: 6, c: A.paper)
            }
        }
        for f in flights where clock >= f.at + f.secs {
            if case .bowl(_, let coins, _) = f.what, coins > 0 { pays.append((f.to.0, f.to.1, coins, clock)) }
        }
        flights.removeAll { clock >= $0.at + $0.secs }
        for p in pays {
            let t = clock - p.at
            if t > 1.1 { continue }
            let x = Int(p.x), y = Int(p.y) - 6 - Int(min(1, t * 1.8) * 12)
            A.coin(b, x - 9, y + 2, turn: Int(t * 14))
            A.number(b, "+\(p.coins)", x - 3, y, A.gold)
        }
        pays.removeAll { clock - $0.at > 1.1 }
        for q in bits {
            let t = clock - q.at
            if t > 0.5 { continue }
            b.rect(Int(q.x + q.vx * t), Int(q.y + q.vy * t + 260 * t * t), 2, 2, q.c)
        }
        bits.removeAll { clock - $0.at > 0.5 }
    }
}
