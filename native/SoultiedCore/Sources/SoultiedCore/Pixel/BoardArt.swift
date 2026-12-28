import Foundation

/*
 * The boards of the games you take turns at (28 Dec: they were plain squares and dots from when the games first came
 * over). Each is a picture two points to a pixel, alive a little all the time, with the last move played out on it:
 * the firefly drops, the lanterns turn over one after another, the bed comes up in flowers, the guess splashes.
 *
 * `age`: seconds since the last move arrived. `turn`: it's your move (`seat` is you), so what you can do shows.
 */
public enum BoardArt {
    typealias G = GameScenes
    typealias K = KitchenArt
    /// every board but the ponds is this wide
    public static let width = 170

    private static var stills: [String: [UInt8]] = [:]
    static func still(_ name: String, _ w: Int, _ h: Int, _ paint: (PixelBuffer) -> Void) -> PixelBuffer {
        let b = PixelBuffer(w, h)
        if let d = stills[name] { b.data = d } else { paint(b); stills[name] = b.data }
        return b
    }

    static func tone(_ s: Side) -> (base: RGB, light: RGB, dark: RGB) { s == .a ? (G.amber, G.amberLight, G.amberDark) : (G.mint, G.mintLight, G.mintDark) }
    static func at(_ s: [UInt8], _ i: Int) -> Side? { i < s.count ? (s[i] == 97 ? .a : s[i] == 98 ? .b : nil) : nil }

    static let digits = ["kkk k.k k.k k.k kkk", ".k. kk. .k. .k. kkk", "kkk ..k kkk k.. kkk", "kkk ..k .kk ..k kkk", "k.k k.k kkk ..k ..k", "kkk k.. kkk ..k kkk", "kkk k.. kkk k.k kkk", "kkk ..k ..k .k. .k.", "kkk k.k kkk k.k kkk", "kkk k.k kkk ..k kkk"].map { $0.split(separator: " ").map(String.init) }
    static func number(_ b: PixelBuffer, _ n: Int, _ cx: Int, _ cy: Int, _ c: RGB) {
        let d = String(n).compactMap(\.wholeNumberValue), w = d.count * 4 - 1
        for (i, k) in d.enumerated() { b.sprite(digits[k], ["k": c], cx - w / 2 + i * 4, cy - 2) }
    }

    /* ---------- Fireflies ---------- */

    public static let jarHeight = 170
    /// one place in the jar, and where the first one is
    public static let jarCell = 22, jarX = 8, jarY = 26

