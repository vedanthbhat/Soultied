import Foundation

/*
 * The climbing games' look (Tied, and the games after it), drawn from code at two pixels to a unit, so a tile is
 * 16 × 16: grass-topped ground and stone, bricks, ? blocks, pipes, ledges, springs, coins, stars, critters, the
 * water, the door, and the two of you as little versions of your own characters (your own head and hair, from the
 * room's drawing, on a small running body). Three looks: a garden by day, a castle at dusk, rooftops in the snow.
 *
 * Plain Swift, so it builds (and draws pictures to check) on Linux too.
 */

public enum PlatformArt {
    /// art pixels to a unit, and to a tile
    public static let S = 2
    public static let T = 16

    /* ---------- the three looks ---------- */

    public struct Theme: Sendable {
        public let id: String
        public let skyTop: RGB, skyBottom: RGB
        public let far: RGB, near: RGB
        /// ground: its cap (grass, moss or snow), the earth or stone under it
        public let cap: RGB, capLight: RGB, capDark: RGB
        public let earth: RGB, earthLight: RGB, earthDark: RGB, speck: RGB
        public let stone: Bool
        public let brick: RGB, brickLight: RGB, brickDark: RGB, mortar: RGB
        public let wood: RGB, woodLight: RGB, woodDark: RGB
        public let pipe: RGB, pipeLight: RGB, pipeDark: RGB
        public let water: RGB, waterLight: RGB
        public let critter: RGB, critterLight: RGB, critterDark: RGB
        public let ink: RGB
        public let snow: Bool
        public let night: Bool
        /// the drawing itself: the classic one (Tied), neon (Trap Swap) or paper (Trust Fall); see PlatformStyles
        public var style: Style = .classic
        /// which of Tied's places it is (TiedPlacesArt), or the old tower
        public var place: Tied.Place = .tower
    }

    public static let garden = Theme(
        id: "garden", skyTop: RGB("#5fb3ec"), skyBottom: RGB("#cdeeff"), far: RGB("#9fd8b4"), near: RGB("#6cbd84"),
        cap: RGB("#5cc23c"), capLight: RGB("#9be864"), capDark: RGB("#358f2b"),
        earth: RGB("#b06c3c"), earthLight: RGB("#cc8a52"), earthDark: RGB("#7e4628"), speck: RGB("#8f5530"), stone: false,
        brick: RGB("#cf6a3f"), brickLight: RGB("#ec9466"), brickDark: RGB("#93402a"), mortar: RGB("#5e2a1c"),
        wood: RGB("#c98a4b"), woodLight: RGB("#efbd7c"), woodDark: RGB("#8c5a2c"),
        pipe: RGB("#46b84e"), pipeLight: RGB("#a6f08a"), pipeDark: RGB("#25803a"),
        water: RGB("#2f7fd0"), waterLight: RGB("#b6e6ff"),
        critter: RGB("#c8463c"), critterLight: RGB("#f07a5c"), critterDark: RGB("#7a2228"),
        ink: RGB("#2a1a16"), snow: false, night: false)

    public static let castle = Theme(
        id: "castle", skyTop: RGB("#4b3b7c"), skyBottom: RGB("#f29a6e"), far: RGB("#7b5f92"), near: RGB("#4e3c66"),
        cap: RGB("#7fa346"), capLight: RGB("#b4d270"), capDark: RGB("#536f2e"),
        earth: RGB("#8e8aa0"), earthLight: RGB("#b8b4c8"), earthDark: RGB("#5f5b72"), speck: RGB("#4b475c"), stone: true,
        brick: RGB("#b45a4a"), brickLight: RGB("#d8806c"), brickDark: RGB("#7c3632"), mortar: RGB("#3e2430"),
        wood: RGB("#b07a4a"), woodLight: RGB("#d8a46c"), woodDark: RGB("#744c2c"),
        pipe: RGB("#4aa6a0"), pipeLight: RGB("#9fe6d6"), pipeDark: RGB("#2a6a6e"),
        water: RGB("#3256a8"), waterLight: RGB("#a8c8ff"),
        critter: RGB("#9aa0b8"), critterLight: RGB("#d4d8ea"), critterDark: RGB("#5a5e78"),
        ink: RGB("#221a2a"), snow: false, night: false)

    public static let snowy = Theme(
        id: "snow", skyTop: RGB("#0b1536"), skyBottom: RGB("#2e5486"), far: RGB("#3c5f8e"), near: RGB("#5f82b4"),
        cap: RGB("#e8f2ff"), capLight: RGB("#ffffff"), capDark: RGB("#a9c2e6"),
        earth: RGB("#6b5c78"), earthLight: RGB("#8e7e9c"), earthDark: RGB("#463a52"), speck: RGB("#54465f"), stone: false,
        brick: RGB("#a8483e"), brickLight: RGB("#cf6a58"), brickDark: RGB("#6c2a2a"), mortar: RGB("#3a1e26"),
        wood: RGB("#a86e42"), woodLight: RGB("#d29a64"), woodDark: RGB("#6e4426"),
        pipe: RGB("#3e9a56"), pipeLight: RGB("#94e09a"), pipeDark: RGB("#22663a"),
        water: RGB("#3a74b8"), waterLight: RGB("#d4f0ff"),
        critter: RGB("#f4f8ff"), critterLight: RGB("#ffffff"), critterDark: RGB("#a6b8d6"),
        ink: RGB("#141428"), snow: true, night: true)

