import Foundation

/* The posters of the live games, and of the escape rooms (GameScenes). */

extension GameScenes {
    /* ---------- Doodle Guess: a studio, and a cat (is it a cat?) ---------- */

    static func doodleStill(_ b: PixelBuffer, _ p: Two) {
        b.rect(0, 0, W, 84, RGB("#e9d3b4"))
        for x in stride(from: 0, to: W, by: 12) { b.rect(x, 0, 6, 84, RGB("#efdcc0")) }
        // a window with the afternoon in it
        K.box(b, 6, 8, 40, 36, RGB("#fffaf0"))
        fade(b, 11, 41, [RGB("#7ac0e8"), RGB("#cdeaf3")], x0: 9, x1: 43)
        mound(b, 19, 42, 13, 9, RGB("#7aa65a"), in: (9, 11, 43, 41))
        mound(b, 36, 43, 11, 8, RGB("#5f8a4a"), in: (9, 11, 43, 41))
        b.rect(9, 41, 34, 3, RGB("#fffaf0"))
        b.rect(25, 10, 2, 32, RGB("#fffaf0"))
        // pictures already guessed, pinned up
        for (k, (x, y)) in [(146, 7), (168, 12), (999, 0)].enumerated() {
            K.box(b, x, y, 17, 19, RGB("#fffaf0"))
            b.rect(x + 7, y - 1, 3, 3, [RGB("#d9475b"), RGB("#3f8f5a"), RGB("#3f78b8")][k])
            switch k {
            case 0: b.sprite(heartRows.map { String($0.prefix(13)) }, heartPal, x + 2, y + 4)
            case 1: b.sprite(["....g....", "...ggg...", "..ggggg..", "...ggg...", "..ggggg..", ".ggggggg.", "....b....", "....b...."], ["g": RGB("#5f9a4a"), "b": RGB("#8a5a3c")], x + 4, y + 6)
            default: b.sprite(["..rrrrr..", ".rrrrrrr.", "rrrrrrrrr", ".wwwwwww.", ".wbwwwbw.", ".wwwdwww.", ".wwwdwww."], ["r": RGB("#d9475b"), "w": RGB("#f1dfc0"), "b": RGB("#6db4e4"), "d": RGB("#8a5a3c")], x + 4, y + 6)
            }
        }
        // floorboards, and paint that missed
        b.rect(0, 82, W, 4, RGB("#fffaf0"))
        b.rect(0, 85, W, 1, RGB("#b89a78"))
        fade(b, 86, H, [RGB("#b87f52"), RGB("#9a6440")])
        for y in [93, 101, 109] { b.rect(0, y, W, 1, RGB("#7f4f32")) }
        for (x, y, c) in [(62, 105, "#e8604f"), (69, 108, "#e8604f"), (128, 104, "#5fcfae"), (52, 98, "#ffc94a"), (136, 109, "#6b8fe0")] { K.ellipse(b, x, y, 4, 1.7, RGB(c)); b.rect(x + 5, y + 1, 2, 1, RGB(c)) }
        // the easel
        line(b, 78, 70, 66, 107, RGB("#6b4226"), thick: 3)
        line(b, 116, 70, 128, 107, RGB("#6b4226"), thick: 3)
        line(b, 97, 0, 97, 100, RGB("#6b4226"), thick: 3)
        K.box(b, 60, 6, 74, 68, RGB("#c9a24e"))
        b.rect(62, 8, 70, 64, RGB("#fffdf6"))
        b.rect(62, 8, 70, 1, RGB("#e8dcc4"))
        K.box(b, 58, 73, 78, 5, RGB("#8f5f38"))
        for (k, c) in ["#e8604f", "#ffc94a", "#5fcfae", "#6b8fe0", "#2a1b18"].enumerated() { b.rect(66 + k * 13, 71, 8, 3, RGB(c)); b.rect(66 + k * 13, 71, 2, 3, RGB("#fffaf0")) }
    }

    /// the drawing, a stroke at a time (in chunky 3-pixel dots)
    private static let cat: [(Int, Int, Character)] = {
        let rows = ["..k.....k..........", "..kk...kk..........", "..kokkkok........k.", "..koooook.......kk.", "..kwooowk......kk..", "..kokokok......k...", "..koopook.....kk...", "...kkkkk...kkkk....", "...koooookkoook....", "...koooooooooook...", "...kookookookook...", "...koo.oo.oo.ook...", "...kk..kk.kk..kk..."]
        var out: [(Int, Int, Character)] = []
        for i in 0..<19 { for (j, r) in rows.enumerated() { let c = Array(r)[i]; if c != "." { out.append((i, j, c)) } } }
        return out.filter { $0.2 == "k" } + out.filter { $0.2 != "k" }
    }()

    static func doodle(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        let t = clock.truncatingRemainder(dividingBy: 7), n = min(cat.count, Int(24 + t / 4.2 * Double(cat.count)))
        let pc: Palette = ["k": RGB("#3b2a4a"), "o": RGB("#f2a04a"), "w": RGB("#6fbf5a"), "p": RGB("#f28aa0")]
        for (i, j, c) in cat.prefix(n) { b.rect(68 + i * 3, 20 + j * 3, 3, 3, pc[c]!) }
        // (on a step, to get to it)
        K.box(b, 44, 90, 24, 9, RGB("#b0703c"))
        K.box(b, 42, 98, 28, 11, RGB("#a8653a"))
        b.rect(45, 91, 22, 2, RGB("#e2a86c"))
        b.rect(43, 99, 26, 2, RGB("#d99a5c"))
        let f = person(b, p.me, 56, 90, clock: clock, free: [1])
        person(b, p.them, 158, 108, clock: clock, seed: 2, flip: true)
        // the pencil, wherever the last stroke went
        let last = cat[max(0, min(cat.count - 1, n - 1))], busy = n < cat.count
        let tx = busy ? 69 + last.0 * 3 : 74, ty = busy ? 21 + last.1 * 3 : 84
        let h = reach(b, f, 1, busy ? 72 : 66, busy ? 60 + last.1 : 84)
        // a good long pencil
        let vx = Double(tx - h.x), vy = Double(ty - h.y), long = max(1, (vx * vx + vy * vy).squareRoot()), cut = min(1, 26 / long)
        let ex = Double(h.x) + vx * cut, ey = Double(h.y) + vy * cut
        line(b, Double(h.x), Double(h.y), ex, ey, ink, thick: 4)
        line(b, Double(h.x), Double(h.y), Double(h.x) + (ex - Double(h.x)) * 0.8, Double(h.y) + (ey - Double(h.y)) * 0.8, RGB("#e8604f"), thick: 2)
        line(b, Double(h.x) + (ex - Double(h.x)) * 0.8, Double(h.y) + (ey - Double(h.y)) * 0.8, ex, ey, RGB("#f1dfc0"), thick: 2)
        b.rect(h.x, h.y, 2, 2, skin(p.me).base)
        // what they make of it
        let up = busy ? 0 : Int(abs(sin(clock * 8)) * 3)
        bubble(b, 139, 40 - up, 38, 17, tail: 156)
        if busy {
            for k in 0..<3 {
                let on = Int(clock * 3) % 3 == k
                b.sprite([".kkk.", "k...k", "...k.", "..k..", ".....", "..k.."], ["k": on ? RGB("#c4584a") : RGB("#8a6a5a")], 144 + k * 10, 45 - (on ? 1 : 0))
            }
        } else {
            b.sprite(["k...k", "kk.kk", "kokok", "kopok", ".kkk."], ["k": RGB("#3b2a4a"), "o": RGB("#f2a04a"), "p": RGB("#f28aa0")], 145, 46 - up)
            b.sprite(["......g", ".....gg", "g...gg.", "gg.gg..", ".ggg...", "..g...."], ["g": RGB("#3f8f5a")], 160, 45 - up)
        }
    }

    /* ---------- Tug of War: the village fair ---------- */