    public static func jar(_ board: String, line: [Int]?, last: Int?, age: Double, turn: Bool, seat: Side, clock: Double) -> PixelBuffer {
        let c = jarCell, x0 = jarX, y0 = jarY, jw = c * 7, jh = c * 6
        let b = still("jar", width, jarHeight) { b in
            G.fade(b, 0, 130, [RGB("#10143a"), RGB("#27336f"), RGB("#4a6a9a")], x1: width)
            for k in 0..<30 { b.set(Int(hash(Double(k) * 7.3) * Double(width)), Int(hash(Double(k) * 3.1 + 5) * 40), G.cream, 90 + hash(Double(k)) * 150) }
            for x in 0..<width { b.rect(x, 118 - Int(3 * sin(Double(x) * 0.09 + 2) + 6 * hash(Double(x / 6) * 3.3 + 4)), 1, 60, RGB("#182648")) }
            G.fade(b, 138, jarHeight, [RGB("#2c5648"), RGB("#1c3a38")], x1: width)
            G.glow(b, 85, 100, 100, RGB("#ffd46a"), 60)
            // the lid, with holes in it so they can breathe
            b.rect(x0 + 10, 9, jw - 20, 9, G.ink)
            b.rect(x0 + 11, 10, jw - 22, 7, RGB("#c99a5a"))
            b.rect(x0 + 11, 10, jw - 22, 2, RGB("#edcd98"))
            b.rect(x0 + 11, 15, jw - 22, 2, RGB("#9c6b38"))
            for k in 0..<9 { b.rect(x0 + 20 + k * 14, 12, 3, 2, RGB("#5a3a20")) }
            b.rect(x0 + 6, 18, jw - 12, 6, RGB("#bfe2f4"), 150)
            b.rect(x0 + 6, 18, jw - 12, 1, RGB("#eefaff"))
            // the glass
            for y in 0..<(jh + 8) {
                let i = y < 4 ? [4, 2, 1, 0][y] : y > jh + 3 ? [0, 1, 2, 4][y - jh - 4] : 0
                for x in (x0 - 4 + i)..<(x0 + jw + 4 - i) {
                    let e = x == x0 - 4 + i || x == x0 + jw + 3 - i || y == 0 || y == jh + 7
                    b.set(x, y0 - 3 + y, e ? RGB("#d5efff") : RGB("#1a2c54"), e ? 240 : 200)
                }
            }
            // a hollow for each of them
            for r in 0..<6 {
                for k in 0..<7 {
                    let cx = x0 + k * c + c / 2, cy = y0 + r * c + c / 2
                    G.disc(b, cx, cy + 1, 8.6, RGB("#2c447a"))
                    G.disc(b, cx, cy, 8.6, RGB("#111d3e"))
                }
            }
            for x in 0..<width where hash(Double(x) * 1.9) > 0.35 { b.rect(x, 164 - Int(hash(Double(x) * 7.7) * 6), 1, 12, x % 3 == 0 ? RGB("#4d8a5e") : RGB("#23483c")) }
        }
        let cells = Array(board.utf8), won = Set(line ?? [])
        if turn {
            // where one would land in each column, faintly
            for k in 0..<7 {
                let r = Fireflies.landingRow(board, k)
                if r < 0 { continue }
                let cx = x0 + k * c + c / 2, cy = y0 + r * c + c / 2, t = tone(seat), lit = sin(clock * 3 - Double(k) * 0.7) * 0.5 + 0.5
                for a in 0..<24 where a % 3 != 0 { let q = Double(a) / 24 * 6.283 + clock * 0.4; b.set(cx + Int((cos(q) * 7).rounded()), cy + Int((sin(q) * 7).rounded()), t.base, 110 + 100 * lit) }
            }
        }
        // light first, then the flies over it
        func spot(_ i: Int) -> (x: Int, y: Int) {
            let r = i / 7, k = i % 7
            var y = Double(y0 + r * c + c / 2)
            if i == last {
                // it falls in from the lid, and bounces once
                let far = Double(r + 1) * Double(c), t = age / (0.16 + 0.05 * Double(r))
                if t < 1 { y -= far * (1 - t * t) } else if t < 1.6 { y -= sin((t - 1) / 0.6 * 3.1416) * 4 }
            }
            let q = Double(i)
            return (x0 + k * c + c / 2 + (Int(clock * 1.1 + q * 1.7) % 7 == 0 ? 1 : 0), Int(y) - (Int(clock * 1.6 + q * 2.3) % 5 == 0 ? 1 : 0))
        }
        for i in 0..<42 {
            guard let s = at(cells, i) else { continue }
            let p = spot(i), beat = won.contains(i) ? 0.5 + 0.5 * sin(clock * 7) : 0.35 + 0.3 * sin(clock * 1.9 + Double(i) * 1.3)
            G.glow(b, p.x, p.y, won.contains(i) ? 17 : 13, tone(s).base, line != nil && !won.contains(i) ? 60 : 120 + 110 * beat)
        }
        for i in 0..<42 {
            guard let s = at(cells, i) else { continue }
            let p = spot(i)
            bug(b, p.x, p.y, s, clock + Double(i) * 0.31, asleep: line != nil && !won.contains(i))
        }
        if let l = line, l.count == 4 {
            let a = (x0 + l[0] % 7 * c + c / 2, y0 + l[0] / 7 * c + c / 2), z = (x0 + l[3] % 7 * c + c / 2, y0 + l[3] / 7 * c + c / 2)
            let n = 40
            for k in 0..<n where (k + Int(clock * 14)) % 5 < 2 {
                let q = Double(k) / Double(n - 1)
                b.rect(a.0 + Int(Double(z.0 - a.0) * q), a.1 + Int(Double(z.1 - a.1) * q), 2, 2, G.white)
            }
        }
        // the glass catches the light
        for y in 0..<92 { b.rect(x0 + 1 + (y > 84 ? 1 : 0), y0 + 8 + y, 2, 1, G.white, 95) }
        b.rect(x0 + 1, y0 + 106, 2, 9, G.white, 80)
        b.rect(x0 + jw - 2, y0 + 20, 1, 70, G.white, 60)
        return b
    }

    /// a firefly, close to: a round lit tail, a dark head, wings going
    static func bug(_ b: PixelBuffer, _ x: Int, _ y: Int, _ s: Side, _ clock: Double, asleep: Bool = false) {
        let t = tone(s), up = !asleep && Int(clock * 9) % 2 == 0
        let k = RGB("#2a1b2e")
        let w = RGB("#dff0ff")
        b.rect(x - 7, y - (up ? 5 : 3), 4, 3, w, 170)
        b.rect(x + 4, y - (up ? 5 : 3), 4, 3, w, 170)
        b.rect(x - 6, y - (up ? 6 : 1), 3, 2, w, 130)
        b.rect(x + 4, y - (up ? 6 : 1), 3, 2, w, 130)
        G.disc(b, x, y + 1, 5.4, t.dark)
        G.disc(b, x, y + 1, 4.4, asleep ? mix(t.base, t.dark, 0.5) : t.base)
        if !asleep { b.rect(x - 2, y, 3, 3, t.light); b.set(x - 1, y - 1, t.light) }
        b.rect(x - 3, y - 5, 7, 4, k)
        b.rect(x - 2, y - 6, 5, 1, k)
        if asleep || Int(clock * 0.9) % 6 == 0 { b.rect(x - 2, y - 3, 2, 1, G.cream); b.rect(x + 1, y - 3, 2, 1, G.cream) } else {
            b.rect(x - 2, y - 4, 2, 2, G.white)
            b.rect(x + 1, y - 4, 2, 2, G.white)
            b.set(x - 1, y - 3, k)
            b.set(x + 1, y - 3, k)
        }
        b.set(x - 3, y - 7, k)
        b.set(x + 3, y - 7, k)
    }

