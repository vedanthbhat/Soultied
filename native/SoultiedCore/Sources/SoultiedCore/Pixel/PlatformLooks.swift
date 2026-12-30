import Foundation

/*
 * The flagship games' looks, take two (Vedanth, 7 Dec: "Trust Fall could be like Fireboy and Watergirl, and Trap
 * Swap some other look"). Same level tiles, new drawings:
 *
 *   temple  Trust Fall: an old stone temple. Mossy stone blocks, carved blocks, fluted pillars, stone slabs for
 *           ledges, fire pits where the spikes were (flames licking up out of lava), a doorway with a gem over it,
 *           and behind it all the temple's back wall in the dark, lit by flickering torches, with vines hanging down.
 *           Three temples for the three stretches: moss (levels 1–4), ember (5–7), tide (8–10).
 *   candy   Trap Swap: a candy factory. Chocolate-wafer ground under pink icing that drips, biscuit blocks,
 *           candy-cane pipes, striped candy-bar ledges, candy-corn spikes, a gingerbread door, conveyor belts for the
 *           moving platforms, glass tubes of sweets running across a striped factory wall, giant lollipops at the
 *           bottom, sprinkles drifting down, and melted chocolate rising behind you. Strawberry, mint and caramel, a
 *           round each.
 *
 * As with the others, the cached tiles are drawn at full strength; the soft light (the torches' and the fire pits'
 * glow) goes on each frame, over the backdrop.
 */

public extension PlatformArt {
    /* ---------- the looks ---------- */

    static let templeMoss = Theme(
        id: "temple-moss", skyTop: RGB("#0c110c"), skyBottom: RGB("#2a3322"), far: RGB("#4a5638"), near: RGB("#1c2418"),
        cap: RGB("#6f9a3a"), capLight: RGB("#a8cc5c"), capDark: RGB("#426624"),
        earth: RGB("#7b7454"), earthLight: RGB("#a29a76"), earthDark: RGB("#4b4632"), speck: RGB("#5e5940"), stone: true,
        brick: RGB("#868060"), brickLight: RGB("#b2aa84"), brickDark: RGB("#55503a"), mortar: RGB("#35321f"),
        wood: RGB("#958d6c"), woodLight: RGB("#c4bb94"), woodDark: RGB("#5a5440"),
        pipe: RGB("#8c876a"), pipeLight: RGB("#bfb994"), pipeDark: RGB("#58543e"),
        water: RGB("#2f6fb0"), waterLight: RGB("#9fd4ff"),
        critter: RGB("#b8552e"), critterLight: RGB("#ec8c4e"), critterDark: RGB("#6a2a14"),
        ink: RGB("#16140c"), snow: false, night: true, style: .temple)

    static let templeEmber = Theme(
        id: "temple-ember", skyTop: RGB("#120605"), skyBottom: RGB("#3a1a10"), far: RGB("#5e2e1c"), near: RGB("#28120a"),
        cap: RGB("#b8642a"), capLight: RGB("#f0a254"), capDark: RGB("#743818"),
        earth: RGB("#7a5846"), earthLight: RGB("#a47c64"), earthDark: RGB("#4a3024"), speck: RGB("#5e3e2e"), stone: true,
        brick: RGB("#8a6250"), brickLight: RGB("#b88a70"), brickDark: RGB("#583a2c"), mortar: RGB("#2c1810"),
        wood: RGB("#93705e"), woodLight: RGB("#c29a82"), woodDark: RGB("#5a3e30"),
        pipe: RGB("#8a6a58"), pipeLight: RGB("#bc967e"), pipeDark: RGB("#563c2e"),
        water: RGB("#3a5aa8"), waterLight: RGB("#a8c4ff"),
        critter: RGB("#5a8a3a"), critterLight: RGB("#94c460"), critterDark: RGB("#2e4a1c"),
        ink: RGB("#140806"), snow: false, night: true, style: .temple)

    static let templeTide = Theme(
        id: "temple-tide", skyTop: RGB("#050f15"), skyBottom: RGB("#123038"), far: RGB("#24505a"), near: RGB("#0e252c"),
        cap: RGB("#3a9a86"), capLight: RGB("#7ad8bc"), capDark: RGB("#1e6a58"),
        earth: RGB("#5a6c74"), earthLight: RGB("#869ea6"), earthDark: RGB("#36444a"), speck: RGB("#46565c"), stone: true,
        brick: RGB("#62767e"), brickLight: RGB("#90a8b0"), brickDark: RGB("#3c4c52"), mortar: RGB("#1e2a2e"),
        wood: RGB("#6c8088"), woodLight: RGB("#9cb4bc"), woodDark: RGB("#40525a"),
        pipe: RGB("#667a82"), pipeLight: RGB("#98b0b8"), pipeDark: RGB("#3e5058"),
        water: RGB("#2a7ab8"), waterLight: RGB("#a8e4ff"),
        critter: RGB("#c85a8a"), critterLight: RGB("#f094bc"), critterDark: RGB("#6e2448"),
        ink: RGB("#060c10"), snow: false, night: true, style: .temple)

