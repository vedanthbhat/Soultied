import Foundation

/* The posters of the games you take turns at (GameScenes). */

extension GameScenes {
    /* ---------- Fireflies: a jar in a night meadow ---------- */

    static func firefliesStill(_ b: PixelBuffer, _ p: Two) {
        fade(b, 0, 84, [RGB("#10143a"), RGB("#27336f"), RGB("#4a6a9a")])
        for k in 0..<46 {
            let x = Int(hash(Double(k) * 7.3) * Double(W)), y = Int(hash(Double(k) * 3.1 + 5) * 52)
            b.set(x, y, cream, 90 + hash(Double(k)) * 150)
        }
        glow(b, 24, 22, 30, RGB("#fff3c8"), 90)
        disc(b, 24, 22, 9, RGB("#fdf3d3"))
        disc(b, 28, 19, 7.5, RGB("#1f2a60"))
        // the wood behind, in two rows
        for x in 0..<W {
            let far = 62 - Int(4 * sin(Double(x) * 0.05) + 5 * hash(Double(x / 5) * 1.7)), near = 74 - Int(3 * sin(Double(x) * 0.09 + 2) + 6 * hash(Double(x / 6) * 3.3 + 4))
            b.rect(x, far, 1, 60, RGB("#26375f"))
            b.rect(x, near, 1, 60, RGB("#182648"))
        }
        // the meadow
        fade(b, 82, H, [RGB("#2c5648"), RGB("#1c3a38")])
        for x in 0..<W { b.rect(x, 81 - Int(hash(Double(x) * 2.9) * 3), 1, 3, RGB("#2c5648")) }
        glow(b, 96, 92, 74, RGB("#ffd46a"), 95, squash: 0.36)
        tufts(b, 90, 110, 60, RGB("#173430"), RGB("#4d8a5e"))
        for k in 0..<12 {
            let x = Int(hash(Double(k) * 9.1 + 2) * Double(W)), y = 92 + Int(hash(Double(k) * 4.4) * 17)
            b.sprite([".p.", "pyp", ".p."], ["p": k % 2 == 0 ? RGB("#c9d6ff") : RGB("#e8b6d0"), "y": amber], x, y)
        }
    }

    static func fireflies(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        let fa = person(b, p.me, 45, 101, clock: clock, free: [1])
        let fb = person(b, p.them, 147, 101, clock: clock, seed: 2, flip: true, free: [-1])
        // the jar: glass, five across and five up
        let jx = 65, jy = 25, jw = 62, jh = 74
        glow(b, 96, 62, 56, RGB("#ffe08a"), 80)
        K.ellipse(b, 96, jy + jh, 33, 4, black, 90)
        for y in 0..<jh {
            let inset = y < 5 ? [5, 3, 2, 1, 1][y] : y > jh - 5 ? [1, 1, 2, 3][y - jh + 4] : 0
            for x in inset..<(jw - inset) {
                let edge = x == inset || x == jw - inset - 1 || y == 0 || y == jh - 1
                b.set(jx + x, jy + y, edge ? RGB("#d5efff") : RGB("#20345c"), edge ? 235 : 165)
            }
        }
        b.rect(jx + 8, jy - 8, jw - 16, 9, RGB("#9fc4de"), 120)
        b.rect(jx + 6, jy - 10, jw - 12, 3, RGB("#e4f6ff"))
        b.rect(jx + 6, jy - 7, jw - 12, 1, RGB("#7ea6c8"))
        b.rect(jx + 8, jy - 6, 1, 7, RGB("#d5efff"))
        b.rect(jx + jw - 9, jy - 6, 1, 7, RGB("#d5efff"))
        b.rect(jx + 4, jy + 8, 2, 44, white, 150)
        b.rect(jx + 4, jy + 56, 2, 6, white, 110)
        b.rect(jx + jw - 5, jy + 14, 1, 40, white, 80)
        // who's landed: amber one short of four on the slant
        let rows = ["....m", "..maa", ".aamm", "mamam", "amaam"]
        for (j, row) in rows.enumerated() {
            for (i, c) in row.enumerated() where c != "." {
                let x = jx + 5 + i * 11, y = jy + 14 + j * 11 + (Int(clock * 1.4 + Double(i * 3 + j)) % 6 == 0 ? -1 : 0)
                glow(b, x + 3, y + 3, 9, c == "a" ? amber : mint, 120)
                b.sprite(fly, pal(c == "a"), x, y)
            }
        }
        // the next one, let go over the jar
        let t = clock.truncatingRemainder(dividingBy: 2.8) / 2.8
        let fy = t < 0.45 ? 5 + Int(2 * sin(clock * 5)) : min(jy + 25, 5 + Int((t - 0.45) * (t - 0.45) * 330))
        let fx = jx + 5 + 22
        glow(b, fx + 3, fy + 3, 15, amber, 170)
        b.sprite(fly, pal(true), fx, fy)
        reach(b, fa, 1, 56, fa.y - 9)
        let hold = reach(b, fb, -1, 135, fb.y - 8)
        glow(b, hold.x, hold.y - 5, 12, mint, 170)
        b.sprite(fly, pal(false), hold.x - 3, hold.y - 8)
        // the ones nobody's caught
        for k in 0..<9 {
            let q = Double(k), x = Int(hash(q * 3.3) * 180 + 6 + 7 * sin(clock * 0.7 + q)), y = Int(24 + hash(q * 8.1 + 2) * 62 + 5 * cos(clock * 0.9 + q * 2))
            if x > 60 && x < 132 { continue }
            let on = 0.45 + 0.55 * sin(clock * 2.4 + q * 1.7)
            if on > 0 {
                glow(b, x, y, 6, amber, 190 * on)
                b.set(x, y, amberLight)
                b.set(x + 1, y, amber)
            }
        }
        // grass in front of the jar's foot
        for x in 58..<134 where hash(Double(x) * 1.9) > 0.45 { b.rect(x, 97 - Int(hash(Double(x) * 7.7) * 4), 1, 6, x % 3 == 0 ? RGB("#4d8a5e") : RGB("#23483c")) }
    }

    /* ---------- Paper Boats: a pond at sundown ---------- */

    static func boatsStill(_ b: PixelBuffer, _ p: Two) {
        fade(b, 0, 46, [RGB("#6a5a9a"), RGB("#e08a86"), RGB("#ffd08a")])
        glow(b, 104, 40, 60, RGB("#fff0b0"), 170)
        disc(b, 104, 38, 10, RGB("#fff6cf"))
        for (x, y, w) in [(8, 12, 40), (140, 9, 44), (58, 20, 26)] { cloud(b, x, y, w, RGB("#ffc0a0"), RGB("#c97f92")) }
        for x in 0..<W {
            b.rect(x, 40 - Int(5 * sin(Double(x) * 0.035 + 1) + 2 * sin(Double(x) * 0.11)), 1, 20, RGB("#8a6a94"))
            b.rect(x, 45 - Int(2 * sin(Double(x) * 0.06 + 3) + 3 * hash(Double(x / 4) * 2.3)), 1, 10, RGB("#4f4a6e"))
        }
        fade(b, 48, H, [RGB("#f2a98a"), RGB("#7d86a8"), RGB("#3f6f8e"), RGB("#2a5674")])
        // the banks you stand on, reeds and all
        for (side, x0) in [(0, -14), (1, 154)] {
            K.ellipse(b, x0 + 26, 106, 34, 17, RGB("#24443c"))
            K.ellipse(b, x0 + 26, 104, 33, 16, RGB("#5f8a4a"))
            K.ellipse(b, x0 + 26, 102, 29, 12, RGB("#7aa65a"))
            for k in 0..<7 {
                let x = side == 0 ? 2 + k * 2 : 189 - k * 2, h = 26 + Int(hash(Double(k + side * 9)) * 16)
                b.rect(x, 104 - h, 1, h, k % 2 == 0 ? RGB("#3c6337") : RGB("#5f8a4a"))
                if k % 3 == 0 { b.rect(x - 1, 100 - h, 3, 7, RGB("#6b4226")); b.set(x - 1, 100 - h, RGB("#8f5f38")) }
            }
        }
        for (x, y) in [(70, 103), (120, 99), (96, 106)] {
            K.ellipse(b, x, y + 1, 9, 3, RGB("#1f4a4e"))
            K.ellipse(b, x, y, 9, 3, RGB("#5f9a5a"))
            b.rect(x + 1, y - 2, 6, 2, RGB("#3f7a4a"))
        }
        b.sprite(["..p..", ".pPp.", "pPyPp", ".ppp."], ["p": RGB("#f2a0b8"), "P": RGB("#ffd8e4"), "y": amber], 68, 98)
    }