    /* ---------- Noughts & Hearts ---------- */

    /// a square, the space between two, and the tray's edge
    public static let tile = 48, tileGap = 4, trayEdge = 9

    public static func noughts(_ board: String, line: [Int], fading: Int?, last: Int?, age: Double, turn: Bool, clock: Double) -> PixelBuffer {
        let b = still("noughts", width, width) { b in
            // a gingham cloth, and a wooden tray on it
            for y in 0..<width { for x in 0..<width { let a = x / 7 % 2 == 0, c = y / 7 % 2 == 0; b.set(x, y, a && c ? RGB("#c9574b") : a || c ? RGB("#e9a08c") : RGB("#fbeedd")) } }
            b.rect(5, 6, width - 10, width - 9, G.black, 60)
            b.rect(3, 3, width - 6, width - 6, G.ink)
            b.rect(4, 4, width - 8, width - 8, RGB("#a06a3c"))
            b.rect(4, 4, width - 8, 2, RGB("#d9a468"))
            b.rect(4, 4, 2, width - 8, RGB("#c48a50"))
            b.rect(4, width - 6, width - 8, 2, RGB("#6b4226"))
            for k in 0..<14 { b.rect(8 + Int(hash(Double(k) * 3.1) * 130), 7 + Int(hash(Double(k) * 7.7) * 154), 12 + k, 1, RGB("#8a5630")) }
            for i in 0..<9 {
                let x = trayEdge + i % 3 * (tile + tileGap), y = trayEdge + i / 3 * (tile + tileGap)
                b.rect(x - 1, y - 1, tile + 2, tile + 2, RGB("#5a3820"))
                b.rect(x, y, tile, tile, RGB("#f6ead2"))
                b.rect(x, y, tile, 2, G.white)
                b.rect(x, y + tile - 4, tile, 4, RGB("#dcc7a0"))
                for k in 0..<5 { b.rect(x + 4 + Int(hash(Double(i * 9 + k)) * 36), y + 6 + Int(hash(Double(i * 5 + k) + 3) * 34), 2, 1, RGB("#ecdcbc")) }
                // little corner stitches
                for (dx, dy) in [(3, 4), (tile - 5, 4), (3, tile - 8), (tile - 5, tile - 8)] { b.rect(x + dx, y + dy, 2, 2, RGB("#d9b98a")) }
            }
        }
        let cells = Array(board.utf8)
        for i in 0..<9 {
            let x = trayEdge + i % 3 * (tile + tileGap), y = trayEdge + i / 3 * (tile + tileGap)
            if line.contains(i) { b.rect(x, y, tile, tile, RGB("#ffe08a"), 130 + 90 * sin(clock * 6)) }
            guard let s = at(cells, i) else {
                if turn {
                    let q = 0.5 + 0.5 * sin(clock * 3 + Double(i))
                    b.rect(x + tile / 2 - 2, y + tile / 2 - 3, 4, 4, RGB("#c9a670"), 90 + 120 * q)
                }
                continue
            }
            let pop = i == last && age < 0.3 ? Int((1 - age / 0.3) * 9) : line.contains(i) ? Int(abs(sin(clock * 6 + Double(i))) * 3) : 0
            mark(b, s, x + tile / 2, y + tile / 2 - 2 - pop, shadow: pop, faint: i == fading ? 0.45 + 0.2 * sin(clock * 4) : 1)
            if i == fading {
                // coming apart already
                for k in 0..<5 {
                    let t = (clock * 0.6 + Double(k) * 0.2).truncatingRemainder(dividingBy: 1)
                    b.rect(x + 9 + Int(hash(Double(k) * 3.3 + floor(clock * 0.6 + Double(k) * 0.2)) * 30), y + 30 - Int(t * 26), 2, 2, s == .a ? RGB("#e8604f") : RGB("#5fcfae"), 220 * (1 - t))
                }
            }
        }
        if line.count == 3 {
            func mid(_ i: Int) -> (Double, Double) { (Double(trayEdge + i % 3 * (tile + tileGap) + tile / 2), Double(trayEdge + i / 3 * (tile + tileGap) + tile / 2 - 2)) }
            let p = mid(line[0]), q = mid(line[2]), k = min(1, max(0, age - 0.2) / 0.35)
            if k > 0 {
                G.line(b, p.0, p.1, p.0 + (q.0 - p.0) * k, p.1 + (q.1 - p.1) * k, G.ink, thick: 6)
                G.line(b, p.0, p.1, p.0 + (q.0 - p.0) * k, p.1 + (q.1 - p.1) * k, G.amber, thick: 4)
            }
        }
        return b
    }

