import Foundation

/*
 * The other games' posters (Vedanth, 28 Dec: Tied, Trust Fall, Trap Swap and Kitchen Rush had good cards; the rest had
 * a little icon on a colour). Each is a place of its own with the two of you in it, playing it: a jar in a night
 * meadow, a pond at sundown, a rooftop, a chai courtyard. 192 × 112 pixels, like the flagship games' (GamePosters).
 *
 * What never moves is painted once for each game and pair of looks (`still`); what's alive is drawn over it, by
 * `clock` (seconds). You're on the left in amber, your person's on the right in mint, as in the games themselves.
 */
enum GameScenes {
    typealias K = KitchenArt
    static let W = GamePosters.width, H = GamePosters.height
    static let ink = RGB("#2a1b18")
    static let amber = RGB("#ffc94a"), amberLight = RGB("#fff4c2"), amberDark = RGB("#b8741f")
    static let mint = RGB("#7fe0c0"), mintLight = RGB("#eafff6"), mintDark = RGB("#2f8f78")
    static let white = RGB("#ffffff"), black = RGB("#000000"), cream = RGB("#fbf3e2")

    static let kinds: [GameKind] = [.fireflies, .boats, .doodle, .noughts, .fence, .lanterns, .tug, .quickdraw, .rps, .coasters, .ludo, .chess, .carrom, .movein, .snack, .halfway, .guesswho, .copyme]

    struct Two { let me: AvatarConfig; let them: AvatarConfig }

    static func paint(_ k: GameKind, _ me: AvatarConfig, _ them: AvatarConfig, _ clock: Double) -> PixelBuffer? {
        let p = Two(me: me, them: them)
        switch k {
        case .fireflies: return scene("fireflies", p, firefliesStill) { fireflies($0, p, clock) }
        case .boats: return scene("boats", p, boatsStill) { boats($0, p, clock) }
        case .doodle: return scene("doodle", p, doodleStill) { doodle($0, p, clock) }
        case .noughts: return scene("noughts", p, noughtsStill) { noughts($0, p, clock) }
        case .fence: return scene("fence", p, fenceStill) { fence($0, p, clock) }
        case .lanterns: return scene("lanterns", p, lanternsStill) { lanterns($0, p, clock) }
        case .tug: return scene("tug", p, tugStill) { tug($0, p, clock) }
        case .quickdraw: return scene("quickdraw", p, quickdrawStill) { quickdraw($0, p, clock) }
        case .rps: return scene("rps", p, rpsStill) { rps($0, p, clock) }
        case .coasters: return scene("coasters", p, coastersStill) { coasters($0, p, clock) }
        case .ludo: return scene("ludo", p, ludoStill) { ludo($0, p, clock) }
        case .chess: return scene("chess", p, chessStill) { chess($0, p, clock) }
        case .carrom: return scene("carrom", p, carromStill) { carrom($0, p, clock) }
        case .movein: return scene("movein", p, moveinStill) { movein($0, p, clock) }
        case .snack: return scene("snack", p, snackStill) { snack($0, p, clock) }
        case .halfway: return scene("halfway", p, halfwayStill) { halfway($0, p, clock) }
        case .guesswho: return scene("guesswho", p, guesswhoStill) { guesswho($0, p, clock) }
        case .copyme: return scene("copyme", p, copymeStill) { copyme($0, p, clock) }
        default: return nil
        }
    }

    static func escapeRooms(_ me: AvatarConfig, _ them: AvatarConfig, _ clock: Double) -> PixelBuffer {
        let p = Two(me: me, them: them)
        return scene("escape", p, escapeStill) { escape($0, p, clock) }
    }

    /* ---------- once, and every frame ---------- */

    private static var stills: [String: [UInt8]] = [:]
    static let climbers = PlatformArt.Painter()

    private static func scene(_ name: String, _ p: Two, _ still: (PixelBuffer, Two) -> Void, _ live: (PixelBuffer) -> Void) -> PixelBuffer {
        let b = PixelBuffer(W, H), key = "\(name)|\(p.me.hashValue)|\(p.them.hashValue)"
        if let d = stills[key] { b.data = d } else {
            still(b, p)
            if stills.count > 40 { stills.removeAll() }
            stills[key] = b.data
        }
        live(b)
        return b
    }

    /* ---------- light and shapes ---------- */