    /// a folded paper boat, `s` its half length, its waterline at y
    static func paperBoat(_ b: PixelBuffer, _ x: Double, _ y: Double, _ s: Double, _ mine: Bool, tilt: Double = 0) {
        func q(_ dx: Double, _ dy: Double) -> (Double, Double) { (x + dx * s + dy * s * tilt, y + dy * s - dx * s * tilt) }
        let paper = RGB("#fffaf0"), shade = mine ? RGB("#f3d9a4") : RGB("#c4e8dc"), deep = mine ? RGB("#d9a95a") : RGB("#7fbfae"), line = RGB("#5b4a4a")
        // its likeness in the water
        for j in 0..<Int(s * 0.9) where j % 2 == 0 { b.rect(Int(x - s * 0.8 + Double(j) * 0.6), Int(y) + 2 + j, Int(s * 1.6 - Double(j) * 1.2), 1, paper, 95 - Double(j) * 4) }
        poly(b, [q(0, -1.24), q(0.66, -0.24), q(-0.66, -0.24)], line)
        poly(b, [q(-1.12, -0.56), q(-0.34, -0.4), q(0.34, -0.4), q(1.12, -0.56), q(0.66, 0.15), q(-0.66, 0.15)], line)
        poly(b, [q(0, -1.08), q(0.52, -0.28), q(-0.52, -0.28)], shade)
        poly(b, [q(0, -1.08), q(0.52, -0.28), q(0.02, -0.28)], deep)
        poly(b, [q(-0.98, -0.44), q(-0.34, -0.28), q(0.34, -0.28), q(0.98, -0.44), q(0.6, 0.06), q(-0.6, 0.06)], paper)
        poly(b, [q(0, -0.26), q(0.34, -0.28), q(0.98, -0.44), q(0.6, 0.06), q(0, 0.06)], shade)
        poly(b, [q(-0.98, -0.44), q(-0.34, -0.28), q(-0.5, -0.12)], shade)
    }

    static func boats(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        // the sun on the water
        for y in 48..<H {
            let r = y - 48, w = 7 + r / 3
            for k in 0..<3 where hash(Double(y * 7 + k) + floor(clock * 2.5) * 0.37) > 0.42 {
                b.rect(104 - w + Int(hash(Double(y * 3 + k) + floor(clock * 2)) * Double(w * 2 - 4)), y, 3 + r / 8, 1, RGB("#fff0b0"), 200 - Double(r) * 2)
            }
        }
        for k in 0..<18 {
            let y = 54 + k * 3, x = (Int(hash(Double(k) * 4.7) * 200) + Int(clock * (3 + Double(k % 3)))) % 210 - 10
            b.rect(x, y, 5 + k / 2, 1, RGB("#cfe6ee"), 90)
        }
        let fa = person(b, p.me, 20, 101, clock: clock, free: [1])
        let fb = person(b, p.them, 172, 101, clock: clock, seed: 2, flip: true, free: [-1])
        let r = sin(clock * 1.6), q = sin(clock * 1.6 + 2)
        paperBoat(b, 132, 64 + r * 0.6, 12, false, tilt: 0.05 * r)
        paperBoat(b, 78, 61 + q * 0.6, 10, true, tilt: 0.05 * q)
        paperBoat(b, 56, 84 + r, 18, true, tilt: 0.06 * q)
        paperBoat(b, 137, 90 + q, 18, false, tilt: 0.06 * r)
        // a guess that landed: rings, and up it goes
        let t = clock.truncatingRemainder(dividingBy: 1.9) / 1.9
        for k in 0..<2 {
            let rr = 5 + (t + Double(k) * 0.5).truncatingRemainder(dividingBy: 1) * 14
            for a in 0..<40 {
                let an = Double(a) / 40 * 6.283
                b.set(98 + Int((cos(an) * rr).rounded()), 80 + Int((sin(an) * rr * 0.34).rounded()), white, 210 - rr * 9)
            }
        }
        for k in -2...2 {
            let h = max(0, sin(t * 3.1416) * (17 - Double(abs(k)) * 5))
            b.rect(97 + k * 3, 80 - Int(h), 2, Int(h), k % 2 == 0 ? white : RGB("#cfeaf5"), 235)
            b.rect(97 + k * 5, 78 - Int(h * 1.2), 2, 2, white, 235)
        }
        reach(b, fa, 1, fa.x + 16, fa.y - 3)
        reach(b, fb, -1, fb.x - 16, fb.y - 3)
    }

    /* ---------- Noughts & Hearts: a board in the garden, at teatime ---------- */

    static func noughtsStill(_ b: PixelBuffer, _ p: Two) {
        fade(b, 0, 78, [RGB("#f7b58a"), RGB("#fbd9a6"), RGB("#fdeccb")])
        // a brick garden wall, ivy down it
        b.rect(0, 38, W, 54, RGB("#8f4a3c"))
        for y in stride(from: 40, to: 92, by: 7) {
            for x in stride(from: (y / 7 % 2) * -8, to: W, by: 16) {
                let c = [RGB("#b8674f"), RGB("#ad5d48"), RGB("#c27257")][Int(hash(Double(x * 3 + y)) * 3)]
                b.rect(x, y, 15, 6, c)
                b.rect(x, y, 15, 1, mix(c, white, 0.25))
            }
        }
        b.rect(0, 36, W, 4, RGB("#d9a184"))
        b.rect(0, 39, W, 1, RGB("#7f3f34"))
        for k in 0..<150 {
            let q = hash(Double(k) * 1.31), x = Int((q < 0.5 ? q * 0.9 : 1 - (1 - q) * 0.9) * Double(W)), drop = hash(Double(k) * 2.77)
            let reach = 20 + 26 * hash(Double(x / 9) * 1.9)
            let c = [RGB("#5f8a4a"), RGB("#3f6a3c"), RGB("#86ab5c")][k % 3]
            b.rect(x, 33 + Int(drop * reach), 3, 2, c)
            b.set(x + 1, 35 + Int(drop * reach), c)
        }
        fade(b, 90, H, [RGB("#8fb562"), RGB("#5f8a4a")])
        tufts(b, 94, 111, 40, RGB("#4c7340"), RGB("#b5d07f"))
        // the board: three by three, in a wooden frame on two legs
        for x in [66, 121] { b.rect(x, 78, 5, 26, RGB("#6b4226")); b.rect(x + 1, 78, 1, 26, RGB("#9a6a40")) }
        K.ellipse(b, 96, 104, 40, 3, black, 60)
        K.box(b, 56, 5, 80, 80, RGB("#8f5f38"))
        b.rect(57, 6, 78, 2, RGB("#c08a55"))
        b.rect(57, 82, 78, 2, RGB("#6b4226"))
        for j in 0..<3 {
            for i in 0..<3 {
                let x = 60 + i * 25, y = 9 + j * 25
                b.rect(x, y, 22, 22, RGB("#6b4226"))
                b.rect(x + 1, y + 1, 21, 21, (i + j) % 2 == 0 ? RGB("#f6e6c6") : RGB("#efdab2"))
                b.rect(x + 1, y + 1, 21, 2, RGB("#d3b98a"))
                for k in 0..<3 { b.rect(x + 4 + k * 5, y + 7 + k * 5, 7, 1, RGB("#dfc79c")) }
            }
        }
    }