    /// a big heart or ring, three to a pixel
    static func mark(_ b: PixelBuffer, _ s: Side, _ cx: Int, _ cy: Int, shadow: Int, faint: Double) {
        let rows = s == .a ? G.heartRows : G.ringRows, pal = s == .a ? G.heartPal : G.ringPal, k = 3
        let x0 = cx - 13 * k / 2, y0 = cy - rows.count * k / 2
        if faint >= 1 { K.ellipse(b, cx, y0 + rows.count * k + 1 + shadow, 14, 3, G.black, 45) }
        for (j, row) in rows.enumerated() {
            for (i, ch) in row.enumerated() {
                guard let c = pal[ch] else { continue }
                for v in 0..<k {
                    for u in 0..<k {
                        let x = x0 + i * k + u, y = y0 + j * k + v
                        if faint < 1 && faint < BAYER4[y & 3][x & 3] { continue }
                        // (rounded off a little, so it isn't only big squares)
                        b.set(x, y, v == 0 && ch == "R" ? mix(c, G.white, 0.3) : c)
                    }
                }
            }
        }
    }

    /* ---------- Fence the Garden ---------- */

    public static let bed = 30, gardenEdge = 10

    /// both ends of a piece of fence, in pixels
    public static func fenceLine(_ e: Int) -> (x0: Int, y0: Int, x1: Int, y1: Int, across: Bool) {
        if e < Fence.hCount {
            let r = e / Fence.n, c = e % Fence.n
            return (gardenEdge + c * bed, gardenEdge + r * bed, gardenEdge + (c + 1) * bed, gardenEdge + r * bed, true)
        }
        let k = e - Fence.hCount, r = k / (Fence.n + 1), c = k % (Fence.n + 1)
        return (gardenEdge + c * bed, gardenEdge + r * bed, gardenEdge + c * bed, gardenEdge + (r + 1) * bed, false)
    }