    static func tugStill(_ b: PixelBuffer, _ p: Two) {
        fade(b, 0, 70, [RGB("#5fb0e6"), RGB("#a8dcf2"), RGB("#e4f4ea")])
        cloud(b, 18, 24, 36, white, RGB("#cfe6f2"))
        cloud(b, 132, 28, 40, white, RGB("#cfe6f2"))
        for x in 0..<W { b.rect(x, 58 - Int(6 * sin(Double(x) * 0.032 + 1) + 2 * sin(Double(x) * 0.1)), 1, 30, RGB("#9cc98a")) }
        // striped tents
        for (x, y, w, c) in [(20, 68, 40, "#d9475b"), (134, 68, 44, "#3f78b8")] as [(Int, Int, Int, String)] {
            let m = Double(x) + Double(w) / 2
            b.rect(x + 3, y - 16, w - 6, 18, ink)
            for k in 0..<(w - 8) { b.rect(x + 4 + k, y - 15, 1, 17, k / 4 % 2 == 0 ? RGB(c) : RGB("#fffaf0")) }
            b.rect(x + w / 2 - 4, y - 9, 8, 11, RGB("#3a2a26"))
            poly(b, [(Double(x) - 1, Double(y) - 14), (m, Double(y) - 34), (Double(x + w) + 1, Double(y) - 14)], ink)
            for k in 0..<6 {
                let a = Double(x) + Double(w) * Double(k) / 6, z = Double(x) + Double(w) * Double(k + 1) / 6
                poly(b, [(a + 0.5, Double(y) - 15), (m, Double(y) - 32), (z, Double(y) - 15)], k % 2 == 0 ? RGB(c) : RGB("#fffaf0"))
            }
            b.rect(Int(m), y - 40, 1, 7, ink)
            b.rect(Int(m) + 1, y - 40, 6, 4, amber)
        }
        fade(b, 68, H, [RGB("#8fc862"), RGB("#5f9a48")])
        tufts(b, 72, 111, 60, RGB("#4f8340"), RGB("#b9de86"))
        // the mud nobody wants
        K.ellipse(b, 96, 99, 29, 8.5, RGB("#4a2c1c"))
        K.ellipse(b, 96, 98, 28, 7.5, RGB("#7a4a2c"))
        K.ellipse(b, 92, 96, 17, 3.5, RGB("#94613a"))
        for (x, y) in [(80, 100), (108, 101), (100, 95)] { K.ellipse(b, x, y, 3, 1.4, RGB("#a8744a")) }
        // bunting along the top
        for (x0, x1, y) in [(0, 98, 2), (94, 191, 2)] {
            sag(b, x0, y, x1, y, 9, ink, each: { x, y, k in
                let c = [RGB("#d9475b"), RGB("#ffc94a"), RGB("#3f8f5a"), RGB("#3f78b8"), RGB("#fffaf0")][k % 5]
                for j in 0..<7 { b.rect(x - (7 - j) / 2 - 1, y + 1 + j, 7 - j + 1, 1, j == 0 ? mix(c, ink, 0.25) : c) }
            }, every: 11)
        }
    }

    static func tug(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        let pull = Int((sin(clock * 2.1) * 4 + sin(clock * 5.7) * 1.5).rounded()), jig = Int(clock * 9) % 2
        let y = 86
        // the rope, with its knot over the mud
        for x in (14 + pull)...(178 + pull) {
            let yy = y + (x < 30 + pull ? (30 + pull - x) / 2 : x > 162 + pull ? (x - 162 - pull) / 2 : 0)
            b.rect(x, yy - 1, 1, 4, ink)
            b.rect(x, yy, 1, 2, (x - pull) % 5 < 2 ? RGB("#c99a5a") : RGB("#edcd98"))
        }
        let k = 96 + pull
        poly(b, [(Double(k) - 4, 87), (Double(k) + 4, 87), (Double(k) + 6, 100), (Double(k), 96), (Double(k) - 6, 100)], ink)
        poly(b, [(Double(k) - 3, 87), (Double(k) + 3, 87), (Double(k) + 5, 98), (Double(k), 94), (Double(k) - 5, 98)], RGB("#d9475b"))
        K.box(b, k - 4, y - 3, 9, 8, RGB("#e8604f"))
        b.rect(k - 3, y - 2, 7, 1, RGB("#ff9d86"))
        for (look, x, s, seed) in [(p.me, 48, 1, 0.0), (p.them, 144, -1, 2.0)] {
            let f = person(b, look, x + pull, 104, clock: clock, seed: seed, flip: s < 0, lean: -0.3 * Double(s), free: [-1, 1])
            reach(b, f, -s, f.x + s * 6, y)
            reach(b, f, s, f.x + s * 14, y)
        }
        // heels digging in, and the effort of it
        for q in 0..<5 {
            let t = (clock * 1.7 + Double(q) * 0.2).truncatingRemainder(dividingBy: 1)
            for s in [-1.0, 1.0] {
                let x = 96 + s * (38 - t * 14) + Double(pull), yy = 104 - sin(t * 3.14) * 7
                b.rect(Int(x), Int(yy), 2, 2, RGB("#a8744a"), 230 * (1 - t))
            }
        }
        for (x, s) in [(30 + pull, -1), (162 + pull, 1)] {
            for j in 0..<3 where (j + jig) % 2 == 0 { b.rect(x + s * (2 + j * 2), 56 + j * 5, 3, 1, RGB("#bfe8ff")); b.rect(x + s * (3 + j * 2), 57 + j * 5, 2, 1, white) }
        }
    }

    /* ---------- Quick Draw: high noon, near enough ---------- */

    static func quickdrawStill(_ b: PixelBuffer, _ p: Two) {
        fade(b, 0, 82, [RGB("#4a2a5e"), RGB("#b8456a"), RGB("#f5813f"), RGB("#ffc45a")])
        glow(b, 96, 72, 80, RGB("#ffe89a"), 150)
        disc(b, 96, 70, 25, RGB("#ffd36a"))
        disc(b, 96, 70, 22, RGB("#fff0b0"))
        for k in 0..<4 { b.rect(66, 62 + k * 6, 60, 1 + k / 2, RGB("#f79a4a")) }
        // mesas a long way off
        for (x, y, w) in [(28, 70, 30), (124, 66, 36)] { poly(b, [(Double(x) - 5, 84), (Double(x), Double(y)), (Double(x + w), Double(y)), (Double(x + w) + 7, 84)], RGB("#a8456a")) }
        // the town: a saloon one side, the store the other
        func front(_ x: Int, _ w: Int, _ top: Int, _ c: RGB, _ left: Bool) {
            b.rect(x, top, w, 92 - top, ink)
            b.rect(x + 1, top + 1, w - 2, 90 - top, c)
            for y in stride(from: top + 4, to: 90, by: 4) { b.rect(x + 1, y, w - 2, 1, mix(c, ink, 0.3)) }
            K.box(b, x + 4, top + 5, w - 8, 11, RGB("#e8c79a"))
            for k in 0..<((w - 14) / 5) { b.rect(x + 8 + k * 5, top + 8, 3, 5, RGB("#7f3835")) }
            for k in 0..<2 {
                let wx = x + 6 + k * (w - 20), wy = top + 22
                K.box(b, wx, wy, 9, 12, RGB("#ffd27a"))
                b.rect(wx + 4, wy + 1, 1, 10, ink)
            }
            // the porch
            let px = left ? x : x - 5
            b.rect(px, 66, w + 5, 4, ink)
            b.rect(px, 66, w + 5, 2, mix(c, white, 0.25))
            for k in 0..<2 { b.rect(px + 2 + k * (w - 1), 69, 3, 24, ink); b.rect(px + 3 + k * (w - 1), 69, 1, 24, mix(c, white, 0.2)) }
        }
        front(-6, 40, 22, RGB("#7a3f4a"), true)
        front(158, 42, 28, RGB("#5f3a5e"), false)
        // the street, with long shadows down it
        fade(b, 84, H, [RGB("#d98a4a"), RGB("#a85a3c")])
        for k in 0..<30 { b.rect(Int(hash(Double(k) * 3.7) * Double(W)), 87 + Int(hash(Double(k) * 9.1) * 24), 4 + k % 6, 1, k % 2 == 0 ? RGB("#eda662") : RGB("#8f4a34")) }
        for (x, s) in [(56, -1.0), (136, 1.0)] { poly(b, [(Double(x) - 5, 103), (Double(x) + 5, 103), (Double(x) + 5 + s * 24, 112), (Double(x) - 9 + s * 24, 112)], RGB("#6b3034"), 170) }
        // the post the lantern hangs from
        b.rect(94, 12, 5, 80, ink)
        b.rect(95, 12, 2, 80, RGB("#8f5f38"))
        b.rect(80, 14, 34, 4, ink)
        b.rect(81, 15, 32, 1, RGB("#8f5f38"))
        K.box(b, 91, 89, 11, 5, RGB("#6b4226"))
    }

