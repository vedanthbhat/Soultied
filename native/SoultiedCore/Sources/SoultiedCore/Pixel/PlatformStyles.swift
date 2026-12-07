import Foundation

/*
 * Each flagship game's own look (Vedanth, 6 Dec: the three games felt like one engine). Tied keeps the classic one
 * (grass, bricks and ? blocks under a sky). The first two looks for the other two games are drawn here, on the same
 * level tiles; since 7 Dec Trap Swap is a candy factory and Trust Fall a stone temple (PlatformLooks.swift), and
 * these two wait for another game:
 *
 *   neon   Trap Swap: a night race in an arcade. Dark panels edged with glowing tubes, ledges that are bars of
 *          light, laser-pink spikes, a striped sun over a neon skyline and a grid floor, and scanlines over it all.
 *          Three of them, a round each: neon (cyan and pink), sunset (orange and red), mint (green and blue).
 *   paper  Trust Fall: a storybook made of paper. Kraft-paper ground under a torn strip of coloured paper, ledges
 *          that are paper strips taped on (so a ledge that's "only painted on" is a story in itself), cardboard boxes
 *          for blocks, folded-paper spikes, cut-paper clouds and hills on a watercolour wash, soft shadows under
 *          everything, ink lines a little uneven, as if drawn by hand. Dawn, dusk and night, for the three stretches.
 *
 * The cached tiles are drawn with full-strength pixels only; anything soft (the glow round a neon tube, the shadow
 * under a paper ledge) goes on in each frame, over the real sky, so it blends properly.
 */

public extension PlatformArt {
    enum Style: Sendable { case classic, neon, paper, temple, candy }

    /* ---------- the looks ---------- */

    static let neon = Theme(
        id: "neon", skyTop: RGB("#06041a"), skyBottom: RGB("#2a0f4e"), far: RGB("#2c1760"), near: RGB("#170c38"),
        cap: RGB("#38f0ff"), capLight: RGB("#d6fdff"), capDark: RGB("#1098c0"),
        earth: RGB("#120c2c"), earthLight: RGB("#2a1f5c"), earthDark: RGB("#08051a"), speck: RGB("#5a46b0"), stone: false,
        brick: RGB("#170e34"), brickLight: RGB("#ff4fd8"), brickDark: RGB("#7a1e86"), mortar: RGB("#0a0620"),
        wood: RGB("#1a1240"), woodLight: RGB("#ff6ad5"), woodDark: RGB("#6c2490"),
        pipe: RGB("#1c1450"), pipeLight: RGB("#38f0ff"), pipeDark: RGB("#0c0a30"),
        water: RGB("#1a3a8a"), waterLight: RGB("#8ad8ff"),
        critter: RGB("#9a5aff"), critterLight: RGB("#d6b4ff"), critterDark: RGB("#4a1a8a"),
        ink: RGB("#04020e"), snow: false, night: true, style: .neon)

    static let neonSunset = Theme(
        id: "neon-sunset", skyTop: RGB("#14041e"), skyBottom: RGB("#5a1440"), far: RGB("#4a1238"), near: RGB("#260a26"),
        cap: RGB("#ffae3b"), capLight: RGB("#fff0c8"), capDark: RGB("#d0661a"),
        earth: RGB("#1e0a22"), earthLight: RGB("#4a1a44"), earthDark: RGB("#0e0412"), speck: RGB("#a03a6a"), stone: false,
        brick: RGB("#22081e"), brickLight: RGB("#ffd23b"), brickDark: RGB("#8a4a10"), mortar: RGB("#100410"),
        wood: RGB("#2a0c28"), woodLight: RGB("#ff4f6d"), woodDark: RGB("#8a1a3a"),
        pipe: RGB("#2a0c30"), pipeLight: RGB("#ffae3b"), pipeDark: RGB("#120414"),
        water: RGB("#3a1a6a"), waterLight: RGB("#ffb0d0"),
        critter: RGB("#ff7a3b"), critterLight: RGB("#ffc89a"), critterDark: RGB("#8a2a10"),
        ink: RGB("#08020a"), snow: false, night: true, style: .neon)

    static let neonMint = Theme(
        id: "neon-mint", skyTop: RGB("#02100f"), skyBottom: RGB("#08363a"), far: RGB("#0c3a44"), near: RGB("#05202a"),
        cap: RGB("#5dffb0"), capLight: RGB("#e0fff0"), capDark: RGB("#1aa070"),
        earth: RGB("#06161c"), earthLight: RGB("#12404a"), earthDark: RGB("#020a0e"), speck: RGB("#2a8a8a"), stone: false,
        brick: RGB("#081a22"), brickLight: RGB("#b4ff4f"), brickDark: RGB("#3a7a1a"), mortar: RGB("#040c10"),
        wood: RGB("#0a1e2a"), woodLight: RGB("#4fd0ff"), woodDark: RGB("#1a5a8a"),
        pipe: RGB("#0a2030"), pipeLight: RGB("#5dffb0"), pipeDark: RGB("#041018"),
        water: RGB("#0a4a5a"), waterLight: RGB("#a0ffe8"),
        critter: RGB("#3bd0ff"), critterLight: RGB("#b4f0ff"), critterDark: RGB("#0a5a8a"),
        ink: RGB("#010608"), snow: false, night: true, style: .neon)