    /// floors 1–3 in the garden, 4–6 at the castle, 7–9 on the snowy roofs
    public static func theme(_ floor: Int) -> Theme { floor < 3 ? garden : floor < 6 ? castle : snowy }

    static let gold = RGB("#f6be2e"), goldLight = RGB("#fff09a"), goldDark = RGB("#c07a10"), goldInk = RGB("#5e3606")
    static let lilac = RGB("#b48ae8"), lilacLight = RGB("#ead6ff"), lilacDark = RGB("#7652b4"), lilacInk = RGB("#3a2266")
    static let used = RGB("#b07a44"), usedLight = RGB("#d6a26a"), usedDark = RGB("#7a4c26")
    static let steel = RGB("#dfe4ee"), steelLight = RGB("#ffffff"), steelDark = RGB("#8c94a8"), steelInk = RGB("#3c4254")
    static let thread = RGB("#e03c44"), threadDark = RGB("#8a1c2a")
    static let white = RGB("#ffffff")

    @inline(__always) static func h2(_ a: Int, _ b: Int, _ s: Int = 0) -> Double {
        var x = UInt64(bitPattern: Int64(a &* 73856093 ^ b &* 19349663 ^ s &* 83492791))
        x ^= x >> 13
        x = x &* 0x9E3779B97F4A7C15
        x ^= x >> 29
        return Double(x % 10000) / 10000
    }

    /* ---------- the tiles that never change, drawn once ---------- */

    static func isGround(_ L: Platform.Level, _ c: Int, _ r: Int) -> Bool {
        if c < 0 || c >= L.cols { return true }
        if r >= L.height { return true }
        if r < 0 { return false }
        return L.at(c, r) == Platform.ground
    }

    /// the ground, bricks, pipes, ledges and spikes (and the scenery behind them that scrolls with the level), at
    /// 16 pixels a tile; everything else is drawn each frame
    public static func tiles(_ L: Platform.Level, _ th: Theme) -> PixelBuffer {
        let W = L.cols * T, H = L.height * T
        let b = PixelBuffer(W, H)
        // the moving ledges' tracks, behind everything
        for m in L.movers where m.kind == .slide && th.place != .balcony {
            let x0 = Int(m.x) * S, y0 = Int(m.y) * S, w = Int(m.w) * S
            let x1 = x0 + Int(m.dx) * S, y1 = y0 + Int(m.dy) * S
            let steps = Swift.max(abs(x1 - x0), abs(y1 - y0)) / 4
            if steps > 0 {
                for i in 0...steps {
                    let x = x0 + (x1 - x0) * i / steps, y = y0 + (y1 - y0) * i / steps
                    if i % 2 == 0 {
                        b.rect(x + w / 2 - 1, y + 6, 2, 2, th.ink, 90)
                    }
                }
            }
        }
        for r in 0..<L.height {
            for c in 0..<L.cols {
                let t = L.at(c, r)
                let x = c * T, y = r * T
                switch t {
                case Platform.ground: ground(b, L, th, c, r)
                case Platform.bricks: brick(b, x, y, th, top: !Platform.solid(L.at(c, r - 1)) && L.at(c, r - 1) != Platform.ledge)
                case Platform.pipe: pipe(b, L, th, c, r)
                case Platform.ledge: ledge(b, x, y, th, left: !ledgy(L.at(c - 1, r)), right: !ledgy(L.at(c + 1, r)), crumbly: false)
                case Platform.spikes: spikes(b, x, y, th)
                default: break
                }
            }
        }
        return b
    }