    static let candyStrawberry = Theme(
        id: "candy-strawberry", skyTop: RGB("#f6d6ee"), skyBottom: RGB("#ffe8d6"), far: RGB("#f4b8d8"), near: RGB("#e48ab8"),
        cap: RGB("#ff8fc0"), capLight: RGB("#ffd0e6"), capDark: RGB("#d2588e"),
        earth: RGB("#7a4a2c"), earthLight: RGB("#9e6640"), earthDark: RGB("#55301a"), speck: RGB("#663c22"), stone: false,
        brick: RGB("#e8b060"), brickLight: RGB("#f8d494"), brickDark: RGB("#b07a34"), mortar: RGB("#7a4a1c"),
        wood: RGB("#ff7aa8"), woodLight: RGB("#fff4f8"), woodDark: RGB("#c24a78"),
        pipe: RGB("#fff4f0"), pipeLight: RGB("#e8384a"), pipeDark: RGB("#a81e30"),
        water: RGB("#5a3020"), waterLight: RGB("#a06a44"),
        critter: RGB("#7ac8ff"), critterLight: RGB("#c4e8ff"), critterDark: RGB("#2e6aa8"),
        ink: RGB("#4a1e2e"), snow: false, night: false, style: .candy)

    static let candyMint = Theme(
        id: "candy-mint", skyTop: RGB("#cdeef0"), skyBottom: RGB("#f0fbe8"), far: RGB("#a8e2d8"), near: RGB("#6cc8b8"),
        cap: RGB("#7ce0b4"), capLight: RGB("#d4fae8"), capDark: RGB("#3aa682"),
        earth: RGB("#6e4228"), earthLight: RGB("#925e3a"), earthDark: RGB("#4a2a16"), speck: RGB("#5c361e"), stone: false,
        brick: RGB("#e0aa62"), brickLight: RGB("#f4d09a"), brickDark: RGB("#a87436"), mortar: RGB("#704418"),
        wood: RGB("#5ccaa8"), woodLight: RGB("#f2fff8"), woodDark: RGB("#2a8a6e"),
        pipe: RGB("#f4fff8"), pipeLight: RGB("#2ab07a"), pipeDark: RGB("#16704c"),
        water: RGB("#4a2818"), waterLight: RGB("#946040"),
        critter: RGB("#ff8fc0"), critterLight: RGB("#ffd0e6"), critterDark: RGB("#b2406e"),
        ink: RGB("#1e3a34"), snow: false, night: false, style: .candy)

    static let candyCaramel = Theme(
        id: "candy-caramel", skyTop: RGB("#fbe0c4"), skyBottom: RGB("#fff4dc"), far: RGB("#f6c898"), near: RGB("#e8a066"),
        cap: RGB("#ffc35a"), capLight: RGB("#fff0c4"), capDark: RGB("#d08a24"),
        earth: RGB("#744628"), earthLight: RGB("#9a623c"), earthDark: RGB("#4e2c16"), speck: RGB("#603820"), stone: false,
        brick: RGB("#eab468"), brickLight: RGB("#fad8a0"), brickDark: RGB("#b07c38"), mortar: RGB("#74481c"),
        wood: RGB("#ff9a4a"), woodLight: RGB("#fff6ea"), woodDark: RGB("#c8662a"),
        pipe: RGB("#fff8ee"), pipeLight: RGB("#9a5ad8"), pipeDark: RGB("#62309a"),
        water: RGB("#55301c"), waterLight: RGB("#a26a40"),
        critter: RGB("#8ad05a"), critterLight: RGB("#c8f0a0"), critterDark: RGB("#3e7a24"),
        ink: RGB("#4a2614"), snow: false, night: false, style: .candy)

    /* ---------- temple: the tiles ---------- */

    static func templeGround(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, _ c: Int, _ r: Int) {
        let x = c * T, y = r * T
        let up = !isGround(L, c, r - 1), down = !isGround(L, c, r + 1)
        let left = !isGround(L, c - 1, r), right = !isGround(L, c + 1, r)
        // stone blocks, eight high and sixteen across, every other row shifted half a block
        for j in 0..<T {
            for i in 0..<T {
                let wy = y + j, row = wy / 8
                let wx = x + i + (row % 2) * 8
                let bx = wx % 16, by = wy % 8
                var col = th.earth
                if bx == 0 || by == 0 { col = th.mortar }
                else if by == 1 || bx == 1 { col = th.earthLight }
                else if by == 7 || bx == 15 { col = th.earthDark }
                else {
                    let n = h2(wx, wy, 91)
                    if n < 0.07 { col = th.speck } else if n > 0.96 { col = mix(th.earth, th.earthLight, 0.6) }
                    // the odd crack across a block
                    if h2(wx / 16, row, 92) > 0.8, by == 4, bx > 3, bx < 11 { col = th.earthDark }
                }
                b.set(x + i, y + j, col)
            }
        }
        // moss over the top, hanging down in places
        if up {
            for i in 0..<T {
                let hang = 2 + Int(h2(x + i, y, 93) * 3.2) + (h2((x + i) / 3, y, 94) > 0.8 ? 3 : 0)
                for j in 0..<hang { b.set(x + i, y + j, j == 0 ? th.capLight : j == hang - 1 ? th.capDark : th.cap) }
                if h2(x + i, y, 95) > 0.85 { b.set(x + i, y + 1, th.capLight) }
            }
        }
        if left { for j in 0..<T { b.set(x, y + j, th.ink) } }
        if right { for j in 0..<T { b.set(x + T - 1, y + j, th.ink) } }
        if down { b.rect(x, y + T - 1, T, 1, th.ink) }
    }

