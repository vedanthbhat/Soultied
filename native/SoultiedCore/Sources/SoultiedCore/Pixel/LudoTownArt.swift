import Foundation

/*
 * Ludo's town (Ludo.swift, LudoTown.swift): fifteen squares each way, sixteen pixels to a square. Your home's always in
 * the bottom left and theirs in the top right, with the park and the market in the other corners, the roads between,
 * and the house you're both on your way to in the middle. What stands still is painted once; the smoke, the lamps, the
 * pond and the lights are drawn over it.
 */
public enum LudoTownArt {
    typealias K = KitchenArt
    public static let cell = 16, side = 240
    static let ink = RGB("#2c1c20"), white = RGB("#ffffff"), black = RGB("#000000")

    /// each side's colours: the body of it, light, dark, and the roof
    static func tint(_ s: Side) -> (body: RGB, light: RGB, dark: RGB, roof: RGB) {
        s == .a ? (RGB("#ff9a5c"), RGB("#ffd0a0"), RGB("#b4502c"), RGB("#d8583c")) : (RGB("#58c8b0"), RGB("#c0f4e4"), RGB("#227868"), RGB("#2f9484"))
    }

    nonisolated(unsafe) private static var still: [Side: PixelBuffer] = [:]

    /// the town as `me` sees it
    public static func paint(me: Side, clock: Double) -> PixelBuffer {
        let b = PixelBuffer(side, side)
        if let s = still[me] { b.data = s.data } else { town(b, me); let c = PixelBuffer(side, side); c.data = b.data; still[me] = c }
        alive(b, me, clock)
        return b
    }

    private static func h(_ a: Int, _ c: Int, _ s: Int = 0) -> Double { PlatformArt.h2(a, c, s) }
    private static func turned(_ me: Side, _ r: Int, _ c: Int) -> (Int, Int) { me == .a ? (r, c) : (14 - r, 14 - c) }