    static func quickdraw(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        let t = clock.truncatingRemainder(dividingBy: 3.6), lit = t > 1.6, flash = max(0, 1 - (t - 1.6) / 1.2)
        // it lights
        if lit {
            glow(b, 96, 33, 62, RGB("#fff3b0"), 120 + 135 * flash)
            for k in 0..<12 {
                let a = Double(k) / 12 * 6.283 + 0.13, r0 = 16.0, r1 = 25 + 12 * flash + Double(k % 2) * 6
                line(b, 96 + cos(a) * r0, 33 + sin(a) * r0, 96 + cos(a) * r1, 33 + sin(a) * r1, RGB("#fffbe0"), 235, thick: 2)
            }
        }
        b.rect(95, 17, 3, 5, ink)
        b.sprite(["....kkkkk....", "...kdddddk...", "..kkkkkkkkk..", ".kyyyyyyyyyk.", ".kyWWyyyyyyk.", ".kyWWyyyyyyk.", ".kyWyyyyyyyk.", ".kyyyyyyyyyk.", ".kyyyyyyyyyk.", ".kyyyyyyyyok.", ".kyyyyyyyook.", "..kkkkkkkkk..", "..kdddddddk..", "...kkkkkkk..."], ["k": ink, "d": RGB("#8a6a4a"), "y": lit ? RGB("#ffe14a") : RGB("#5a4a5c"), "W": lit ? white : RGB("#8a7a8c"), "o": lit ? RGB("#ffb03a") : RGB("#4a3b4c")], 90, 22)
        let fa = person(b, p.me, 56, 104, clock: clock, lean: lit ? 0.12 : 0, free: [1])
        let fb = person(b, p.them, 136, 104, clock: clock, seed: 2, flip: true, lean: lit ? -0.12 : 0, free: [-1])
        // hands: hovering, then going for it
        if lit {
            reach(b, fa, 1, fa.x + 20, fa.y - 4 - Int(flash * 2))
            reach(b, fb, -1, fb.x - 20, fb.y - 1)
        } else {
            let tw = Int(clock * 11) % 2
            reach(b, fa, 1, fa.x + 9, fa.y + 8 + tw)
            reach(b, fb, -1, fb.x - 9, fb.y + 9 - tw)
        }
        if lit { b.sprite(["kkkk", "kyyk", "kyyk", "kyyk", "kkkk", "kyyk", "kkkk"], ["k": ink, "y": RGB("#ffe14a")], 57, 46); b.sprite(["kkkk", "kyyk", "kyyk", "kyyk", "kkkk", "kyyk", "kkkk"], ["k": ink, "y": RGB("#ffe14a")], 131, 43) }
        // a tumbleweed, unbothered
        let x = Int((clock * 17).truncatingRemainder(dividingBy: 230)) - 16, y = 104 - Int(abs(sin(clock * 3)) * 5)
        for k in 0..<26 { let a = Double(k) * 2.4 + clock * 4, r = 2 + Double(k % 4) * 1.5; b.rect(x + Int(cos(a) * r), y + Int(sin(a) * r), 2, 1, k % 2 == 0 ? RGB("#8a5a34") : RGB("#c99a5a")) }
    }

    /* ---------- Paper, Scissors, Stone ---------- */

    static func rpsStill(_ b: PixelBuffer, _ p: Two) {
        // two halves, and lines racing into the middle
        for y in 0..<H {
            for x in 0..<W {
                let edge = 96 + (56 - y) / 3 + (y / 8 % 2 == 0 ? 4 : -4) + (y / 8 % 2 == 0 ? -(y % 8) : y % 8)
                let mine = x < edge
                let dx = Double(x - 96), dy = Double(y - 52) * 1.5, a = atan2(dy, dx), d = (dx * dx + dy * dy).squareRoot()
                let ray = Int((a / 6.2832 + 0.5) * 56) % 2 == 0 && d > 26 + hash(Double(Int((a / 6.2832 + 0.5) * 56))) * 34
                let c = mine ? (ray ? RGB("#ffb84a") : RGB("#ef8f3a")) : (ray ? RGB("#5fc4b8") : RGB("#2f8f8a"))
                b.set(x, y, mix(c, mine ? RGB("#a8433a") : RGB("#1d4a5c"), min(0.55, d / 230)))
                if abs(x - edge) < 3 { b.set(x, y, abs(x - edge) < 2 ? white : RGB("#ffe9a8")) }
            }
        }
    }

    /// a finger or a wrist: a rounded bar, outlined, lit from above
    static func bar(_ b: PixelBuffer, _ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ r: Double, _ c: RGB, _ hi: RGB, _ lo: RGB, _ k: RGB) {
        for y in Int(min(y0, y1) - r - 2)...Int(max(y0, y1) + r + 2) {
            for x in Int(min(x0, x1) - r - 2)...Int(max(x0, x1) + r + 2) {
                let px = Double(x) + 0.5, py = Double(y) + 0.5, dx = x1 - x0, dy = y1 - y0
                let t = max(0, min(1, ((px - x0) * dx + (py - y0) * dy) / max(0.01, dx * dx + dy * dy)))
                let u = px - x0 - dx * t, v = py - y0 - dy * t, d = (u * u + v * v).squareRoot()
                if d > r + 1 { continue }
                b.set(x, y, d > r ? k : v < -r * 0.45 ? hi : v > r * 0.5 ? lo : c)
            }
        }
    }

    static func rps(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        let t = clock.truncatingRemainder(dividingBy: 3), shake = t < 1.5 ? Int((-abs(sin(t * 6.283)) * 7).rounded()) : 0, shown = t >= 1.5
        let pop = shown ? max(0, 1 - (t - 1.5) / 0.25) : 0
        person(b, p.me, 24, 108, clock: clock)
        person(b, p.them, 168, 108, clock: clock, seed: 2, flip: true)
        let y = Double(48 + shake) - pop * 4
        hand(b, shown ? .scissors : .stone, p.me, 53, y, 1)
        hand(b, shown ? .paper : .stone, p.them, 139, y, -1)
        // the count, then the clash
        if shown {
            for k in 0..<8 {
                let a = Double(k) / 8 * 6.283 + 0.3, r = 7 + (t - 1.5) * 26
                if r < 34 { b.rect(98 + Int(cos(a) * r), 46 + Int(sin(a) * r * 0.8), 3, 3, k % 2 == 0 ? white : RGB("#ffe14a")) }
            }
        }
        for k in 0..<3 {
            let on = shown || Int(t * 2) >= k
            K.box(b, 84 + k * 9, 97, 7, 7, on ? RGB("#ffe14a") : RGB("#6b4a4a"))
        }
    }

    /// a big hand coming in from the side, its sleeve first: `x` the middle of the palm, `s` which way it points (1 right)
    static func hand(_ b: PixelBuffer, _ k: Rps.Hand, _ look: AvatarConfig, _ x: Double, _ y: Double, _ s: Double) {
        let q = cloth(look), sk = skin(look), edge = mix(q.shadow, ink, 0.7)
        let c = (sk.base, sk.light, sk.shadow, mix(sk.shadow, ink, 0.7))
        func f(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ r: Double) { bar(b, x + s * x0, y + y0, x + s * x1, y + y1, r, c.0, c.1, c.2, c.3) }
        bar(b, x - s * 60, y + 3, x - s * 15, y + 2, 9, q.base, q.light, q.shadow, edge)
        b.rect(Int(x - s * 11) - 2, Int(y) - 9, 5, 22, edge)
        b.rect(Int(x - s * 11) - 1, Int(y) - 8, 3, 20, q.light)
        switch k {
        case .stone:
            f(0, 2, 4, 2, 11)
            for k in 0..<4 { f(7, -6 + Double(k) * 5.4, 12, -6 + Double(k) * 5.4, 2.5) }
            f(-2, -6, 8, -3, 3)
        case .scissors:
            f(5, -2, 35, -12, 4)
            f(5, 3, 37, 7, 4)
            f(-3, 3, 3, 3, 10.5)
            f(5, 9, 11, 9, 3)
            f(5, 14, 9, 13, 2.6)
            f(-1, 12, 10, 6, 3)
        case .paper:
            for k in 0..<4 { f(7, -7 + Double(k) * 6, 32 - abs(Double(k) - 1.4) * 3, -11 + Double(k) * 7.4, 3.2) }
            f(-3, 3, 3, 3, 11)
            f(0, -7, 11, -17, 3.2)
            for k in 0..<3 { line(b, x + s * 6, y - 1 + Double(k) * 5, x + s * 11, y - 1 + Double(k) * 5, c.2) }
        }
    }

    /* ---------- Coasters: hockey on the coffee table ---------- */

    static let coffeeTable = Flat(cx: 96, y0: 58, y1: 103, w0: 128, w1: 178)

    static func coastersStill(_ b: PixelBuffer, _ p: Two) {
        // the front room of an evening
        fade(b, 0, 74, [RGB("#4a5a5c"), RGB("#5f706c")])
        for x in stride(from: 3, to: W, by: 14) { for y in stride(from: (x / 14 % 2) * 7 + 3, to: 58, by: 14) { b.sprite([".l.", "lll", ".l."], ["l": RGB("#6d7f78")], x, y) } }
        for (x, y, w, h, c) in [(60, 6, 20, 16, "#e8a94a"), (86, 4, 24, 20, "#7fb0c0"), (116, 8, 18, 14, "#c4584a")] as [(Int, Int, Int, Int, String)] {
            K.box(b, x, y, w, h, RGB("#c9a24e"))
            b.rect(x + 3, y + 3, w - 6, h - 6, RGB(c))
            mound(b, x + w / 2, y + h - 3, Double(w) / 2 - 3, 4, mix(RGB(c), ink, 0.35), in: (x + 3, y + 3, x + w - 3, y + h - 3))
            b.rect(x + 3, y + h - 3, w - 6, 2, RGB("#c9a24e"))
            disc(b, x + w - 7, y + 6, 1.6, cream)
        }
        // the sofa behind
        K.box(b, 30, 32, 132, 40, RGB("#b8573f"))
        b.rect(32, 33, 128, 2, RGB("#d97e5c"))
        for x in [74, 117] { b.rect(x, 35, 1, 30, RGB("#7f3835")) }
        for x in stride(from: 40, to: 158, by: 14) { b.set(x, 46, RGB("#7f3835")); b.set(x, 45, RGB("#d97e5c")) }
        for x in [18, 156] { K.box(b, x, 40, 18, 34, RGB("#a84c38")); b.rect(x + 2, 41, 14, 2, RGB("#d97e5c")) }
        fade(b, 72, H, [RGB("#7a4a34"), RGB("#5a3426")])
        K.ellipse(b, 96, 108, 100, 22, RGB("#8f3f44"))
        K.ellipse(b, 96, 108, 92, 18, RGB("#c9785a"))
        K.ellipse(b, 96, 108, 88, 16, RGB("#a84c48"))
    }

