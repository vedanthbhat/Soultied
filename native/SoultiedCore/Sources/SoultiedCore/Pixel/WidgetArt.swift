import Foundation

/*
 * The pictures in the widgets. Each is a small scene drawn a pixel at a time, with room left for the words the widget
 * puts over it:
 *   couch      the two of you on your own couch in front of the fire
 *   theirSky   the sky where your person is, at the hour it is there, and their house with its light on (or off)
 *   trip       your house and theirs, and a little plane getting closer as the day you meet does
 *   portrait   your person, up close
 *   cassette   their newest voice note, on tape
 * and for the lock screen, which iOS draws in one colour, pictures made of white and see-through.
 */
public enum WidgetArt {
    static let ink = RGB("#2a1b18")
    static let paper = RGB("#fbf3e2")

    /* ---------- the couch ---------- */

    /// the room, close in on the couch and the fire: w × h room pixels
    public static func couch(_ st: RoomState, w: Int, h: Int, bottom: Int = 166) -> PixelBuffer {
        let room = RoomRenderer().render(st, 2.0)
        let x0 = max(0, min(ROOM_W - w, 232 - w / 2)), y0 = max(0, bottom - h)
        let b = PixelBuffer(w, h)
        for y in 0..<h {
            for x in 0..<w {
                let i = ((y0 + y) * ROOM_W + x0 + x) * 4
                b.set(x, y, RGB(room.data[i], room.data[i + 1], room.data[i + 2]))
            }
        }
        return b
    }

    /* ---------- skies ---------- */

    /// the sky's top and bottom at an hour of the day (0 to 24)
    static func sky(_ hour: Double) -> (RGB, RGB) {
        let k: [(Double, String, String)] = [
            (0, "#12152f", "#2a2d5c"), (4.5, "#1a1d40", "#46406f"), (6, "#5a5590", "#f0a184"), (7.5, "#7fb6de", "#fbdcae"), (11, "#6db4e4", "#cdeaf3"),
            (16, "#74b3dd", "#f3e3bd"), (18, "#7a6aa6", "#f7a26b"), (19.3, "#3d3870", "#d9776b"), (21, "#1b1e45", "#4a3f74"), (24, "#12152f", "#2a2d5c"),
        ]
        let i = max(1, k.firstIndex { $0.0 >= hour } ?? k.count - 1)
        let a = k[i - 1], b = k[i], t = (hour - a.0) / (b.0 - a.0)
        return (mix(RGB(a.1), RGB(b.1), t), mix(RGB(a.2), RGB(b.2), t))
    }

    /// a sky in dithered bands
    static func paintSky(_ b: PixelBuffer, _ c: (RGB, RGB), to: Int) {
        for y in 0..<b.h {
            let k = min(1, Double(y) / Double(max(1, to)))
            for x in 0..<b.w { b.set(x, y, mix(c.0, c.1, min(1, (k * 9 + BAYER4[y & 3][x & 3]).rounded(.down) / 9))) }
        }
    }

    static func disc(_ b: PixelBuffer, _ cx: Int, _ cy: Int, _ r: Double, _ c: RGB, _ alpha: Double = 255) {
        for y in Int(-r)...Int(r) { for x in Int(-r)...Int(r) where Double(x * x + y * y) <= r * r + r * 0.4 { b.set(cx + x, cy + y, c, alpha) } }
    }

    static func stars(_ b: PixelBuffer, _ n: Int, to: Int, bright: Double) {
        for k in 0..<n {
            let x = Int(hash(Double(k) * 7.3) * Double(b.w)), y = Int(hash(Double(k) * 3.1 + 5) * Double(to))
            b.set(x, y, RGB("#fff4d8"), (120 + hash(Double(k)) * 135) * bright)
            if k % 7 == 0 { for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { b.set(x + dx, y + dy, RGB("#fff4d8"), 90 * bright) } }
        }
    }