    static func noughts(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        let g = ["h.o", ".h.", "o.."]
        for (j, row) in g.enumerated() {
            for (i, c) in row.enumerated() where c != "." {
                let x = 60 + i * 25, y = 9 + j * 25
                if c == "h" { b.sprite(heartRows, heartPal, x + 5, y + 6) } else { b.sprite(ringRows, ringPal, x + 5, y + 5) }
            }
        }
        // where it's going: the third in the row
        let on = 0.5 + 0.5 * sin(clock * 4)
        for k in 0..<22 where (k + Int(clock * 6)) % 4 < 2 {
            for (x, y) in [(110 + k, 59), (110 + k, 80), (110, 59 + k), (131, 59 + k)] { b.set(x, y, RGB("#e8604f"), 130 + 120 * on) }
        }
        let fa = person(b, p.me, 28, 105, clock: clock, free: [1])
        let fb = person(b, p.them, 164, 105, clock: clock, seed: 2, flip: true, free: [-1])
        let ring = reach(b, fb, -1, 151, fb.y - 8)
        b.sprite(ringRows, ringPal, ring.x - 6, ring.y - 12)
        let bob = Int((sin(clock * 3) * 1.5).rounded())
        let heart = reach(b, fa, 1, 40, fa.y - 8 + bob)
        b.sprite(heartRows, heartPal, heart.x - 5, heart.y - 11)
        // leaves coming down
        for k in 0..<6 {
            let q = Double(k), t = (clock * 0.16 + hash(q * 3.1)).truncatingRemainder(dividingBy: 1)
            let x = Int(hash(q * 6.7) * 190 + 8 * sin(clock * 1.5 + q)), y = Int(t * 104)
            if x > 54 && x < 138 && y < 86 { continue }
            b.rect(x, y, 2, 1, k % 2 == 0 ? RGB("#d9743f") : RGB("#e8a94a"))
            b.set(x + 1, y + 1, RGB("#a8522f"))
        }
    }

    /* ---------- Fence the Garden ---------- */

    static let plot = Flat(cx: 96, y0: 37, y1: 108, w0: 112, w1: 184)

    static func fenceStill(_ b: PixelBuffer, _ p: Two) {
        fade(b, 0, 34, [RGB("#6db4e4"), RGB("#b5e0f0")])
        cloud(b, 16, 9, 34, white, RGB("#d2e8f2"))
        cloud(b, 120, 6, 42, white, RGB("#d2e8f2"))
        for x in 0..<W { b.rect(x, 25 - Int(4 * sin(Double(x) * 0.045)), 1, 20, RGB("#9cc98a")) }
        // the cottage, and trees either side
        tree(b, 14, 36, 1.0, (RGB("#6a9f55"), RGB("#97c574"), RGB("#4a7a44")))
        tree(b, 178, 36, 1.1, (RGB("#6a9f55"), RGB("#97c574"), RGB("#4a7a44")))
        K.box(b, 78, 14, 36, 22, RGB("#f6e6c6"))
        poly(b, [(72, 16), (82, 3), (110, 3), (120, 16)], ink)
        poly(b, [(74, 15), (83, 4), (109, 4), (118, 15)], RGB("#c4584a"))
        for y in stride(from: 6, to: 15, by: 3) { b.rect(80 - (y - 4) / 2, y, 33 + (y - 4), 1, RGB("#a3443c")) }
        K.box(b, 104, 0, 6, 8, RGB("#a3443c"))
        K.box(b, 91, 22, 10, 15, RGB("#8f5f38"))
        b.set(98, 30, amber)
        for x in [82, 104] { K.box(b, x, 20, 7, 7, RGB("#bfe3f5")); b.rect(x + 3, 21, 1, 5, ink) }
        fade(b, 34, H, [RGB("#a5cf72"), RGB("#76aa52"), RGB("#5a9046")])
        tufts(b, 38, 111, 70, RGB("#4f8340"), RGB("#c4e08c"))
        // the beds: four across, three deep
        plot.fill(b) { u, v, x, y in
            let i = u * 4, j = v * 3, fi = i - i.rounded(.down), fj = j - j.rounded(.down)
            if fi < 0.09 || fi > 0.91 || fj < 0.1 || fj > 0.9 { return nil }
            if fi < 0.13 || fi > 0.87 || fj < 0.17 { return RGB("#5b3826") }
            return Int(fj * 7) % 2 == 0 ? RGB("#8a5a3c") : RGB("#7a4d33")
        }
        // what's growing, thickest where a bed's been won
        for j in 0..<3 {
            for i in 0..<4 {
                let o = Self.owner[j][i]
                for r in 0..<2 {
                    for c in 0..<3 {
                        let a = plot.at((Double(i) + 0.25 + Double(c) * 0.25) / 4, (Double(j) + 0.42 + Double(r) * 0.36) / 3)
                        let x = Int(a.x.rounded()), y = Int(a.y.rounded())
                        if o == "." { b.rect(x, y - 2, 1, 2, RGB("#7fb35c")); b.set(x - 1, y - 3, RGB("#a5cf72")); b.set(x + 1, y - 3, RGB("#a5cf72")); continue }
                        b.rect(x, y - 5, 1, 6, RGB("#3f7a3c"))
                        b.set(x + 1, y - 2, RGB("#5f9a4a"))
                        b.sprite([".p.p.", "pPpPp", ".pcp.", "pPpPp", ".p.p."], ["p": o == "a" ? amber : mint, "P": o == "a" ? amberDark : mintDark, "c": amberLight], x - 2, y - 9)
                    }
                }
            }
        }
    }

    private static let owner = ["a.b.", "ab.b", ".aab"].map { Array($0).map { String($0) } }

    /// a bit of white picket fence between two corners of the plot
    private static func picket(_ b: PixelBuffer, _ i0: Int, _ j0: Int, _ i1: Int, _ j1: Int, lift: Double = 0) {
        let p0 = plot.at(Double(i0) / 4, Double(j0) / 3), p1 = plot.at(Double(i1) / 4, Double(j1) / 3)
        let n = j0 == j1 ? 5 : 3, h = 9.0
        for k in [0.4, 0.75] { line(b, p0.x, p0.y - h * k * p0.k - lift, p1.x, p1.y - h * k * p1.k - lift, RGB("#cfc4b0"), thick: 2) }
        for k in 0...n {
            let t = Double(k) / Double(n), x = Int((p0.x + (p1.x - p0.x) * t).rounded()), y = p0.y + (p1.y - p0.y) * t, s = p0.k + (p1.k - p0.k) * t
            let top = Int((y - h * s - lift).rounded()), foot = Int((y - lift).rounded())
            b.rect(x - 2, top, 5, foot - top + 1, RGB("#5b4a3c"))
            b.rect(x - 1, top - 1, 3, 1, RGB("#5b4a3c"))
            b.rect(x - 1, top, 3, foot - top, RGB("#fffaf0"))
            b.rect(x + 1, top, 1, foot - top, RGB("#d9cdb8"))
        }
    }