    /// a fade through some colours, in dithered bands
    static func fade(_ b: PixelBuffer, _ y0: Int, _ y1: Int, _ c: [RGB], x0: Int = 0, x1: Int = W, bands: Double = 6) {
        let n = c.count - 1
        for y in max(0, y0)..<max(max(0, y0), min(b.h, y1)) {
            let k = Double(y - y0) / Double(max(1, y1 - y0 - 1)) * Double(n)
            let i = min(n - 1, Int(k)), f = k - Double(i), row = BAYER4[y & 3]
            for x in x0..<x1 { b.set(x, y, mix(c[i], c[i + 1], min(1, (f * bands + row[x & 3]).rounded(.down) / bands))) }
        }
    }

    /// light round a point, falling off in dithered steps
    static func glow(_ b: PixelBuffer, _ cx: Int, _ cy: Int, _ r: Double, _ c: RGB, _ a: Double, squash: Double = 1) {
        let rr = Int(r), ry = Int(r * squash)
        for y in max(0, cy - ry)...max(max(0, cy - ry), min(b.h - 1, cy + ry)) {
            for x in max(0, cx - rr)...max(max(0, cx - rr), min(b.w - 1, cx + rr)) {
                let u = Double(x - cx) / r, v = Double(y - cy) / (r * squash), d = u * u + v * v
                if d >= 1 { continue }
                let q = 1 - d.squareRoot(), s = ((q * q * 6 + BAYER4[y & 3][x & 3]).rounded(.down)) / 6
                if s > 0 { b.set(x, y, c, min(255, a * s)) }
            }
        }
    }

    /// a mound inside a frame: nothing of it past the edges
    static func mound(_ b: PixelBuffer, _ cx: Int, _ cy: Int, _ rx: Double, _ ry: Double, _ c: RGB, in f: (x0: Int, y0: Int, x1: Int, y1: Int)) {
        for y in f.y0..<f.y1 { for x in f.x0..<f.x1 { let u = Double(x - cx) / rx, v = Double(y - cy) / ry; if u * u + v * v <= 1 { b.set(x, y, c) } } }
    }

    static func disc(_ b: PixelBuffer, _ cx: Int, _ cy: Int, _ r: Double, _ c: RGB, _ a: Double = 255) { WidgetArt.disc(b, cx, cy, r, c, a) }

    static func poly(_ b: PixelBuffer, _ p: [(Double, Double)], _ c: RGB, _ a: Double = 255) {
        let ys = p.map { $0.1 }
        let lo = max(0, Int(ys.min()!.rounded(.down))), hi = min(b.h - 1, Int(ys.max()!.rounded(.up)))
        if lo > hi { return }
        for y in lo...hi {
            let yy = Double(y) + 0.5
            var xs: [Double] = []
            for i in p.indices {
                let (x1, y1) = p[i], (x2, y2) = p[(i + 1) % p.count]
                if (y1 <= yy) != (y2 <= yy) { xs.append(x1 + (yy - y1) / (y2 - y1) * (x2 - x1)) }
            }
            xs.sort()
            var i = 0
            while i + 1 < xs.count {
                let l = Int(xs[i].rounded()), r = Int(xs[i + 1].rounded())
                if r > l { b.rect(l, y, r - l, 1, c, a) }
                i += 2
            }
        }
    }

    static func line(_ b: PixelBuffer, _ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ c: RGB, _ a: Double = 255, thick: Int = 1) {
        let n = max(1, Int(max(abs(x1 - x0), abs(y1 - y0)).rounded()))
        for i in 0...n {
            let k = Double(i) / Double(n), x = Int((x0 + (x1 - x0) * k).rounded()), y = Int((y0 + (y1 - y0) * k).rounded())
            if thick == 1 { b.set(x, y, c, a) } else { b.rect(x - thick / 2, y - thick / 2, thick, thick, c, a) }
        }
    }

    /// something hanging between two points
    static func sag(_ b: PixelBuffer, _ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ drop: Double, _ c: RGB, each: ((Int, Int, Int) -> Void)? = nil, every: Int = 14) {
        var k = 0
        for x in x0...x1 {
            let t = Double(x - x0) / Double(max(1, x1 - x0)), y = Int((Double(y0) + Double(y1 - y0) * t + drop * 4 * t * (1 - t)).rounded())
            b.set(x, y, c)
            if (x - x0) % every == every / 2 {
                each?(x, y, k)
                k += 1
            }
        }
    }