    static func cloud(_ b: PixelBuffer, _ x: Int, _ y: Int, _ c: RGB) {
        b.sprite(["....wwww......", "..wwwwwwww.ww.", ".wwwwwwwwwwwww", "wwwwwwwwwwwwww"], ["w": c], x, y)
    }

    /// a row of soft hills: `h` tall at their highest, along the bottom
    static func hills(_ b: PixelBuffer, _ h: Int, _ c: RGB, phase: Double, edge: RGB? = nil) {
        for x in 0..<b.w {
            let t = Double(x) / 26 + phase
            let y = b.h - Int((Double(h) * (0.72 + 0.2 * sin(t) + 0.08 * sin(t * 2.3 + 1))).rounded())
            for j in max(0, y)..<b.h { b.set(x, j, c) }
            if let edge { b.set(x, y, edge) }
        }
    }

    /// a little house, its feet at (x, y): 17 × 18, with a chimney
    static func house(_ b: PixelBuffer, _ x: Int, _ y: Int, wall: RGB, roof: RGB, lit: Bool, night: Double) {
        let w = mix(wall, RGB("#2a2848"), night * 0.55), d = mix(w, ink, 0.3), r = mix(roof, RGB("#2a2848"), night * 0.45)
        b.rect(x + 12, y - 19, 3, 6, d)
        b.rect(x + 1, y - 10, 15, 10, ink)
        b.rect(x + 2, y - 10, 13, 9, w)
        b.rect(x + 12, y - 10, 3, 9, d)
        for k in 0..<8 {
            b.rect(x + 8 - k, y - 18 + k, 1 + k * 2, 1, ink)
            if k > 0 { b.rect(x + 9 - k, y - 18 + k, k * 2 - 1, 1, k < 3 ? mix(r, paper, 0.25) : r) }
        }
        b.rect(x, y - 10, 17, 1, ink)
        // the window, and the door
        let glow = lit ? RGB("#ffd76a") : RGB("#454a72")
        b.rect(x + 3, y - 8, 5, 5, ink)
        b.rect(x + 4, y - 7, 3, 3, glow)
        b.rect(x + 9, y - 7, 4, 7, ink)
        b.rect(x + 10, y - 6, 2, 6, mix(RGB("#a8623f"), RGB("#2a2848"), night * 0.5))
        if lit && night > 0.3 {
            for (dx, dy, a) in [(2, -9, 60), (8, -9, 60), (2, -3, 60), (8, -3, 60), (5, -2, 70), (4, -1, 40), (6, -1, 40)] as [(Int, Int, Double)] { b.set(x + dx, y + dy, RGB("#ffd76a"), a * night) }
        }
    }

    static func night(_ hour: Double) -> Double {
        hour < 5 || hour > 20.5 ? 1 : hour < 7 ? (7 - hour) / 2 : hour > 18 ? (hour - 18) / 2.5 : 0
    }

