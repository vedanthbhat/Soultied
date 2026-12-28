import Foundation

/*
 * Coasters, from above: the coffee table on a rug in the front room, a goal at each end, your faces on the coasters
 * and a bottle cap between you. (28 Dec: it was the website's table, at half this much detail.) Two pixels to one of
 * the table's own units; the table sits in the middle of the screen, with what you'd find round it.
 */
public final class CoasterStage {
    typealias G = GameScenes
    typealias K = KitchenArt
    /// pixels to a unit
    public static let k = 2
    public static let tableW = Int(Coasters.w) * k, tableH = Int(Coasters.h) * k

    /// how it all fits a screen: the picture's size, where the table is in it, and how many points a pixel takes
    public struct Fit: Equatable, Sendable {
        public let w: Int
        public let h: Int
        public let x: Int
        public let y: Int
        public let unit: Double

        /// `top`: how much of the screen the bar and the score take
        public init(width: Double, height: Double, top: Double) {
            let u = min(width / Double(CoasterStage.tableW + 16), (height - top) / Double(CoasterStage.tableH + 22))
            unit = max(0.5, u)
            w = Int((width / unit).rounded(.up))
            h = Int((height / unit).rounded(.up))
            x = (w - CoasterStage.tableW) / 2
            let bar = Int(top / unit)
            y = bar + max(8, (h - bar - CoasterStage.tableH) / 3)
        }
    }

    public struct Look {
        /// in the table's units, already turned round for you (your goal at the bottom)
        public var cap: (x: Double, y: Double)
        public var capR = Coasters.puckR
        public var mine: (x: Double, y: Double)
        public var theirs: (x: Double, y: Double)
        /// where the cap's been, newest first
        public var trail: [(x: Double, y: Double)] = []
        /// the last touches: where, and how long ago
        public var hits: [(x: Double, y: Double, age: Double)] = []
        /// how lively the cap is, 0 to 1
        public var heat = 0.0
        /// a goal just now: 1 yours, -1 theirs, and how long ago
        public var goal = 0
        public var goalAge = 9.0
        public init(cap: (Double, Double), mine: (Double, Double), theirs: (Double, Double)) {
            self.cap = cap
            self.mine = mine
            self.theirs = theirs
        }
    }

    private var still: (Fit, [UInt8])?
    private var faces: [Int: PixelBuffer] = [:]
    public init() {}

    public func paint(_ s: Look, me: AvatarConfig, them: AvatarConfig, tones: (me: Side, them: Side), fit f: Fit, clock: Double) -> PixelBuffer {
        let b = PixelBuffer(f.w, f.h)
        if let q = still, q.0 == f { b.data = q.1 } else {
            room(b, f)
            still = (f, b.data)
        }
        let k = Double(Self.k)
        func px(_ p: (x: Double, y: Double)) -> (Int, Int) { (f.x + Int((p.x * k).rounded()), f.y + Int((p.y * k).rounded())) }
        // the goals: each in the colour of whoever defends it
        for (top, side) in [(true, tones.them), (false, tones.me)] {
            let c = BoardArt.tone(side), y = top ? f.y : f.y + Self.tableH - 6, x0 = f.x + Int(Coasters.goalX0) * Self.k, w = Int(Coasters.goalX1 - Coasters.goalX0) * Self.k
            b.rect(x0, top ? y + 5 : y, w, 1, c.base)
            for q in [x0 - 4, x0 + w] { b.rect(q, y - 1, 4, 8, G.ink); b.rect(q + 1, y, 2, 6, c.base); b.rect(q + 1, y, 1, 6, c.light) }
            let scored = s.goal != 0 && s.goalAge < 1.1 && (s.goal == 1) == top
            if scored {
                let a = 1 - s.goalAge / 1.1
                G.glow(b, x0 + w / 2, top ? y + 4 : y + 2, 60, c.light, 230 * a)
                for q in 0..<26 {
                    let an = (top ? 0.1 : 3.24) + Double(q) / 26 * 2.94, r = (0.3 + hash(Double(q) * 3.3)) * 90 * s.goalAge
                    b.rect(x0 + w / 2 + Int(cos(an) * r), (top ? y + 4 : y) + Int(sin(an) * r), 3, 3, [c.base, c.light, G.white, RGB("#ff8a6a")][q % 4], 255 * a)
                }
            }
        }
        // where the cap's been
        for (i, p) in s.trail.enumerated() {
            let q = px(p), a = 1 - Double(i) / Double(max(1, s.trail.count)), hot = s.heat > 0.45
            G.disc(b, q.0, q.1, max(1, s.capR * k * 0.85 * a), hot ? mix(RGB("#ffb03a"), RGB("#ff5a3a"), 1 - a) : G.cream, (hot ? 130 : 26 + 60 * s.heat) * a)
        }
        coaster(b, px(s.theirs), them, tones.them, 1)
        coaster(b, px(s.mine), me, tones.me, 0)
        cap(b, px(s.cap), Int(s.capR * k), s.heat, clock)
        for h in s.hits where h.age < 0.3 {
            let q = px((h.x, h.y)), r = 5 + h.age * 60
            for n in 0..<7 { let a = Double(n) / 7 * 6.283 + h.x; b.rect(q.0 + Int(cos(a) * r), q.1 + Int(sin(a) * r), 2, 2, n % 2 == 0 ? G.white : G.amber, 255 * (1 - h.age / 0.3)) }
        }
        return b
    }