    static let paperDawn = Theme(
        id: "paper-dawn", skyTop: RGB("#f7ead6"), skyBottom: RGB("#f4cdb8"), far: RGB("#eab7a2"), near: RGB("#d99884"),
        cap: RGB("#93bb7c"), capLight: RGB("#bcdaa6"), capDark: RGB("#6a945a"),
        earth: RGB("#e3c9a4"), earthLight: RGB("#f3e2c6"), earthDark: RGB("#c4a27a"), speck: RGB("#b08c62"), stone: false,
        brick: RGB("#d4a06a"), brickLight: RGB("#ecc493"), brickDark: RGB("#a8764a"), mortar: RGB("#8a5c34"),
        wood: RGB("#fbf5ea"), woodLight: RGB("#ffffff"), woodDark: RGB("#dccdb4"),
        pipe: RGB("#9ec3d6"), pipeLight: RGB("#cfe5f0"), pipeDark: RGB("#6a96ac"),
        water: RGB("#7fb2d9"), waterLight: RGB("#d8ecf8"),
        critter: RGB("#e8897a"), critterLight: RGB("#f6bcae"), critterDark: RGB("#a85448"),
        ink: RGB("#5a3a2e"), snow: false, night: false, style: .paper)

    static let paperDusk = Theme(
        id: "paper-dusk", skyTop: RGB("#eadcf0"), skyBottom: RGB("#f3c6d4"), far: RGB("#cfaedc"), near: RGB("#b08cc6"),
        cap: RGB("#d98ab8"), capLight: RGB("#f2b8d6"), capDark: RGB("#a85a8a"),
        earth: RGB("#dcc6ae"), earthLight: RGB("#efe0cc"), earthDark: RGB("#b89c80"), speck: RGB("#a48468"), stone: false,
        brick: RGB("#c99a72"), brickLight: RGB("#e2bc94"), brickDark: RGB("#9a6c4a"), mortar: RGB("#7a5236"),
        wood: RGB("#fbf6ee"), woodLight: RGB("#ffffff"), woodDark: RGB("#dccfbe"),
        pipe: RGB("#a9b8e0"), pipeLight: RGB("#d4dcf4"), pipeDark: RGB("#7684b4"),
        water: RGB("#8a9ad8"), waterLight: RGB("#dce2f8"),
        critter: RGB("#8ab0e0"), critterLight: RGB("#c4dcf6"), critterDark: RGB("#4a6aa0"),
        ink: RGB("#4e2e48"), snow: false, night: false, style: .paper)

    static let paperNight = Theme(
        id: "paper-night", skyTop: RGB("#262c4c"), skyBottom: RGB("#3e4674"), far: RGB("#323a66"), near: RGB("#272d52"),
        cap: RGB("#e9d9b2"), capLight: RGB("#fbf0d4"), capDark: RGB("#bca880"),
        earth: RGB("#c9b394"), earthLight: RGB("#dfcbae"), earthDark: RGB("#a48c6c"), speck: RGB("#8a7456"), stone: false,
        brick: RGB("#b88a62"), brickLight: RGB("#d2a87e"), brickDark: RGB("#8a6042"), mortar: RGB("#6a4630"),
        wood: RGB("#f2ead8"), woodLight: RGB("#fffaf0"), woodDark: RGB("#cbbfa6"),
        pipe: RGB("#8a96c8"), pipeLight: RGB("#b8c2e8"), pipeDark: RGB("#5a6494"),
        water: RGB("#4a5aa0"), waterLight: RGB("#b8c4f0"),
        critter: RGB("#f0c860"), critterLight: RGB("#fae6a8"), critterDark: RGB("#a07c28"),
        ink: RGB("#1c1a30"), snow: false, night: true, style: .paper)

    /// Trap Swap's look for a round: the candy factory, strawberry, mint, then caramel
    static func trapTheme(_ round: Int) -> Theme { [candyStrawberry, candyMint, candyCaramel][((round % 3) + 3) % 3] }
    /// Trust Fall's look for a level: the stone temple, mossy (1–4), ember (5–7), then tide (8–10)
    static func trustTheme(_ level: Int) -> Theme { level < 4 ? templeMoss : level < 7 ? templeEmber : templeTide }

    /* ---------- neon: the tiles ---------- */