    private static func town(_ b: PixelBuffer, _ me: Side) {
        let T = cell
        // the grass
        for y in 0..<side { for x in 0..<side {
            let n = h(x, y), m = h(x / 9, y / 9, 3)
            b.set(x, y, n > 0.965 ? RGB("#9cc868") : n < 0.05 ? RGB("#4c7c44") : mix(RGB("#5f9650"), RGB("#6ca658"), m))
        } }
        for i in 0..<70 { let x = Int(h(i, 1) * 238), y = Int(h(i, 2) * 238); b.rect(x, y, 2, 2, [RGB("#ffe080"), RGB("#ff9cb0"), white, RGB("#c0a0f0")][i % 4]); b.set(x + 1, y + 2, RGB("#3c6c3c")) }
        // the roads
        func road(_ r: Int, _ c: Int) -> Bool {
            guard r >= 0, c >= 0, r < 15, c < 15 else { return false }
            switch Ludo.square(r, c) { case .yard, .garden: return false; default: return true }
        }
        for r in 0..<15 { for c in 0..<15 where road(r, c) {
            let x = c * T, y = r * T
            for j in 0..<T { for i in 0..<T {
                let course = (y + j) / 4, off = course % 2 == 0 ? 0 : 3, e = (y + j) % 4 == 3 || (x + i + off) % 6 == 5
                b.set(x + i, y + j, e ? RGB("#bfa67e") : mix(RGB("#e2cda4"), RGB("#d4bc90"), h((x + i + off) / 6, course, 7)))
            } }
            if !road(r - 1, c) { b.rect(x, y - 1, T, 1, RGB("#3c6438")); b.rect(x, y, T, 1, RGB("#f4e6c4")) }
            if !road(r + 1, c) { b.rect(x, y + T - 1, T, 1, RGB("#8c7450")); b.rect(x, y + T, T, 2, RGB("#3c6438")) }
            if !road(r, c - 1) { b.rect(x, y, 1, T, RGB("#f4e6c4")) }
            if !road(r, c + 1) { b.rect(x + T - 1, y, 1, T, RGB("#8c7450")) }
        } }
        // what's on them
        for r in 0..<15 { for c in 0..<15 {
            let (R, C) = turned(me, r, c), x = c * T, y = r * T
            // (a flagstone for every step, so you can count them)
            if road(r, c) {
                b.rect(x + 1, y + 2, 14, 12, RGB("#b0946a")); b.rect(x + 2, y + 1, 12, 14, RGB("#b0946a"))
                b.rect(x + 2, y + 2, 12, 12, RGB("#f2e2bc")); b.rect(x + 2, y + 2, 12, 1, RGB("#fff6dc")); b.rect(x + 2, y + 13, 12, 1, RGB("#d8c090"))
                for q in 0..<3 { b.set(x + 3 + Int(h(x, y, q) * 10), y + 4 + Int(h(y, x, q) * 8), RGB("#dcc89c")) }
            }
            if case .path(let s) = Ludo.square(R, C) {
                // your own way up to the door, with the red thread along it
                let t = tint(s)
                b.rect(x + 1, y, T - 2, T, t.body); b.rect(x + 1, y, 1, T, t.dark); b.rect(x + T - 2, y, 1, T, t.dark)
                b.rect(x + 3, y, 1, T, t.light); b.rect(x + T - 4, y, 1, T, t.light)
                for j in 0..<T { b.rect(x + 7 + ((y + j) / 4 % 2), y + j, 2, 1, RGB("#d83c48")) }
            }
        } }
        for (i, sq) in Ludo.path.enumerated() {
            let (r, c) = turned(me, sq.0, sq.1), x = c * T, y = r * T
            for s in Side.allCases where i == Ludo.start(s) {
                let t = tint(s); b.rect(x + 1, y + 1, T - 2, T - 2, t.dark); b.rect(x + 2, y + 2, T - 4, T - 4, t.body); b.rect(x + 2, y + 2, T - 4, 1, t.light)
                b.sprite(["h.h", "hhh", ".h."], ["h": t.light], x + 6, y + 6)
            }
            if Ludo.safe.contains(i), i != Ludo.start(.a), i != Ludo.start(.b) {
                // under a street lamp, nobody bumps into anybody
                K.ellipse(b, x + 8, y + 9, 7, 6, RGB("#fff0a8"), 190); K.ellipse(b, x + 8, y + 12, 3, 1.4, RGB("#8c7450"))
                b.rect(x + 7, y + 1, 2, 11, ink); b.rect(x + 5, y - 3, 6, 5, ink); b.rect(x + 6, y - 2, 4, 3, RGB("#fff4a0"))
            }
            switch Ludo.stop(i) {
            case .station:
                b.rect(x + 1, y + 1, 14, 14, RGB("#4c5878")); b.rect(x + 1, y + 1, 14, 1, RGB("#8894b8"))
                b.sprite(["..kkkkkkkk..", ".krrrrrrrrk.", ".kyybkkbyyk.", ".krrrrrrrrk.", ".krwwwwwwrk.", ".krrrrrrrrk.", "..kkkkkkkk..", "..kk....kk.."], ["k": ink, "r": RGB("#e85c50"), "y": RGB("#fff0a8"), "b": RGB("#fff0a8"), "w": white], x + 2, y + 2)
                b.rect(x + 2, y + 12, 12, 1, RGB("#c8d0e0")); for q in stride(from: 3, to: 14, by: 3) { b.rect(x + q, y + 11, 1, 3, RGB("#a88868")) }
            case .puddle:
                K.ellipse(b, x + 8, y + 9, 7, 5, RGB("#5c94b8")); K.ellipse(b, x + 8, y + 9, 6, 4, RGB("#78c0e0")); K.ellipse(b, x + 6, y + 7, 2.4, 1, RGB("#d8f4ff")); b.rect(x + 11, y + 11, 2, 1, RGB("#d8f4ff"))
            case .post:
                b.rect(x + 4, y - 3, 8, 16, ink); b.rect(x + 5, y - 2, 6, 14, RGB("#d83c48")); b.rect(x + 5, y - 2, 6, 2, RGB("#ff7c80")); b.rect(x + 6, y + 2, 4, 1, ink); b.rect(x + 6, y + 5, 4, 4, RGB("#fff4e0")); b.rect(x + 3, y + 12, 10, 2, ink)
            case nil: break
            }
        }
        home(b, 0, 9 * T, me)
        home(b, 9 * T, 0, me.other)
        park(b)
        market(b)
        middle(b)
    }