    /// a flat thing seen from the front and a little above: its far edge `w0` wide at `y0`, its near edge `w1` at `y1`
    struct Flat {
        let cx: Double, y0: Double, y1: Double, w0: Double, w1: Double
        /// u and v from 0 to 1, across and towards you
        func at(_ u: Double, _ v: Double) -> (x: Double, y: Double, k: Double) {
            let w = 1 / (1 / w0 - v * (1 / w0 - 1 / w1))
            return (cx + (u - 0.5) * w, y0 + (w - w0) / (w1 - w0) * (y1 - y0), w / w1)
        }
        func fill(_ b: PixelBuffer, _ c: (Double, Double, Int, Int) -> RGB?) {
            for y in Int(y0)..<Int(y1) {
                let w = w0 + (Double(y) + 0.5 - y0) / (y1 - y0) * (w1 - w0), v = (1 / w0 - 1 / w) / (1 / w0 - 1 / w1)
                let l = Int((cx - w / 2).rounded()), r = Int((cx + w / 2).rounded())
                for x in l..<r { if let q = c((Double(x) + 0.5 - cx) / w + 0.5, v, x, y) { b.set(x, y, q) } }
            }
        }
    }

    /// a low disc lying on something flat: a coaster, a carrom man, a Ludo token's foot
    static func puck(_ b: PixelBuffer, _ x: Double, _ y: Double, _ r: Double, _ c: RGB, _ light: RGB, _ dark: RGB, tall: Int = 2) {
        let cx = Int(x.rounded()), cy = Int(y.rounded())
        K.ellipse(b, cx + 1, cy + tall + 1, r + 1, r * 0.55 + 1, black, 70)
        K.ellipse(b, cx, cy + tall, r + 1, r * 0.55 + 1, ink)
        K.ellipse(b, cx, cy, r + 1, r * 0.55 + 1, ink)
        K.ellipse(b, cx, cy + tall - 1, r, r * 0.55, dark)
        K.ellipse(b, cx, cy, r, r * 0.55, c)
        K.ellipse(b, cx, cy, r * 0.62, r * 0.34, light)
        if r > 4 { K.ellipse(b, cx, cy, r * 0.42, r * 0.23, c) }
    }

    /* ---------- the two of you ---------- */

    static func cloth(_ a: AvatarConfig) -> Swatch { Wardrobe.find(Wardrobe.clothColors, a.topColor) }
    static func skin(_ a: AvatarConfig) -> Swatch { Wardrobe.find(Wardrobe.skinTones, a.skin) }

    /// one of you, `x` your middle and `feet` where you stand. `lean`: pixels sideways for each one up. `cut`: nothing
    /// from this row down (you're behind something)
    @discardableResult
    static func person(_ b: PixelBuffer, _ look: AvatarConfig, _ x: Int, _ feet: Int, clock: Double = 0, seed: Double = 0, flip: Bool = false, lean: Double = 0, cut: Int = 999, sit: Bool = false, shadow: Bool = true, dim: (RGB, Double)? = nil, free: [Int] = []) -> Body {
        let blink = (clock + seed * 1.3 + 1).truncatingRemainder(dividingBy: 3.7) < 0.14
        let bob = sin((clock + seed) * 2.2) > 0.3 ? 1 : 0
        var frame = CharacterFrame(blink: blink, bob: bob)
        frame.noLeft = free.contains(flip ? 1 : -1)
        frame.noRight = free.contains(flip ? -1 : 1)
        let r = renderCharacter(look, sit ? .sit : .stand, frame)
        if shadow { K.ellipse(b, x, feet, 10, 2.4, black, 70) }
        for j in 0..<r.buf.h {
            let y = feet - r.anchor.y + j
            if y >= cut { break }
            let off = Int((Double(r.anchor.y - j) * lean).rounded())
            for i in 0..<r.buf.w {
                let q = (j * r.buf.w + i) * 4
                if r.buf.data[q + 3] == 0 { continue }
                var c = RGB(r.buf.data[q], r.buf.data[q + 1], r.buf.data[q + 2])
                if let d = dim { c = mix(c, d.0, d.1) }
                b.set(x + off + (flip ? 12 - i : i - 12), y, c)
            }
        }
        // the shoulders: three rows down from the collar
        let up = r.anchor.y - (r.headTop + 13)
        return Body(look: look, x: x + Int((Double(up) * lean).rounded()), y: feet - up, dim: dim)
    }

    /// where a figure's shoulders are, for its arms (`person` hands it back)
    struct Body {
        let look: AvatarConfig
        /// between the shoulders
        let x: Int
        let y: Int
        let dim: (RGB, Double)?
    }

    /// how long an arm is, shoulder to hand: it never stretches past this
    static let armLength = 11.5