    static func ground(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, _ c: Int, _ r: Int) {
        if th.style == .neon { return neonGround(b, L, th, c, r) }
        if th.style == .paper { return paperGround(b, L, th, c, r) }
        if th.style == .temple { return templeGround(b, L, th, c, r) }
        if th.style == .candy { return candyGround(b, L, th, c, r) }
        let x = c * T, y = r * T
        let up = !isGround(L, c, r - 1), down = !isGround(L, c, r + 1)
        let left = !isGround(L, c - 1, r), right = !isGround(L, c + 1, r)
        // the earth (or stone)
        for j in 0..<T {
            for i in 0..<T {
                var col = th.earth
                if th.stone {
                    // big stones: mortar lines, offset each course
                    let course = (r * 2 + j / 8)
                    let off = course % 2 == 0 ? 0 : 6
                    if j % 8 == 7 || (i + off + c * 4) % 12 == 0 { col = th.speck }
                    else if j % 8 == 0 { col = th.earthLight }
                    else if j % 8 == 6 { col = th.earthDark }
                } else {
                    let n = h2(x + i, y + j)
                    if n < 0.05 { col = th.speck } else if n > 0.965 { col = th.earthLight }
                    // little pebbles
                    if h2(c, r, 7) > 0.55 && abs(i - 5 - Int(h2(c, r, 8) * 6)) <= 1 && abs(j - 9 - Int(h2(c, r, 9) * 4)) <= 1 {
                        col = th.earthLight
                    }
                }
                b.set(x + i, y + j, col)
            }
        }
        // the cap: grass (or moss, or snow) on top, with tufts, and drips down the sides
        if up {
            for i in 0..<T {
                let depth = 4 + Int(h2(x + i, y, 3) * 3) - (i % 5 == 0 ? 1 : 0)
                for j in 0..<depth {
                    b.set(x + i, y + j, j == 0 ? th.capLight : j < depth - 1 ? th.cap : th.capDark)
                }
                // tufts above the edge
                if !th.snow && h2(x + i, y, 4) > 0.7 { b.set(x + i, y - 1, th.cap) }
                if th.snow && h2(x + i, y, 4) > 0.6 { b.set(x + i, y - 1, th.capLight) }
            }
            if th.snow {
                // a soft round top on the snow
                for i in stride(from: 1, to: T, by: 5) { b.set(x + i, y - 2, th.capLight, 200) }
            }
        }
        // edges: a dark line and a lit one where the ground meets the air
        if left {
            for j in 0..<T { b.set(x, y + j, th.ink); b.set(x + 1, y + j, up && j < 4 ? th.capLight : th.earthLight) }
            if up { b.set(x, y, RGB(0, 0, 0), 0); b.set(x, y - 1, RGB(0, 0, 0), 0) }
        }
        if right {
            for j in 0..<T { b.set(x + T - 1, y + j, th.ink); b.set(x + T - 2, y + j, up && j < 4 ? th.capDark : th.earthDark) }
        }
        if down {
            for i in 0..<T { b.set(x + i, y + T - 1, th.ink); b.set(x + i, y + T - 2, th.earthDark) }
        }
        if up {
            for i in 0..<T where b.alphaAt(x + i, y - 1) == 0 { b.set(x + i, y - 1, mix(th.ink, th.capDark, 0.35), 200) }
        }
    }

    static func brick(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, top: Bool) {
        if th.style == .neon { return neonBrick(b, x, y, th, top: top) }
        if th.style == .paper { return paperBrick(b, x, y, th, top: top) }
        if th.style == .temple { return templeBrick(b, x, y, th, top: top) }
        if th.style == .candy { return candyBrick(b, x, y, th, top: top) }
        b.rect(x, y, T, T, th.mortar)
        for row in 0..<2 {
            let by = y + row * 8
            let off = row == 0 ? 0 : 4
            for k in -1..<2 {
                let bx = x + off + k * 8
                let x0 = Swift.max(x, bx), x1 = Swift.min(x + T, bx + 7)
                if x1 <= x0 { continue }
                b.rect(x0, by, x1 - x0, 7, th.brick)
                b.rect(x0, by, x1 - x0, 1, th.brickLight)
                b.rect(x0, by + 6, x1 - x0, 1, th.brickDark)
                if bx >= x { b.rect(bx, by, 1, 7, th.brickLight) }
            }
        }
        b.rect(x, y + T - 1, T, 1, th.ink)
        if top {
            b.rect(x, y, T, 1, th.ink)
            if th.snow { snowCap(b, x, y) }
        }
    }

    static func snowCap(_ b: PixelBuffer, _ x: Int, _ y: Int) {
        for i in 0..<T {
            let d = 2 + Int(h2(x + i, y, 5) * 2)
            for j in 0..<d { b.set(x + i, y - 1 + j, j == 0 ? white : RGB("#dce8fa")) }
        }
    }