    static func neonGround(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, _ c: Int, _ r: Int) {
        let x = c * T, y = r * T
        let up = !isGround(L, c, r - 1), down = !isGround(L, c, r + 1)
        let left = !isGround(L, c - 1, r), right = !isGround(L, c + 1, r)
        for j in 0..<T {
            for i in 0..<T {
                var col = th.earth
                // a panel grid, faint, and the odd lit fleck
                if (x + i) % 8 == 0 || (y + j) % 8 == 0 { col = mix(th.earth, th.earthLight, 0.45) }
                if h2(x + i, y + j, 21) > 0.988 { col = th.speck }
                b.set(x + i, y + j, col)
            }
        }
        if up {
            b.rect(x, y, T, 1, th.capLight)
            b.rect(x, y + 1, T, 1, th.cap)
            b.rect(x, y + 2, T, 1, mix(th.cap, th.earth, 0.65))
        }
        if left {
            b.rect(x, y, 1, T, th.capDark)
            if up { b.set(x, y, th.cap) }
        }
        if right {
            b.rect(x + T - 1, y, 1, T, th.capDark)
            if up { b.set(x + T - 1, y, th.cap) }
        }
        if down { b.rect(x, y + T - 1, T, 1, th.earthDark) }
    }

    static func neonBrick(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, top: Bool) {
        b.rect(x, y, T, T, th.brick)
        // a glowing outline, inset, with soft corners
        let edge = th.brickLight
        b.rect(x + 2, y + 1, T - 4, 1, edge); b.rect(x + 2, y + T - 2, T - 4, 1, edge)
        b.rect(x + 1, y + 2, 1, T - 4, edge); b.rect(x + T - 2, y + 2, 1, T - 4, edge)
        // a diamond in the middle
        for j in 0..<5 {
            let half = 2 - abs(j - 2)
            for i in -half...half { b.set(x + 8 + i, y + 6 + j, i == -half || i == half ? th.brickDark : mix(edge, th.brick, 0.55)) }
        }
        b.rect(x, y + T - 1, T, 1, th.ink)
        if top { b.rect(x, y, T, 1, th.ink) }
    }

    static func neonPipe(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, _ c: Int, _ r: Int) {
        let x = c * T, y = r * T
        let leftEnd = L.at(c - 1, r) != Platform.pipe, rightEnd = L.at(c + 1, r) != Platform.pipe
        let lip = L.at(c, r - 1) != Platform.pipe
        let x0 = leftEnd ? 2 : 0, x1 = rightEnd ? T - 2 : T
        b.rect(x + x0, y, x1 - x0, T, th.pipe)
        if leftEnd { b.rect(x + x0, y, 1, T, th.pipeLight); b.rect(x + x0 + 2, y, 1, T, mix(th.pipeLight, th.pipe, 0.6)) }
        if rightEnd { b.rect(x + x1 - 1, y, 1, T, th.pipeLight) }
        if lip {
            b.rect(x, y, T, 6, th.pipeDark)
            b.rect(x, y, T, 1, th.pipeLight); b.rect(x, y + 5, T, 1, th.pipeLight)
            if leftEnd { b.rect(x, y, 1, 6, th.pipeLight) }
            if rightEnd { b.rect(x + T - 1, y, 1, 6, th.pipeLight) }
        }
    }

    /// a bar of light you can jump up through
    static func neonLedge(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, left: Bool, right: Bool, crumbly: Bool, alpha: Double) {
        let x0 = left ? 1 : 0, x1 = right ? T - 1 : T
        for i in x0..<x1 {
            // (a cracked one flickers: bits of its tube out)
            let out = crumbly && h2(x + i, y, 31) > 0.62
            b.set(x + i, y, out ? th.woodDark : mix(th.woodLight, RGB("#ffffff"), 0.45), alpha)
            b.set(x + i, y + 1, out ? th.wood : th.woodLight, alpha)
            b.set(x + i, y + 2, th.wood, alpha)
            b.set(x + i, y + 3, th.wood, alpha)
            b.set(x + i, y + 4, th.woodDark, alpha)
        }
        if left { b.rect(x, y + 1, 1, 3, th.woodLight, alpha); b.rect(x + 2, y + 5, 2, 2, th.woodDark, alpha) }
        if right { b.rect(x + T - 1, y + 1, 1, 3, th.woodLight, alpha); b.rect(x + T - 4, y + 5, 2, 2, th.woodDark, alpha) }
    }

    static func neonSpikes(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme) {
        let hot = th.woodLight
        b.rect(x, y + 13, T, 3, th.ink)
        b.rect(x, y + 13, T, 1, hot)
        for k in 0..<3 {
            let cx = x + 2 + k * 5
            for j in 0..<6 {
                let half = (j + 1) / 2
                for i in -half...half {
                    let edge = i == -half || i == half
                    b.set(cx + i + 1, y + 7 + j, edge ? hot : mix(hot, th.ink, 0.6))
                }
            }
            b.set(cx + 1, y + 6, RGB("#ffffff"))
        }
    }

    /// a ? block in an arcade: a dark panel with a glowing edge and a glowing ?
    static func neonBlock(_ b: PixelBuffer, _ x: Int, _ y: Int, kind: UInt8, empty: Bool, t: Double, _ th: Theme) {
        let glow = kind == Platform.starBlock ? th.brickLight : RGB("#ffd23b")
        let pulse = 0.75 + 0.25 * cosLite(t * 5)
        let edge = empty ? mix(glow, th.brick, 0.75) : mix(th.brick, glow, pulse)
        b.rect(x, y, T, T, th.ink)
        b.rect(x + 1, y + 1, T - 2, T - 2, th.brick)
        b.rect(x + 1, y + 1, T - 2, 1, edge); b.rect(x + 1, y + T - 2, T - 2, 1, edge)
        b.rect(x + 1, y + 1, 1, T - 2, edge); b.rect(x + T - 2, y + 1, 1, T - 2, edge)
        if empty { return }
        if kind == Platform.starBlock {
            b.sprite(["...w...", "...w...", "wwwwwww", ".wwwww.", "..www..", ".ww.ww.", ".w...w."], ["w": edge], x + 5, y + 4)
        } else {
            b.sprite([".wwww.", "ww..ww", "....ww", "...ww.", "..ww..", "......", "..ww.."], ["w": edge], x + 5, y + 4)
        }
    }