    /// cork, a ring of your colour, and your face
    private func coaster(_ b: PixelBuffer, _ p: (Int, Int), _ look: AvatarConfig, _ side: Side, _ slot: Int) {
        let r = Coasters.malletR * Double(Self.k), c = BoardArt.tone(side)
        G.disc(b, p.0 + 2, p.1 + 3, r, G.black, 80)
        G.disc(b, p.0, p.1, r, G.ink)
        G.disc(b, p.0, p.1, r - 1, RGB("#c89a5c"))
        G.disc(b, p.0 - 1, p.1 - 1, r - 2, RGB("#dcb37a"))
        G.disc(b, p.0, p.1, r - 2.4, c.base)
        G.disc(b, p.0, p.1, r - 4.6, c.dark)
        G.disc(b, p.0, p.1, r - 5.4, mix(c.dark, G.ink, 0.35))
        let key = look.hashValue
        if faces.count > 6 { faces.removeAll() }
        let face = faces[key] ?? {
            // head and collar, from the standing figure
            let q = renderCharacter(look, .stand), t = PixelBuffer(24, 22), top = max(0, q.headTop - 1)
            for y in 0..<22 { for x in 0..<24 where q.buf.alphaAt(x, top + y) > 0 { let i = ((top + y) * q.buf.w + x) * 4; t.set(x, y, RGB(q.buf.data[i], q.buf.data[i + 1], q.buf.data[i + 2])) } }
            faces[key] = t
            return t
        }()
        for y in 0..<22 {
            for x in 0..<24 {
                let i = (y * 24 + x) * 4, dx = Double(x) - 11.5, dy = Double(y) - 10
                if face.data[i + 3] == 0 || (dy > 0 && dx * dx + dy * dy > (r - 3) * (r - 3)) { continue }
                b.set(p.0 - 12 + x, p.1 - 11 + y, RGB(face.data[i], face.data[i + 1], face.data[i + 2]))
            }
        }
    }

    /// a crimped bottle cap, glowing once it's really going
    private func cap(_ b: PixelBuffer, _ p: (Int, Int), _ r: Int, _ heat: Double, _ clock: Double) {
        let R = Double(r)
        if heat > 0.3 { G.glow(b, p.0, p.1, R * 2.6, RGB("#ff9a3a"), 190 * heat) }
        G.disc(b, p.0 + 2, p.1 + 2, R, G.black, 90)
        G.disc(b, p.0, p.1, R + 0.6, G.ink)
        for k in 0..<12 { let a = Double(k) / 12 * 6.283 + clock * 3; b.set(p.0 + Int((cos(a) * R).rounded()), p.1 + Int((sin(a) * R).rounded()), RGB("#f0b8b0")) }
        G.disc(b, p.0, p.1, R - 1.2, RGB("#c4392f"))
        G.disc(b, p.0 - 1, p.1 - 1, R - 3, RGB("#e8604f"))
        b.sprite(["y.y", "yyy", ".y."], ["y": RGB("#fff1c2")], p.0 - 1, p.1 - 1)
        b.rect(p.0 - 4, p.1 - 5, 3, 1, G.white, 220)
    }