    static func coasters(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        // the lamp
        glow(b, 172, 20, 48, RGB("#ffdf9a"), 150)
        b.rect(171, 28, 2, 30, ink)
        poly(b, [(164, 10), (180, 10), (187, 28), (157, 28)], ink)
        poly(b, [(165, 11), (179, 11), (185, 27), (159, 27)], RGB("#ffe6a8"))
        b.rect(160, 25, 25, 2, RGB("#e8b25a"))
        // (sat up, so their shoulders and chests show over the table: lower down, the arm came out of nowhere)
        let fa = person(b, p.me, 52, 67, clock: clock, shadow: false, free: [-1, 1])
        let fb = person(b, p.them, 140, 67, clock: clock, seed: 2, flip: true, shadow: false, free: [-1, 1])
        // the table over their knees
        let f = coffeeTable
        for x in [20, 164] { K.box(b, x, 104, 8, 8, RGB("#6b4226")) }
        poly(b, [(f.cx - f.w0 / 2 - 3, f.y0 - 2), (f.cx + f.w0 / 2 + 3, f.y0 - 2), (f.cx + f.w1 / 2 + 3, f.y1), (f.cx + f.w1 / 2 + 3, f.y1 + 6), (f.cx - f.w1 / 2 - 3, f.y1 + 6), (f.cx - f.w1 / 2 - 3, f.y1)], ink)
        b.rect(Int(f.cx - f.w1 / 2) - 2, Int(f.y1), Int(f.w1) + 4, 5, RGB("#7a4a2c"))
        f.fill(b) { u, v, x, y in
            // a goal chalked at each end, the line down the middle, and its ring
            let r = ((u - 0.5) * (u - 0.5) * 6 + (v - 0.5) * (v - 0.5)).squareRoot()
            if abs(u - 0.5) < 0.005 || abs(r - 0.25) < 0.025 { return RGB("#f1dcb0") }
            if v > 0.27 && v < 0.73 && (u < 0.03 || u > 0.97) { return u < 0.5 ? amber : mint }
            let plank = Int(v * 5), grain = hash(Double(plank * 13 + Int(u * 26))) > 0.78 && Int(v * 40) % 3 == 0
            let c = [RGB("#c98a52"), RGB("#c0814a"), RGB("#d1935a")][plank % 3]
            return (v * 5).truncatingRemainder(dividingBy: 1) < 0.09 ? RGB("#94602f") : grain ? RGB("#a86e3c") : c
        }
        // the cap, off one coaster and on to the other
        let t = (clock / 1.5).truncatingRemainder(dividingBy: 2), k = t < 1 ? t : 2 - t, side = t < 1
        let v = 0.24 + 0.36 * abs(((clock / 1.5 + 0.35) * 1.3).truncatingRemainder(dividingBy: 2) - 1)
        let c = f.at(0.32 + 0.36 * k, v)
        for j in 1..<6 {
            let bk = k + (side ? -1 : 1) * Double(j) * 0.05
            if bk > 0 && bk < 1 { let q = f.at(0.32 + 0.36 * bk, v); K.ellipse(b, Int(q.x), Int(q.y), 5 - Double(j) * 0.6, 2.6 - Double(j) * 0.3, RGB("#fff3d0"), 130 - Double(j) * 22) }
        }
        puck(b, c.x, c.y, 5, RGB("#d9475b"), RGB("#ffb0a8"), RGB("#8f2f3c"), tall: 2)
        for (u, mine) in [(0.26 + 0.025 * sin(clock * 4), true), (0.74 - 0.025 * sin(clock * 4), false)] {
            // (where they can get to it)
            let q = f.at(u, 0.16), face = mine ? amber : mint, who = mine ? fa : fb, side = mine ? 1 : -1
            puck(b, q.x, q.y, 9, RGB("#d6ad63"), face, RGB("#8a5f2c"), tall: 3)
            reach(b, who, side, Int(q.x) - 1, Int(q.y) - 3, long: 14)
            // the other hand on the table's edge
            reach(b, who, -side, who.x - side * 8 - 1, Int(f.y0) - 1)
        }
        mug(b, 78, 50, RGB("#3f78b8"), clock: clock)
        K.ellipse(b, 116, 61, 11, 3.4, ink)
        K.ellipse(b, 116, 60, 10, 2.8, RGB("#fffaf0"))
        for (x, y) in [(111, 58), (118, 58), (114, 55)] { K.ellipse(b, x, y, 4, 2.2, RGB("#8a5a34")); K.ellipse(b, x, y - 1, 3.4, 1.7, RGB("#d9a05a")); b.set(x - 1, y - 1, ink); b.set(x + 1, y, ink) }
    }

    /* ---------- Moving In ---------- */

    static func moveinStill(_ b: PixelBuffer, _ p: Two) {
        fade(b, 0, 88, [RGB("#7ab8e0"), RGB("#c6e4ea"), RGB("#fbe6c4")])
        cloud(b, 8, 12, 34, white, RGB("#d6e6ee"))
        cloud(b, 66, 22, 26, white, RGB("#d6e6ee"))
        for x in 0..<W { b.rect(x, 82 - Int(5 * sin(Double(x) * 0.04)), 1, 14, RGB("#8fbf7a")) }
        fade(b, 90, H, [RGB("#d8cbb4"), RGB("#b8a88e")])
        b.rect(0, 90, W, 1, RGB("#8a7c66"))
        for x in stride(from: 8, to: W, by: 26) { b.rect(x, 91, 1, 21, RGB("#a89880")) }
        // the van, its back open
        K.box(b, -8, 46, 46, 46, RGB("#e8a13a"))
        b.rect(-7, 47, 44, 2, RGB("#ffd07a"))
        b.rect(-7, 84, 44, 7, RGB("#b8742a"))
        K.box(b, 6, 52, 27, 33, RGB("#4a3226"))
        for (x, y, w, h) in [(8, 71, 12, 13), (21, 74, 10, 10), (10, 60, 9, 11)] { K.box(b, x, y, w, h, RGB("#c99a62")); b.rect(x + w / 2 - 1, y + 1, 2, h - 2, RGB("#e8c79a")) }
        for x in [2, 27] { disc(b, x, 93, 6, ink); disc(b, x, 93, 3, RGB("#c9c4bc")) }
        // the house, cut open: four rooms, three of them yours already
        poly(b, [(98, 28), (145, 1), (192, 28)], ink)
        poly(b, [(101, 27), (145, 3), (189, 27)], RGB("#c4584a"))
        for k in 0..<5 { b.rect(140 - k * 8, 7 + k * 4, 11 + k * 16, 1, RGB("#a3443c")) }
        K.box(b, 168, 2, 9, 17, RGB("#a3443c"))
        b.rect(103, 27, 84, 66, ink)
        for (k, (x, y)) in [(106, 30), (146, 30), (106, 62), (146, 62)].enumerated() {
            let c = [RGB("#f3cfa8"), RGB("#a9c9c4"), RGB("#e8b8a8"), RGB("#f6e6c6")][k]
            b.rect(x, y, 38, 29, c)
            for s in stride(from: 1, to: 38, by: 5) { b.rect(x + s, y, 2, 29, mix(c, white, 0.25)) }
            b.rect(x, y + 26, 38, 3, RGB("#a8683c"))
            b.rect(x, y + 26, 38, 1, RGB("#d09a62"))
        }
        // the bedroom
        K.box(b, 109, 46, 26, 10, RGB("#5f8a94"))
        b.rect(110, 47, 8, 5, cream)
        b.rect(118, 47, 16, 2, RGB("#8ab4bc"))
        b.rect(108, 41, 3, 15, RGB("#6b4226"))
        b.rect(133, 46, 3, 10, RGB("#6b4226"))
        K.box(b, 137, 32, 5, 7, RGB("#c9a24e"))
        // a shelf and a plant
        K.box(b, 149, 34, 14, 23, RGB("#8f5f38"))
        for j in 0..<3 { b.rect(150, 35 + j * 7, 12, 6, RGB("#5b3826")); for i in 0..<4 { b.rect(151 + i * 3, 36 + j * 7 + i % 2, 2, 5 - i % 2, [RGB("#d9475b"), RGB("#ffc94a"), RGB("#3f8f5a"), RGB("#6b8fe0")][(i + j) % 4]) } }
        K.box(b, 170, 50, 8, 7, RGB("#c4584a"))
        for k in 0..<5 { line(b, 174, 50, Double(166 + k * 4), Double(38 + abs(k - 2) * 2), k % 2 == 0 ? RGB("#4f8a4a") : RGB("#79b35c"), thick: 2) }
        // the kitchen
        K.box(b, 108, 75, 20, 14, RGB("#fffaf0"))
        b.rect(108, 75, 20, 3, RGB("#8f5f38"))
        b.rect(117, 79, 1, 9, RGB("#c9b89c"))
        K.box(b, 131, 66, 11, 23, RGB("#8ab4bc"))
        b.rect(132, 75, 9, 1, ink)
        b.rect(133, 69, 1, 4, ink)
        for x in [110, 116, 122] { b.rect(x, 65, 1, 3, ink); b.rect(x - 1, 68, 3, 3, RGB("#c98a4a")) }
    }