    /// the way out: an arch drawn in light, lit inside
    static func neonDoor(_ b: PixelBuffer, _ x: Int, _ y: Int, open: Double, t: Double, _ th: Theme) {
        let W = 32, H = 32
        let pulse = 0.8 + 0.2 * cosLite(t * 3)
        for j in 0..<H {
            for i in 0..<W {
                let dx = Double(i) - 15.5, dy = Double(j) - 12
                let inArch = j >= 12 ? (i >= 3 && i <= 28) : (dx * dx + dy * dy <= 13.5 * 13.5)
                let inside = j >= 12 ? (i >= 6 && i <= 25) : (dx * dx + dy * dy <= 10.5 * 10.5)
                let rim = j >= 12 ? (i == 3 || i == 28) : abs((dx * dx + dy * dy).squareRoot() - 13.5) < 0.8
                let innerRim = j >= 12 ? (i == 6 || i == 25) : abs((dx * dx + dy * dy).squareRoot() - 10.5) < 0.8
                if inArch && !inside { b.set(x + i, y + j, rim ? th.cap : innerRim ? mix(th.cap, th.earth, 1 - pulse) : th.earth) }
                if inside && j >= 2 {
                    let k = Double(j) / Double(H)
                    b.set(x + i, y + j, mix(mix(th.capLight, th.woodLight, k), th.ink, 0.15))
                }
            }
        }
        // the door, swinging in: a dark slab with a seam of light
        let dw = Int((1 - open) * 20)
        if dw > 0 {
            for j in 2..<H {
                for i in 6..<(6 + dw) {
                    let dx = Double(i) - 15.5, dy = Double(j) - 12
                    if j < 12 && dx * dx + dy * dy > 10.5 * 10.5 { continue }
                    b.set(x + i, y + j, i == 6 + dw - 1 ? th.cap : th.wood)
                }
            }
            if dw > 6 { b.rect(x + 6 + dw - 4, y + 19, 2, 2, th.woodLight) }
        }
        b.rect(x + 2, y + H - 2, W - 4, 2, th.ink)
        b.rect(x + 2, y + H - 2, W - 4, 1, th.cap)
    }

    static func neonMover(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ th: Theme, t: Double) {
        b.rect(x, y, w, 7, th.wood)
        b.rect(x, y, w, 1, th.woodLight)
        b.rect(x, y + 6, w, 1, th.woodLight)
        b.rect(x, y, 1, 7, th.woodLight)
        b.rect(x + w - 1, y, 1, 7, th.woodLight)
        // running lights
        let k = Int(t * 8)
        for i in stride(from: 3, to: w - 2, by: 4) { b.rect(x + i, y + 3, 2, 1, (i / 4 + k) % 3 == 0 ? th.cap : th.woodDark) }
    }

    /* ---------- neon: the sky ---------- */