    /// An arm of a figure drawn with that side `free` (-1 the left of the picture, 1 the right), its hand going for
    /// (x, y). It's joined at the shoulder, bends at the elbow, and stops at arm's length. Where the hand ended up, so
    /// what it's holding can be in it. (Until 28 Dec arms were loose bars laid over the figure: they started at the
    /// jaw, stretched to anything, and the figure's own two were still there.)
    @discardableResult
    static func reach(_ b: PixelBuffer, _ f: Body, _ side: Int, _ x: Int, _ y: Int, long armLength: Double = armLength) -> (x: Int, y: Int) {
        let sx = Double(f.x + (side < 0 ? -5 : 4)), sy = Double(f.y)
        var dx = Double(x) - sx, dy = Double(y) - sy
        let far = (dx * dx + dy * dy).squareRoot()
        if far > armLength { dx *= armLength / far; dy *= armLength / far }
        let d = max(0.5, min(far, armLength)), half = armLength / 2 + 0.4
        // the elbow: out to the side, or down, whichever's natural
        let bend = max(0, half * half - d * d / 4).squareRoot()
        var nx = -dy / d, ny = dx / d
        if ny * 1.2 + nx * Double(side) * 0.8 < 0 { nx = -nx; ny = -ny }
        let ex = sx + dx / 2 + nx * bend, ey = sy + dy / 2 + ny * bend, hx = sx + dx, hy = sy + dy
        let c = cloth(f.look), s = skin(f.look), bare = f.look.top == "tee"
        func t(_ q: RGB) -> RGB { f.dim.map { mix(q, $0.0, $0.1) } ?? q }
        func dark(_ q: RGB) -> RGB { t(mix(q, black, 0.6)) }
        var dots: [(x: Int, y: Int, c: RGB, l: RGB)] = []
        func run(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ q: Swatch) {
            let n = max(1, Int((max(abs(x1 - x0), abs(y1 - y0)) * 1.5).rounded(.up)))
            for i in 0...n { let k = Double(i) / Double(n); dots.append((Int((x0 + (x1 - x0) * k).rounded()), Int((y0 + (y1 - y0) * k).rounded()), q.base, q.light)) }
        }
        run(sx, sy, ex, ey, c)
        run(ex, ey, hx, hy, bare ? s : c)
        let h = (x: Int(hx.rounded()), y: Int(hy.rounded()))
        for (i, q) in dots.enumerated() where i > 1 { b.rect(q.x - 1, q.y - 1, 4, 4, dark(q.c)) }
        b.rect(h.x - 1, h.y - 1, 4, 4, dark(s.shadow))
        for q in dots { b.rect(q.x, q.y, 2, 2, t(q.c)) }
        for q in dots { b.set(q.x, q.y, t(q.l)) }
        b.rect(h.x, h.y, 2, 2, t(s.base))
        b.set(h.x, h.y, t(s.light))
        return h
    }

    /// a hand on its own, come round from behind somebody
    static func hand(_ b: PixelBuffer, _ of: AvatarConfig, _ x: Int, _ y: Int) {
        let s = skin(of)
        b.sprite([".kk.", "klsk", "kssk", ".kk."], ["k": mix(s.shadow, black, 0.6), "l": s.light, "s": s.base], x - 1, y - 1)
    }

    /// two hands holding, one of each colour
    static func clasp(_ b: PixelBuffer, _ l: AvatarConfig, _ r: AvatarConfig, _ x: Int, _ y: Int) {
        let a = skin(l), c = skin(r)
        b.sprite([".kkkk.", "kaacdk", "kabcck", ".kkkk."], ["k": mix(a.shadow, black, 0.6), "a": a.base, "b": a.light, "c": c.base, "d": c.light], x - 2, y - 1)
    }

    static func bubble(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ h: Int, tail: Int, fill: RGB = RGB("#fffaf0")) {
        K.box(b, x, y, w, h, fill)
        b.rect(tail - 1, y + h - 1, 4, 1, fill)
        b.rect(tail - 2, y + h - 1, 1, 2, ink)
        b.rect(tail - 1, y + h, 3, 1, fill)
        b.rect(tail + 2, y + h - 1, 1, 1, ink)
        b.set(tail + 2, y + h, ink)
        b.rect(tail - 1, y + h + 1, 2, 1, fill)
        b.set(tail + 1, y + h + 1, ink)
        b.set(tail - 2, y + h + 1, ink)
        b.rect(tail - 2, y + h + 2, 2, 1, ink)
    }

    /* ---------- things ---------- */