    static func movein(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        // the last room, with just the shape of what goes there
        for x in 0..<30 where (x + Int(clock * 5)) % 5 < 3 { b.set(150 + x, 73, RGB("#c4584a")); b.set(150 + x, 87, RGB("#c4584a")) }
        for y in 0..<15 where (y + Int(clock * 5)) % 5 < 3 { b.set(150, 73 + y, RGB("#c4584a")); b.set(180, 73 + y, RGB("#c4584a")) }
        // the piano, coming in from above
        let sw = sin(clock * 1.3) * 3, px = 66 + Int(sw)
        line(b, 66, 0, Double(px), 15, ink)
        line(b, Double(px), 15, Double(px - 13), 24, ink)
        line(b, Double(px), 15, Double(px + 13), 24, ink)
        K.box(b, px - 15, 24, 31, 18, RGB("#4a3226"))
        b.rect(px - 14, 25, 29, 2, RGB("#7a5238"))
        b.rect(px - 13, 34, 27, 5, cream)
        for k in 0..<9 where k % 3 != 2 { b.rect(px - 11 + k * 3, 34, 1, 3, ink) }
        for x in [px - 14, px + 11] { b.rect(x, 42, 3, 4, ink) }
        // the sofa, between you
        let step = Int(abs(sin(clock * 5)) * 2), fx = PlatformArt.Runner(look: p.me, x: 0, y: 0, vx: 40, g: true, f: 1, walk: clock * 46), fy = PlatformArt.Runner(look: p.them, x: 0, y: 0, vx: 40, g: true, f: -1, walk: clock * 46 + 9)
        K.ellipse(b, 74, 107, 38, 3, black, 60)
        b.blit(climbers.figure(fx, clock: clock), 26, 75)
        b.blit(climbers.figure(fy, clock: clock + 1), 92, 75)
        let y = 88 - step
        K.box(b, 52, y - 4, 45, 14, RGB("#3f8f8a"))
        b.rect(54, y - 3, 41, 2, RGB("#7fd0c4"))
        b.rect(74, y - 2, 1, 9, RGB("#256660"))
        K.box(b, 48, y + 1, 9, 14, RGB("#4fa39c"))
        K.box(b, 92, y + 1, 9, 14, RGB("#4fa39c"))
        b.rect(56, y + 8, 37, 6, ink)
        b.rect(56, y + 8, 37, 5, RGB("#5fb8ae"))
        b.rect(56, y + 8, 37, 1, RGB("#a5e4d8"))
        for x in [50, 96] { b.rect(x, y + 15, 3, 3, ink) }
        // boxes on the pavement
        for (x, yy, w, h) in [(100, 95, 0, 0), (140, 96, 15, 12), (144, 87, 11, 10)] where w > 0 {
            K.box(b, x, yy, w, h, RGB("#c99a62"))
            b.rect(x + w / 2 - 1, yy + 1, 3, h - 2, RGB("#e8c79a"))
            b.rect(x + 1, yy + 1, w - 2, 1, RGB("#e0b684"))
        }
        b.sprite(smallHeart, smallPal, 144, 100)
    }

    /* ---------- Midnight Snack ---------- */

    static func snackStill(_ b: PixelBuffer, _ p: Two) {
        // the kitchen with the lights off
        b.rect(0, 0, W, 84, RGB("#1c1a3a"))
        for y in stride(from: 44, to: 84, by: 8) { for x in stride(from: (y / 8 % 2) * -6, to: W, by: 12) { b.rect(x, y, 11, 7, RGB("#25224a")) } }
        // the moon in the window
        K.box(b, 14, 6, 34, 32, RGB("#3a3566"))
        fade(b, 9, 35, [RGB("#26336f"), RGB("#4a5fa0")], x0: 17, x1: 45)
        disc(b, 36, 17, 5.5, RGB("#fdf3d3"))
        disc(b, 39, 15, 4.6, RGB("#2f3f7c"))
        b.rect(30, 8, 2, 28, RGB("#3a3566"))
        for k in 0..<5 { b.set(19 + k * 5, 12 + (k * 7) % 15, cream) }
        // shelves, jars
        b.rect(60, 26, 54, 3, RGB("#3a2f5a"))
        for (k, x) in [63, 73, 84, 95, 104].enumerated() { K.box(b, x, 16 + k % 2 * 2, 8, 10 - k % 2 * 2, RGB("#322d5c")); b.rect(x + 1, 15 + k % 2 * 2, 6, 2, RGB("#4a4380")) }
        // the counter, a plate of cookies on it
        K.box(b, 54, 60, 66, 28, RGB("#2c2752"))
        b.rect(52, 58, 70, 4, RGB("#5a4a7c"))
        for x in [76, 98] { b.rect(x, 63, 1, 24, ink) }
        fade(b, 84, H, [RGB("#241f45"), RGB("#15122c")])
        for x in stride(from: -60, to: W + 60, by: 20) { line(b, Double(x), 84, Double(96 + (x - 96) * 3 / 2), 112, RGB("#322c5c"), 150) }
        for y in [92, 101] { b.rect(0, y, W, 1, RGB("#322c5c"), 150) }
        // the fridge, open: everything you came for
        for y in 20..<H {
            let k = Double(y - 20) / 92, l = 146 - 70 * k
            for x in Int(l)..<W where x < 150 || y > 91 {
                let edge = min(1, (Double(x) - l) / 26), far = 1 - 0.55 * Double(max(0, 146 - x)) / 70
                b.set(x, y, RGB("#ffe9a0"), 20 * ((edge * far * (y > 84 ? 1.3 : 0.75) * 6 + BAYER4[y & 3][x & 3]).rounded(.down)))
            }
        }
        K.box(b, 146, 12, 38, 80, RGB("#cfdde8"))
        b.rect(150, 16, 30, 72, RGB("#fff8dc"))
        for y in [32, 50, 68] { b.rect(150, y, 30, 2, RGB("#b9cdd8")) }
        K.box(b, 138, 11, 8, 83, RGB("#9db4c4"))
        b.rect(139, 13, 2, 78, RGB("#dfeaf0"))
        K.box(b, 153, 20, 6, 12, white)
        b.rect(154, 25, 4, 3, RGB("#6db4e4"))
        K.box(b, 162, 24, 14, 8, RGB("#f2a0b8"))
        b.rect(163, 25, 12, 2, white)
        b.rect(168, 20, 2, 4, RGB("#d9475b"))
        b.sprite(["....yy", "..yyyy", ".yyoyy", "yyyyyo", "yoyyyy", "yyyyyy"], ["y": RGB("#ffc94a"), "o": RGB("#e08a2a")], 153, 43)
        K.box(b, 163, 40, 7, 10, RGB("#7fbf5a"))
        K.box(b, 172, 42, 6, 8, RGB("#c4584a"))
        for k in 0..<5 { K.ellipse(b, 155 + k * 5, 65, 2.6, 2.6, k % 2 == 0 ? RGB("#e8604f") : RGB("#7fbf5a")) }
        K.box(b, 153, 73, 23, 14, RGB("#e8c79a"))
        b.rect(154, 74, 21, 4, RGB("#8a4a2c"))
        for x in [157, 163, 169] { b.rect(x, 71, 3, 3, RGB("#d9475b")) }
    }