    static func neonBackdrop(_ b: PixelBuffer, _ th: Theme, camY: Int, levelH: Int, clock: Double) {
        let W = b.w, H = b.h
        // the sky, darkest at the top of the climb (where it's highest), in dithered bands
        let total = Double(Swift.max(levelH, H))
        for y in 0..<H {
            let v = Swift.min(1, Swift.max(0, Double(camY + y) / total)) * 12
            let lo = v.rounded(.down), frac = v - lo
            let c0 = mix(th.skyTop, th.skyBottom, lo / 12), c1 = mix(th.skyTop, th.skyBottom, Swift.min(1, (lo + 1) / 12))
            for x in 0..<W {
                let c = frac > BAYER4[y & 3][x & 3] ? c1 : c0
                let i = (y * W + x) * 4
                b.data[i] = c.r; b.data[i + 1] = c.g; b.data[i + 2] = c.b; b.data[i + 3] = 255
            }
        }
        stars(b, camY: camY, clock: clock)
        // slow bands of light across the sky (an aurora), a little way apart going up
        let shift = Int((Double(camY) * 0.2).rounded())
        for n in 0..<3 {
            let base = ((Int(h2(n, 7, 41) * 360) - shift) % 360 + 360) % 360
            if base > H + 20 { continue }
            for x in 0..<W {
                let yy = base + Int((6 * cosLite(Double(x) * 0.05 + clock * 0.4 + Double(n) * 2)).rounded())
                for j in 0..<3 { b.set(x, yy + j, j == 1 ? th.cap : th.capDark, j == 1 ? 46 : 22) }
            }
        }
        // at the bottom of the level: a striped sun going down behind a skyline, and a grid floor
        let camBottom = Swift.max(0, levelH - H)
        let foot = H + Int((Double(camBottom - camY) * 0.7).rounded())
        if foot - 120 < H {
            let sunY = foot - 56, sunR = 30, cx = W / 2
            for j in -sunR...sunR {
                let yy = sunY + j
                if yy < 0 || yy >= H { continue }
                // stripes cut out of its lower half, wider towards the bottom
                if j > 2 && (j % 6) < 1 + j / 9 { continue }
                let half = Int(Double(sunR * sunR - j * j).squareRoot())
                let col = mix(RGB("#ffd36b"), th.woodLight, Double(j + sunR) / Double(2 * sunR))
                for i in -half...half { b.set(cx + i, yy, col) }
            }
            // the skyline: blocks of buildings with lit windows
            var x = -4, n = 0
            while x < W {
                let w = 12 + Int(h2(n, 3, 43) * 16), hgt = 14 + Int(h2(n, 4, 44) * 34)
                let top = foot - 40 - hgt
                let y0 = Swift.max(0, top), y1 = Swift.min(H, foot - 40)
                for yy in y0..<Swift.max(y0, y1) {
                    for i in 0..<w {
                        let lit = (yy - top) % 5 == 2 && i % 4 == 1 && h2(n, (yy - top) / 5 * 7 + i, 45) > 0.55
                        b.set(x + i, yy, lit ? mix(th.cap, th.near, 0.35) : i == 0 || yy == top ? mix(th.near, th.cap, 0.25) : th.near)
                    }
                }
                x += w + 1
                n += 1
            }
            // the grid floor
            let floorTop = foot - 40
            let f0 = Swift.max(0, floorTop), f1 = Swift.min(H, foot + 200)
            for yy in f0..<Swift.max(f0, f1) {
                let d = Double(yy - floorTop)
                for xx in 0..<W { b.set(xx, yy, th.ink) }
                // lines across, closer together towards the horizon
                let k = (d * d * 0.02 + clock * 6).truncatingRemainder(dividingBy: 8)
                if k < 1 { for xx in 0..<W { b.set(xx, yy, th.cap, 150) } }
                // lines going off to the middle of the horizon
                for n in -8...8 {
                    let xx = cx + Int(Double(n) * (6 + d * 1.6))
                    b.set(xx, yy, th.woodLight, 170)
                }
                if yy == floorTop { for xx in 0..<W { b.set(xx, yy, th.capLight) } }
            }
        }
    }

    /// the glow round the tubes, over the sky, a little brighter and dimmer as they hum
    static func neonGlows(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, camY: Int, over: [Int: UInt8], clock: Double) {
        let hum = 0.85 + 0.15 * cosLite(clock * 7)
        let r0 = Swift.max(0, camY / T - 1), r1 = Swift.min(L.height - 1, (camY + b.h) / T + 1)
        if r0 > r1 { return }
        for r in r0...r1 {
            for c in 0..<L.cols {
                let t = over[Platform.tileKey(c, r)] ?? L.at(c, r)
                let x = c * T, y = r * T - camY
                let above = over[Platform.tileKey(c, r - 1)] ?? L.at(c, r - 1)
                switch t {
                case Platform.ground where above != Platform.ground:
                    for (j, a) in [(1, 120.0), (2, 60.0), (3, 26.0)] { b.rect(x, y - j, T, 1, th.cap, a * hum) }
                case Platform.ledge, Platform.fakeLedge, Platform.dropAway:
                    for (j, a) in [(1, 110.0), (2, 50.0)] { b.rect(x, y - j, T, 1, th.woodLight, a * hum) }
                    b.rect(x, y + 5, T, 1, th.woodLight, 50 * hum)
                case Platform.bricks, Platform.coinBlock, Platform.starBlock:
                    if !Platform.solid(above) { b.rect(x + 1, y - 1, T - 2, 1, th.brickLight, 60 * hum) }
                case Platform.spikes:
                    b.rect(x, y + 5, T, 1, th.woodLight, 50 * hum)
                default: break
                }
            }
        }
    }

    /// scanlines, the arcade screen's
    static func scanlines(_ b: PixelBuffer) {
        for y in stride(from: 2, to: b.h, by: 3) {
            var i = y * b.w * 4
            for _ in 0..<b.w {
                b.data[i] = UInt8(Int(b.data[i]) * 7 / 8)
                b.data[i + 1] = UInt8(Int(b.data[i + 1]) * 7 / 8)
                b.data[i + 2] = UInt8(Int(b.data[i + 2]) * 7 / 8)
                i += 4
            }
        }
    }

    /* ---------- paper: the tiles ---------- */

    /// a pixel made see-through again
    @inline(__always) static func clear(_ b: PixelBuffer, _ x: Int, _ y: Int) {
        if x < 0 || y < 0 || x >= b.w || y >= b.h { return }
        let i = (y * b.w + x) * 4
        b.data[i] = 0; b.data[i + 1] = 0; b.data[i + 2] = 0; b.data[i + 3] = 0
    }