    /// a carved block: a sun cut into it
    static func templeBrick(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, top: Bool) {
        b.rect(x, y, T, T, th.brick)
        b.rect(x + 1, y + 1, T - 2, 1, th.brickLight); b.rect(x + 1, y + 1, 1, T - 2, th.brickLight)
        b.rect(x + 1, y + T - 2, T - 2, 1, th.brickDark); b.rect(x + T - 2, y + 1, 1, T - 2, th.brickDark)
        b.sprite(["..d.d..", ".ddddd.", "dd...dd", ".d.d.d.", "dd...dd", ".ddddd.", "..d.d.."], ["d": th.brickDark], x + 4, y + 4)
        b.sprite(["..l.l..", ".l...l.", ".......", "...l...", ".......", ".l...l.", "..l.l.."], ["l": th.brickLight], x + 4, y + 5)
        b.rect(x, y + T - 1, T, 1, th.ink)
        b.rect(x, y, 1, T, th.ink); b.rect(x + T - 1, y, 1, T, th.ink)
        if top { b.rect(x, y, T, 1, th.ink) }
    }

    /// a fluted stone pillar, with a capital where it starts
    static func templePipe(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, _ c: Int, _ r: Int) {
        let x = c * T, y = r * T
        let leftEnd = L.at(c - 1, r) != Platform.pipe, rightEnd = L.at(c + 1, r) != Platform.pipe
        let lip = L.at(c, r - 1) != Platform.pipe
        let x0 = leftEnd ? 2 : 0, x1 = rightEnd ? T - 2 : T
        for i in x0..<x1 {
            let k = (c * T + i) % 5
            b.rect(x + i, y, 1, T, k == 0 ? th.pipeDark : k == 1 ? th.pipeLight : th.pipe)
        }
        if leftEnd { b.rect(x + x0, y, 1, T, th.ink) }
        if rightEnd { b.rect(x + x1 - 1, y, 1, T, th.ink) }
        if lip {
            b.rect(x, y, T, 6, th.pipe)
            b.rect(x, y, T, 1, th.ink)
            b.rect(x, y + 1, T, 1, th.pipeLight)
            b.rect(x, y + 4, T, 1, th.pipeDark)
            b.rect(x, y + 5, T, 1, th.ink)
            if leftEnd { b.rect(x, y, 1, 6, th.ink); b.set(x + 1, y + 2, th.pipeDark) }
            if rightEnd { b.rect(x + T - 1, y, 1, 6, th.ink); b.set(x + T - 2, y + 2, th.pipeDark) }
        }
    }

    /// a stone slab, a little moss on it (a cracked one has a crack right through)
    static func templeLedge(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, left: Bool, right: Bool, crumbly: Bool, alpha: Double) {
        let x0 = left ? 1 : 0, x1 = right ? T - 1 : T
        for i in x0..<x1 {
            b.set(x + i, y, th.ink, alpha)
            b.set(x + i, y + 1, h2(x + i, y, 96) > 0.7 ? th.capLight : th.woodLight, alpha)
            b.set(x + i, y + 2, th.wood, alpha)
            b.set(x + i, y + 3, th.wood, alpha)
            b.set(x + i, y + 4, th.woodDark, alpha)
            b.set(x + i, y + 5, th.ink, alpha)
        }
        if left { b.rect(x, y + 1, 1, 4, th.ink, alpha) }
        if right { b.rect(x + T - 1, y + 1, 1, 4, th.ink, alpha) }
        if crumbly {
            for (i, j) in [(6, 1), (7, 2), (7, 3), (8, 4)] { b.set(x + i, y + j, th.ink, alpha) }
            b.set(x + 10, y + 2, th.woodDark, alpha); b.set(x + 4, y + 3, th.woodDark, alpha)
        }
    }