    static func snack(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        // two eyes in the dark; and one that's been caught in the light
        for (x, y, s) in [(8, 60, 0.0), (128, 40, 1.7)] {
            if (clock + s).truncatingRemainder(dividingBy: 3.1) > 0.2 { b.rect(x, y, 2, 3, RGB("#ffe066")); b.rect(x + 5, y, 2, 3, RGB("#ffe066")) }
        }
        let bob = Int((sin(clock * 3) * 1).rounded())
        // cookies
        K.ellipse(b, 100, 57, 13, 3, ink)
        K.ellipse(b, 100, 56, 12, 2.4, RGB("#8a86b8"))
        for (x, y) in [(94, 53), (102, 53), (107, 54), (98, 50)] { K.ellipse(b, x, y, 4.4, 2.6, RGB("#5a3826")); K.ellipse(b, x, y - 1, 3.8, 2, RGB("#c08a52")); b.set(x - 1, y - 1, ink); b.set(x + 2, y - 1, ink) }
        // the lantern's light
        glow(b, 80, 88, 62, RGB("#ffcf6a"), 130, squash: 0.8)
        let wob = Int(clock * 12) % 2
        b.sprite(["....kkkkkkk....", "..kkSSSSSSSkk..", ".kSsSSSSSSSSSk.", ".kSSSSSSSSSSSk.", "kSSwwSSSSwwSSSk", "kSSwkSSSSwkSSSk", "kSSSSSkkSSSSSSk", "kSSSSkppkSSSSSk", "kSSSSSkkSSSSSSk", "kSSSSSSSSSSSSSk", "kSSSSSSSSSSSSSk", "kSSkSSSkSSSkSSk", ".kk.kkk.kkk.kk."], ["k": RGB("#1b1726"), "S": RGB("#8b8ab8"), "s": RGB("#c4c3e6"), "w": white, "p": RGB("#e8604f")], 112 + wob, 82)
        for k in 0..<3 where (Int(clock * 6) + k) % 3 != 0 { let x = [108, 129, 119][k], y = [80, 84, 76][k]; b.rect(x, y, 1, 3, RGB("#fff3c4")); b.rect(x - 1, y + 1, 3, 1, RGB("#fff3c4")) }
        // the two of you, on tiptoe
        let dim = (RGB("#4a3560"), 0.18)
        let fb = person(b, p.them, 40, 104, clock: clock, seed: 2, dim: dim, free: [1])
        let fa = person(b, p.me, 65, 106 - max(0, bob), clock: clock, lean: 0.06, free: [1])
        reach(b, fa, 1, 80, 86 + bob)
        let ly = 88 + bob
        b.rect(80, ly - 1, 1, 3, ink)
        b.sprite(["..kkk..", ".kkkkk.", "kyyyyyk", "kyWWyyk", "kyWWyyk", "kyyyyok", "kyyyook", ".kkkkk."], ["k": ink, "y": RGB("#ffe07a"), "W": white, "o": RGB("#ffb03a")], 77, ly + 2)
        reach(b, fb, 1, fb.x + 13, fb.y + 3)
        // a trail of crumbs
        for k in 0..<5 { b.rect(18 - k * 4 + 4, 107 - k % 2 * 2, 2, 1, RGB("#c08a52")) }
    }

    /* ---------- Meet Me Halfway: from above ---------- */

    static func halfwayStill(_ b: PixelBuffer, _ p: Two) {
        // three strips you can stand on, a road and a river between
        for (y, h) in [(0, 32), (55, 12), (89, 23)] {
            b.rect(0, y, W, h, RGB("#7cba56"))
            b.rect(0, y, W, 2, RGB("#a5d878"))
            b.rect(0, y + h - 2, W, 2, RGB("#4f8a3e"))
            for k in 0..<22 {
                let x = Int(hash(Double(k) * 3.3 + Double(y)) * Double(W)), yy = y + 5 + Int(hash(Double(k) * 7.1 + Double(y)) * Double(max(1, h - 10)))
                if k % 4 == 0 { b.sprite([".p.", "pyp", ".p."], ["p": k % 8 == 0 ? white : RGB("#f2a0b8"), "y": amber], x, yy) } else { b.rect(x, yy, 1, 3, RGB("#5a9a44")); b.rect(x + 2, yy + 1, 1, 2, RGB("#5a9a44")) }
            }
        }
        b.rect(0, 32, W, 23, RGB("#5a5662"))
        b.rect(0, 32, W, 2, RGB("#8a8690"))
        b.rect(0, 53, W, 2, RGB("#8a8690"))
        for x in stride(from: 4, to: W, by: 18) { b.rect(x, 42, 10, 2, RGB("#f1dfa0")) }
        fade(b, 67, 89, [RGB("#3f9ac4"), RGB("#5ab8d8"), RGB("#3f9ac4")])
        b.rect(0, 67, W, 2, RGB("#2a6f94"))
        for (x, y, s) in [(12, 22, 0.8), (178, 24, 0.9), (184, 110, 1.0), (10, 111, 0.9)] { K.ellipse(b, x, y, 9, 2, black, 60); tree(b, x, y, s, (RGB("#4f9a4a"), RGB("#7fc466"), RGB("#357a3c"))) }
    }

    static func halfway(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        // the traffic
        for (k, len) in [1.0, 2.0, 1.0].enumerated() {
            let x = (clock * 26 + Double(k) * 84).truncatingRemainder(dividingBy: 252) - 48
            HalfwayArt.car(b, Int(x), 31, Halfway.Thing(x0: 0, len: len, look: [0, 2, 3][k]), faceRight: true)
        }
        // the river, and what's floating down it
        for k in 0..<20 { let x = (Int(hash(Double(k) * 5.7) * 200) + 210 - Int(clock * 8) % 210) % 210 - 8; b.rect(x, 71 + (k * 5) % 16, 6, 1, RGB("#bfeaf5"), 150) }
        for k in 0..<3 {
            let x = 200 - (clock * 14 + Double(k) * 82).truncatingRemainder(dividingBy: 246)
            HalfwayArt.logAt(b, Int(x), 66, 48)
        }
        // you from down here, them from up there, and the square where you'll meet
        let beat = sin(clock * 4)
        for r in 0..<3 { K.ellipse(b, 97, 61, 15 - Double(r) * 4, 5 - Double(r) * 1.3, r % 2 == 0 ? RGB("#fff3c4") : RGB("#f2a0b8"), 190) }
        glow(b, 97, 51, 20, RGB("#ffd8e4"), 150 + 40 * beat)
        b.sprite(heartRows, heartPal, 91, 45 - Int((beat * 1.6).rounded()))
        let h1 = abs(sin(clock * 3)), h2 = abs(sin(clock * 3 + 1.6))
        K.ellipse(b, 50, 108, 9, 2.4, black, 80)
        K.ellipse(b, 143, 30, 9, 2.4, black, 80)
        b.blit(climbers.figure(PlatformArt.Runner(look: p.me, x: 0, y: 0, vy: -20, g: h1 < 0.25, f: 1), clock: clock), 36, 76 - Int(h1 * 7))
        b.blit(climbers.figure(PlatformArt.Runner(look: p.them, x: 0, y: 0, vy: -20, g: h2 < 0.25, f: -1), clock: clock + 1), 129, 1 - Int(h2 * 3))
    }

    /* ---------- Guess Which: your photos on a string ---------- */

    static func guesswhoStill(_ b: PixelBuffer, _ p: Two) {
        fade(b, 0, H, [RGB("#5f3a5c"), RGB("#8a5272"), RGB("#a8647a")])
        for x in stride(from: 2, to: W, by: 10) { b.rect(x, 0, 1, H, RGB("#a8708a"), 70) }
        glow(b, 96, 40, 96, RGB("#ffd9b0"), 90)
        b.rect(0, 100, W, 12, RGB("#6b4226"))
        b.rect(0, 100, W, 2, RGB("#a8683c"))
        for y in [35, 81] where y > 0 { _ = y }
    }

    /// a photo, 24 × 27: `n` is what's in it
    private static func photo(_ b: PixelBuffer, _ x: Int, _ y: Int, _ n: Int, _ p: Two, down: Bool, lit: Bool = false) {
        K.ellipse(b, x + 13, y + 28, 11, 1.6, black, 50)
        K.box(b, x, y, 24, 27, down ? RGB("#c9a48a") : RGB("#fffaf0"), lit ? RGB("#8f3b2a") : ink)
        if down {
            // turned round: just the card's back
            for k in 0..<5 { line(b, Double(x + 3), Double(y + 4 + k * 5), Double(x + 20), Double(y + 4 + k * 5), RGB("#b58d72")) }
            b.sprite(["..k..", ".k.k.", "...k.", "..k..", ".....", "..k.."], ["k": RGB("#8a5f4a")], x + 9, y + 10)
            return
        }
        let ox = x + 3, oy = y + 3, pw = 18, ph = 16
        func at(_ dx: Int, _ dy: Int, _ w: Int, _ h: Int, _ c: String) { b.rect(ox + dx, oy + dy, min(w, pw - dx), min(h, ph - dy), RGB(c)) }
        switch n {
        case 0:     // the beach
            at(0, 0, 18, 9, "#8fd0ee"); at(0, 8, 18, 4, "#3f9ac4"); at(0, 11, 18, 5, "#f3d9a4"); at(12, 2, 3, 3, "#ffe14a"); at(4, 4, 7, 2, "#e8604f"); at(3, 6, 9, 1, "#e8604f"); at(7, 6, 1, 8, "#8a5a3c")
        case 1:     // a birthday
            at(0, 0, 18, 16, "#7a5a8a"); at(4, 8, 10, 6, "#f2a0b8"); at(4, 7, 10, 2, "#fffaf0"); at(6, 4, 1, 3, "#6db4e4"); at(9, 4, 1, 3, "#ffc94a"); at(12, 4, 1, 3, "#7fe0c0"); at(6, 3, 1, 1, "#ffe14a"); at(9, 3, 1, 1, "#ffe14a"); at(12, 3, 1, 1, "#ffe14a"); at(2, 14, 14, 1, "#fffaf0")
        case 2:     // the cat
            at(0, 0, 18, 16, "#a9c9c4"); at(5, 5, 8, 7, "#f2a04a"); at(5, 3, 2, 2, "#f2a04a"); at(11, 3, 2, 2, "#f2a04a"); at(6, 7, 2, 2, "#2a1b18"); at(10, 7, 2, 2, "#2a1b18"); at(8, 9, 2, 1, "#f28aa0"); at(4, 12, 10, 4, "#e8903a"); at(7, 12, 4, 4, "#fffaf0")
        case 3:     // up a mountain
            at(0, 0, 18, 16, "#f0a184"); at(0, 0, 18, 4, "#c97f92")
            for k in 0..<9 { at(9 - k, 4 + k, 1 + k * 2, 1, k < 3 ? "#fffaf0" : "#5f5a7c") }
            at(0, 13, 18, 3, "#3f4a5e")
        case 4:     // a night train
            at(0, 0, 18, 16, "#26336f"); at(3, 2, 1, 1, "#fbf3e2"); at(13, 3, 1, 1, "#fbf3e2"); at(8, 1, 1, 1, "#fbf3e2"); at(1, 7, 16, 6, "#d9475b"); at(3, 8, 3, 2, "#ffe07a"); at(8, 8, 3, 2, "#ffe07a"); at(13, 8, 3, 2, "#ffe07a"); at(0, 13, 18, 1, "#8a86a8")
        case 5:     // flowers
            at(0, 0, 18, 16, "#f3cfa8"); at(6, 9, 6, 6, "#5f8a94"); at(5, 3, 3, 3, "#d9475b"); at(9, 2, 3, 3, "#ffc94a"); at(11, 5, 3, 3, "#c07ae0"); at(7, 6, 1, 3, "#4f8a4a"); at(10, 5, 1, 4, "#4f8a4a")
        case 6:     // the city, the night you walked it
            at(0, 0, 18, 16, "#3b2a5e"); at(1, 6, 4, 10, "#1c1636"); at(6, 3, 4, 13, "#241c44"); at(11, 8, 5, 8, "#1c1636")
            for (dx, dy) in [(2, 8), (7, 5), (8, 9), (12, 10), (14, 12), (3, 12), (7, 12)] { at(dx, dy, 1, 1, "#ffd27a") }
        default:    // the two of you
            at(0, 0, 18, 16, n == 7 ? "#ffd08a" : "#a5d3e8")
            for (k, look) in [p.me, p.them].enumerated() {
                let r = renderCharacter(look, .stand)
                for j in 0..<16 {
                    for i in 0..<18 {
                        let sx = i + (k == 0 ? 7 : -3) , sy = r.headTop - 3 + j
                        if sx < 0 || sx > 23 || r.buf.alphaAt(sx, sy) == 0 { continue }
                        let q = (sy * r.buf.w + sx) * 4
                        b.set(ox + i, oy + j, RGB(r.buf.data[q], r.buf.data[q + 1], r.buf.data[q + 2]))
                    }
                }
            }
        }
        b.rect(ox + 3, y + 22, 9, 1, RGB("#c9b89c"))
    }