    /// one of your homes: a garden with a fence, the house at the back, and room out front to wait
    private static func home(_ b: PixelBuffer, _ x0: Int, _ y0: Int, _ s: Side) {
        let t = tint(s), W = 96
        // the garden
        for y in 4..<92 { for x in 4..<92 { b.set(x0 + x, y0 + y, h(x, y, 5) > 0.93 ? mix(t.light, RGB("#7cb464"), 0.5) : mix(RGB("#78b45c"), t.body, 0.16)) } }
        // the fence
        func rail(_ x: Int, _ y: Int, _ w: Int, _ hh: Int) { b.rect(x, y, w, hh, ink); b.rect(x + 1, y + 1, w - 2, hh - 2, white) }
        for q in stride(from: 2, to: W - 4, by: 7) { for y in [2, W - 9] { rail(x0 + q, y0 + y, 5, 7) } }
        for q in stride(from: 2, to: W - 8, by: 8) { for x in [2, W - 7] { rail(x0 + x, y0 + q, 5, 7) } }
        b.rect(x0 + 4, y0 + 5, W - 8, 2, RGB("#d8d4e4")); b.rect(x0 + 4, y0 + W - 6, W - 8, 2, RGB("#d8d4e4"))
        // the house
        let hx = x0 + 18, hy = y0 + 24, hw = 60, hh = 34
        K.ellipse(b, hx + hw / 2, hy + hh, Double(hw) / 2 + 4, 4, black, 60)
        b.rect(hx, hy, hw, hh, ink); b.rect(hx + 1, hy, hw - 2, hh - 1, RGB("#fff0d8")); b.rect(hx + 1, hy + hh - 5, hw - 2, 4, RGB("#d8bc98"))
        for j in 0..<20 { let w = hw + 8 - j * 2; b.rect(hx + hw / 2 - w / 2, hy - j, w, 1, j == 19 || j == 0 ? ink : j % 4 == 0 ? mix(t.roof, black, 0.22) : t.roof); b.set(hx + hw / 2 - w / 2, hy - j, ink); b.set(hx + hw / 2 + w / 2 - 1, hy - j, ink) }
        b.rect(hx + 42, hy - 27, 9, 16, ink); b.rect(hx + 43, hy - 26, 7, 15, RGB("#b86c54")); b.rect(hx + 41, hy - 28, 11, 3, ink)
        for wx in [6, 42] { b.rect(hx + wx, hy + 8, 13, 13, ink); b.rect(hx + wx + 1, hy + 9, 11, 11, RGB("#ffe08a")); b.rect(hx + wx + 6, hy + 9, 1, 11, ink); b.rect(hx + wx + 1, hy + 14, 11, 1, ink); b.rect(hx + wx - 1, hy + 21, 15, 4, t.dark); for q in 0..<5 { b.rect(hx + wx + q * 3, hy + 19, 2, 2, [RGB("#ff8098"), RGB("#ffd860")][q % 2]) } }
        b.rect(hx + 24, hy + 10, 13, 23, ink); b.rect(hx + 25, hy + 11, 11, 22, t.body); b.rect(hx + 25, hy + 11, 11, 1, t.light); b.rect(hx + 28, hy + 14, 5, 5, RGB("#ffe08a")); b.rect(hx + 33, hy + 22, 2, 2, RGB("#ffe08a"))
        // the round window in the roof, with a heart in it
        K.ellipse(b, hx + hw / 2, hy - 8, 6, 6, ink); K.ellipse(b, hx + hw / 2, hy - 8, 4.6, 4.6, RGB("#ffe08a")); b.sprite(["h.h", "hhh", ".h."], ["h": RGB("#d83c48")], hx + hw / 2 - 2, hy - 10)
        // the path out, and a tree
        for j in 0..<26 { b.rect(hx + 25 - j / 6, hy + hh + j, 11 + j / 3, 1, j % 5 == 4 ? RGB("#b89c74") : RGB("#e0cca4")) }
        tree(b, x0 + 12, y0 + 38, 10); tree(b, x0 + 86, y0 + 40, 8)
    }

    private static func tree(_ b: PixelBuffer, _ x: Int, _ y: Int, _ r: Int, _ c: RGB = RGB("#4c9450")) {
        K.ellipse(b, x, y + r + 4, Double(r), 3, black, 60); b.rect(x - 2, y + 2, 4, r + 2, RGB("#6c4830"))
        K.ellipse(b, x, y, Double(r) + 1, Double(r) + 1, ink); K.ellipse(b, x, y, Double(r), Double(r), c); K.ellipse(b, x - r / 4, y - r / 4, Double(r) * 0.6, Double(r) * 0.55, mix(c, white, 0.28))
        for i in 0..<r { b.set(x - r + Int(h(i, r, x) * Double(r * 2)), y - r / 2 + Int(h(i, r, y) * Double(r)), mix(c, black, 0.25)) }
    }