    static func pipe(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, _ c: Int, _ r: Int) {
        if th.style == .neon { return neonPipe(b, L, th, c, r) }
        if th.style == .paper { return paperPipe(b, L, th, c, r) }
        if th.style == .temple { return templePipe(b, L, th, c, r) }
        if th.style == .candy { return candyPipe(b, L, th, c, r) }
        let x = c * T, y = r * T
        let leftEnd = L.at(c - 1, r) != Platform.pipe, rightEnd = L.at(c + 1, r) != Platform.pipe
        let lip = L.at(c, r - 1) != Platform.pipe
        // the body: inset from the outer edges, lit on the left, shaded on the right
        let bx0 = leftEnd ? 2 : 0, bx1 = rightEnd ? T - 2 : T
        for i in bx0..<bx1 {
            let col: RGB = (leftEnd && i < bx0 + 1) || (rightEnd && i >= bx1 - 1) ? th.ink
                : (leftEnd && i < 6) ? (i == 4 ? th.pipeLight : th.pipe)
                : (rightEnd && i > 9) ? th.pipeDark : th.pipe
            b.rect(x + i, y, 1, T, col)
        }
        if leftEnd { b.rect(x + 5, y, 1, T, th.pipeLight) }
        if lip {
            let lx0 = leftEnd ? 0 : 0, lx1 = rightEnd ? T : T
            b.rect(x + lx0, y, lx1 - lx0, 7, th.pipe)
            b.rect(x + lx0, y, lx1 - lx0, 1, th.ink)
            b.rect(x + lx0, y + 6, lx1 - lx0, 1, th.ink)
            b.rect(x + lx0, y + 1, lx1 - lx0, 1, th.pipeLight)
            b.rect(x + lx0, y + 5, lx1 - lx0, 1, th.pipeDark)
            if leftEnd { b.rect(x, y, 1, 7, th.ink); b.rect(x + 3, y + 2, 2, 3, th.pipeLight) }
            if rightEnd { b.rect(x + T - 1, y, 1, 7, th.ink); b.rect(x + T - 4, y + 2, 3, 3, th.pipeDark) }
            if th.snow { snowCap(b, x, y) }
        }
    }

    /// a ledge you can jump up through: a plank (or a cracked slab) with brackets under its ends
    static func ledge(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, left: Bool, right: Bool, crumbly: Bool, alpha: Double = 255) {
        if th.style == .neon { return neonLedge(b, x, y, th, left: left, right: right, crumbly: crumbly, alpha: alpha) }
        if th.style == .paper { return paperLedge(b, x, y, th, left: left, right: right, crumbly: crumbly, alpha: alpha) }
        if th.style == .temple { return templeLedge(b, x, y, th, left: left, right: right, crumbly: crumbly, alpha: alpha) }
        if th.style == .candy { return candyLedge(b, x, y, th, left: left, right: right, crumbly: crumbly, alpha: alpha) }
        if th.place != .tower, !crumbly, alpha >= 255 { return placeLedge(b, x, y, th, left: left, right: right) }
        let base = crumbly ? RGB("#c4a07a") : th.wood, light = crumbly ? RGB("#e6c8a0") : th.woodLight, dark = crumbly ? RGB("#8a6a4c") : th.woodDark
        let x0 = left ? 1 : 0, x1 = right ? T - 1 : T
        b.rect(x + x0, y, x1 - x0, 6, base, alpha)
        b.rect(x + x0, y, x1 - x0, 1, th.ink, alpha)
        b.rect(x + x0, y + 1, x1 - x0, 1, light, alpha)
        b.rect(x + x0, y + 4, x1 - x0, 1, dark, alpha)
        b.rect(x + x0, y + 5, x1 - x0, 1, th.ink, alpha)
        // grain, or cracks
        for i in stride(from: x0 + 3, to: x1 - 2, by: 6) { b.rect(x + i, y + 2, 2, 1, dark, alpha) }
        if crumbly {
            b.set(x + 5, y + 2, th.ink, alpha); b.set(x + 6, y + 3, th.ink, alpha); b.set(x + 11, y + 1, th.ink, alpha); b.set(x + 10, y + 2, th.ink, alpha)
        }
        if left {
            b.rect(x, y + 1, 1, 4, th.ink, alpha)
            b.rect(x + 2, y + 6, 3, 2, dark, alpha); b.rect(x + 3, y + 8, 1, 2, dark, alpha)
        }
        if right {
            b.rect(x + T - 1, y + 1, 1, 4, th.ink, alpha)
            b.rect(x + T - 5, y + 6, 3, 2, dark, alpha); b.rect(x + T - 4, y + 8, 1, 2, dark, alpha)
        }
        if th.snow && !crumbly {
            for i in x0..<x1 { b.set(x + i, y - 1, white, alpha); if h2(x + i, y) > 0.5 { b.set(x + i, y - 2, white, alpha * 0.8) } }
        }
    }

    /// a sliding ledge: metal-edged boards, w pixels wide
    public static func mover(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ th: Theme, t: Double = 0) {
        if th.style == .neon { return neonMover(b, x, y, w, th, t: t) }
        if th.style == .paper { return paperMover(b, x, y, w, th) }
        if th.style == .temple { return templeMover(b, x, y, w, th) }
        if th.style == .candy { return candyMover(b, x, y, w, th, t: t) }
        b.rect(x, y, w, 7, th.woodDark)
        b.rect(x, y, w, 1, th.ink)
        b.rect(x, y + 1, w, 2, steelLight)
        b.rect(x, y + 3, w, 2, th.wood)
        b.rect(x, y + 5, w, 1, th.woodDark)
        b.rect(x, y + 6, w, 1, th.ink)
        b.rect(x, y, 1, 7, th.ink)
        b.rect(x + w - 1, y, 1, 7, th.ink)
        for i in stride(from: 3, to: w - 2, by: 8) { b.rect(x + i, y + 3, 2, 2, steelDark) }
        // a little wheel underneath
        b.rect(x + w / 2 - 2, y + 7, 4, 3, steelDark)
        b.rect(x + w / 2 - 1, y + 8, 2, 1, steel)
        if th.snow { for i in 0..<w where h2(x + i, 3) > 0.35 { b.set(x + i, y - 1, white) } }
    }