    /// an ink line pixel, now and then missed out, as if drawn by hand
    @inline(__always) static func inked(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme) {
        if h2(x, y, 51) > 0.92 { return }
        b.set(x, y, th.ink)
    }

    static func paperGround(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, _ c: Int, _ r: Int) {
        let x = c * T, y = r * T
        let up = !isGround(L, c, r - 1), down = !isGround(L, c, r + 1)
        let left = !isGround(L, c - 1, r), right = !isGround(L, c + 1, r)
        // kraft paper: fibres and flecks
        for j in 0..<T {
            for i in 0..<T {
                var col = th.earth
                let n = h2(x + i, y + j, 52)
                if n < 0.06 { col = th.earthDark } else if n > 0.95 { col = th.earthLight }
                if h2((x + i) / 4, y + j, 53) > 0.93 { col = mix(th.earth, th.speck, 0.35) }
                b.set(x + i, y + j, col)
            }
        }
        // a strip of coloured paper over the top, torn along its upper edge (the tear lets the sky through)
        if up {
            for i in 0..<T {
                let tear = Int((h2((x + i) / 2, y, 54) * 2.4).rounded(.down))
                let depth = 5 - tear / 2
                for j in 0..<tear { clear(b, x + i, y + j) }
                for j in tear..<(tear + depth) { b.set(x + i, y + j, j == tear ? th.capLight : th.cap) }
                b.set(x + i, y + tear + depth, th.capDark)
            }
        }
        if left { for j in 0..<T { inked(b, x, y + j, th) } }
        if right { for j in 0..<T { inked(b, x + T - 1, y + j, th) } }
        if down { for i in 0..<T { inked(b, x + i, y + T - 1, th) } }
    }

    /// a cardboard box, taped shut
    static func paperBrick(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, top: Bool) {
        b.rect(x, y, T, T, th.brick)
        b.rect(x + 1, y + 1, T - 2, 1, th.brickLight)
        // the flaps
        b.rect(x + 1, y + 5, T - 2, 1, th.brickDark)
        b.rect(x + 8, y + 1, 1, 4, th.brickDark)
        // the tape across them
        b.rect(x + 6, y, 5, 7, mix(RGB("#f6e7a8"), th.brick, 0.35))
        b.rect(x + 6, y + 6, 5, 1, mix(RGB("#f6e7a8"), th.brickDark, 0.5))
        for i in 0..<T { inked(b, x + i, y + T - 1, th); if top { inked(b, x + i, y, th) } }
        for j in 0..<T { inked(b, x, y + j, th); inked(b, x + T - 1, y + j, th) }
    }

    static func paperPipe(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, _ c: Int, _ r: Int) {
        let x = c * T, y = r * T
        let leftEnd = L.at(c - 1, r) != Platform.pipe, rightEnd = L.at(c + 1, r) != Platform.pipe
        let lip = L.at(c, r - 1) != Platform.pipe
        let x0 = leftEnd ? 2 : 0, x1 = rightEnd ? T - 2 : T
        for i in x0..<x1 { b.rect(x + i, y, 1, T, (i / 3) % 2 == 0 ? th.pipe : th.pipeLight) }
        if leftEnd { for j in 0..<T { inked(b, x + x0, y + j, th) } }
        if rightEnd { for j in 0..<T { inked(b, x + x1 - 1, y + j, th) } }
        if lip {
            b.rect(x, y, T, 6, th.pipeLight)
            b.rect(x, y + 4, T, 2, th.pipeDark)
            for i in 0..<T { inked(b, x + i, y, th); inked(b, x + i, y + 5, th) }
        }
    }

    /// a strip of paper, taped on at its ends (a cracked one is torn part way through)
    static func paperLedge(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, left: Bool, right: Bool, crumbly: Bool, alpha: Double) {
        let x0 = left ? 1 : 0, x1 = right ? T - 1 : T
        for i in x0..<x1 {
            let n = h2(x + i, y, 55)
            if h2(x + i, y, 51) <= 0.92 { b.set(x + i, y, th.ink, alpha) }
            b.set(x + i, y + 1, n > 0.9 ? th.woodDark : th.woodLight, alpha)
            b.set(x + i, y + 2, th.wood, alpha)
            b.set(x + i, y + 3, n < 0.1 ? th.woodDark : th.wood, alpha)
            b.set(x + i, y + 4, th.woodDark, alpha)
            if h2(x + i, y + 5, 51) <= 0.92 { b.set(x + i, y + 5, th.ink, alpha) }
        }
        if crumbly {
            // a tear: a zigzag gap through the middle, and a crease
            for (i, j) in [(7, 1), (8, 2), (7, 3), (8, 4)] { b.set(x + i, y + j, th.ink, alpha) }
            b.rect(x + 4, y + 2, 2, 1, th.woodDark, alpha); b.rect(x + 11, y + 3, 2, 1, th.woodDark, alpha)
        }
        // washi tape where it's stuck on
        let tape = th.capLight, tapeDark = th.cap
        if left {
            b.rect(x, y + 1, 1, 4, th.ink, alpha)
            for j in 0..<7 { for i in 0..<4 { b.set(x + 1 + i, y - 1 + j, (i + j) % 3 == 0 ? tapeDark : tape, alpha) } }
        }
        if right {
            b.rect(x + T - 1, y + 1, 1, 4, th.ink, alpha)
            for j in 0..<7 { for i in 0..<4 { b.set(x + T - 5 + i, y - 1 + j, (i + j) % 3 == 0 ? tapeDark : tape, alpha) } }
        }
    }