    /// where the spikes were: a fire pit, flames licking up out of the lava
    static func templeSpikes(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme) {
        let lava = RGB("#e2541e"), lavaHot = RGB("#ffb03a"), lavaTop = RGB("#ffe58a"), lavaDeep = RGB("#9c2a10")
        // the basin: stone posts at either side, lava between
        b.rect(x, y + 11, T, 5, lava)
        b.rect(x, y + 11, T, 1, lavaTop)
        b.rect(x, y + 12, T, 1, lavaHot)
        for i in 0..<T where h2(x + i, y, 97) > 0.7 { b.set(x + i, y + 14, lavaDeep) }
        b.rect(x, y + 10, 2, 6, th.earthDark); b.rect(x + T - 2, y + 10, 2, 6, th.earthDark)
        b.set(x, y + 10, th.earthLight); b.set(x + T - 1, y + 10, th.earthLight)
        // three flames
        let flame = [".y.", "yoy", "yoy", "oro", "oro", "rrr"]
        for k in 0..<3 {
            let h = 4 + Int(h2(x + k, y, 98) * 3)
            let rows = Array(flame.suffix(h))
            b.sprite(rows, ["y": lavaTop, "o": lavaHot, "r": lava], x + 2 + k * 4, y + 11 - h)
        }
    }

    /// the way out: a stone doorway with a gem over it, light inside, the door a slab sliding up
    static func templeDoor(_ b: PixelBuffer, _ x: Int, _ y: Int, open: Double, t: Double, _ th: Theme) {
        let W = 32, H = 32
        let warm = RGB("#ffd98a"), warmDeep = RGB("#f0a64a")
        // the frame: two pillars and a lintel
        b.rect(x + 2, y + 4, 28, H - 4, th.brick)
        b.rect(x + 2, y + 4, 28, 1, th.brickLight)
        b.rect(x, y + 2, W, 6, th.brick)
        b.rect(x, y + 2, W, 1, th.brickLight)
        b.rect(x, y + 7, W, 1, th.brickDark)
        b.rect(x, y + 1, W, 1, th.ink); b.rect(x, y + 1, 1, 7, th.ink); b.rect(x + W - 1, y + 1, 1, 7, th.ink)
        b.rect(x + 2, y + 8, 1, H - 8, th.ink); b.rect(x + W - 3, y + 8, 1, H - 8, th.ink)
        // the opening, lit
        for j in 9..<H { b.rect(x + 7, y + j, 18, 1, j > 26 ? warmDeep : warm) }
        b.rect(x + 6, y + 9, 1, H - 9, th.ink); b.rect(x + 25, y + 9, 1, H - 9, th.ink)
        // the slab, rising as it opens
        let slab = Int((1 - open) * 23)
        if slab > 0 {
            b.rect(x + 7, y + H - slab, 18, slab, th.wood)
            b.rect(x + 7, y + H - slab, 18, 1, th.woodLight)
            for j in stride(from: H - slab + 5, to: H, by: 6) { b.rect(x + 7, y + j, 18, 1, th.woodDark) }
        }
        // the gem, glinting
        let glint = cosLite(t * 3) > 0.6
        b.sprite([".kkk.", "kgGgk", "kgggk", ".kgk.", "..k.."], ["k": th.ink, "g": RGB("#3ad0a0"), "G": glint ? RGB("#ffffff") : RGB("#9cf2d4")], x + 13, y)
        b.rect(x + 2, y + H - 1, W - 4, 1, th.ink)
    }

    /// a stone platform hung on chains
    static func templeMover(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ th: Theme) {
        b.rect(x, y, w, 6, th.wood)
        b.rect(x, y, w, 1, th.woodLight)
        b.rect(x, y + 4, w, 1, th.woodDark)
        b.rect(x, y + 5, w, 1, th.ink)
        b.rect(x, y, 1, 6, th.ink); b.rect(x + w - 1, y, 1, 6, th.ink)
        for cx in [x + 3, x + w - 4] {
            for j in stride(from: -10, to: 0, by: 3) { b.rect(cx, y + j, 1, 2, RGB("#8a8270")); b.set(cx, y + j + 2, th.ink) }
        }
    }

    /* ---------- temple: the back wall ---------- */