    /// spikes in a look's own drawing
    static func spikes(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme) {
        switch th.style {
        case .neon: neonSpikes(b, x, y, th)
        case .paper: paperSpikes(b, x, y, th)
        case .temple: templeSpikes(b, x, y, th)
        case .candy: candySpikes(b, x, y, th)
        case .classic: spikes(b, x, y)
        }
    }

    static func spikes(_ b: PixelBuffer, _ x: Int, _ y: Int) {
        b.rect(x, y + 13, T, 3, steelInk)
        b.rect(x, y + 13, T, 1, steelDark)
        for k in 0..<3 {
            let cx = x + 2 + k * 5
            for j in 0..<6 {
                let half = (j + 1) / 2
                let yy = y + 7 + j
                for i in -half...half {
                    let col = i < 0 ? steelLight : i == 0 ? steel : steelDark
                    b.set(cx + i + 1, yy, col)
                }
            }
            b.set(cx + 1, y + 6, steelInk)
        }
    }

    /* ---------- the things drawn each frame ---------- */

    /// a ? block (or a star block, or an empty one), `lift` pixels up while it's being bumped
    public static func block(_ b: PixelBuffer, _ x: Int, _ y: Int, kind: UInt8, empty: Bool, t: Double, _ th: Theme? = nil) {
        if let th, th.style == .neon { return neonBlock(b, x, y, kind: kind, empty: empty, t: t, th) }
        if let th, th.place != .tower { return parcel(b, x, y, star: kind == Platform.starBlock, empty: empty, t: t) }
        let base: RGB, light: RGB, dark: RGB, ink: RGB
        if empty { (base, light, dark, ink) = (used, usedLight, usedDark, RGB("#3e240e")) }
        else if kind == Platform.starBlock { (base, light, dark, ink) = (lilac, lilacLight, lilacDark, lilacInk) }
        else { (base, light, dark, ink) = (gold, goldLight, goldDark, goldInk) }
        b.rect(x, y, T, T, base)
        b.rect(x, y, T, 1, ink); b.rect(x, y + T - 1, T, 1, ink); b.rect(x, y, 1, T, ink); b.rect(x + T - 1, y, 1, T, ink)
        b.rect(x + 1, y + 1, T - 2, 1, light); b.rect(x + 1, y + 1, 1, T - 2, light)
        b.rect(x + 1, y + T - 2, T - 2, 1, dark); b.rect(x + T - 2, y + 1, 1, T - 2, dark)
        for (rx, ry) in [(3, 3), (11, 3), (3, 11), (11, 11)] { b.set(x + rx, y + ry, dark); b.set(x + rx + 1, y + ry + 1, light) }
        if empty { return }
        if kind == Platform.starBlock {
            b.sprite(["...w...", "...w...", "wwwwwww", ".wwwww.", "..www..", ".ww.ww.", ".w...w."], ["w": white], x + 5, y + 4)
            b.sprite(["...k...", "...k...", "kkkkkkk", ".kkkkk.", "..kkk..", ".kk.kk.", ".k...k."].map { String($0) }, ["k": dark], x + 6, y + 5)
            b.sprite(["...w...", "...w...", "wwwwwww", ".wwwww.", "..www..", ".ww.ww.", ".w...w."], ["w": white], x + 5, y + 4)
        } else {
            let q = [".wwww.", "ww..ww", "....ww", "...ww.", "..ww..", "......", "..ww.."]
            b.sprite(q, ["w": dark], x + 6, y + 5)
            b.sprite(q, ["w": white], x + 5, y + 4)
        }
        // a glint that runs across now and then
        let g = Int((t * 0.8 - (t * 0.8).rounded(.down)) * 40) - 8
        if g >= 0 && g < T - 2 { b.rect(x + 1 + g, y + 1, 2, 1, white); b.set(x + 1 + g, y + 2, white, 160) }
    }