    public static func garden(_ st: Fence.State, age: Double, turn: Bool, seat: Side, clock: Double) -> PixelBuffer {
        let b = still("garden", width, width) { b in
            b.rect(0, 0, width, width, RGB("#6aa84f"))
            for k in 0..<260 {
                let x = Int(hash(Double(k) * 5.1) * Double(width)), y = Int(hash(Double(k) * 2.7 + 9) * Double(width)), c = k % 3 == 0 ? RGB("#8cc868") : RGB("#549040")
                b.rect(x, y - 2, 1, 3, c)
                b.rect(x + 2, y - 1, 1, 2, c)
            }
            for i in 0..<25 where (i * 7) % 3 != 0 {
                let x = gardenEdge + i % 5 * bed + 7 + Int(hash(Double(i) * 3.3) * 14), y = gardenEdge + i / 5 * bed + 9 + Int(hash(Double(i) * 8.1) * 12)
                b.sprite([".p.", "pyp", ".p."], ["p": i % 2 == 0 ? G.white : RGB("#f2a0b8"), "y": G.amber], x, y)
            }
        }
        let beds = Array(st.beds.utf8), fences = Array(st.fences.utf8), fresh = Set(st.lastBeds)
        for i in 0..<25 {
            guard let s = at(beds, i) else { continue }
            let x = gardenEdge + i % 5 * bed, y = gardenEdge + i / 5 * bed
            b.rect(x + 2, y + 3, bed - 3, bed - 3, RGB("#4a2f1e"))
            b.rect(x + 3, y + 4, bed - 5, bed - 5, RGB("#7a5030"))
            for r in 0..<4 { b.rect(x + 3, y + 8 + r * 6, bed - 5, 1, RGB("#5f3d24")); b.rect(x + 3, y + 5 + r * 6, bed - 5, 1, RGB("#94653e")) }
            // the flowers come up one after another
            for k in 0..<5 {
                let g = fresh.contains(i) ? min(1, max(0, age - 0.15 - Double(k) * 0.09) / 0.35) : 1
                if g <= 0 { continue }
                let fx = x + [8, 21, 14, 7, 22][k], fy = y + [13, 12, 19, 26, 26][k], tall = Int(g * 7), sway = Int((sin(clock * 1.7 + Double(i) + Double(k)) * 0.8).rounded())
                b.rect(fx, fy - tall, 1, tall, RGB("#2f6b34"))
                if tall > 3 { b.rect(fx - 2, fy - 2, 2, 1, RGB("#4f9a48")); b.rect(fx + 1, fy - 3, 2, 1, RGB("#4f9a48")) }
                if g > 0.6 { blossom(b, fx + sway, fy - tall - 2, s) }
            }
        }
        // the gaps
        for e in 0..<Fence.edges where fences[e] == 46 {
            let l = fenceLine(e), n = bed - 8
            for k in stride(from: 4, to: n + 4, by: 4) {
                let on = turn && Int(clock * 5 + Double(e) * 0.3) % (n / 4 + 6) == k / 4
                let c = on ? G.white : RGB("#e8f3cf"), a: Double = on ? 255 : turn ? 150 : 80
                if l.across { b.rect(l.x0 + k + 1, l.y0, 2, 1, c, a) } else { b.rect(l.x0, l.y0 + k + 1, 1, 2, c, a) }
            }
        }
        // the fences and the posts, from the back to the front
        for r in 0...Fence.n {
            for c in 0..<Fence.n where fences[Fence.hEdge(r, c)] != 46 { picket(b, Fence.hEdge(r, c), st.lastEdge == Fence.hEdge(r, c), at(fences, Fence.hEdge(r, c)) ?? .a, age) }
            for c in 0...Fence.n {
                let x = gardenEdge + c * bed, y = gardenEdge + r * bed
                if r < Fence.n, fences[Fence.vEdge(r, c)] != 46 { picket(b, Fence.vEdge(r, c), st.lastEdge == Fence.vEdge(r, c), at(fences, Fence.vEdge(r, c)) ?? .a, age) }
                b.rect(x - 2, y - 5, 6, 9, G.ink)
                b.rect(x - 1, y - 4, 4, 7, RGB("#b07a48"))
                b.rect(x - 1, y - 4, 4, 2, RGB("#e2b57c"))
                b.rect(x + 2, y - 2, 1, 5, RGB("#7a4a2c"))
            }
        }
        // a bee, busy
        let open = beds.contains { $0 != 46 }
        if open {
            let t = clock * 0.5, x = 85 + Int(sin(t * 1.3) * 62 + sin(t * 3.1) * 10), y = 80 + Int(cos(t * 1.1) * 58 + sin(t * 4.3) * 7)
            b.rect(x, y + 7, 4, 1, G.black, 50)
            b.sprite(Int(clock * 14) % 2 == 0 ? [".ww..", "..w..", "ykyky", ".yky."] : [".....", ".www.", "ykyky", ".yky."], ["w": G.white, "y": G.amber, "k": G.ink], x, y)
        }
        return b
    }

    static func blossom(_ b: PixelBuffer, _ x: Int, _ y: Int, _ s: Side) {
        if s == .a { b.sprite([".yYy.", "yYkYy", "YkkkY", "yYkYy", ".yYy."], ["y": RGB("#f2a92c"), "Y": RGB("#ffd95a"), "k": RGB("#8a4a1c")], x - 2, y - 2) } else { b.sprite([".m.m.", "mMmMm", ".mwm.", "mMmMm", ".m.m."], ["m": RGB("#5fd0b4"), "M": RGB("#c4fbe8"), "w": RGB("#fff4c2")], x - 2, y - 2) }
    }

    private static func picket(_ b: PixelBuffer, _ e: Int, _ last: Bool, _ s: Side, _ age: Double) {
        let l = fenceLine(e), up = last ? max(0, 1 - age / 0.22) : 0, dy = -Int(up * 10)
        let wood = last ? RGB("#fff6d8") : RGB("#f4e6cc"), shade = last ? RGB("#ffd76a") : RGB("#cdb48e")
        // (a dab of whoever put it up)
        let c = tone(s).base
        if l.across {
            b.rect(l.x0 + 3, l.y0 - 2 + dy, bed - 5, 5, G.ink)
            b.rect(l.x0 + 3, l.y0 - 1 + dy, bed - 5, 1, wood)
            b.rect(l.x0 + 3, l.y0 + 1 + dy, bed - 5, 1, shade)
            for k in 0..<5 {
                let x = l.x0 + 5 + k * 5
                b.rect(x - 1, l.y0 - 6 + dy, 5, 11, G.ink)
                b.rect(x, l.y0 - 5 + dy, 3, 9, wood)
                b.rect(x + 2, l.y0 - 4 + dy, 1, 8, shade)
                b.set(x, l.y0 - 5 + dy, G.ink)
                b.set(x + 2, l.y0 - 5 + dy, G.ink)
                if k == 2 { b.rect(x, l.y0 - 3 + dy, 3, 2, c) }
            }
        } else {
            b.rect(l.x0 - 1, l.y0 + 3 + dy, 5, bed - 5, G.ink)
            for k in 0..<5 {
                let y = l.y0 + 4 + k * 5
                b.rect(l.x0 - 1, y - 2 + dy, 5, 6, G.ink)
                b.rect(l.x0, y - 1 + dy, 3, 4, wood)
                b.rect(l.x0 + 2, y - 1 + dy, 1, 4, shade)
                if k == 2 { b.rect(l.x0, y + dy, 3, 2, c) }
            }
        }
    }