    static func fence(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        // a fence on every side of a bed that's won, back to front
        for j in 0...3 {
            for i in 0..<4 where (j > 0 && owner[j - 1][i] != ".") || (j < 3 && owner[j][i] != ".") { picket(b, i, j, i + 1, j) }
            if j == 1 { person(b, p.them, 176, 72, clock: clock, seed: 2, flip: true) }
            if j < 3 { for i in 0...4 where (i > 0 && owner[j][i - 1] != ".") || (i < 4 && owner[j][i] != ".") { picket(b, i, j, i, j + 1) } }
        }
        // you, with the piece that closes the last one
        let bob = 2 + 2 * abs(sin(clock * 2.6))
        picket(b, 0, 3, 1, 3, lift: 13 + bob)
        let f = person(b, p.me, 14, 109, clock: clock, free: [1])
        reach(b, f, 1, 29, 93 - Int(bob))
        // butterflies
        for k in 0..<3 {
            let q = Double(k) * 2.1, x = Int(60 + Double(k) * 34 + 16 * sin(clock * 0.8 + q)), y = Int(44 + 9 * sin(clock * 1.3 + q * 2)), open = Int(clock * 8 + q * 3) % 2 == 0
            let c = [RGB("#ffffff"), RGB("#f2a0b8"), RGB("#ffe14a")][k]
            b.rect(x - (open ? 2 : 1), y - 1, open ? 2 : 1, 2, c)
            b.rect(x + 1, y - 1, open ? 2 : 1, 2, c)
            b.rect(x, y - 1, 1, 3, ink)
        }
    }

    /* ---------- Lanterns: a festival on the river ---------- */

    static func lanternsStill(_ b: PixelBuffer, _ p: Two) {
        fade(b, 0, 72, [RGB("#0e1a38"), RGB("#1d3a5c"), RGB("#3f6a78"), RGB("#c98a6a")])
        for k in 0..<40 { b.set(Int(hash(Double(k) * 5.9) * Double(W)), Int(hash(Double(k) * 2.3 + 1) * 40), cream, 80 + hash(Double(k) * 4) * 140) }
        for x in 0..<W {
            b.rect(x, 58 - Int(9 * sin(Double(x) * 0.028 + 0.6) + 4 * sin(Double(x) * 0.075)), 1, 30, RGB("#24465a"))
            b.rect(x, 66 - Int(4 * sin(Double(x) * 0.05 + 3)), 1, 12, RGB("#16303f"))
        }
        // a little town along the far bank, its windows lit
        for k in 0..<17 {
            let x = k * 12 - 4, h = 7 + Int(hash(Double(k) * 3.7) * 8), w = 9 + Int(hash(Double(k)) * 4)
            b.rect(x, 71 - h, w, h, RGB("#0f2230"))
            poly(b, [(Double(x) - 1, Double(71 - h)), (Double(x) + Double(w) / 2, Double(66 - h)), (Double(x + w) + 1, Double(71 - h))], RGB("#0b1a26"))
            for i in 0..<2 where hash(Double(k * 5 + i)) > 0.3 { b.rect(x + 2 + i * 4, 73 - h + 1, 2, 2, RGB("#ffcf6a")) }
        }
        fade(b, 71, H, [RGB("#4d6a72"), RGB("#1d4454"), RGB("#0f2a3a")])
        // the jetty
        poly(b, [(58, 112), (72, 93), (120, 93), (134, 112)], RGB("#2b1a14"))
        for k in 0..<5 {
            let y = 94 + k * 4, w = 47 + k * 7
            b.rect(96 - w / 2, y, w, 3, k % 2 == 0 ? RGB("#7a4d33") : RGB("#6b4230"))
            b.rect(96 - w / 2, y, w, 1, RGB("#a8704a"))
        }
    }

    static func paperLantern(_ b: PixelBuffer, _ x: Int, _ y: Int, _ s: Int, _ mine: Bool, turn: Double = 1) {
        let c = mine ? amber : mint, l = mine ? amberLight : mintLight, d = mine ? RGB("#e08a3a") : RGB("#3fa88c")
        let w = max(1, Int((Double(s) * turn).rounded())), h = s + s / 3
        glow(b, x, y, Double(s) * 2.6, c, 120)
        for j in -h...h {
            let k = Double(j) / Double(h), half = Int((Double(w) * (0.72 + 0.3 * (1 - k * k))).rounded())
            let e = j == -h || j == h
            b.rect(x - half - 1, y + j, half * 2 + 3, 1, mix(d, ink, 0.55))
            if !e {
                b.rect(x - half, y + j, half * 2 + 1, 1, j > h / 3 ? l : c)
                b.rect(x + half - max(0, w / 3), y + j, max(1, w / 3 + 1), 1, j > h / 3 ? c : d)
            }
        }
        if s > 3 { b.rect(x - 1, y + h - 3, 3, 2, white) }
    }

    static func lanterns(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        // rising up the sky, small ones far off
        let far: [(Int, Int, Int, Bool)] = [(22, 40, 2, true), (44, 30, 2, false), (70, 44, 2, true), (128, 42, 2, false), (150, 28, 2, true), (172, 42, 2, false), (98, 34, 2, true), (8, 22, 2, false), (184, 16, 2, true)]
        for (k, l) in far.enumerated() { paperLantern(b, l.0 + Int((sin(clock * 0.5 + Double(k)) * 2).rounded()), l.1 + Int((sin(clock * 0.8 + Double(k) * 2) * 1.5).rounded()), l.2, l.3) }
        // a line of theirs caught between two of yours: they turn over, one by one
        let t = clock.truncatingRemainder(dividingBy: 6)
        for k in 0..<5 {
            let x = 40 + k * 28, y = 22 + Int((sin(clock * 0.9 + Double(k) * 0.8) * 2).rounded()) - Int(5 * sin(Double(k) / 4 * 3.1416))
            let s = (t - 1.2 - Double(k) * 0.35) / 0.5
            let ends = k == 0 || k == 4, turning = !ends && s > 0 && s < 1
            let mine = ends || (s >= 0.5 && t < 5.4)
            paperLantern(b, x, y, 6, mine, turn: turning ? max(0.15, abs(cos(s * 3.1416))) : 1)
        }
        // what the river gives back
        for k in 0..<5 {
            let x = 40 + k * 28
            for j in 0..<9 {
                let dx = Int((sin(clock * 2 + Double(j) * 1.1 + Double(k)) * 2).rounded())
                b.rect(x - 4 + dx + j / 3, 75 + j * 3, 9 - j / 2, 1, k == 0 || k == 4 ? amber : mint, 150 - Double(j) * 14)
            }
        }
        for (k, x) in [14, 34, 158, 180].enumerated() {
            let y = 88 + k % 2 * 9 + Int((sin(clock * 1.2 + Double(k)) * 1).rounded())
            glow(b, x, y, 13, k % 2 == 0 ? mint : amber, 120, squash: 0.6)
            K.ellipse(b, x, y + 4, 7, 2, RGB("#0b1a26"))
            K.box(b, x - 4, y - 5, 9, 9, k % 2 == 0 ? mint : amber, mix(k % 2 == 0 ? mintDark : amberDark, ink, 0.4))
            b.rect(x - 2, y - 2, 5, 5, k % 2 == 0 ? mintLight : amberLight)
        }
        glow(b, 96, 76, 40, amber, 60)
        let dim = (RGB("#1d3a5c"), 0.16)
        let fa = person(b, p.me, 81, 105, clock: clock, dim: dim, free: [1])
        let fb = person(b, p.them, 111, 105, clock: clock, seed: 2, flip: true, dim: dim, free: [-1])
        let up = Int((sin(clock * 1.4) * 1.5).rounded())
        // (letting it go: it's just over their fingertips)
        reach(b, fa, 1, 91, fa.y - 10 + up)
        reach(b, fb, -1, 100, fa.y - 10 + up)
        paperLantern(b, 96, 65 + up, 7, true)
    }