    /// a coin turning: face on, then narrower, edge on (a thin gold bar), narrower again
    public static func coin(_ b: PixelBuffer, _ cx: Int, _ cy: Int, t: Double, alpha: Double = 255) {
        let f = Swift.min(5, Int((t * 8 / 6).part * 6))
        let half = [4, 3, 1, 0, 1, 3][f]
        if half == 0 {
            // edge on: a bar two wide, lit on one side
            for j in -6...6 {
                b.set(cx - 1, cy + j, j == -6 || j == 6 ? goldDark : goldLight, alpha)
                b.set(cx, cy + j, j == -6 || j == 6 ? goldInk : goldDark, alpha)
            }
            return
        }
        for j in -6...6 {
            let w = j == -6 || j == 6 ? Swift.max(0, half - 2) : j == -5 || j == 5 ? Swift.max(0, half - 1) : half
            for i in -w...w {
                let edge = (i == -w || i == w || j == -6 || j == 6) && half > 1
                let col = edge ? goldInk : (i < 0 ? goldLight : i > w / 2 ? goldDark : gold)
                b.set(cx + i, cy + j, col, alpha)
            }
        }
        if half >= 3 { b.rect(cx, cy - 3, 1, 7, goldDark, alpha); b.set(cx - 2, cy - 4, white, alpha) }
        if half == 1 { for j in -5...5 { b.set(cx - 1, cy + j, goldLight, alpha) } }
    }

    static let starShape = [
        ".......k.......",
        "......kyk......",
        ".....kyyyk.....",
        ".....kyyyk.....",
        "kkkkkkyyyykkkkk",
        "kwyyyyyyyyyyyok",
        ".kwyyyyyyyyyok.",
        "..kyyyyyyyyok..",
        "...kyyyyyyyk...",
        "...kyyyoyyyk...",
        "..kyyyokoyyyk..",
        "..kyyok.koyyk..",
        ".kyok.....koyk.",
        ".kkk.......kkk.",
    ]

    /// a star, bobbing and glowing
    public static func star(_ b: PixelBuffer, _ cx: Int, _ cy: Int, t: Double, alpha: Double = 255) {
        let pulse = 0.5 + 0.5 * abs(2 * (t * 1.2 - (t * 1.2).rounded(.down)) - 1)
        for j in -11...11 {
            for i in -11...11 {
                let d = i * i + j * j
                if d < 121 { b.set(cx + i, cy + j, RGB("#fff3a0"), (1 - Double(d) / 121) * 70 * pulse * alpha / 255) }
            }
        }
        b.sprite(starShape, ["k": RGB("#8a4a08"), "y": RGB("#ffd23c"), "w": RGB("#fff8c8"), "o": RGB("#f09a20")], cx - 7, cy - 7)
        if alpha < 255 { return }
        b.set(cx - 2, cy - 1, RGB("#fff8c8"))
    }

    /// a critter: a round little thing with feet, walking (two steps), or squashed flat
    public static func critter(_ b: PixelBuffer, _ x: Int, _ y: Int, dir: Double, t: Double, squashed: Bool, _ th: Theme) {
        let pal: Palette = ["k": th.ink, "b": th.critter, "l": th.critterLight, "d": th.critterDark, "w": white, "e": RGB("#141414"), "f": th.snow ? RGB("#e0703a") : th.critterDark]
        if squashed {
            b.sprite(["................", "..kkkkkkkkkkkk..", ".kbbblbbbbbbbbk.", "kdddddddddddddddk".prefix(16).description, ".kkkkkkkkkkkkkk."], pal, x, y + 9)
            return
        }
        let step = Int((t * 6).rounded(.down)) % 2
        var rows = [
            ".....kkkkkk.....",
            "...kkbbblbbkk...",
            "..kbbblllbbbbk..",
            ".kbbllbbbbbbbbk.",
            ".kbbbbwebbwebbk.",
            "kbbbbbwebbwebbbk",
            "kbbbbbbbbbbbbbbk",
            "kdbbbbbbffbbbbdk",
            ".kdbbbbbbbbbbdk.",
            "..kddddddddddk..",
            "...kkkkkkkkkk...",
        ]
        rows += step == 0 ? ["...kkk....kkk...", "...kkk.....kk..."] : ["....kk....kkk...", "...kkk....kkk..."]
        if th.snow {
            // a snowball with a carrot nose and twig arms
            rows[7] = "kdbbbbbbffbbbbdk"
        }
        b.sprite(rows, pal, x, y + 1, flip: dir < 0)
        if th.snow { b.set(dir < 0 ? x - 1 : x + 16, y + 6, RGB("#6e4426")); b.set(dir < 0 ? x - 2 : x + 17, y + 5, RGB("#6e4426")) }
    }