    /* ---------- Lanterns ---------- */

    public static let lanternCell = 20, riverEdge = 5

    public static func river(_ st: Lanterns.State, age: Double, turn: Bool, seat: Side, over: Bool, clock: Double) -> PixelBuffer {
        let b = still("river", width, width) { b in
            G.fade(b, 0, width, [RGB("#1c2c5c"), RGB("#1a3f63"), RGB("#17324f")], x1: width)
            for y in 0..<8 {
                for x in 0..<8 where (x + y) % 2 == 0 { b.rect(riverEdge + x * lanternCell, riverEdge + y * lanternCell, lanternCell, lanternCell, RGB("#5a8fb8"), 34) }
            }
            for k in 0...8 {
                b.rect(riverEdge + k * lanternCell, riverEdge, 1, 160, RGB("#7fb0d0"), 40)
                b.rect(riverEdge, riverEdge + k * lanternCell, 160, 1, RGB("#7fb0d0"), 40)
            }
            // stones round the edge
            for k in 0..<44 {
                let t = k * 16 % (width * 4), x = k < 11 ? k * 16 : k < 22 ? width - 5 : k < 33 ? (k - 22) * 16 : -2, y = k < 11 ? -2 : k < 22 ? (k - 11) * 16 : k < 33 ? width - 5 : (k - 33) * 16
                let c = [RGB("#5b6275"), RGB("#6c7388"), RGB("#4f5568")][(k * 7 + t) % 3]
                K.box(b, x, y, k < 11 || (k >= 22 && k < 33) ? 15 : 8, k < 11 || (k >= 22 && k < 33) ? 7 : 15, c)
                b.rect(x + 1, y + 1, 5, 1, mix(c, G.white, 0.35))
            }
        }
        // ripples going downstream
        for k in 0..<26 {
            let y = 9 + Int(hash(Double(k) * 3.9) * 150), x = (Int(hash(Double(k) * 7.1) * 170) + Int(clock * (4 + Double(k % 4)))) % 158 + 6
            b.rect(x, y, 4 + k % 5, 1, RGB("#a8d4ec"), 70)
        }
        let cells = Array(st.board.utf8), flipped = Set(st.flipped), last = st.lastCell ?? -1
        func mid(_ i: Int) -> (x: Int, y: Int) { (riverEdge + i % 8 * lanternCell + 10, riverEdge + i / 8 * lanternCell + 10) }
        for i in 0..<64 {
            guard let s = at(cells, i) else { continue }
            let p = mid(i)
            G.glow(b, p.x, p.y + 1, 14, tone(s).base, 105 + 45 * sin(clock * 1.7 + Double(i) * 1.1))
        }
        for i in 0..<64 {
            let p = mid(i)
            guard let s = at(cells, i) else { continue }
            var side = s, w = 1.0, dy = Int((sin(clock * 1.5 + Double(i) * 0.9) * 0.8).rounded())
            if flipped.contains(i) && last >= 0 {
                // turned one after another, going out from the one that was lit
                let d = Double(max(abs(i % 8 - last % 8), abs(i / 8 - last / 8))), t = (age - 0.12 - d * 0.11) / 0.32
                if t < 0 { side = s.other } else if t < 1 {
                    w = max(0.12, abs(cos(t * 3.1416)))
                    if t < 0.5 { side = s.other }
                    dy -= Int(sin(t * 3.1416) * 5)
                }
            }
            if i == last && age < 0.3 { dy -= Int((1 - age / 0.3) * 8) }
            if over { dy -= Int(abs(sin(clock * 4 + Double(i) * 0.4)) * 2) }
            floatLantern(b, p.x, p.y + dy, side, w)
            if i == last { for (dx, dy2) in [(-9, -9), (8, -9), (-9, 8), (8, 8)] { b.rect(p.x + dx, p.y + dy2, 2, 2, G.white) } }
        }
        if turn {
            // where you can light one, and how many it would turn
            for i in Lanterns.legal(st.board, seat) {
                let p = mid(i), n = Lanterns.flips(st.board, seat, i).count, t = tone(seat), q = 0.5 + 0.5 * sin(clock * 3 + Double(i % 8 + i / 8) * 0.6)
                G.disc(b, p.x, p.y, 6.4, t.dark, 150)
                G.disc(b, p.x, p.y, 5.4, RGB("#14243f"), 220)
                number(b, n, p.x, p.y, mix(t.base, t.light, q))
            }
        }
        return b
    }