    /* ---------- Ludo: up on the roof, as the lights come on ---------- */

    static let roofBoard = Flat(cx: 96, y0: 56, y1: 107, w0: 92, w1: 136)

    static func ludoStill(_ b: PixelBuffer, _ p: Two) {
        fade(b, 0, 62, [RGB("#3b2a5e"), RGB("#8a4a7c"), RGB("#f08a6a"), RGB("#ffc98a")])
        // the city, two rows of it
        for k in 0..<20 {
            let x = k * 10 - 3, h = 10 + Int(hash(Double(k) * 2.9) * 22)
            b.rect(x, 62 - h, 11, h, RGB("#7a4270"))
        }
        for k in 0..<15 {
            let x = k * 14 - 6, h = 6 + Int(hash(Double(k) * 5.3 + 2) * 18), w = 12
            b.rect(x, 66 - h, w, h, RGB("#4a2b56"))
            if k % 4 == 1 { b.rect(x + 3, 61 - h, 6, 5, RGB("#38203f")); b.rect(x + 4, 66 - h, 1, 2, RGB("#38203f")) }
            for i in 0..<3 { for j in 0..<4 where hash(Double(k * 31 + i * 7 + j * 3)) > 0.52 && j * 5 + 3 < h { b.rect(x + 2 + i * 3, 69 - h + j * 5, 2, 2, RGB("#ffd27a")) } }
        }
        // the parapet and the floor
        b.rect(0, 62, W, 8, RGB("#c47a5a"))
        b.rect(0, 62, W, 2, RGB("#eaa57c"))
        b.rect(0, 69, W, 1, RGB("#7a3f3c"))
        for x in stride(from: 5, to: W, by: 16) { b.rect(x, 65, 9, 3, RGB("#a35f4a")) }
        fade(b, 70, H, [RGB("#a8604e"), RGB("#7c4344")])
        for y in stride(from: 78, to: H, by: 9) { b.rect(0, y, W, 1, RGB("#7a3f3c"), 130) }
        for x in stride(from: -40, to: W + 60, by: 22) { line(b, Double(96 + (x - 96)), 70, Double(96 + (x - 96) * 3 / 2), 112, RGB("#7a3f3c"), 110) }
        for (x, y) in [(6, 88), (178, 88)] {
            K.box(b, x - 1, y, 12, 11, RGB("#c4584a"))
            b.rect(x, y + 1, 10, 2, RGB("#e58a6a"))
            for k in 0..<9 { line(b, Double(x + 5), Double(y), Double(x - 4 + k * 2), Double(y - 9 - (k % 3) * 4), k % 2 == 0 ? RGB("#4f8a4a") : RGB("#79b35c"), thick: 2) }
        }
        ludoBoard(b)
    }

    private static let homes = [RGB("#d9475b"), RGB("#3f8f5a"), RGB("#e8b23a"), RGB("#3f78b8")]

    private static func ludoBoard(_ b: PixelBuffer) {
        let f = roofBoard
        poly(b, [(f.cx - f.w0 / 2 - 4, f.y0 - 2), (f.cx + f.w0 / 2 + 4, f.y0 - 2), (f.cx + f.w1 / 2 + 5, f.y1 + 1), (f.cx + f.w1 / 2 + 5, f.y1 + 5), (f.cx - f.w1 / 2 - 5, f.y1 + 5), (f.cx - f.w1 / 2 - 5, f.y1 + 1)], ink)
        poly(b, [(f.cx - f.w0 / 2 - 3, f.y0 - 1), (f.cx + f.w0 / 2 + 3, f.y0 - 1), (f.cx + f.w1 / 2 + 4, f.y1 + 1), (f.cx - f.w1 / 2 - 4, f.y1 + 1)], RGB("#8f5f38"))
        b.rect(Int(f.cx - f.w1 / 2) - 4, Int(f.y1) + 1, Int(f.w1) + 8, 3, RGB("#6b4226"))
        f.fill(b) { u, v, _, _ in
            let i = min(14, Int(u * 15)), j = min(14, Int(v * 15)), fi = u * 15 - Double(i), fj = v * 15 - Double(j)
            let paper = RGB("#fdf3dc"), rule = RGB("#c9b48c")
            // the four homes
            if (i < 6 || i > 8) && (j < 6 || j > 8) {
                let c = homes[(i > 8 ? 1 : 0) + (j > 8 ? 2 : 0)], li = i > 8 ? i - 9 : i, lj = j > 8 ? j - 9 : j
                if li == 0 || li == 5 || lj == 0 || lj == 5 { return c }
                let du = (u * 15 - (i > 8 ? 9 : 0) - 3), dv = (v * 15 - (j > 8 ? 9 : 0) - 3)
                for (a, q) in [(-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)] where (du - a) * (du - a) + (dv - q) * (dv - q) < 0.5 { return mix(c, white, 0.15) }
                return paper
            }
            // the middle, four triangles
            if (6...8).contains(i) && (6...8).contains(j) {
                let x = u * 15 - 7.5, y = v * 15 - 7.5
                return abs(x) > abs(y) ? (x < 0 ? homes[0] : homes[3]) : (y < 0 ? homes[1] : homes[2])
            }
            if fi < 0.1 || fj < 0.14 { return rule }
            if j == 7 && i > 0 && i < 6 || i == 1 && j == 6 { return homes[0] }
            if i == 7 && j > 0 && j < 6 || i == 8 && j == 1 { return homes[1] }
            if i == 7 && j > 8 && j < 14 || i == 6 && j == 13 { return homes[2] }
            if j == 7 && i > 8 && i < 14 || i == 13 && j == 8 { return homes[3] }
            return paper
        }
    }

    static func pawn(_ b: PixelBuffer, _ x: Double, _ y: Double, _ c: RGB, lift: Double = 0) {
        let X = Int(x.rounded()), Y = Int((y - lift).rounded()), l = mix(c, white, 0.5), d = mix(c, ink, 0.35), k = mix(c, ink, 0.75)
        K.ellipse(b, X + 1, Int(y.rounded()) + 1, 5, 2, black, 80)
        b.sprite(["..kkk..", ".klcck.", ".kccdk.", "..kkk..", ".kccdk.", ".kccdk.", "klcccdk", "klcccdk", ".kkkkk."], ["k": k, "c": c, "l": l, "d": d], X - 3, Y - 8)
    }