    /// a spring: squashed for a moment after someone bounces on it
    public static func spring(_ b: PixelBuffer, _ x: Int, _ y: Int, squash: Double, _ th: Theme) {
        let s = Int(squash * 5)
        b.rect(x + 1, y + 13, 14, 3, steelInk)
        b.rect(x + 2, y + 13, 12, 1, steelDark)
        let coilTop = y + 5 + s
        var i = 0
        var yy = coilTop + 2
        while yy < y + 13 {
            let off = i % 2 == 0 ? 0 : 2
            b.rect(x + 3 + off, yy, 10 - off, 1, i % 2 == 0 ? steelLight : steelDark)
            yy += Swift.max(1, (y + 13 - coilTop - 2) / 4)
            i += 1
        }
        b.rect(x + 1, coilTop, 14, 3, RGB("#e04848"))
        b.rect(x + 1, coilTop, 14, 1, RGB("#ff9a8a"))
        b.rect(x + 1, coilTop + 2, 14, 1, RGB("#8a1c24"))
        b.rect(x, coilTop, 1, 3, th.ink); b.rect(x + 15, coilTop, 1, 3, th.ink)
    }

    /// a crumbling ledge: shaking just before it goes; gone, it's a few pieces falling
    public static func crumble(_ b: PixelBuffer, _ x: Int, _ y: Int, shake: Int, fall: Double, left: Bool, right: Bool, _ th: Theme) {
        if fall < 0 {
            ledge(b, x + shake, y, th, left: left, right: right, crumbly: true)
        } else if fall < 1 {
            let d = Int(fall * fall * 40)
            let a = 255 * (1 - fall)
            let piece = th.style == .classic ? RGB("#c4a07a") : th.style == .neon || th.style == .candy ? th.woodLight : th.wood
            let pieceDark = th.style == .classic ? RGB("#8a6a4c") : th.woodDark
            for k in 0..<4 {
                let px = x + 1 + k * 4 + (k % 2 == 0 ? -d / 6 : d / 6)
                b.rect(px, y + d + (k % 2) * 2, 3, 3, piece, a)
                b.rect(px, y + d + (k % 2) * 2 + 2, 3, 1, pieceDark, a)
            }
        }
    }

    /// a plate in the floor: up, or pressed down (and lit)
    public static func plate(_ b: PixelBuffer, _ x: Int, _ y: Int, pressed: Bool) {
        if pressed {
            b.rect(x + 1, y + 14, 14, 2, goldDark)
            b.rect(x + 2, y + 14, 12, 1, goldLight)
            for i in 0..<14 { b.set(x + 1 + i, y + 12, goldLight, 90) }
        } else {
            b.rect(x + 1, y + 12, 14, 4, goldDark)
            b.rect(x + 2, y + 12, 12, 2, gold)
            b.rect(x + 2, y + 12, 12, 1, goldLight)
            b.rect(x + 1, y + 12, 14, 1, goldInk)
        }
    }

    /// a gate: iron bars, or (open) pulled up into the frame
    public static func gate(_ b: PixelBuffer, _ x: Int, _ y: Int, open: Double, _ th: Theme) {
        let h = Int(Double(T) * (1 - open))
        if h > 0 {
            b.rect(x, y, T, h, RGB("#1c1820"), 150)
            for i in stride(from: 2, to: T, by: 4) {
                b.rect(x + i, y, 2, h, steelDark)
                b.rect(x + i, y, 1, h, steel)
            }
            b.rect(x, y + Swift.max(0, h - 3), T, 2, steelInk)
            b.rect(x, y + Swift.max(0, h - 3), T, 1, steelDark)
            if h > 8 { b.rect(x, y + 4, T, 2, steelInk) }
        }
        b.rect(x, y, T, 2, steelInk)
    }