    /// a paper lantern afloat, `w` how much of its width shows (turning over)
    static func floatLantern(_ b: PixelBuffer, _ x: Int, _ y: Int, _ s: Side, _ w: Double) {
        let t = tone(s)
        func bar(_ half: Double, _ yy: Int, _ h: Int, _ c: RGB) { let q = max(0.5, half * w), l = Int((Double(x) - q).rounded()); b.rect(l, y + yy, max(1, Int((q * 2).rounded())), h, c) }
        bar(8, 5, 3, RGB("#0f1c33"))
        bar(7, 4, 3, RGB("#7a4a2c"))
        bar(7, 4, 1, RGB("#c08a52"))
        bar(6, -7, 12, G.ink)
        bar(5, -6, 10, t.base)
        bar(5, -6, 2, t.light)
        bar(5, 2, 2, t.dark)
        if w > 0.6 {
            b.rect(x - 1, y - 3, 3, 5, G.white)
            b.rect(x, y - 4, 1, 1, G.white)
            b.rect(x - 4, y - 4, 1, 6, t.light)
            b.rect(x + 3, y - 5, 1, 9, t.dark)
        }
    }

    /* ---------- Paper Boats ---------- */

    public static let pondCell = 18
    public static let pond = pondCell * Boats.size

    /// one pond. `last`: the guess that's just been made at it; `aim`: it's your guess (so it's listening)
    public static func pond(boats: [Boats.Boat], soggy: [Boats.Boat], shots: String, last: Int?, age: Double, aim: Bool, mine: Bool, clock: Double) -> PixelBuffer {
        let P = pondCell
        let b = still("pond\(mine)", pond, pond) { b in
            G.fade(b, 0, pond, mine ? [RGB("#5aa6b4"), RGB("#3f8ba4"), RGB("#2f7090")] : [RGB("#4f86b4"), RGB("#3a6f9c"), RGB("#2c5780")], x1: pond)
            for y in 0..<8 { for x in 0..<8 where (x + y) % 2 == 0 { b.rect(x * P, y * P, P, P, G.white, 16) } }
            for k in 1..<8 { b.rect(k * P, 0, 1, pond, G.white, 34); b.rect(0, k * P, pond, 1, G.white, 34) }
        }
        for k in 0..<30 {
            let y = 2 + Int(hash(Double(k) * 3.9) * Double(pond - 4)), x = (Int(hash(Double(k) * 7.1) * Double(pond)) + Int(clock * (3 + Double(k % 4)))) % (pond + 8) - 8, w = 4 + k % 5
            b.rect(x, y, w, 1, G.white, 60)
            b.rect(x + 1, y + 1, w - 2, 1, RGB("#1d4a68"), 60)
        }
        let marks = Array(shots.utf8)
        for (q, o) in soggy.enumerated() { boat(b, o, wet: true, tilt: 0, sinking: last.map { o.cells.contains($0) } == true ? age : 9, clock: clock + Double(q)) }
        for (q, o) in boats.enumerated() { boat(b, o, wet: false, tilt: sin(clock * 1.6 + Double(q) * 2), sinking: 9, clock: clock + Double(q)) }
        for i in marks.indices where marks[i] != 46 {
            let x = i % 8 * P + P / 2, y = i / 8 * P + P / 2, hit = marks[i] == 120, new = i == last, t = new ? age : 9
            if new && t < 0.18 {
                // the pebble, on its way down
                let h = Int((1 - t / 0.18) * 40)
                K.ellipse(b, x, y, 3, 1.6, G.black, 90)
                G.disc(b, x, y - h, 3, G.ink)
                G.disc(b, x, y - h, 2, RGB("#c9c2b4"))
                continue
            }
            if new && t < 1.1 {
                let s = (t - 0.18) / 0.92
                for k in 0..<2 {
                    let r = 3 + (s + Double(k) * 0.3) * 13
                    for a in 0..<36 { let an = Double(a) / 36 * 6.283; b.set(x + Int((cos(an) * r).rounded()), y + Int((sin(an) * r * 0.7).rounded()), G.white, 220 * (1 - s)) }
                }
                for k in -2...2 {
                    let h = Int(max(0, sin(min(1, s * 1.6) * 3.1416)) * Double(16 - abs(k) * 4))
                    b.rect(x + k * 3, y - h, 2, h, k % 2 == 0 ? G.white : RGB("#cfeaf5"), 235)
                }
            }
            if hit {
                // on fire
                let f = Int(clock * 8 + Double(i)) % 3
                b.sprite(["...r...", "..rr.r.", ".rroor.", ".roooor", "rrowoor", "rowwwor", ".rowor."].enumerated().map { j, r in f == 1 && j < 3 ? String(r.reversed()) : r }, ["r": RGB("#d9432f"), "o": RGB("#ff9a3a"), "w": RGB("#fff1b0")], x - 3, y - 5 - (f == 2 ? 1 : 0))
                let s = (clock * 0.7 + Double(i) * 0.37).truncatingRemainder(dividingBy: 1)
                b.rect(x + Int(sin(s * 5) * 2), y - 6 - Int(s * 9), 2, 2, RGB("#5a5560"), 170 * (1 - s))
            } else {
                let r = 4.4 + sin(clock * 2 + Double(i)) * 0.7
                for a in 0..<20 { let an = Double(a) / 20 * 6.283; b.set(x + Int((cos(an) * r).rounded()), y + Int((sin(an) * r * 0.75).rounded()), G.white, 190) }
                b.rect(x, y, 1, 1, G.white)
            }
            if new { for (dx, dy) in [(-8, -8), (6, -8), (-8, 6), (6, 6)] { b.rect(x + dx, y + dy, 3, 3, G.amber) } }
        }
        if aim {
            // a sheen going over it: it's waiting for you
            let s = (clock * 0.35).truncatingRemainder(dividingBy: 1) * 2 * Double(pond)
            for y in 0..<pond { let x = Int(s) - y; for w in 0..<5 where x + w >= 0 && x + w < pond { b.set(x + w, y, G.white, 26) } }
        }
        return b
    }