    /* ---------- the room ---------- */

    private func room(_ b: PixelBuffer, _ f: Fit) {
        // floorboards
        for y in 0..<f.h {
            let r = y / 18
            for x in 0..<f.w {
                let board = (x + r * 53) / 76, c = [RGB("#6e4630"), RGB("#66402c"), RGB("#744b34")][Int(hash(Double(board * 7 + r * 13)) * 3) % 3]
                b.set(x, y, y % 18 == 0 || (x + r * 53) % 76 == 0 ? RGB("#4a2c1f") : c)
            }
        }
        for k in 0..<(f.h * f.w / 420) { b.rect(Int(hash(Double(k) * 3.7) * Double(f.w)), Int(hash(Double(k) * 9.1) * Double(f.h)), 6 + k % 9, 1, RGB("#5a3826")) }
        // the rug, fringed at both ends
        let rx0 = -4, rx1 = f.w + 4, ry0 = f.y - 16, ry1 = f.y + Self.tableH + 20
        for x in stride(from: rx0, to: rx1, by: 4) { for y in [ry0 - 5, ry1] { b.rect(x, y, 2, 5, RGB("#e8d2a6")) } }
        for y in ry0..<ry1 {
            for x in max(0, rx0)..<min(f.w, rx1) {
                let e = min(y - ry0, ry1 - 1 - y), z = (x + e) % 12 < 6 ? x % 12 : 11 - x % 12
                b.set(x, y, e < 2 ? RGB("#7a2f34") : e < 5 ? RGB("#e0b062") : e < 11 ? (z < 6 ? RGB("#2f6b6a") : RGB("#a8433f")) : e < 13 ? RGB("#e0b062") : (x + y) % 2 == 0 ? RGB("#a8433f") : RGB("#a03c3a"))
            }
        }
        // what's lying about, where there's room
        let low = f.y + Self.tableH + 26
        if f.h - low > 40 {
            mugTop(b, 30, low + 24, G.mint)
            book(b, f.w - 74, low + 8)
            b.rect(76, low + 18, 34, 12, G.ink)
            b.rect(77, low + 19, 32, 10, RGB("#3a3a44"))
            for k in 0..<4 { b.rect(82 + k * 6, low + 22, 3, 3, [RGB("#d9475b"), G.white, G.white, G.amber][k]) }
        }
        // the table: its shadow, its edge, its planks
        let x = f.x, y = f.y, w = Self.tableW, h = Self.tableH
        b.rect(x - 2, y + 4, w + 10, h + 8, G.black, 90)
        rounded(b, x - 8, y - 8, w + 16, h + 16, 30, G.ink)
        rounded(b, x - 7, y - 7, w + 14, h + 14, 29, RGB("#8a5530"))
        rounded(b, x - 6, y - 6, w + 12, h + 12, 28, RGB("#b97b48"))
        rounded(b, x - 2, y - 2, w + 4, h + 4, 29, RGB("#5e3a22"))
        let cr = Coasters.cornerR * Double(Self.k)
        for j in 0..<h {
            for i in 0..<w {
                let cx = Double(i) < cr ? cr - Double(i) - 0.5 : Double(i) > Double(w) - cr ? Double(i) + 0.5 - (Double(w) - cr) : 0
                let cy = Double(j) < cr ? cr - Double(j) - 0.5 : Double(j) > Double(h) - cr ? Double(j) + 0.5 - (Double(h) - cr) : 0
                if cx * cx + cy * cy > cr * cr { continue }
                let plank = i / 25, c = [RGB("#cf9558"), RGB("#c78b4e"), RGB("#d69e62"), RGB("#ca9054")][Int(hash(Double(plank) * 3.7) * 4) % 4]
                let grain = hash(Double(plank * 17 + j / 26) * 1.3) > 0.55 && (i + Int(3 * sin(Double(j) * 0.05 + Double(plank)))) % 9 == 0
                b.set(x + i, y + j, i % 25 == 0 ? RGB("#9c6634") : grain ? RGB("#b67c44") : c)
            }
        }
        // chalked on: the line across, the ring, the ends
        let chalk = RGB("#f6e6c4"), mid = y + h / 2
        for i in stride(from: 4, to: w - 4, by: 6) { b.rect(x + i, mid, 4, 1, chalk, 190) }
        for (cx, cy, r) in [(x + w / 2, mid, 27.0), (x + w / 2, y, 44.0), (x + w / 2, y + h, 44.0)] {
            for a in 0..<220 where a % 7 != 0 {
                let t = Double(a) / 220 * 6.283, px = cx + Int((cos(t) * r).rounded()), py = cy + Int((sin(t) * r).rounded())
                if py > y + 6 && py < y + h - 7 { b.set(px, py, chalk, 190) }
            }
        }
        b.sprite(G.smallHeart, ["r": chalk, "R": chalk], x + w / 2 - 3, mid - 3)
        // the goals: a slot in each end
        let g0 = x + Int(Coasters.goalX0) * Self.k, gw = Int(Coasters.goalX1 - Coasters.goalX0) * Self.k
        for gy in [y - 8, y + h] { b.rect(g0, gy, gw, 8, RGB("#1d100c")); b.rect(g0, gy == y + h ? gy : gy + 7, gw, 1, RGB("#3a2418")) }
        b.rect(g0, y, gw, 3, RGB("#1d100c"), 150)
        b.rect(g0, y + h - 3, gw, 3, RGB("#1d100c"), 150)
        // rings from last night's mugs
        for (cx, cy) in [(x + 46, y + 92), (x + w - 40, y + h - 70)] { for a in 0..<80 { let t = Double(a) / 80 * 6.283; b.set(cx + Int((cos(t) * 13).rounded()), cy + Int((sin(t) * 13).rounded()), RGB("#8f5a2e"), a % 11 < 8 ? 90 : 30) } }
    }