    static func templeBackdrop(_ b: PixelBuffer, _ th: Theme, camY: Int, levelH: Int, clock: Double) {
        let W = b.w, H = b.h
        let shift = Int((Double(camY) * 0.5).rounded())
        let total = Double(Swift.max(levelH, H))
        // the wall: big blocks in the dark, a little warmer lower down
        for y in 0..<H {
            let wy = y + shift
            let row = wy >= 0 ? wy / 12 : (wy - 11) / 12
            let by = ((wy % 12) + 12) % 12
            let v = Swift.min(1, Swift.max(0, Double(camY + y) / total))
            let base = mix(th.skyTop, th.skyBottom, v)
            let line = mix(base, th.ink, 0.55), lit = mix(base, th.far, 0.3)
            let off = (row & 1) * 12
            let di = y * W * 4
            for x in 0..<W {
                let bx = ((x + off) % 24 + 24) % 24
                var c = base
                if by == 0 || bx == 0 { c = line } else if by == 1 || bx == 1 { c = lit } else if h2(x, wy, 99) > 0.95 { c = mix(base, th.far, 0.2) }
                let i = di + x * 4
                b.data[i] = c.r; b.data[i + 1] = c.g; b.data[i + 2] = c.b; b.data[i + 3] = 255
            }
        }
        // carvings: a row of faint glyphs now and then
        for n in 0..<6 {
            let wy = n * 170 + 60 - (shift % 1020 + 1020) % 1020
            let yy = ((wy % 1020) + 1020) % 1020 - 60
            if yy < -10 || yy > H { continue }
            for k in 0..<(W / 24) where h2(k, n, 100) > 0.5 {
                b.sprite(["d.d.d", ".ddd.", "dd.dd", ".ddd.", "d.d.d"], ["d": mix(th.near, th.far, 0.4)], k * 24 + 9, yy)
            }
        }
        // vines hanging down from the top of each stretch of wall
        for n in 0..<5 {
            let vx = Int(h2(n, 3, 101) * Double(W - 8)) + 4
            let top = n * 210 - (shift % 1050 + 1050) % 1050
            let start = ((top % 1050) + 1050) % 1050 - 100
            let len = 40 + Int(h2(n, 4, 102) * 70)
            for j in 0..<len {
                let yy = start + j
                if yy < 0 || yy >= H { continue }
                let sway = Int((1.5 * cosLite(Double(j) * 0.12 + clock * 0.8 + Double(n))).rounded())
                b.set(vx + sway, yy, mix(th.capDark, th.skyTop, 0.35))
                if j % 6 == 3 { b.set(vx + sway + (j % 12 == 3 ? 1 : -1), yy, mix(th.cap, th.skyTop, 0.35)) }
            }
        }
        // torches on the wall, flickering
        for n in 0..<8 {
            let ty = n * 140 + 70 - (shift % 1120 + 1120) % 1120
            let yy = ((ty % 1120) + 1120) % 1120 - 100
            if yy < -60 || yy > H + 60 { continue }
            let tx = n % 2 == 0 ? 24 + Int(h2(n, 5, 103) * 20) : W - 28 - Int(h2(n, 6, 104) * 20)
            torch(b, tx, yy, clock: clock + Double(n) * 0.37)
        }
    }

    /// a torch on a bracket, and the light round it
    static func torch(_ b: PixelBuffer, _ x: Int, _ y: Int, clock: Double) {
        let flick = 0.85 + 0.15 * cosLite(clock * 11) * cosLite(clock * 7.3)
        let warm = RGB("#ffb24a")
        for j in -26...26 {
            for i in -26...26 {
                let d2 = Double(i * i + j * j)
                if d2 > 676 { continue }
                b.set(x + i, y + j, warm, (1 - d2 / 676) * 46 * flick)
            }
        }
        // the bracket and the stick
        b.rect(x - 1, y + 4, 3, 9, RGB("#3a2a1c"))
        b.rect(x - 3, y + 12, 7, 2, RGB("#5a4a3a"))
        // the flame
        let f = Swift.min(2, Int((clock * 3).part * 3))
        let flames = [[".y.", "yoy", "oro", ".r."], ["y..", "yoy", "oro", ".r."], ["..y", "yoy", "oro", ".r."]]
        b.sprite(flames[f], ["y": RGB("#fff0a0"), "o": RGB("#ffb03a"), "r": RGB("#e2541e")], x - 1, y)
    }

    /// the fire pits' glow, rising and falling, over the backdrop
    static func templeGlows(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, camY: Int, over: [Int: UInt8], clock: Double) {
        let r0 = Swift.max(0, camY / T - 1), r1 = Swift.min(L.height - 1, (camY + b.h) / T + 1)
        if r0 > r1 { return }
        let glow = RGB("#ff8a2a")
        for r in r0...r1 {
            for c in 0..<L.cols {
                let t = over[Platform.tileKey(c, r)] ?? L.at(c, r)
                guard t == Platform.spikes else { continue }
                let x = c * T, y = r * T - camY
                let breathe = 0.8 + 0.2 * cosLite(clock * 4 + Double(c))
                for j in 0..<12 { b.rect(x - 2, y + 10 - j, T + 4, 1, glow, (12 - Double(j)) * 5 * breathe) }
            }
        }
    }

    /// a torch-lit room: darker at the sides and the top
    static func templeShade(_ b: PixelBuffer, _ th: Theme) {
        for x in 0..<10 {
            let a = Double(10 - x) * 9
            for y in 0..<b.h { b.set(x, y, th.ink, a); b.set(b.w - 1 - x, y, th.ink, a) }
        }
        for y in 0..<14 { b.rect(0, y, b.w, 1, th.ink, Double(14 - y) * 7) }
    }

    /* ---------- candy: the tiles ---------- */