    /// their sky, now. The words go at the top left (the time) and along the bottom.
    public static func theirSky(w: Int, h: Int, hour: Double, asleep: Bool) -> PixelBuffer {
        let b = PixelBuffer(w, h), n = night(hour)
        paintSky(b, sky(hour), to: h - 22)
        if n > 0.2 { stars(b, w / 2, to: h - 30, bright: n) }
        // the sun over the day, the moon over the night, on the left under the words
        if hour > 5.5 && hour < 19 {
            let t = (hour - 5.5) / 13.5, y = h - 25 - Int(sin(t * Double.pi) * 18)
            disc(b, 19, y, 9, RGB("#fff0b8"), 70)
            disc(b, 19, y, 6.5, t < 0.12 || t > 0.86 ? RGB("#ffb35c") : RGB("#ffe07a"))
        } else {
            let t = (hour < 12 ? hour + 24 - 19 : hour - 19) / 10.5, y = h - 32 - Int(sin(max(0.1, min(0.9, t)) * Double.pi) * 10)
            disc(b, 19, y, 6.5, RGB("#fdf3d3"))
            disc(b, 22, y - 2, 5.5, mix(sky(hour).0, sky(hour).1, Double(y) / Double(h)))
        }
        if n < 0.5 {
            let c = mix(RGB("#ffffff"), sky(hour).1, 0.25)
            cloud(b, w / 2 + 2, h / 2 - 5, c)
        }
        let far = mix(RGB("#7fa07c"), RGB("#262a55"), 0.25 + n * 0.55), near = mix(RGB("#55794f"), RGB("#171a38"), 0.1 + n * 0.72)
        hills(b, 27, mix(far, sky(hour).1, 0.25), phase: 2.2)
        hills(b, 20, near, phase: 0.4, edge: mix(near, paper, 0.18))
        let hx = w - 28, hy = h - 15
        house(b, hx, hy, wall: RGB("#f1dfbd"), roof: RGB("#c4584a"), lit: !asleep, night: n)
        if asleep {
            for (k, (dx, dy)) in [(15, -23), (19, -29), (24, -36)].enumerated() { b.sprite(k == 0 ? ["zzz", ".z.", "zzz"] : ["zzzz", "..z.", ".z..", "zzzz"], ["z": RGB("#fdf3d3")], hx + dx - 6, hy + dy) }
        } else if n > 0.3 || hour < 9 {
            for (dx, dy, a) in [(13, -22, 170), (14, -24, 130), (13, -27, 80)] as [(Int, Int, Double)] { b.rect(hx + dx, hy + dy, 2, 2, paper, a) }
        }
        return b
    }

    /* ---------- the trip ---------- */

    /// a little plane, nose to the right, 13 × 9
    static let plane = ["...kk........", "...kwk.......", "k...kwk......", "kk..kwwkkkkk.", "krwwwwwwwwbwk", "krrwwwwwwwwwk", ".kkkkkwwkkkk.", "....kwwk.....", "....kkk......"]