    /// folded paper spikes
    static func paperSpikes(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme) {
        b.rect(x, y + 13, T, 3, th.earth)
        for i in 0..<T { inked(b, x + i, y + 13, th) }
        for k in 0..<3 {
            let cx = x + 2 + k * 5
            for j in 0..<7 {
                let half = (j + 1) / 2
                for i in -half...half {
                    let edge = i == -half || i == half
                    b.set(cx + i + 1, y + 6 + j, edge ? th.ink : i < 0 ? th.woodLight : th.woodDark)
                }
            }
        }
    }

    /// a storybook door: a paper arch, a cardboard door, a round knob
    static func paperDoor(_ b: PixelBuffer, _ x: Int, _ y: Int, open: Double, t: Double, _ th: Theme) {
        let W = 32, H = 32
        let warm = RGB("#ffe6a0"), warmDeep = RGB("#f7c36a")
        for j in 0..<H {
            for i in 0..<W {
                let dx = Double(i) - 15.5, dy = Double(j) - 12
                let d = (dx * dx + dy * dy).squareRoot()
                let inArch = j >= 12 ? (i >= 3 && i <= 28) : d <= 13.5
                let inside = j >= 12 ? (i >= 6 && i <= 25) : d <= 10.5
                let outerLine = j >= 12 ? (i == 3 || i == 28) : abs(d - 13.5) < 0.75
                let innerLine = j >= 12 ? (i == 6 || i == 25) : abs(d - 10.5) < 0.75
                if inArch && !inside { b.set(x + i, y + j, outerLine || innerLine ? th.ink : th.capLight) }
                if inside && j >= 2 { b.set(x + i, y + j, j > 24 ? warmDeep : warm) }
            }
        }
        let dw = Int((1 - open) * 20)
        if dw > 0 {
            for j in 2..<H {
                for i in 6..<(6 + dw) {
                    let dx = Double(i) - 15.5, dy = Double(j) - 12
                    if j < 12 && dx * dx + dy * dy > 10.5 * 10.5 { continue }
                    let seam = i == 6 + dw - 1 || (i - 6) % 5 == 4
                    b.set(x + i, y + j, seam ? th.brickDark : th.brick)
                }
            }
            if dw > 6 { b.rect(x + 6 + dw - 4, y + 18, 3, 3, th.capDark); b.set(x + 6 + dw - 4, y + 18, th.capLight) }
        }
        for i in 2..<(W - 2) { inked(b, x + i, y + H - 1, th) }
    }

    static func paperMover(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ th: Theme) {
        b.rect(x, y, w, 6, th.wood)
        b.rect(x, y + 4, w, 1, th.woodDark)
        for i in 0..<w { inked(b, x + i, y, th); inked(b, x + i, y + 5, th) }
        b.rect(x, y, 1, 6, th.ink); b.rect(x + w - 1, y, 1, 6, th.ink)
        // the string it hangs from, up out of sight
        b.rect(x + w / 2, y - 6, 1, 6, th.ink)
    }

    /* ---------- paper: the sky ---------- */

    /// the paper backdrop, drawn once per look: a watercolour wash on paper, cut-paper clouds (and, at night, star
    /// stickers and a paper moon), 400 pixels tall and repeating as you climb
    private static var paperSkies: [String: PixelBuffer] = [:]
    static let paperSkyH = 400