    static func candyGround(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, _ c: Int, _ r: Int) {
        let x = c * T, y = r * T
        let up = !isGround(L, c, r - 1), down = !isGround(L, c, r + 1)
        let left = !isGround(L, c - 1, r), right = !isGround(L, c + 1, r)
        // chocolate wafer: a waffle of little squares, lit on their top-left
        for j in 0..<T {
            for i in 0..<T {
                let wx = x + i, wy = y + j
                let gx = wx % 4, gy = wy % 4
                let col = gx == 0 || gy == 0 ? th.earthDark : (gx == 1 || gy == 1) ? th.earthLight : th.earth
                b.set(wx, wy, col)
            }
        }
        // icing over the top, dripping, with sprinkles
        if up {
            let sprinkles = [RGB("#ffe14a"), RGB("#5ad0ff"), RGB("#ffffff"), RGB("#9a6aff"), RGB("#5ae08a")]
            for i in 0..<T {
                let drip = 3 + (h2((x + i) / 2, y, 111) > 0.72 ? 2 + Int(h2(x + i, y, 112) * 3) : 0)
                for j in 0..<drip { b.set(x + i, y + j, j == 0 ? th.capLight : j == drip - 1 ? th.capDark : th.cap) }
                if h2(x + i, y, 113) > 0.86 { b.set(x + i, y + 1, sprinkles[Int(h2(x + i, y, 114) * 5) % 5]) }
            }
        }
        if left { for j in 0..<T { b.set(x, y + j, th.ink) } }
        if right { for j in 0..<T { b.set(x + T - 1, y + j, th.ink) } }
        if down { b.rect(x, y + T - 1, T, 1, th.ink) }
    }

    /// a biscuit: golden, with its little holes
    static func candyBrick(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, top: Bool) {
        b.rect(x, y, T, T, th.brick)
        b.rect(x + 1, y + 1, T - 2, 1, th.brickLight); b.rect(x + 1, y + 1, 1, T - 2, th.brickLight)
        b.rect(x + 1, y + T - 2, T - 2, 1, th.brickDark); b.rect(x + T - 2, y + 1, 1, T - 2, th.brickDark)
        for hy in [4, 8, 11] { for hx in [4, 8, 11] { b.set(x + hx, y + hy, th.mortar); b.set(x + hx + 1, y + hy + 1, th.brickLight) } }
        b.rect(x, y + T - 1, T, 1, th.ink)
        b.rect(x, y, 1, T, th.ink); b.rect(x + T - 1, y, 1, T, th.ink)
        if top { b.rect(x, y, T, 1, th.ink) }
    }

    /// a candy-cane pipe, with a mint band where it starts
    static func candyPipe(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, _ c: Int, _ r: Int) {
        let x = c * T, y = r * T
        let leftEnd = L.at(c - 1, r) != Platform.pipe, rightEnd = L.at(c + 1, r) != Platform.pipe
        let lip = L.at(c, r - 1) != Platform.pipe
        let x0 = leftEnd ? 2 : 0, x1 = rightEnd ? T - 2 : T
        for j in 0..<T {
            for i in x0..<x1 {
                let stripe = ((x + i) + (y + j)) % 8 < 3
                b.set(x + i, y + j, stripe ? th.pipeLight : th.pipe)
            }
        }
        if leftEnd { b.rect(x + x0, y, 1, T, th.ink); b.rect(x + x0 + 1, y, 1, T, mix(th.pipe, RGB("#ffffff"), 0.6)) }
        if rightEnd { b.rect(x + x1 - 1, y, 1, T, th.ink); b.rect(x + x1 - 2, y, 1, T, mix(th.pipeDark, th.pipe, 0.5)) }
        if lip {
            b.rect(x, y, T, 6, th.cap)
            b.rect(x, y + 1, T, 1, th.capLight)
            b.rect(x, y + 4, T, 1, th.capDark)
            b.rect(x, y, T, 1, th.ink); b.rect(x, y + 5, T, 1, th.ink)
            if leftEnd { b.rect(x, y, 1, 6, th.ink) }
            if rightEnd { b.rect(x + T - 1, y, 1, 6, th.ink) }
        }
    }

    /// a striped candy bar (a cracked one has a bite out of it)
    static func candyLedge(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, left: Bool, right: Bool, crumbly: Bool, alpha: Double) {
        let x0 = left ? 1 : 0, x1 = right ? T - 1 : T
        for i in x0..<x1 {
            b.set(x + i, y, th.ink, alpha)
            for j in 1...4 {
                let stripe = ((x + i) - j) % 6 < 3
                b.set(x + i, y + j, j == 4 ? (stripe ? th.woodDark : mix(th.woodLight, th.woodDark, 0.4)) : stripe ? th.wood : th.woodLight, alpha)
            }
            b.set(x + i, y + 5, th.ink, alpha)
        }
        if left { b.rect(x, y + 1, 1, 4, th.ink, alpha) }
        if right { b.rect(x + T - 1, y + 1, 1, 4, th.ink, alpha) }
        if crumbly {
            for (i, j) in [(9, 1), (10, 1), (11, 2), (9, 2), (10, 3)] { b.set(x + i, y + j, th.ink, alpha) }
        }
    }