    private func rounded(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ r: Int, _ c: RGB) {
        for j in 0..<h {
            let e = min(j, h - 1 - j), d = e < r ? r - Int((Double(r * r) - Double((r - e) * (r - e))).squareRoot()) : 0
            b.rect(x + d, y + j, w - d * 2, 1, c)
        }
    }

    private func mugTop(_ b: PixelBuffer, _ x: Int, _ y: Int, _ c: RGB) {
        G.disc(b, x + 2, y + 3, 14, G.black, 80)
        b.rect(x + 11, y - 4, 10, 8, G.ink)
        b.rect(x + 12, y - 3, 8, 6, c)
        b.rect(x + 13, y - 1, 5, 2, G.ink)
        G.disc(b, x, y, 14, G.ink)
        G.disc(b, x, y, 13, c)
        G.disc(b, x, y, 10, RGB("#4a2818"))
        G.disc(b, x - 1, y - 1, 8, RGB("#7a4a2c"))
        b.rect(x - 5, y - 5, 4, 1, RGB("#c08a5c"))
    }

    private func book(_ b: PixelBuffer, _ x: Int, _ y: Int) {
        b.rect(x + 3, y + 4, 52, 34, G.black, 80)
        b.rect(x, y, 52, 34, G.ink)
        b.rect(x + 1, y + 1, 50, 32, RGB("#2f5d8f"))
        b.rect(x + 1, y + 1, 6, 32, RGB("#234a75"))
        b.rect(x + 14, y + 8, 28, 3, RGB("#f3d9a4"))
        b.rect(x + 18, y + 14, 20, 2, RGB("#f3d9a4"))
        b.sprite(G.smallHeart, G.smallPal, x + 25, y + 21)
    }
}