    static let fly = ["..hhh..", ".hbbbh.", "hbbwbbh", "hbwwwbh", "hbbwbbh", ".hbbbh.", "..hhh.."]
    static func pal(_ mine: Bool) -> Palette { mine ? ["b": amber, "w": amberLight, "h": amberDark, "L": amber, "t": amberDark] : ["b": mint, "w": mintLight, "h": mintDark, "L": mint, "t": mintDark] }
    static let heartRows = [".kkkk...kkkk.", "kRRrrk.krrrrk", "kRwwrrkrrrrdk", "kRwrrrrrrrrdk", "krrrrrrrrrrdk", ".krrrrrrrrdk.", "..krrrrrrdk..", "...krrrrdk...", "....krrdk....", ".....kdk.....", "......k......"]
    static let ringRows = ["....kkkkk....", "..kkRRrrrkk..", ".kRRrrrrrrdk.", ".kRrrkkkrrdk.", "kRrrk...krrdk", "kRrk.....krdk", "krrk.....krdk", "krrk.....krdk", "krrrk...krrdk", ".krrrkkkrrdk.", ".krrrrrrrddk.", "..kkrrrddkk..", "....kkkkk...."]
    static let heartPal: Palette = ["k": RGB("#6e2430"), "r": RGB("#e8604f"), "R": RGB("#ff9d86"), "w": RGB("#ffe3d6"), "d": RGB("#b83c40")]
    static let ringPal: Palette = ["k": RGB("#1d5a50"), "r": RGB("#5fcfae"), "R": RGB("#b6f5df"), "d": RGB("#35957c")]
    static let smallHeart = [".rr.rr.", "rRrrrrr", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."]
    static let smallPal: Palette = ["r": RGB("#e0485f"), "R": RGB("#ffc2cb")]

    static func tree(_ b: PixelBuffer, _ x: Int, _ foot: Int, _ s: Double, _ c: (RGB, RGB, RGB), trunk: RGB = RGB("#5a3a28")) {
        b.rect(x - 2, foot - Int(12 * s), 4, Int(12 * s), trunk)
        b.rect(x + 1, foot - Int(12 * s), 1, Int(12 * s), mix(trunk, ink, 0.5))
        K.blob(b, Double(x) - 7 * s, Double(foot) - 16 * s, 9 * s, 8 * s, c, edge: false)
        K.blob(b, Double(x) + 7 * s, Double(foot) - 17 * s, 9 * s, 8 * s, c, edge: false)
        K.blob(b, Double(x), Double(foot) - 23 * s, 11 * s, 10 * s, c, edge: false)
    }

    static func cloud(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ c: RGB, _ under: RGB) {
        for (dx, dy, r) in [(0.18, -1.0, 0.13), (0.42, -4.0, 0.2), (0.68, -2.0, 0.16), (0.88, 0.0, 0.1)] as [(Double, Double, Double)] {
            K.ellipse(b, x + Int(dx * Double(w)), y + Int(dy), r * Double(w), r * Double(w) * 0.8, c)
        }
        b.rect(x + 2, y + w / 10, w - 4, 2, under)
        b.rect(x + 4, y + w / 10 - 1, w - 8, 1, c)
    }

    static func tufts(_ b: PixelBuffer, _ y0: Int, _ y1: Int, _ n: Int, _ dark: RGB, _ light: RGB, seed: Double = 0) {
        for k in 0..<n {
            let x = Int(hash(Double(k) * 5.1 + seed) * Double(W)), y = y0 + Int(hash(Double(k) * 2.7 + seed + 9) * Double(max(1, y1 - y0)))
            let c = k % 3 == 0 ? light : dark
            b.rect(x, y - 2, 1, 3, c)
            b.rect(x + 2, y - 1, 1, 2, c)
            b.set(x - 1, y - 1, c)
        }
    }

    static func mug(_ b: PixelBuffer, _ x: Int, _ y: Int, _ c: RGB, clock: Double? = nil) {
        K.box(b, x + 8, y + 2, 5, 6, mix(c, ink, 0.25))
        b.rect(x + 9, y + 4, 2, 2, mix(c, ink, 0.7))
        K.box(b, x, y, 10, 11, c)
        b.rect(x + 1, y + 1, 8, 2, RGB("#6b3d26"))
        b.rect(x + 1, y + 3, 1, 7, mix(c, white, 0.5))
        b.rect(x + 7, y + 3, 2, 7, mix(c, ink, 0.22))
        if let t = clock {
            for k in 0..<5 {
                let yy = y - 2 - k * 2, dx = Int((sin(t * 2 + Double(k) * 0.9) * 1.4).rounded())
                b.rect(x + 4 + dx, yy, 1, 2, white, 120 - Double(k) * 22)
            }
        }
    }
}