    private static func park(_ b: PixelBuffer) {
        K.ellipse(b, 48, 54, 33, 22, RGB("#3c6438")); K.ellipse(b, 48, 53, 32, 21, RGB("#d8c494")); K.ellipse(b, 48, 53, 28, 17, RGB("#4c94b8")); K.ellipse(b, 48, 52, 26, 15, RGB("#64b0d4"))
        for (x, y) in [(36, 46), (58, 60)] { K.ellipse(b, x, y, 5, 3, RGB("#4c9450")); b.rect(x - 1, y - 2, 3, 2, RGB("#ffb0c8")) }
        tree(b, 14, 18, 11); tree(b, 80, 16, 10, RGB("#e09048")); tree(b, 12, 74, 9, RGB("#e8a0b4")); tree(b, 84, 78, 10)
        // a bench for two
        b.rect(38, 76, 22, 2, ink); b.rect(38, 78, 22, 3, RGB("#b87c4c")); b.rect(38, 83, 22, 3, RGB("#b87c4c")); b.rect(40, 86, 2, 4, ink); b.rect(56, 86, 2, 4, ink)
    }

    private static func market(_ b: PixelBuffer) {
        let x0 = 144, y0 = 144
        for y in 6..<90 { for x in 6..<90 where (x + y / 6 * 5) % 10 != 0 && y % 6 != 0 { b.set(x0 + x, y0 + y, mix(RGB("#d8bc94"), RGB("#c8a87c"), h(x / 10, y / 6, 9))) } }
        for (n, (sx, sy, c)) in [(8, 14, "#e85c70"), (52, 14, "#f0b440"), (8, 54, "#6cb868"), (52, 54, "#6c90d8")].enumerated() {
            let x = x0 + sx, y = y0 + sy, col = RGB(c)
            K.ellipse(b, x + 17, y + 28, 19, 3, black, 60)
            b.rect(x + 1, y + 8, 2, 20, ink); b.rect(x + 31, y + 8, 2, 20, ink); b.rect(x, y + 17, 34, 11, ink); b.rect(x + 1, y + 18, 32, 9, RGB("#b87c4c")); b.rect(x + 1, y + 18, 32, 2, RGB("#e0a870"))
            for i in 0..<34 { b.rect(x + i, y, 1, 9 + (i % 8 < 4 ? 2 : 0), (i / 4) % 2 == 0 ? col : RGB("#fff4e4")) }
            b.rect(x, y, 34, 1, ink)
            for i in 0..<7 { let g = [["#e84c50", "#f08c40"], ["#f8e0b0", "#d8a060"], ["#8cc850", "#f0d040"], ["#f090b0", "#fff4f8"]][n]; K.ellipse(b, x + 5 + i * 4, y + 15, 2.6, 2.6, RGB(g[i % 2])) }
        }
    }

    /// the house you're both on the way to
    private static func middle(_ b: PixelBuffer) {
        let x = 96, y = 96
        K.ellipse(b, x + 24, y + 24, 30, 30, RGB("#bfa67e")); K.ellipse(b, x + 24, y + 24, 28, 28, RGB("#f0dcb4"))
        for i in 0..<12 { let a = Double(i) / 12 * 2 * .pi; b.rect(x + 23 + Int(25 * cos(a)), y + 23 + Int(25 * sin(a)), 2, 2, RGB("#d83c48")) }
        K.ellipse(b, x + 24, y + 42, 21, 4, black, 70)
        b.rect(x + 6, y + 18, 36, 24, ink); b.rect(x + 7, y + 18, 34, 23, RGB("#fff4e0"))
        for j in 0..<17 { let w = 44 - j * 2; b.rect(x + 24 - w / 2, y + 18 - j, w, 1, j == 0 || j == 16 ? ink : j % 4 == 0 ? RGB("#a83440") : RGB("#d04c54")); b.set(x + 24 - w / 2, y + 18 - j, ink); b.set(x + 23 + w / 2, y + 18 - j, ink) }
        b.rect(x + 20, y + 26, 9, 15, ink); b.rect(x + 21, y + 27, 7, 14, RGB("#ffe08a"))
        for wx in [9, 32] { b.rect(x + wx, y + 24, 8, 9, ink); b.rect(x + wx + 1, y + 25, 6, 7, RGB("#ffe08a")); b.rect(x + wx + 3, y + 25, 1, 7, ink) }
        b.sprite([".hh.hh.", "hHhhhhh", "hhhhhhh", ".hhhhh.", "..hhh..", "...h..."], ["h": RGB("#ffd0d0"), "H": white], x + 21, y + 8)
    }