    /// your house and theirs with a plane on the way: `along` 0 (just set) to 1 (there)
    public static func trip(w: Int, h: Int, along: Double, today: Bool) -> PixelBuffer {
        let b = PixelBuffer(w, h)
        let c = today ? sky(7.4) : sky(18.3)
        paintSky(b, c, to: h - 18)
        if !today { stars(b, w / 6, to: h / 3, bright: 0.5) }
        disc(b, w / 2, h - 18, 13, RGB("#fff0b8"), 60)
        disc(b, w / 2, h - 18, 9, RGB("#ffd98a"))
        cloud(b, w / 2 - 34, h - 40, mix(c.1, paper, 0.45))
        cloud(b, w / 2 + 16, h - 47, mix(c.1, paper, 0.3))
        hills(b, 21, mix(RGB("#7d6a8e"), c.1, today ? 0.35 : 0.2), phase: 1.1)
        hills(b, 13, today ? RGB("#6b8f5e") : RGB("#4c4468"), phase: 3.6, edge: today ? RGB("#8fb07a") : RGB("#665b84"))
        let hy = h - 6, x0 = 3, x1 = w - 20
        house(b, x0, hy, wall: RGB("#e4ead2"), roof: RGB("#6a8a5c"), lit: true, night: today ? 0 : 0.45)
        house(b, x1, hy, wall: RGB("#f1dfbd"), roof: RGB("#c4584a"), lit: true, night: today ? 0 : 0.45)
        // the way there, in dots, over the hills
        let from = (Double(x0 + 9), Double(hy - 21)), to = (Double(x1 + 8), Double(hy - 21)), top = 9.0 + Double(w) / 14
        func at(_ t: Double) -> (Double, Double) { (from.0 + (to.0 - from.0) * t, from.1 - sin(t * Double.pi) * top) }
        let n = Int(Double(w) / 5.5)
        for k in 1..<n {
            let t = Double(k) / Double(n), p = at(t)
            b.rect(Int(p.0), Int(p.1), 2, 1, paper, t < along ? 255 : 105)
        }
        if today {
            b.sprite([".rr.rr.", "rRrrrrr", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."], ["r": RGB("#d9475b"), "R": RGB("#ffc2cb")], w / 2 - 3, Int(at(0.5).1) - 3)
        } else {
            let p = at(max(0.12, min(0.88, along)))
            b.sprite(plane, ["k": ink, "w": RGB("#fffaf0"), "r": RGB("#d9574b"), "b": RGB("#7fb2d9")], Int(p.0) - 6, Int(p.1) - 5)
        }
        return b
    }

    /* ---------- your person, up close ---------- */

    /// colours behind them for each mood: the wall, and its stripes
    static func wall(_ m: MoodId?) -> (RGB, RGB) {
        switch m {
        case .happy, .excited, .hungry: return (RGB("#f4d58d"), RGB("#efcb79"))
        case .loved, .missing: return (RGB("#f0b9ae"), RGB("#ebaca0"))
        case .sleepy, .low, .unwell: return (RGB("#8f95bd"), RGB("#858bb4"))
        case .busy, .stressed: return (RGB("#a9bfc9"), RGB("#9eb5c0"))
        case .playful: return (RGB("#c7b1da"), RGB("#bda5d2"))
        default: return (RGB("#c8d1ae"), RGB("#bec8a2"))
        }
    }

    /// them, from the waist up, standing at `x` (their middle) against a papered wall; what they feel in a bubble
    public static func portrait(w: Int, h: Int, look: AvatarConfig?, mood: MoodId?, x: Int, bubble: Glyph? = nil) -> PixelBuffer {
        let b = PixelBuffer(w, h), c = wall(mood)
        b.rect(0, 0, w, h, c.0)
        for k in stride(from: 1, to: w, by: 6) { b.rect(k, 0, 3, h, c.1) }
        // the light from a window, falling across it
        for y in 0..<h { for dx in 0..<17 where dx % 9 != 8 && (y + 4) % 15 != 0 { b.set(w - 4 - y / 2 - dx, y, RGB("#fff6d8"), 60) } }
        // the panelling
        let py = h - 13
        b.rect(0, py, w, h - py, RGB("#8a5a3c"))
        b.rect(0, py, w, 1, RGB("#b88458"))
        b.rect(0, py + 1, w, 1, RGB("#5e3a26"))
        for k in stride(from: 4, to: w, by: 14) { b.rect(k, py + 5, 1, h - py, RGB("#744a30")) }
        guard let look else { return b }
        let r = renderCharacter(look, .stand, CharacterFrame(sleepy: mood == .sleepy))
        let top = h - 33
        for (dx, a) in [(2, 70.0)] { shadow(b, r.buf, x - 12 + dx, top - r.headTop + 6, a) }
        b.blit(r.buf, x - 12, top - r.headTop + 6)
        if let g = bubble {
            let gw = Int(g.width), gh = g.rows.count, bw = gw + 6, bx = max(1, x - 14 - bw), by = max(2, top - 11)
            b.rect(bx + 1, by, bw - 2, gh + 6, ink)
            b.rect(bx, by + 1, bw, gh + 4, ink)
            b.rect(bx + 1, by + 1, bw - 2, gh + 4, RGB("#fffaf0"))
            b.sprite(g.rows, g.pal, bx + 3, by + 3)
            b.rect(bx + bw, by + gh, 1, 3, ink)
            b.rect(bx + bw - 1, by + gh + 1, 2, 1, RGB("#fffaf0"))
            b.set(bx + bw + 1, by + gh + 1, ink)
        }
        return b
    }

    private static func shadow(_ b: PixelBuffer, _ s: PixelBuffer, _ x: Int, _ y: Int, _ a: Double) {
        for j in 0..<s.h { for i in 0..<s.w where s.alphaAt(i, j) > 0 { b.set(x + i, y + j, ink, a) } }
    }

    /* ---------- a tape ---------- */

    /// their voice note on a cassette, 64 × 40: `peaks` (0 to 9) run across its label
    public static func cassette(_ peaks: [Int], fresh: Bool) -> PixelBuffer {
        let b = PixelBuffer(64, 40)
        let body = fresh ? RGB("#c4584a") : RGB("#7d8f6c"), dark = mix(body, ink, 0.35), light = mix(body, paper, 0.35)
        b.rect(1, 0, 62, 40, ink)
        b.rect(0, 1, 64, 38, ink)
        b.rect(1, 1, 62, 38, body)
        b.rect(1, 1, 62, 1, light)
        b.rect(1, 37, 62, 2, dark)
        for (x, y) in [(3, 3), (60, 3), (3, 35), (60, 35)] { b.set(x, y, ink) }
        // the label, with their voice written across it
        b.rect(5, 4, 54, 24, ink)
        b.rect(6, 5, 52, 22, RGB("#fffaf0"))
        b.rect(6, 5, 52, 2, RGB("#f3c04f"))
        for k in 0..<24 {
            let p = peaks.isEmpty ? 2 : peaks[k * peaks.count / 24], h = 1 + p
            b.rect(9 + k * 2, 12 - h / 2, 1, h, k % 2 == 0 ? RGB("#b8674f") : RGB("#d9a08a"))
        }
        // the window and the reels
        b.rect(14, 18, 36, 11, ink)
        b.rect(15, 19, 34, 9, RGB("#5b4038"))
        for (cx, r) in [(22, 4.0), (42, 3.0)] {
            disc(b, cx, 23, r + 1, RGB("#2a1b18"))
            disc(b, cx, 23, 2.4, RGB("#fbf3e2"))
            b.set(cx, 23, ink)
            for (dx, dy) in [(2, 0), (-2, 0), (0, 2), (0, -2)] { b.set(cx + dx, 23 + dy, ink) }
        }
        b.rect(17, 32, 30, 8, dark)
        b.rect(17, 32, 30, 1, ink)
        for x in [21, 31, 41] { b.rect(x, 35, 2, 2, ink) }
        return b
    }

    /* ---------- the lock screen: one colour ---------- */

    private static func on(_ b: PixelBuffer, _ x: Int, _ y: Int, _ a: Double) {
        if x < 0 || y < 0 || x >= b.w || y >= b.h { return }
        let i = (y * b.w + x) * 4
        for k in 0..<3 { b.data[i + k] = 255 }
        b.data[i + 3] = UInt8(max(0, min(255, a)))
    }
    private static func stamp(_ b: PixelBuffer, _ rows: [String], _ x: Int, _ y: Int, faint: Double = 120) {
        for (j, r) in rows.enumerated() { for (i, ch) in r.enumerated() { if ch == "#" { on(b, x + i, y + j, 255) } else if ch == "+" { on(b, x + i, y + j, faint) } else if ch == "o" { on(b, x + i, y + j, 0) } } }
    }

    static let flameInk = [".....#.....", ".....##....", "....###....", "....####...", ".#.#####...", ".#######.#.", "##########.", "####oo####.", "###o++o####", "###o++o####", ".##o++o###.", "..##oo###.."]
    static let embersInk = ["...........", "....+......", "......+....", "...+.......", ".....+.....", "...........", "..#.....#..", "...##.##...", "..#######..", ".#########.", "###########", "..........."]
    static let planeInk = ["...##.......", "...###......", "#...###.....", "##..####....", "############", "###########.", "....####....", "...###......", "..###......."]
    static let houseInk = ["......#..##..", ".....###.##..", "....#####.#..", "...#######...", "..#########..", ".###########.", "#############", "..#########..", "..#ooo#oo##..", "..#ooo#oo##..", "..#ooo#oo##..", "..#####oo##.."]

    /// a ring round a circle, `parts` pieces with `lit` of them bright (parts 0: a smooth one, `lit` from 0 to 1)
    static func ring(_ b: PixelBuffer, parts: Int, lit: Double) {
        let c = Double(b.w - 1) / 2, r = c - 0.2
        for y in 0..<b.h {
            for x in 0..<b.w {
                let dx = Double(x) - c, dy = Double(y) - c, d = (dx * dx + dy * dy).squareRoot()
                if d > r || d < r - 2.4 { continue }
                var a = atan2(dx, -dy) / (2 * Double.pi)
                if a < 0 { a += 1 }
                if parts > 0 {
                    let p = a * Double(parts), f = p - p.rounded(.down)
                    if f < 0.09 || f > 0.91 { continue }
                    on(b, x, y, p.rounded(.down) < lit ? 255 : 80)
                } else { on(b, x, y, a <= lit ? 255 : 80) }
            }
        }
    }

    /// round, 38 × 38: the flame, in a ring of the last seven days (the number goes under it)
    public static func lockFire(streak: Int, level: Int) -> PixelBuffer {
        let b = PixelBuffer(38, 38)
        ring(b, parts: 7, lit: Double(min(7, streak)))
        stamp(b, level > 0 ? flameInk : embersInk, 13, 6)
        return b
    }

    /// round, 38 × 38: how near the day is, as a ring, with the plane on it (the number goes in the middle)
    public static func lockCount(along: Double) -> PixelBuffer {
        let b = PixelBuffer(38, 38)
        ring(b, parts: 0, lit: along)
        return b
    }

    /// round, 38 × 38: the sun or the moon over their house (the time goes under it)
    public static func lockSky(hour: Double) -> PixelBuffer {
        let b = PixelBuffer(38, 24)
        let day = hour > 6 && hour < 19, t = day ? (hour - 6) / 13 : ((hour < 12 ? hour + 24 : hour) - 19) / 11
        for k in 0...24 {
            let a = Double(k) / 24
            if k % 2 == 0 { on(b, 4 + Int(a * 29), 20 - Int(sin(a * Double.pi) * 13), 90) }
        }
        let x = 4 + Int(t * 29), y = 20 - Int(sin(t * Double.pi) * 13)
        for j in -5...5 {
            for i in -5...5 {
                let d = i * i + j * j
                if day { if d <= 13 { on(b, x + i, y + j, 255) } else if d <= 30 && (i == 0 || j == 0 || abs(i) == abs(j)) && d > 18 { on(b, x + i, y + j, 255) } else if d <= 18 { on(b, x + i, y + j, 0) } } else if d <= 18 { on(b, x + i, y + j, (i - 2) * (i - 2) + (j + 1) * (j + 1) <= 11 ? 0 : 255) }
            }
        }
        for x in 2..<36 { on(b, x, 23, 255) }
        return b
    }

    /// long, 78 × 15: your house, the dotted way there, the plane, and theirs
    public static func lockTrip(along: Double, today: Bool) -> PixelBuffer {
        let b = PixelBuffer(78, 15)
        stamp(b, houseInk, 0, 3)
        stamp(b, houseInk, 65, 3)
        let p = 15 + Int(max(0, min(1, along)) * 36)
        for x in stride(from: 16, to: 63, by: 4) where today || x < p - 1 || x > p + 12 { for k in 0..<2 { on(b, x + k, 9, x < p ? 255 : 110) } }
        if today { stamp(b, [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."], 35, 6) } else { stamp(b, planeInk, p, 4) }
        return b
    }

    /// long, 62 × 6: the last seven days, a box each
    public static func lockWeek(streak: Int) -> PixelBuffer {
        let b = PixelBuffer(62, 6)
        for k in 0..<7 {
            let full = k < min(7, streak)
            for y in 0..<6 { for x in 0..<8 where full || y == 0 || y == 5 || x == 0 || x == 7 { on(b, k * 9 + x, y, full ? 255 : 120) } }
        }
        return b
    }

    /// the flame on its own, 11 × 12
    public static func lockFlame(level: Int) -> PixelBuffer {
        let b = PixelBuffer(11, 12)
        stamp(b, level > 0 ? flameInk : embersInk, 0, 0)
        return b
    }

    /// a mood's little picture, all in white
    public static func lockGlyph(_ g: Glyph) -> PixelBuffer {
        let b = PixelBuffer(Int(g.width), g.rows.count)
        for (y, r) in g.rows.enumerated() { for (x, ch) in r.enumerated() where g.pal[ch] != nil { on(b, x, y, 255) } }
        return b
    }
}