    static func ludo(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        // strings of lights over the roof
        for (x0, y0, x1, y1, d) in [(0, 6, 100, 2, 9.0), (92, 2, 191, 8, 9.0)] {
            sag(b, x0, y0, x1, y1, d, RGB("#38203f"), each: { x, y, k in
                let on = (k + Int(clock * 1.6)) % 4 != 0
                if on { glow(b, x, y + 2, 8, RGB("#ffe08a"), 170) }
                b.rect(x - 1, y + 1, 3, 3, on ? RGB("#fff0b0") : RGB("#c9924a"))
            }, every: 15)
        }
        // a kite, a long way up
        let kx = 150 + 6 * sin(clock * 0.7), ky = 22 + 3 * cos(clock * 0.9)
        poly(b, [(kx, ky - 6), (kx + 5, ky), (kx, ky + 7), (kx - 5, ky)], RGB("#d9475b"))
        poly(b, [(kx, ky - 6), (kx + 5, ky), (kx, ky)], RGB("#ffc94a"))
        for k in 0..<7 { b.rect(Int(kx + sin(clock * 3 + Double(k)) * 1.6), Int(ky) + 8 + k * 2, 1, 2, RGB("#fbf3e2")) }
        let fa = person(b, p.me, 29, 95, clock: clock, free: [1])
        let fb = person(b, p.them, 164, 95, clock: clock, seed: 2, flip: true, free: [-1])
        // the tokens: one of yours on its way round
        let f = roofBoard
        func at(_ i: Double, _ j: Double) -> (Double, Double) { let q = f.at((i + 0.5) / 15, (j + 0.5) / 15); return (q.x, q.y) }
        for (i, j, c) in [(1.5, 1.5, 0), (3.5, 1.5, 0), (10.5, 1.5, 1), (12.5, 3.5, 1), (8.0, 4.0, 1), (10.5, 12.5, 3), (12.5, 10.5, 3), (3.5, 12.5, 2)] as [(Double, Double, Int)] {
            let q = at(i, j)
            pawn(b, q.0, q.1, homes[c])
        }
        let hop = clock * 2.2, step = Double(Int(hop) % 5), part = hop - floor(hop)
        let a = at(1 + step + (part < 0.55 ? part / 0.55 : 1), 6)
        pawn(b, a.0, a.1, homes[0], lift: part < 0.55 ? 7 * sin(part / 0.55 * 3.1416) : 0)
        // the die, thrown
        let t = clock.truncatingRemainder(dividingBy: 2.6) / 2.6, up = t < 0.6 ? abs(sin(t / 0.6 * 6.283)) * (t < 0.3 ? 26 : 9) : 0
        let dx = 118, dy = 47 - Int(up)
        K.ellipse(b, dx + 1, 64, 11, 3, black, 80)
        die(b, dx, dy, t < 0.6 ? Int(clock * 12) % 6 : 5)
        reach(b, fa, 1, fa.x + 16, fa.y + 2)
        reach(b, fb, -1, fb.x - 16, fb.y - 4)
    }

    /// a big die on its corner: its top, and the two sides you see
    static func die(_ b: PixelBuffer, _ x: Int, _ y: Int, _ n: Int) {
        let X = Double(x), Y = Double(y)
        poly(b, [(X, Y - 10), (X + 13, Y - 3), (X + 13, Y + 11), (X, Y + 18), (X - 13, Y + 11), (X - 13, Y - 3)], ink)
        poly(b, [(X, Y - 9), (X + 12, Y - 3), (X, Y + 4), (X - 12, Y - 3)], RGB("#fffaf0"))
        poly(b, [(X - 12, Y - 2), (X, Y + 5), (X, Y + 17), (X - 12, Y + 10)], RGB("#f1dfc0"))
        poly(b, [(X + 12, Y - 2), (X, Y + 5), (X, Y + 17), (X + 12, Y + 10)], RGB("#d3b48c"))
        let red = RGB("#d9475b")
        let spots: [[(Int, Int)]] = [[(0, 0)], [(-5, 0), (5, 0)], [(-6, 0), (0, 0), (6, 0)], [(-6, 0), (6, 0), (0, -3), (0, 3)], [(-6, 0), (6, 0), (0, -3), (0, 3), (0, 0)], [(-6, 0), (6, 0), (-3, -2), (3, 2), (-3, 2), (3, -2)]]
        for (dx, dy) in spots[n] { b.rect(x + dx - 1, y - 3 + dy, 3, 2, n == 0 ? red : ink) }
        for (dx, dy) in [(-8, 4), (-4, 10)] { b.rect(x + dx, y + dy, 2, 3, ink) }
        for (dx, dy) in [(3, 7), (7, 5), (3, 12), (8, 10)] { b.rect(x + dx, y + dy, 2, 2, ink) }
    }

    /* ---------- Chess: late, in the library ---------- */

    static let chessBoard = Flat(cx: 96, y0: 70, y1: 118, w0: 118, w1: 200)

    static func chessStill(_ b: PixelBuffer, _ p: Two) {
        b.rect(0, 0, W, H, RGB("#3a2419"))
        // shelves, floor to ceiling, and the window
        for s in 0..<4 {
            let y = 2 + s * 20
            b.rect(0, y + 16, W, 3, RGB("#6b4226"))
            b.rect(0, y + 16, W, 1, RGB("#94613a"))
            b.rect(0, y + 19, W, 1, RGB("#22140e"))
            var x = 1
            var k = 0
            while x < W {
                let w = 3 + Int(hash(Double(s * 41 + k)) * 3), h = 10 + Int(hash(Double(s * 17 + k) * 1.7) * 6)
                let c = [RGB("#7f3835"), RGB("#3f5f5a"), RGB("#a87a3a"), RGB("#4a4a72"), RGB("#5f6f43"), RGB("#8a5a4a")][Int(hash(Double(s * 7 + k) * 2.3) * 6)]
                b.rect(x, y + 16 - h, w, h, mix(c, RGB("#2a1812"), 0.25))
                b.rect(x, y + 16 - h, 1, h, mix(c, white, 0.2))
                b.rect(x, y + 18 - h, w, 1, mix(c, amber, 0.5))
                x += w + (hash(Double(k * 3 + s)) > 0.9 ? 5 : 1)
                k += 1
            }
        }
        K.box(b, 72, -2, 48, 58, RGB("#94613a"))
        fade(b, 0, 53, [RGB("#1a2350"), RGB("#3f4a86"), RGB("#7a6a9a")], x0: 75, x1: 117)
        for k in 0..<16 { b.set(76 + Int(hash(Double(k) * 3.9) * 40), Int(hash(Double(k) * 6.1) * 34), cream, 190) }
        glow(b, 105, 14, 18, RGB("#fdf3d3"), 90)
        disc(b, 105, 14, 6, RGB("#fdf3d3"))
        for (x, r) in [(82, 10.0), (98, 13.0), (112, 9.0)] { mound(b, x, 54, r, r * 0.7, RGB("#2a2f5e"), in: (75, 40, 117, 53)) }
        b.rect(75, 53, 42, 3, RGB("#6b4226"))
        b.rect(95, 0, 2, 54, RGB("#94613a"))
        b.rect(75, 26, 42, 2, RGB("#94613a"))
        // the table
        fade(b, 62, H, [RGB("#5a3522"), RGB("#3f2417")])
        b.rect(0, 62, W, 1, RGB("#94613a"))
    }