    static func guesswho(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        // two strings of photos, some turned over already
        let turned = Int(clock / 1.6) % 4
        let rows: [[(Int, Bool)]] = [[(0, false), (1, true), (7, false), (3, turned > 0), (4, false)], [(5, false), (6, turned > 1), (2, false)]]
        for (j, row) in rows.enumerated() {
            let x0 = j == 0 ? 21 : 58, y0 = j == 0 ? 5 : 51
            let sway = Int((sin(clock * 1.1 + Double(j)) * 0.8).rounded())
            sag(b, 0, y0 - 4, W - 1, y0 - 4, 5, RGB("#e8c79a"))
            for (i, c) in row.enumerated() {
                let x = x0 + i * (j == 0 ? 31 : 32), u = Double(x + 12) / Double(W), y = y0 + Int(20 * u * (1 - u)) - 3 + (i % 2 == 0 ? sway : 0)
                photo(b, x, y, c.0, p, down: c.1, lit: j == 1 && i == 2)
                K.box(b, x + 10, y - 3, 4, 7, RGB("#d9a05a"))
            }
        }
        person(b, p.me, 24, 109, clock: clock)
        let fb = person(b, p.them, 168, 109, clock: clock, seed: 2, flip: true, free: [-1])
        // the glass, over the one it might be
        let gx = 134 + sin(clock * 1.2) * 3, gy = 66 + cos(clock * 1.2) * 2
        for y in Int(gy) - 13...Int(gy) + 13 {
            for x in Int(gx) - 13...Int(gx) + 13 {
                let d = ((Double(x) - gx) * (Double(x) - gx) + (Double(y) - gy) * (Double(y) - gy)).squareRoot()
                if d < 9.5 { b.set(x, y, white, 38) } else if d < 12.8 { b.set(x, y, d < 10.4 || d > 11.9 ? ink : RGB("#ffc94a")) }
            }
        }
        line(b, gx + 9, gy + 9, 154, 86, ink, thick: 5)
        line(b, gx + 9, gy + 9, 154, 86, RGB("#8f5f38"), thick: 3)
        for k in 0..<4 { b.rect(Int(gx) - 6 + k, Int(gy) - 4 - k, 2, 1, white, 210) }
        reach(b, fb, -1, 153, 85)
        bubble(b, 30, 62, 20, 15, tail: 34)
        b.sprite([".kkk.", "k...k", "...k.", "..k..", ".....", "..k.."], ["k": RGB("#8f3b2a")], 38, 66)
    }

    /* ---------- Copy Me: on stage ---------- */

    static func copymeStill(_ b: PixelBuffer, _ p: Two) {
        fade(b, 0, 90, [RGB("#3a1c40"), RGB("#5e2c52"), RGB("#8a3f5e")])
        // the lights
        for (x, dir) in [(40, 1.0), (152, -1.0)] {
            for y in 0..<104 {
                let c = Double(x) + dir * Double(y) * 0.3, w = 5 + Double(y) * 0.24
                for xx in Int(c - w)...Int(c + w) where (xx + y) % 2 == 0 { b.set(xx, y, RGB("#ffe6b0"), 74 - Double(y) * 0.3) }
            }
        }
        fade(b, 90, H, [RGB("#b87a4a"), RGB("#8a5232")])
        b.rect(0, 89, W, 2, RGB("#e8b57c"))
        for x in stride(from: -80, to: W + 80, by: 18) { line(b, Double(96 + (x - 96) * 3 / 4), 91, Double(x), 112, RGB("#6b3a24"), 170) }
        for x in [72, 120] { K.ellipse(b, x, 104, 25, 5.5, RGB("#ffe6b0"), 120) }
        // curtains, tied back
        for side in 0..<2 {
            for y in 0..<100 {
                let w = y < 62 ? 31 - y * y / 210 : 13 + (y - 62) / 5
                for i in 0..<w {
                    let x = side == 0 ? i : W - 1 - i, f = (i + y / 9) % 8
                    b.set(x, y, i == w - 1 ? RGB("#4a1420") : f < 2 ? RGB("#e0606a") : f < 5 ? RGB("#c23f50") : RGB("#8f2a3c"))
                }
            }
            let x = side == 0 ? 0 : W - 15
            b.rect(x, 60, 15, 4, RGB("#ffc94a"))
            b.rect(x, 63, 15, 1, RGB("#b8741f"))
        }
        for k in 0..<13 {
            let x = k * 16 - 8
            for j in 0..<9 { let h = Int((64 - Double((j - 1) * (j - 1))).squareRoot()); b.rect(x + 8 - h, j, h * 2, 1, j > 6 ? RGB("#ffc94a") : (k % 2 == 0 ? RGB("#c23f50") : RGB("#a83246"))) }
        }
    }

    private static let moves: [([String], Palette)] = [
        // a hug, a kiss, a boop, a heart
        ([".kkkk.kkkk.", "kaaaakbbbbk", "kakaakbbkbk", "kakaakbbkbk", "kaaaakbbbbk", "kaakakbkbbk", "kaakkkkkbbk", ".kaaakbbbk.", "..kkkkkkk.."], ["k": RGB("#4a2a2a"), "a": RGB("#ffc94a"), "b": RGB("#7fe0c0")]),
        (["...........", "..kk...kk..", ".krrk.krrk.", "krrrrkrrrrk", "krRRrrrRRrk", "kkkkkkkkkkk", ".krrrrrrrk.", "..kkrrrkk..", "....kkk...."], ["k": RGB("#7f1f34"), "r": RGB("#e0485f"), "R": RGB("#ffb3c1")]),
        (["....kk.....", "...kssk....", "...kssk....", "...ksskkk..", "...ksskskk.", ".kkssssssk.", "kssksssssk.", ".kkssssssk.", "...kkkkkk.."], ["k": RGB("#5a3226"), "s": RGB("#f3c19a")]),
        (["..kk...kk..", ".krrk.krrk.", "krRrrkrrrrk", "krRrrrrrrrk", "krrrrrrrrrk", ".krrrrrrrk.", "..krrrrrk..", "...krrrk...", "....kkk...."], ["k": RGB("#7f1f34"), "r": RGB("#e8604f"), "R": RGB("#ffc2b4")]),
    ]