    private static func alive(_ b: PixelBuffer, _ me: Side, _ clock: Double) {
        // smoke from the three chimneys
        for (n, (x, y)) in [(64, 138), (208, -6), (120, 90)].enumerated() {
            for i in 0..<4 { let u = clock * 0.35 + Double(i) / 4 + Double(n) * 0.13, k = u - u.rounded(.down); K.ellipse(b, x + Int(5 * PlatformArt.cosLite(k * 5 + Double(n))), y - Int(k * 20), 2 + k * 3.5, 2 + k * 3, RGB("#fff8f0"), 170 * (1 - k)) }
        }
        // the pond, and somebody on it
        for i in 0..<5 { let x = 28 + i * 9, k = PlatformArt.cosLite(clock * 1.4 + Double(i) * 1.7); b.rect(x, 48 + i % 3 * 5, 5 + Int(2 * k), 1, RGB("#c0ecff"), 150 + 60 * k) }
        let dx = 48 + Int(15 * PlatformArt.cosLite(clock * 0.3)), left = PlatformArt.cosLite(clock * 0.3 + 1.57) > 0
        b.sprite(["..kk....", ".kwwk...", "ookwk.k.", ".kwwwkwk", ".kwwwwwk", "..kkkkk."], ["k": ink, "w": white, "o": RGB("#f08c30")], dx - 4, 47 + Int(PlatformArt.cosLite(clock * 2)), flip: !left)
        // the lamps breathe a little
        for (i, sq) in Ludo.path.enumerated() where Ludo.safe.contains(i) && i != Ludo.start(.a) && i != Ludo.start(.b) {
            let (r, c) = turned(me, sq.0, sq.1); K.ellipse(b, c * cell + 8, r * cell, 6, 6, RGB("#fff4a0"), 60 + 30 * PlatformArt.cosLite(clock * 1.7 + Double(i)))
        }
        // lights strung over the market
        for (y0, d) in [(150, 7.0), (190, 7.0)] { for i in 0..<12 { let x = 150 + i * 7, s = Double(i) / 11, y = y0 + Int(d * 4 * s * (1 - s)), on = (i + Int(clock * 2)) % 3 != 0; b.rect(x, y, 2, 3, on ? [RGB("#fff080"), RGB("#ff9cb0"), RGB("#a0ecff")][i % 3] : RGB("#8c7858")) } }
    }

    /// one of your people, on a disc of their colour so you can tell whose it is
    public static func person(_ look: AvatarConfig, _ s: Side, painter: PlatformArt.Painter, walking: Bool = false, clock: Double = 0, left: Bool = false) -> PixelBuffer {
        let b = PixelBuffer(30, 34), t = tint(s)
        K.ellipse(b, 15, 28, 11, 5, ink); K.ellipse(b, 15, 27, 10, 4.4, t.dark); K.ellipse(b, 15, 26, 10, 4, t.body); K.ellipse(b, 15, 26, 7, 2.4, t.light)
        let f = painter.figure(PlatformArt.Runner(look: look, x: 0, y: 0, vx: walking ? 40 : 0, g: true, f: left ? -1 : 1, walk: walking ? clock * 60 : 0), clock: clock)
        // (stood on the disc, whatever's empty round the figure)
        var x0 = f.w, x1 = 0, y1 = 0
        for y in 0..<f.h { for x in 0..<f.w where f.data[(y * f.w + x) * 4 + 3] > 0 { x0 = min(x0, x); x1 = max(x1, x); y1 = max(y1, y) } }
        if x1 >= x0 { b.blit(f, 15 - (x0 + x1 + 1) / 2, 27 - y1) }
        return b
    }
}