    /// candy corn, three of them, points up
    static func candySpikes(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme) {
        let tip = RGB("#fff6e2"), mid = RGB("#ff8a2a"), base = RGB("#ffd23b")
        b.rect(x, y + 14, T, 2, th.earthDark)
        b.rect(x, y + 14, T, 1, th.ink)
        for k in 0..<3 {
            let cx = x + 2 + k * 5
            for j in 0..<8 {
                let half = (j + 1) / 2
                for i in -half...half {
                    let edge = i == -half || i == half
                    let col = edge ? th.ink : j < 3 ? tip : j < 6 ? mid : base
                    b.set(cx + i + 1, y + 6 + j, col)
                }
            }
            b.set(cx + 1, y + 6, th.ink)
            b.set(cx, y + 9, RGB("#ffffff"))
        }
    }

    /// a gingerbread door: an arch of biscuit piped with white icing, gumdrops on top
    static func candyDoor(_ b: PixelBuffer, _ x: Int, _ y: Int, open: Double, t: Double, _ th: Theme) {
        let W = 32, H = 32
        let ginger = RGB("#b06a32"), gingerLight = RGB("#d08a48"), icing = RGB("#fffaf4"), warm = RGB("#ffe6b0")
        for j in 0..<H {
            for i in 0..<W {
                let dx = Double(i) - 15.5, dy = Double(j) - 13
                let d = (dx * dx + dy * dy).squareRoot()
                let inArch = j >= 13 ? (i >= 3 && i <= 28) : d <= 13.5
                let inside = j >= 13 ? (i >= 7 && i <= 24) : d <= 9.5
                if inArch && !inside {
                    // piped icing along the arch's outer and inner edges, little dots between
                    let edge = j >= 13 ? (i == 4 || i == 27 || i == 7 - 1 || i == 25) : (abs(d - 12.5) < 0.7 || abs(d - 10.4) < 0.7)
                    b.set(x + i, y + j, edge ? icing : (i + j) % 4 == 0 ? gingerLight : ginger)
                }
                if inside && j >= 4 { b.set(x + i, y + j, warm) }
            }
        }
        let dw = Int((1 - open) * 18)
        if dw > 0 {
            for j in 4..<H {
                for i in 7..<(7 + dw) {
                    let dx = Double(i) - 15.5, dy = Double(j) - 13
                    if j < 13 && dx * dx + dy * dy > 9.5 * 9.5 { continue }
                    b.set(x + i, y + j, i == 7 + dw - 1 ? th.ink : (j % 6 == 0 ? icing : th.wood))
                }
            }
            if dw > 5 { b.rect(x + 7 + dw - 4, y + 19, 2, 2, RGB("#ffe14a")) }
        }
        // gumdrops on top
        for (gx, col) in [(9, RGB("#ff5a7a")), (15, RGB("#5ad0ff")), (21, RGB("#ffe14a"))] {
            b.sprite([".cc.", "cccc"], ["c": col], x + gx - 1, y)
        }
        b.rect(x + 2, y + H - 1, W - 4, 1, th.ink)
    }

    /// a short conveyor belt
    static func candyMover(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ th: Theme, t: Double) {
        b.rect(x, y, w, 7, RGB("#3a2a3a"))
        b.rect(x, y, w, 1, th.ink); b.rect(x, y + 6, w, 1, th.ink)
        let k = Int(t * 10)
        for i in 1..<(w - 1) where (i + k) % 5 == 0 { b.rect(x + i, y + 1, 1, 2, RGB("#8a7a8a")) }
        b.rect(x + 1, y + 3, w - 2, 1, th.wood)
        for rx in [x + 2, x + w - 5] {
            b.rect(rx, y + 4, 3, 3, RGB("#c8c0cc"))
            b.set(rx + 1, y + 5, th.ink)
        }
    }

    /* ---------- candy: the factory ---------- */