    static func chess(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        let flick = 0.9 + 0.1 * sin(clock * 9) * sin(clock * 5.3)
        for x in [10, 182] { glow(b, x, 40, 46, RGB("#ffb95a"), 105 * flick) }
        person(b, p.me, 47, 78, clock: clock, cut: 67, shadow: false)
        person(b, p.them, 145, 78, clock: clock, seed: 2, flip: true, cut: 67, shadow: false)
        // candles
        for x in [10, 182] {
            K.box(b, x - 5, 64, 11, 4, RGB("#c9a24e"))
            K.box(b, x - 3, 48, 7, 17, cream)
            b.rect(x + 1, 49, 2, 15, RGB("#d9c8a4"))
            K.flames(b, x: x - 2, y: 47, w: 5, h: 9 * flick, clock: clock, seed: Double(x))
        }
        // the board
        let f = chessBoard
        poly(b, [(f.cx - f.w0 / 2 - 4, f.y0 - 3), (f.cx + f.w0 / 2 + 4, f.y0 - 3), (f.cx + f.w1 / 2 + 6, f.y1), (f.cx - f.w1 / 2 - 6, f.y1)], ink)
        poly(b, [(f.cx - f.w0 / 2 - 3, f.y0 - 2), (f.cx + f.w0 / 2 + 3, f.y0 - 2), (f.cx + f.w1 / 2 + 5, f.y1), (f.cx - f.w1 / 2 - 5, f.y1)], RGB("#8f5f38"))
        f.fill(b) { u, v, _, _ in (Int(u * 8) + Int(v * 8)) % 2 == 0 ? RGB("#f0dcb4") : RGB("#9a5f3c") }
        func piece(_ k: String, _ i: Double, _ j: Double, _ light: Bool, _ s: Double, lift: Double = 0) {
            let q = f.at((i + 0.5) / 8, (j + 0.5) / 8)
            chessman(b, k, q.x, q.y, light, s, lift: lift)
        }
        piece("R", 2.1, 0.2, false, 0.58)
        piece("P", 3.2, 0.9, false, 0.6)
        piece("K", 4.1, 0.1, false, 0.64)
        piece("P", 5.1, 1.2, false, 0.62)
        piece("P", 0.3, 1.7, false, 0.66)
        // your knight, mid-leap; their king has seen it
        let t = clock.truncatingRemainder(dividingBy: 4), up = t < 1.2 ? sin(t / 1.2 * 3.1416) * 9 : 0
        piece("B", 6.7, 2.2, false, 0.8)
        piece("P", 0.5, 4.2, true, 0.92)
        piece("N", 2.5, 4.2, true, 1.12, lift: up)
        piece("Q", 4.9, 4.4, false, 1.04)
        piece("P", 6.8, 5.0, true, 0.95)
    }

    /// a chessman, turned on a lathe (the knight carved): `s` 1 is about 34 pixels tall
    static func chessman(_ b: PixelBuffer, _ kind: String, _ x: Double, _ y: Double, _ light: Bool, _ s: Double, lift: Double = 0) {
        let c = light ? RGB("#f6e6c6") : RGB("#4a3a44"), hi = light ? RGB("#fffaf0") : RGB("#8a7484"), lo = light ? RGB("#c9a878") : RGB("#2c2029"), edge = light ? RGB("#6b4a2c") : RGB("#140d12")
        K.ellipse(b, Int(x) + 2, Int(y) + 1, 10 * s, 3.4 * s, black, 90)
        let base = y - lift
        // half widths from the foot up, a row for each 1/34th
        let shape: [Double]
        switch kind {
        case "P": shape = [9, 9, 9, 8, 7, 5, 4, 4, 3.5, 3.5, 3.5, 4, 6, 5, 4, 5, 6, 6, 6, 5.5, 4.5, 3]
        case "R": shape = [10, 10, 10, 9, 8, 6.5, 6, 5.5, 5.5, 5.5, 5.5, 5.5, 5.5, 6, 6, 7, 8, 8, 8, 8, 8, 8, 8]
        case "B": shape = [10, 10, 10, 9, 8, 6, 5, 4.5, 4, 4, 4, 4, 4, 4, 6, 7, 5, 5.5, 6, 6.5, 6.5, 6, 5.5, 5, 4, 3, 2, 1.5, 2, 1.5]
        case "Q": shape = [10.5, 10.5, 10.5, 9.5, 8, 6.5, 5.5, 5, 4.5, 4.5, 4.5, 4.5, 4.5, 4.5, 5, 5, 7, 8, 6, 5.5, 6, 6.5, 7, 7.5, 8, 8.5, 9, 7, 4, 2, 2.5, 2]
        case "K": shape = [10.5, 10.5, 10.5, 9.5, 8, 6.5, 5.5, 5, 5, 5, 5, 5, 5, 5, 5, 5.5, 7.5, 8.5, 6.5, 6, 6.5, 7, 7.5, 8, 8, 7.5, 6, 3, 1.2, 1.2, 4, 4, 1.2, 1.2]
        default: shape = [10.5, 10.5, 10.5, 9.5, 8.5, 7.5]
        }
        let n = Int((Double(shape.count) * s).rounded())
        func half(_ j: Int) -> Double { shape[min(shape.count - 1, Int(Double(j) / s))] * s * 0.92 }
        for j in -1...n {
            let w = j < 0 ? half(0) : j >= n ? half(n - 1) - 1 : half(j)
            let yy = Int(base.rounded()) - j
            b.rect(Int((x - w).rounded()) - 1, yy, Int((w * 2).rounded()) + 2, 1, edge)
            if j < 0 || j >= n { continue }
            for i in 0..<Int((w * 2).rounded()) {
                let u = (Double(i) + 0.5) / (w * 2)
                b.set(Int((x - w).rounded()) + i, yy, u < 0.16 ? mix(c, lo, 0.4) : u < 0.42 ? hi : u < 0.72 ? c : lo)
            }
        }
        if kind == "R" { for k in [-1.0, 1.0] { b.rect(Int(x + k * 3.6 * s - 1), Int(base) - n + 1, 2, 3, edge) } }
        if kind == "B" { line(b, x, base - 24 * s, x + 3.5 * s, base - 20 * s, edge) }
        guard kind == "N" else { return }
        func q(_ dx: Double, _ dy: Double) -> (Double, Double) { (x + dx * s, base - dy * s) }
        // a horse's head, looking right: mane, brow, nose, jaw and neck
        let head = [q(-7.5, 5), q(-8.5, 12), q(-7.5, 20), q(-4, 26.5), q(-2.5, 31.5), q(0.5, 28), q(4, 26), q(9.5, 20.5), q(12, 16), q(10.5, 13), q(7, 13.5), q(3, 16), q(4.5, 11), q(8, 5)]
        for (dx, dy) in [(-1.0, 0.0), (1, 0), (0, -1), (0, 1)] { poly(b, head.map { ($0.0 + dx, $0.1 + dy) }, edge) }
        poly(b, head, c)
        poly(b, [q(-7.5, 5), q(-8.5, 12), q(-7.5, 20), q(-4, 26.5), q(-4.5, 20), q(-4.5, 12), q(-3.5, 5)], hi)
        poly(b, [q(3, 16), q(4.5, 11), q(8, 5), q(3, 5), q(1, 11), q(0, 17)], lo)
        poly(b, [q(7, 13.5), q(10.5, 13), q(12, 16), q(9, 16)], lo)
        for k in 0..<4 { let a = q(-8.6, 9 + Double(k) * 4.2), z = q(-5, 11 + Double(k) * 4.2); line(b, a.0, a.1, z.0, z.1, edge) }
        let e = q(2.5, 22)
        b.rect(Int(e.0), Int(e.1), 2, 2, edge)
        let nose = q(9, 17)
        b.set(Int(nose.0), Int(nose.1), edge)
    }

    /* ---------- Carrom: a chai courtyard ---------- */

    static let carromBoard = Flat(cx: 96, y0: 50, y1: 106, w0: 98, w1: 152)