    /// a folded paper boat, `len` squares long, seen from a little above
    private static func boat(_ b: PixelBuffer, _ o: Boats.Boat, wet: Bool, tilt: Double, sinking: Double, clock: Double) {
        let P = pondCell, w = o.len * P, t = PixelBuffer(w, P)
        let paper = wet ? RGB("#8fa3ac") : RGB("#fffaf0"), shade = wet ? RGB("#75899a") : RGB("#e8d6b0"), deep = wet ? RGB("#5c7088") : RGB("#c9a97c"), edge = wet ? RGB("#3a5068") : RGB("#5b4a4a")
        let m = Double(P) / 2, W = Double(w)
        // the hull: pointed both ends
        G.poly(t, [(1, m), (9, 2), (W - 9, 2), (W - 1, m), (W - 9, Double(P) - 2), (9, Double(P) - 2)], edge)
        G.poly(t, [(3, m), (10, 3), (W - 10, 3), (W - 3, m), (W - 10, Double(P) - 3), (10, Double(P) - 3)], paper)
        G.poly(t, [(3, m), (W - 3, m), (W - 10, Double(P) - 3), (10, Double(P) - 3)], shade)
        // the fold down the middle, and a sail for every two squares
        t.rect(5, Int(m), w - 10, 1, deep)
        let sails = max(1, o.len / 2)
        for k in 0..<sails {
            let c = (Double(k) + 0.5) * W / Double(sails)
            G.poly(t, [(c - 9, m), (c, 3), (c + 9, m), (c, Double(P) - 3)], edge)
            G.poly(t, [(c - 7, m), (c, 5), (c + 7, m)], paper)
            G.poly(t, [(c - 7, m), (c + 7, m), (c, Double(P) - 5)], deep)
            G.poly(t, [(c, 5), (c + 7, m), (c, m)], shade)
        }
        let dx = o.down ? 0 : Int((tilt * 0.8).rounded()), dy = o.down ? Int((tilt * 0.8).rounded()) : 0, going = sinking < 1.2
        for y in 0..<P {
            for x in 0..<w {
                let q = (y * w + x) * 4
                if t.data[q + 3] == 0 { continue }
                let X = o.x * P + (o.down ? P - 1 - y : x) + dx, Y = o.y * P + (o.down ? x : y) + dy
                if !wet { b.set(X + 1, Y + 2, G.black, 45) }
            }
        }
        for y in 0..<P {
            for x in 0..<w {
                let q = (y * w + x) * 4
                if t.data[q + 3] == 0 { continue }
                let X = o.x * P + (o.down ? P - 1 - y : x) + dx, Y = o.y * P + (o.down ? x : y) + dy
                b.set(X, Y, RGB(t.data[q], t.data[q + 1], t.data[q + 2]), wet && !going ? 175 : 255)
            }
        }
        if wet { for k in 0..<3 { let s = (clock * 0.8 + Double(k) * 0.33).truncatingRemainder(dividingBy: 1), x = o.x * P + (o.down ? P / 2 : 8 + k * (w - 16) / 2), y = o.y * P + (o.down ? 8 + k * (w - 16) / 2 : P / 2); b.rect(x + k % 2 * 3 - 1, y - Int(s * 7), 2, 2, G.white, 190 * (1 - s)) } }
    }
}