    static func candyBackdrop(_ b: PixelBuffer, _ th: Theme, camY: Int, levelH: Int, clock: Double) {
        let W = b.w, H = b.h
        let shift = Int((Double(camY) * 0.35).rounded())
        let total = Double(Swift.max(levelH, H))
        // the wall: soft candy stripes going up, a little darker towards the top of the climb
        for y in 0..<H {
            let v = Swift.min(1, Swift.max(0, Double(camY + y) / total))
            let base = mix(th.skyTop, th.skyBottom, v)
            let stripe = mix(base, th.far, 0.35)
            let di = y * W * 4
            for x in 0..<W {
                let c = ((x + 4) / 10) % 2 == 0 ? base : stripe
                let i = di + x * 4
                b.data[i] = c.r; b.data[i + 1] = c.g; b.data[i + 2] = c.b; b.data[i + 3] = 255
            }
        }
        // glass tubes running across, sweets sliding along them
        let sweets = [RGB("#ff5a7a"), RGB("#5ad0ff"), RGB("#ffe14a"), RGB("#7ce0b4"), RGB("#b88aff")]
        for n in 0..<6 {
            let ty = n * 190 + 50 - (shift % 1140 + 1140) % 1140
            let yy = ((ty % 1140) + 1140) % 1140 - 80
            if yy < -12 || yy > H + 12 { continue }
            b.rect(0, yy, W, 10, RGB("#ffffff"), 70)
            b.rect(0, yy, W, 1, th.near, 160)
            b.rect(0, yy + 9, W, 1, th.near, 160)
            b.rect(0, yy + 2, W, 1, RGB("#ffffff"), 140)
            let dir = n % 2 == 0 ? 1.0 : -1.0
            let run = Int((clock * 22 * dir).rounded())
            for k in stride(from: -16, to: W + 16, by: 14) {
                let sx = ((k + run) % (W + 28) + (W + 28)) % (W + 28) - 14
                let col = sweets[(k / 14 + n + 50) % sweets.count]
                b.sprite([".cc.", "cccc", "cccc", ".cc."], ["c": col], sx, yy + 3)
                b.set(sx + 1, yy + 3, RGB("#ffffff"))
            }
        }
        // sprinkles drifting down
        let colors = [RGB("#ff5a7a"), RGB("#5ad0ff"), RGB("#ffe14a"), RGB("#7ce0b4"), RGB("#ffffff")]
        for n in 0..<26 {
            let sx = Int(h2(n, 1, 121) * Double(W))
            let fall = (clock * (10 + h2(n, 2, 122) * 10) + h2(n, 3, 123) * 600 + Double(shift)).truncatingRemainder(dividingBy: Double(H + 20))
            let sy = Int(fall) - 10
            let col = colors[n % colors.count]
            if n % 2 == 0 { b.rect(sx, sy, 2, 1, col, 200) } else { b.rect(sx, sy, 1, 2, col, 200) }
        }
        // at the bottom of the level: giant lollipops and gumdrops
        let camBottom = Swift.max(0, levelH - H)
        let foot = H + Int((Double(camBottom - camY) * 0.6).rounded())
        if foot - 120 < H {
            var lx = 10, n = 0
            while lx < W + 20 {
                let stickH = 40 + Int(h2(n, 7, 124) * 36), r = 12 + Int(h2(n, 8, 125) * 8)
                let top = foot - 30 - stickH
                // the stick
                // (either end can be off the picture while you climb: never a range that runs backwards)
                let s0 = Swift.max(0, top)
                for yy in s0..<Swift.max(s0, Swift.min(H, foot - 30)) { b.rect(lx - 1, yy, 3, 1, RGB("#fff8f0")); b.set(lx + 1, yy, th.near) }
                // the swirl
                for j in -r...r {
                    for i in -r...r where i * i + j * j <= r * r {
                        let a = atan2(Double(j), Double(i)), d = (Double(i * i + j * j)).squareRoot()
                        let swirl = Int((a / 6.283 * 4 + d / 4 + clock * 0.3).rounded(.down))
                        let col = d > Double(r) - 1.2 ? th.ink : swirl % 2 == 0 ? sweets[n % sweets.count] : RGB("#fffaf4")
                        b.set(lx + i, top - r + j, col)
                    }
                }
                lx += 2 * r + 18 + Int(h2(n, 9, 126) * 20)
                n += 1
            }
            // the factory floor
            let f0 = Swift.max(0, foot - 30), f1 = Swift.min(H, foot + 200)
            for yy in f0..<Swift.max(f0, f1) {
                let check = ((yy - (foot - 30)) / 6) % 2
                for xx in 0..<W { b.set(xx, yy, ((xx / 6) % 2 == check) ? th.near : mix(th.near, RGB("#ffffff"), 0.35)) }
            }
            if foot - 30 >= 0 && foot - 30 < H { b.rect(0, foot - 30, W, 1, th.ink) }
        }
    }

    /// melted chocolate, rising: a wavy glossy top, bubbles, and dark under it
    static func chocolate(_ b: PixelBuffer, edge: Int, clock: Double) {
        if edge >= b.h + 6 { return }
        let body = RGB("#4a2414"), top = RGB("#7a4224"), gloss = RGB("#b87a4a")
        for x in 0..<b.w {
            let wave = Int((2 * cosLite(Double(x) * 0.18 + clock * 2.2) + cosLite(Double(x) * 0.07 - clock * 1.3)).rounded())
            let surf = edge + wave
            let from = Swift.min(Swift.max(0, surf), b.h)
            for y in from..<b.h { b.set(x, y, y - surf < 3 ? top : body, y - surf < 2 ? 255 : 240) }
            if surf - 1 >= 0 && surf - 1 < b.h { b.set(x, surf - 1, gloss) }
        }
        // bubbles popping on top
        for n in 0..<6 {
            let bx = Int(h2(n, Int(clock * 1.5), 127) * Double(b.w))
            let by = edge + 3 + Int(h2(n, 9, 128) * 10)
            if by > 0 && by < b.h { b.sprite([".g.", "g.g", ".g."], ["g": gloss], bx, by) }
        }
    }
}