    static func paperSky(_ th: Theme, width W: Int) -> PixelBuffer {
        let key = "\(th.id)|\(W)"
        if let s = paperSkies[key] { return s }
        let H = paperSkyH
        let s = PixelBuffer(W, H)
        // the wash: soft blotches of the sky's two colours, on paper grain
        func blot(_ x: Int, _ y: Int) -> Double {
            // value noise on a coarse grid, wrapped top to bottom so the sky repeats
            let cx = Double(x) / 28, cy = Double(y) / 28
            let x0 = Int(cx), y0 = Int(cy), fx = cx - Double(x0), fy = cy - Double(y0)
            let rows = H / 28 + 1
            func v(_ a: Int, _ b: Int) -> Double { h2(a, ((b % rows) + rows) % rows, 61) }
            let sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy)
            let top = v(x0, y0) + (v(x0 + 1, y0) - v(x0, y0)) * sx
            let bot = v(x0, y0 + 1) + (v(x0 + 1, y0 + 1) - v(x0, y0 + 1)) * sx
            return top + (bot - top) * sy
        }
        for y in 0..<H {
            for x in 0..<W {
                let k = blot(x, y)
                var c = mix(th.skyTop, th.skyBottom, k)
                // the paper's own grain
                let g = h2(x, y, 62)
                if g > 0.93 { c = mix(c, RGB("#ffffff"), th.night ? 0.06 : 0.18) } else if g < 0.05 { c = mix(c, th.ink, 0.06) }
                // the darker rim a wash leaves where it dried
                if abs(k - 0.62) < 0.012 { c = mix(c, th.far, 0.35) }
                let i = (y * W + x) * 4
                s.data[i] = c.r; s.data[i + 1] = c.g; s.data[i + 2] = c.b; s.data[i + 3] = 255
            }
        }
        if th.night {
            // star stickers and a paper moon
            for n in 0..<14 {
                let x = Int(h2(n, 1, 63) * Double(W - 8)) + 4, y = Int(h2(n, 2, 64) * Double(H - 8)) + 4
                s.sprite(["..k..", ".kyk.", "kyyyk", ".kyk.", "k...k"], ["k": th.ink, "y": RGB("#f6d77a")], x - 2, y - 2)
            }
            for j in -10...10 {
                for i in -10...10 where i * i + j * j <= 100 { s.set(40 + i + 2, 60 + j + 2, mix(th.skyTop, th.ink, 0.4)) }
            }
            for j in -10...10 {
                for i in -10...10 where i * i + j * j <= 100 { s.set(40 + i, 60 + j, i * i + j * j > 81 ? th.ink : RGB("#f7efd8")) }
            }
        } else {
            // cut-paper clouds, each with its shadow
            for n in 0..<5 {
                let w = 30 + Int(h2(n, 3, 65) * 30)
                let cx = Int(h2(n, 4, 66) * Double(W - w)), cy = 30 + Int(h2(n, 5, 67) * Double(H - 60))
                cloud(s, cx + 2, cy + 2, w: w, white: mix(th.skyBottom, th.ink, 0.18), shade: mix(th.skyBottom, th.ink, 0.18), seed: n * 5 + 3)
                cloud(s, cx, cy, w: w, white: RGB("#fffaf2"), shade: RGB("#f4ead8"), seed: n * 5 + 3)
            }
        }
        if paperSkies.count > 12 { paperSkies.removeAll() }
        paperSkies[key] = s
        return s
    }

    static func paperBackdrop(_ b: PixelBuffer, _ th: Theme, camY: Int, levelH: Int, clock: Double) {
        let W = b.w, H = b.h
        let sky = paperSky(th, width: W)
        let shift = Int((Double(camY) * 0.25).rounded())
        for y in 0..<H {
            let sy = ((y + shift) % paperSkyH + paperSkyH) % paperSkyH
            let si = sy * W * 4, di = y * W * 4
            for k in 0..<(W * 4) { b.data[di + k] = sky.data[si + k] }
        }
        // cut-paper hills at the bottom of the level, two layers, each with a shadow and an ink edge
        let camBottom = Swift.max(0, levelH - H)
        for (k, base, hgt, seed, col) in [(0.35, 40, 46, 71, th.far), (0.55, 8, 30, 72, th.near)] {
            let foot = H + base + Int((Double(camBottom - camY) * k).rounded())
            if foot - hgt > H { continue }
            for x in 0..<W {
                var top = 0.0
                for n in 0..<3 {
                    let cx = Double(W) * h2(n, seed, 1), r = Double(hgt) * (0.6 + 0.5 * h2(n, seed, 2))
                    let dx = Double(x) - cx
                    if abs(dx) < r * 1.6 { top = Swift.max(top, r * (1 - (dx * dx) / (r * r * 2.56))) }
                }
                let ytop = foot - Int(top) - base
                if ytop >= H { continue }
                for y in Swift.max(0, ytop - 2)..<H {
                    if y < ytop { b.set(x, y, th.ink, 40); continue }
                    b.set(x, y, y == ytop ? th.ink : col)
                }
            }
        }
    }

    /// the soft shadows paper casts: under and to the right of the ground, the boxes and the ledges
    static func paperShadows(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, camY: Int, over: [Int: UInt8]) {
        let r0 = Swift.max(0, camY / T - 1), r1 = Swift.min(L.height - 1, (camY + b.h) / T + 1)
        if r0 > r1 { return }
        let shade = mix(th.skyBottom, th.ink, 0.5)
        for r in r0...r1 {
            for c in 0..<L.cols {
                let t = over[Platform.tileKey(c, r)] ?? L.at(c, r)
                let x = c * T + 3, y = r * T - camY + 3
                switch t {
                case Platform.ground, Platform.bricks, Platform.pipe, Platform.coinBlock, Platform.starBlock: b.rect(x, y, T, T, shade, 55)
                case Platform.ledge, Platform.fakeLedge, Platform.dropAway: b.rect(x, y + 1, T, 5, shade, 55)
                default: break
                }
            }
        }
    }

    /// a soft darkening round the edges, like the corners of an old page
    static func paperVignette(_ b: PixelBuffer, _ th: Theme) {
        for x in 0..<6 {
            let a = Double(6 - x) * 7
            for y in 0..<b.h { b.set(x, y, th.ink, a); b.set(b.w - 1 - x, y, th.ink, a) }
        }
    }
}