    /// the door: two tiles square, in a stone arch; `open` swings it in (0 shut, 1 open)
    public static func door(_ b: PixelBuffer, _ x: Int, _ y: Int, open: Double, t: Double, _ th: Theme) {
        if th.style == .neon { return neonDoor(b, x, y, open: open, t: t, th) }
        if th.style == .paper { return paperDoor(b, x, y, open: open, t: t, th) }
        if th.style == .temple { return templeDoor(b, x, y, open: open, t: t, th) }
        if th.style == .candy { return candyDoor(b, x, y, open: open, t: t, th) }
        let W = 32, H = 32
        // the arch
        let stone = RGB("#9c8c80"), stoneLight = RGB("#c8b8a8"), stoneDark = RGB("#5c4e46")
        for j in 0..<H {
            for i in 0..<W {
                let dx = Double(i) - 15.5, dy = Double(j) - 12
                let inArch = j >= 12 ? (i >= 3 && i <= 28) : (dx * dx + dy * dy <= 13.5 * 13.5)
                let inside = j >= 12 ? (i >= 6 && i <= 25) : (dx * dx + dy * dy <= 10.5 * 10.5)
                if inArch && !inside {
                    let n = h2(x + i, y + j)
                    b.set(x + i, y + j, n > 0.8 ? stoneLight : n < 0.15 ? stoneDark : stone)
                }
            }
        }
        // inside: warm light
        let warm = RGB("#ffd76a"), warmDeep = RGB("#e8913a")
        for j in 2..<H {
            for i in 6...25 {
                let dx = Double(i) - 15.5, dy = Double(j) - 12
                if j < 12 && dx * dx + dy * dy > 10.5 * 10.5 { continue }
                b.set(x + i, y + j, j > 24 ? warmDeep : warm)
            }
        }
        // the door itself, swinging in (it narrows towards its hinge on the left)
        let dw = Int((1 - open) * 20)
        if dw > 0 {
            let wood = th.wood, woodDark = th.woodDark, woodLight = th.woodLight
            for j in 2..<H {
                for i in 6..<(6 + dw) {
                    let dx = Double(i) - 15.5, dy = Double(j) - 12
                    if j < 12 && dx * dx + dy * dy > 10.5 * 10.5 { continue }
                    let plank = (i - 6) * 4 / Swift.max(1, dw)
                    let col = (i - 6) % Swift.max(1, dw / 4) == 0 ? woodDark : (plank % 2 == 0 ? wood : woodLight)
                    b.set(x + i, y + j, col)
                }
            }
            if dw > 6 {
                b.rect(x + 6 + dw - 4, y + 19, 2, 2, gold)
                b.rect(x + 6, y + 10, dw, 1, woodDark)
                b.rect(x + 6, y + 24, dw, 1, woodDark)
            }
        }
        // the step
        b.rect(x + 2, y + H - 2, W - 4, 2, stoneDark)
        b.rect(x + 2, y + H - 2, W - 4, 1, stoneLight)
        // a wreath in the snow, a lantern otherwise
        if th.snow {
            for k in 0..<12 {
                let a = Double(k) / 12 * 6.283
                let px = x + 16 + Int((cos(a) * 4).rounded()), py = y + 3 + Int((sin(a) * 4).rounded())
                b.set(px, py, RGB("#2e7a3c")); b.set(px + 1, py, RGB("#3e9a4c"))
            }
            b.set(x + 16, y + 7, RGB("#e03c44")); b.set(x + 17, y + 7, RGB("#e03c44"))
        } else {
            let flick = 0.7 + 0.3 * h2(Int(t * 10), 1)
            for j in -5...5 { for i in -5...5 where i * i + j * j < 25 { b.set(x + 30 + i, y + 8 + j, warm, (1 - Double(i * i + j * j) / 25) * 90 * flick) } }
            b.rect(x + 29, y + 6, 3, 4, RGB("#ffe9a0")); b.rect(x + 29, y + 5, 3, 1, th.ink); b.rect(x + 29, y + 10, 3, 1, th.ink)
        }
    }

    /// the water, from its surface down to the bottom of the picture
    public static func water(_ b: PixelBuffer, surface: Int, t: Double, _ th: Theme) {
        if surface >= b.h { return }
        let top = Swift.max(0, surface)
        for y in top..<b.h {
            let depth = y - surface
            let a = Swift.min(215.0, 150 + Double(depth) * 0.8)
            for x in 0..<b.w { b.set(x, y, th.water, a) }
            if depth > 3 && (y + Int(t * 12)) % 9 == 0 {
                for x in 0..<b.w where h2(x / 6, y, 2) > 0.7 { b.set(x, y, th.waterLight, 50) }
            }
        }
        if surface >= 0 {
            for x in 0..<b.w {
                let w = Int((2.5 * (0.5 + 0.5 * cosLite(Double(x) * 0.35 + t * 3.2))).rounded())
                for j in 0..<2 { b.set(x, surface - w + j, th.waterLight, j == 0 ? 255 : 160) }
            }
        }
    }

    /// a smooth wobble without sin or cos (looks only; nothing depends on it)
    @inline(__always) static func cosLite(_ v: Double) -> Double {
        let p = v / 6.2831853 - (v / 6.2831853).rounded(.down)
        let z = 1 - abs(2 * p - 1)
        return 2 * (z * z * (3 - 2 * z)) - 1
    }

    /// the red thread between two middles: slack, it sags; tight, it's straight (it never sags below the lower one's feet)
    public static func thread(_ b: PixelBuffer, ax: Double, ay: Double, bx: Double, by: Double, rope: Double, feet: Double) {
        let dx = bx - ax, dy = by - ay
        let d = (dx * dx + dy * dy).squareRoot()
        let sag = Swift.min(10, Swift.max(0, rope * Double(S) - d) * 0.3)
        let cx = (ax + bx) / 2, cy = (ay + by) / 2 + sag
        let n = Int(d) + 16
        for i in 0...n {
            let t = Double(i) / Double(n), u = 1 - t
            let x = u * u * ax + 2 * u * t * cx + t * t * bx
            let y = Swift.min(feet - 3, u * u * ay + 2 * u * t * cy + t * t * by)
            b.set(Int(x.rounded(.down)), Int(y.rounded(.down)) + 1, threadDark)
            b.set(Int(x.rounded(.down)), Int(y.rounded(.down)), thread)
        }
    }
}