    static func copyme(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        // the chain so far, sounding one by one; the next is yours to add
        let beat = Int(clock * 2) % 7
        for x in 40..<152 where x % 4 < 2 { b.rect(x, 33 + Int((3 * sin(Double(x) * 0.09)).rounded()), 1, 1, RGB("#ffd9b0")) }
        for k in 0..<5 {
            let on = beat == k, x = 32 + k * 26, y = 24 + Int((3 * sin(Double(x + 10) * 0.09)).rounded()) - (on ? 4 : 0)
            if on { glow(b, x + 10, y + 9, 22, RGB("#ffe6a0"), 230) }
            K.box(b, x, y, 21, 19, k == 4 ? RGB("#7a3f5e") : on ? RGB("#fffaf0") : RGB("#f6dcc4"))
            if k < 4 { let m = moves[[3, 0, 2, 1][k]]; b.sprite(m.0, m.1, x + 5, y + 5) } else {
                let c = Int(clock * 2) % 2 == 0 ? RGB("#ffe14a") : RGB("#d9a0b0")
                b.rect(x + 9, y + 5, 3, 9, c)
                b.rect(x + 6, y + 8, 9, 3, c)
            }
        }
        // the same thing, at the same time
        let up = beat % 2 == 0, h = up ? 3 : 0
        let fa = person(b, p.me, 83, 104 - h, clock: clock, free: [-1, 1])
        let fb = person(b, p.them, 109, 104 - h, clock: clock, seed: 2, flip: true, free: [-1, 1])
        reach(b, fa, 1, up ? 94 : 93, fa.y + (up ? -9 : 7))
        reach(b, fb, -1, up ? 97 : 98, fb.y + (up ? -9 : 7))
        reach(b, fa, -1, fa.x - (up ? 11 : 9), fa.y + (up ? -10 : 7))
        reach(b, fb, 1, fb.x + (up ? 11 : 9), fb.y + (up ? -10 : 7))
        if up { for k in 0..<6 { let a = Double(k) / 6 * 6.283; b.rect(95 + Int(cos(a) * 7), fa.y - 11 + Int(sin(a) * 6), 2, 2, RGB("#ffe14a")) } }
        // paper hearts, falling
        for k in 0..<7 {
            let q = Double(k), t = (clock * 0.2 + hash(q * 2.7)).truncatingRemainder(dividingBy: 1), x = 34 + Int(hash(q * 5.9) * 122 + 5 * sin(clock * 2 + q)), y = Int(44 + t * 58)
            b.rect(x, y, 2, 2, [RGB("#ffc94a"), RGB("#7fe0c0"), RGB("#f2a0b8")][k % 3], 230)
        }
    }

    /* ---------- the escape rooms: the dark door ---------- */

    static func escapeStill(_ b: PixelBuffer, _ p: Two) {
        // a stone passage
        b.rect(0, 0, W, H, RGB("#1b1622"))
        for y in stride(from: 0, to: 92, by: 11) {
            for x in stride(from: (y / 11 % 2) * -12, to: W, by: 24) {
                let n = hash(Double(x * 7 + y * 3)), c = mix(RGB("#3a3244"), RGB("#4d4256"), n)
                b.rect(x, y, 23, 10, c)
                b.rect(x, y, 23, 1, mix(c, white, 0.12))
                b.rect(x, y + 9, 23, 1, RGB("#2a2333"))
                if n > 0.7 { b.rect(x + 7, y + 4, 4, 1, RGB("#2a2333")) }
            }
        }
        fade(b, 92, H, [RGB("#3a2f3c"), RGB("#1d1824")])
        for y in [98, 105] { b.rect(0, y, W, 1, RGB("#1b1622")) }
        // ivy, and a clock that's stopped
        for k in 0..<190 { let x = Int(hash(Double(k) * 1.9) * 44), y = Int(hash(Double(k) * 4.3) * (46 - Double(x) * 0.8)); b.rect(x, y, 3, 2, k % 3 == 0 ? RGB("#5a7a4a") : RGB("#38543a")) }
        disc(b, 164, 24, 13, ink)
        disc(b, 164, 24, 11.4, RGB("#c9a24e"))
        disc(b, 164, 24, 9.6, RGB("#f1e2c4"))
        for k in 0..<12 { let a = Double(k) / 12 * 6.283; b.set(164 + Int((cos(a) * 8).rounded()), 24 + Int((sin(a) * 8).rounded()), ink) }
        line(b, 164, 24, 164, 18, ink, thick: 2)
        line(b, 164, 24, 169, 26, ink)
        // the doorway, warm behind
        func arch(_ grow: Int, _ c: RGB) {
            let r = 25 + grow
            for y in 0..<(82 + grow) {
                let k = Double(r - y), w = y < r ? Int((Double(r * r) - k * k).squareRoot()) : r
                b.rect(96 - w, 13 - grow + y, w * 2, 1, c)
            }
        }
        arch(7, ink)
        arch(6, RGB("#6b5f70"))
        arch(1, ink)
        arch(0, RGB("#ffb84a"))
        for y in 14..<95 { for x in 72..<120 { let i = (y * W + x) * 4; if b.data[i] == 255 && b.data[i + 1] == 184 { let d = abs(Double(x) - 116) / 46; b.set(x, y, mix(RGB("#fff3c4"), RGB("#f0903a"), min(1, max(0, (d * 5 + BAYER4[y & 3][x & 3]).rounded(.down) / 5)))) } } }
        for k in 0..<7 { let a = Double(k) / 6 * 3.1416; b.rect(96 - Int(cos(a) * 29) - 1, 38 - Int(sin(a) * 29), 2, 3, RGB("#3a3244")) }
    }

    static func escape(_ b: PixelBuffer, _ p: Two, _ clock: Double) {
        let creak = 0.62 + 0.05 * sin(clock * 0.9), flick = 0.9 + 0.1 * sin(clock * 11) * sin(clock * 6.1)
        // the door, swung most of the way to, its light down the passage
        let w = 50 * creak
        for y in 13..<95 {
            let k = Double(25 - (y - 13)), half = y < 38 ? (625 - k * k).squareRoot() : 25
            for i in 0..<Int(w) {
                let u = Double(i) / w * 50 - 25
                if abs(u) > half { continue }
                let plank = Int((u + 25) / 8.4), e = ((u + 25) / 8.4).truncatingRemainder(dividingBy: 1) < 0.14
                var c = e ? RGB("#2a1712") : [RGB("#6b3d28"), RGB("#5f3524"), RGB("#744530")][plank % 3]
                if (y > 36 && y < 41) || (y > 74 && y < 79) { c = y % 38 == 37 % 38 || y == 37 || y == 75 ? RGB("#7f7a8a") : RGB("#4a4656") }
                if half - abs(u) < 1.6 { c = ink }
                b.set(71 + i, y, c)
            }
        }
        b.rect(71 + Int(w), 18, 3, 77, ink)
        b.rect(71 + Int(w), 20, 2, 75, RGB("#a8683c"))
        for y in 95..<H {
            let k = Double(y - 95), l = Int(71 + w - k * 0.4), r = Int(121 + k * 2.6)
            for x in l..<r where (x + y) % 2 == 0 || k < 6 { b.set(x, y, RGB("#ffc86a"), 175 - k * 6) }
        }
        glow(b, 112, 60, 48, RGB("#ffcf7a"), 85)
        // four locks, two of them open
        for k in 0..<4 {
            let x = 71 + Int(w) - 11, y = 44 + k * 8 + (k > 1 ? 6 : 0), open = k < 2
            b.rect(x + 1, y - (open ? 4 : 3), 5, 4, open ? RGB("#8a8496") : RGB("#c9c4d4"))
            b.rect(x + 2, y - (open ? 3 : 2), 3, 3, RGB("#5f3524"))
            K.box(b, x - 1, y, 9, 6, open ? RGB("#8a6a2c") : RGB("#ffc94a"))
            b.rect(x + 3, y + 2, 1, 2, ink)
        }
        // the two of you, by candlelight
        let fa = person(b, p.me, 47, 107, clock: clock, dim: (RGB("#3a2a44"), 0.12), free: [-1])
        let fb = person(b, p.them, 144, 107, clock: clock, seed: 2, flip: true, dim: (RGB("#3a2a44"), 0.12), free: [-1])
        glow(b, 34, 78, 34, RGB("#ffc86a"), 130 * flick)
        reach(b, fa, -1, 34, 89)
        K.box(b, 32, 78, 5, 8, cream)
        K.box(b, 30, 86, 9, 3, RGB("#c9a24e"))
        K.flames(b, x: 32, y: 77, w: 5, h: 8 * flick, clock: clock, seed: 3)
        // the key they've found
        let ky = 73 + Int((sin(clock * 2) * 1.5).rounded())
        reach(b, fb, -1, 130, ky + 9)
        glow(b, 128, ky, 13, RGB("#fff0b0"), 170)
        b.sprite([".kkkk......", "kyyyyk.....", "kyk.kkkkkkk", "kyk.kyyyyyk", "kyyyykkykyk", ".kkkk.k.k.k"], ["k": ink, "y": RGB("#ffd84a")], 121, ky - 2)
        // dust in the light
        for k in 0..<9 { let q = Double(k), t = (clock * 0.12 + hash(q * 3.9)).truncatingRemainder(dividingBy: 1); b.set(104 + Int(hash(q * 7.7) * 34 + 4 * sin(clock + q)), 96 - Int(t * 70), RGB("#fff3c4"), 200 * sin(t * 3.14)) }
    }
}