    static func carromStill(_ b: PixelBuffer, _ p: Two) {
        // a teal wall, its plaster coming away, an arch into the dark
        b.rect(0, 0, W, 70, RGB("#2f7f7a"))
        for k in 0..<60 { b.rect(Int(hash(Double(k) * 3.3) * Double(W)), Int(hash(Double(k) * 7.9) * 66), 3 + k % 5, 1, k % 2 == 0 ? RGB("#3f958c") : RGB("#276b69")) }
        for (x, y, w, h) in [(4, 48, 13, 9), (150, 6, 16, 8), (58, 2, 10, 5)] { b.rect(x, y, w, h, RGB("#d9b48a")); b.rect(x + 2, y - 1, w - 5, h + 2, RGB("#d9b48a")); b.rect(x + 3, y + 2, 5, 2, RGB("#b8674f")) }
        for y in 0..<44 {
            let k = Double(14 - y), w = y < 14 ? Int((196 - k * k).squareRoot()) : 14
            b.rect(96 - w - 3, y + 6, w * 2 + 6, 1, RGB("#e8c79a"))
        }
        for y in 0..<42 {
            let k = Double(14 - y), w = y < 14 ? Int((196 - k * k).squareRoot()) : 14
            b.rect(96 - w, y + 8, w * 2, 1, RGB("#1d3a44"))
        }
        b.rect(0, 58, W, 12, RGB("#b8573f"))
        b.rect(0, 58, W, 1, RGB("#e39a72"))
        fade(b, 68, H, [RGB("#c98a5a"), RGB("#8f5638")])
        for y in stride(from: 74, to: H, by: 9) { b.rect(0, y, W, 1, RGB("#8f5638"), 150) }
        // marigolds strung along the top
        sag(b, 0, 2, 70, 3, 6, RGB("#3f6a3c"), each: { x, y, k in disc(b, x, y + 1, 1.6, k % 2 == 0 ? RGB("#f59a2e") : RGB("#ffc94a")) }, every: 5)
        sag(b, 122, 3, 191, 2, 6, RGB("#3f6a3c"), each: { x, y, k in disc(b, x, y + 1, 1.6, k % 2 == 0 ? RGB("#f59a2e") : RGB("#ffc94a")) }, every: 5)
        // the board: dark frame, pale ply, a net in each corner
        let f = carromBoard
        poly(b, [(f.cx - f.w0 / 2 - 7, f.y0 - 5), (f.cx + f.w0 / 2 + 7, f.y0 - 5), (f.cx + f.w1 / 2 + 9, f.y1 + 1), (f.cx + f.w1 / 2 + 9, f.y1 + 6), (f.cx - f.w1 / 2 - 9, f.y1 + 6), (f.cx - f.w1 / 2 - 9, f.y1 + 1)], ink)
        poly(b, [(f.cx - f.w0 / 2 - 6, f.y0 - 4), (f.cx + f.w0 / 2 + 6, f.y0 - 4), (f.cx + f.w1 / 2 + 8, f.y1 + 1), (f.cx - f.w1 / 2 - 8, f.y1 + 1)], RGB("#6b3a22"))
        b.rect(Int(f.cx - f.w0 / 2) - 5, Int(f.y0) - 4, Int(f.w0) + 10, 1, RGB("#a8683c"))
        f.fill(b) { u, v, x, y in
            for (a, c) in [(0.045, 0.05), (0.955, 0.05), (0.045, 0.95), (0.955, 0.95)] {
                let d = (u - a) * (u - a) + (v - c) * (v - c)
                if d < 0.0032 { return RGB("#1a100c") }
                if d < 0.0046 { return RGB("#a8683c") }
            }
            let line = RGB("#8f3b2a"), x0 = min(u, 1 - u), y0 = min(v, 1 - v)
            if (abs(y0 - 0.17) < 0.009 || abs(y0 - 0.23) < 0.009) && x0 > 0.2 { return line }
            if (abs(x0 - 0.17) < 0.006 || abs(x0 - 0.23) < 0.006) && y0 > 0.2 { return line }
            for (a, c) in [(0.2, 0.2), (0.8, 0.2), (0.2, 0.8), (0.8, 0.8)] where (u - a) * (u - a) + (v - c) * (v - c) < 0.0011 { return RGB("#d9475b") }
            let r = ((u - 0.5) * (u - 0.5) + (v - 0.5) * (v - 0.5)).squareRoot()
            if abs(r - 0.16) < 0.009 { return line }
            if x0 > 0.1 && x0 < 0.17 && abs(x0 - y0) < 0.006 { return line }
            return (Int(u * 60) + Int(hash(Double(Int(u * 60))) * 9)) % 7 == 0 ? RGB("#e2bd84") : RGB("#edcd98")
        }
    }

    static func carrom(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        let sway = sin(clock * 1.1) * 3
        let fa = person(b, p.me, 22, 96, clock: clock, free: [1])
        let fb = person(b, p.them, 170, 96, clock: clock, seed: 2, flip: true, free: [-1])
        // the bulb over the board
        line(b, 96, 0, 96 + sway, 17, ink)
        poly(b, [(92 + sway, 16), (100 + sway, 16), (107 + sway, 24), (85 + sway, 24)], ink)
        poly(b, [(93 + sway, 17), (99 + sway, 17), (105 + sway, 23), (87 + sway, 23)], RGB("#c4584a"))
        glow(b, 96 + Int(sway), 27, 17, RGB("#fff0b0"), 230)
        disc(b, 96 + Int(sway), 26, 2.4, white)
        for y in 28..<108 where y % 2 == 0 {
            let w = 10 + (y - 28) * 3 / 4
            for x in stride(from: 96 + Int(sway) - w, to: 96 + Int(sway) + w, by: 2) { b.set(x + (y / 2) % 2, y, RGB("#ffe9a8"), 42) }
        }
        let f = carromBoard
        // the men, broken from the middle; the queen; one on its way into the corner
        let t = clock.truncatingRemainder(dividingBy: 3.2), go = max(0, min(1, (t - 0.9) / 0.8))
        let men: [(Double, Double, Int)] = [(0.44, 0.38, 1), (0.6, 0.41, 0), (0.36, 0.5, 0), (0.5, 0.5, 2), (0.62, 0.53, 1), (0.43, 0.6, 1), (0.56, 0.64, 0), (0.7, 0.34, 0), (0.3, 0.36, 1)]
        for (u, v, k) in men {
            let q = f.at(u, v), r = 4.6 * q.k
            let c = k == 0 ? RGB("#f6e6c6") : k == 1 ? RGB("#4a3a44") : RGB("#d9475b")
            puck(b, q.x, q.y, r, c, mix(c, white, k == 1 ? 0.25 : 0.5), mix(c, ink, 0.45), tall: 1)
        }
        let w = f.at(0.74 + 0.19 * go, 0.68 + 0.23 * go)
        if go < 1 { puck(b, w.x, w.y, 4.2, RGB("#f6e6c6"), white, RGB("#a8895f"), tall: 1) }
        // the striker, and where it's aimed
        let hit = max(0, min(1, (t - 0.65) / 0.25))
        let s0 = f.at(0.42, 0.83), s1 = f.at(0.68, 0.7), sx = s0.x + (s1.x - s0.x) * hit, sy = s0.y + (s1.y - s0.y) * hit
        if t < 0.65 { for k in 1..<8 { b.rect(Int(s0.x + (s1.x - s0.x) * Double(k) / 8), Int(s0.y + (s1.y - s0.y) * Double(k) / 8), 2, 1, RGB("#c4584a")) } }
        puck(b, sx, sy, 6, RGB("#ffe08a"), RGB("#e05a4a"), RGB("#b8842f"), tall: 2)
        reach(b, fa, 1, fa.x + 15, fa.y + 5)
        reach(b, fb, -1, fb.x - 15, fb.y + 3)
        // chai
        for (x, y) in [(5, 97), (178, 99)] {
            K.ellipse(b, x + 5, y + 11, 8, 2, black, 70)
            K.box(b, x, y, 9, 12, RGB("#e8d9c4"))
            b.rect(x + 1, y + 3, 7, 8, RGB("#c47f46"))
            b.rect(x + 1, y + 3, 7, 1, RGB("#e8b57c"))
            b.rect(x + 2, y + 1, 1, 9, white, 190)
            for k in 0..<4 { b.rect(x + 4 + Int((sin(clock * 2 + Double(k) + Double(x)) * 1.4).rounded()), y - 3 - k * 2, 1, 2, white, 130 - Double(k) * 26) }
        }
    }
}
