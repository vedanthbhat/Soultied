import Foundation

/*
 * What Tied's ten places look like (TiedPlaces.swift has their floors): each one's far wall or sky, its own ledges and
 * moving things (train carriages, big-wheel cabins, ducks), the wind and the steam, whatever comes swooping through,
 * and the keepsake over its door. The ground, the coins and the two of you are PlatformArt's.
 */
extension PlatformArt {
    typealias K = KitchenArt

    /* ---------- the colours ---------- */

    static func placed(_ p: Tied.Place, sky: (String, String), far: String, near: String, cap: (String, String, String), earth: (String, String, String, String), stone: Bool = false,
                       brick: (String, String, String, String), wood: (String, String, String), water: (String, String) = ("#2f7fd0", "#b6e6ff"), critter: (String, String, String), ink: String, night: Bool = false) -> Theme {
        var t = Theme(id: "place-\(p.rawValue)", skyTop: RGB(sky.0), skyBottom: RGB(sky.1), far: RGB(far), near: RGB(near), cap: RGB(cap.0), capLight: RGB(cap.1), capDark: RGB(cap.2),
                      earth: RGB(earth.0), earthLight: RGB(earth.1), earthDark: RGB(earth.2), speck: RGB(earth.3), stone: stone,
                      brick: RGB(brick.0), brickLight: RGB(brick.1), brickDark: RGB(brick.2), mortar: RGB(brick.3),
                      wood: RGB(wood.0), woodLight: RGB(wood.1), woodDark: RGB(wood.2), pipe: RGB("#46b84e"), pipeLight: RGB("#a6f08a"), pipeDark: RGB("#25803a"),
                      water: RGB(water.0), waterLight: RGB(water.1), critter: RGB(critter.0), critterLight: RGB(critter.1), critterDark: RGB(critter.2), ink: RGB(ink), snow: false, night: night)
        t.place = p
        return t
    }

    static let places: [Tied.Place: Theme] = [
        .balcony: placed(.balcony, sky: ("#7cc8ea", "#ffe6c0"), far: "#e8a878", near: "#c97f58", cap: ("#6fc04a", "#b4ea78", "#3f8a34"), earth: ("#c67a52", "#e29a70", "#94523a", "#a8623f"), brick: ("#d8805a", "#f4a880", "#a0503a", "#6a3022"), wood: ("#b87848", "#e2a870", "#7c4c2c"), critter: ("#d8506a", "#ff90a0", "#8a2440"), ink: "#3a2018"),
        .laundry: placed(.laundry, sky: ("#ff9a6a", "#ffe2a0"), far: "#d87a6a", near: "#a8526a", cap: ("#c8b8a8", "#efe4d4", "#94867c"), earth: ("#a86a5c", "#c88a76", "#7a443e", "#8c5248"), stone: true, brick: ("#b85c50", "#da8270", "#803a38", "#4a2028"), wood: ("#e8e0d4", "#ffffff", "#a89c94"), critter: ("#6a8ac8", "#a8c4f4", "#3a5088"), ink: "#3a1c28"),
        .station: placed(.station, sky: ("#3a3468", "#e88a78"), far: "#6a5080", near: "#443658", cap: ("#d8c8a8", "#fff0c8", "#a08c70"), earth: ("#7c7488", "#a09aac", "#544c64", "#40384e"), stone: true, brick: ("#8a4a4a", "#b46c60", "#5c2e38", "#321c28"), wood: ("#8c8698", "#c8c4d4", "#585068"), critter: ("#7a7a90", "#b4b4c8", "#444458"), ink: "#1e1830"),
        .kitchen: placed(.kitchen, sky: ("#d8ecd8", "#f8f0d8"), far: "#c0dcc8", near: "#98c0ac", cap: ("#e8dcc4", "#fff8e8", "#b8a68a"), earth: ("#b8845c", "#d8a47a", "#88583c", "#986848"), brick: ("#c87858", "#e8a080", "#905040", "#583028"), wood: ("#c08850", "#e8b880", "#845830"), critter: ("#e85c48", "#ff9880", "#983028"), ink: "#3a2820"),
        .moon: placed(.moon, sky: ("#05061c", "#1c2250"), far: "#6c7098", near: "#4c5078", cap: ("#c8cce0", "#f4f6ff", "#9094b4"), earth: ("#888cac", "#a8acc8", "#62668a", "#545880"), brick: ("#7880a8", "#a0a8cc", "#505880", "#2c3058"), wood: ("#a8acc8", "#e0e4f8", "#6c7098"), critter: ("#8ae0a0", "#d0ffd8", "#3c9060"), ink: "#14163a", night: true),
        .fair: placed(.fair, sky: ("#141038", "#5c2a70"), far: "#3c2458", near: "#281848", cap: ("#d85c78", "#ffa0b0", "#943850"), earth: ("#a8743c", "#d09c58", "#704824", "#845830"), brick: ("#c84c68", "#f08898", "#843048", "#481c30"), wood: ("#d8a048", "#ffd888", "#8c602c"), critter: ("#f0a040", "#ffd890", "#985820"), ink: "#1c1030", night: true),
        .cat: placed(.cat, sky: ("#3c5464", "#587888"), far: "#4a6474", near: "#345060", cap: ("#b04850", "#e08080", "#742c38"), earth: ("#8c5438", "#b07850", "#5c3424", "#70442c"), brick: ("#a86040", "#d08c60", "#704028", "#402418"), wood: ("#9c5c38", "#cc8c58", "#603420"), critter: ("#a8a4b0", "#dcd8e4", "#686470"), ink: "#24161a"),
        .bath: placed(.bath, sky: ("#a8dce0", "#d8f4f0"), far: "#88c8d0", near: "#68acb8", cap: ("#f4fcff", "#ffffff", "#a8ccd8"), earth: ("#d8ecf0", "#f4ffff", "#98bcc8", "#b4d4dc"), brick: ("#f0a0b0", "#ffd0d8", "#b86878", "#784050"), wood: ("#e8d0a0", "#fff0c8", "#a88c5c"), water: ("#48a8d8", "#e0faff"), critter: ("#f0a0b0", "#ffd8e0", "#a85c70"), ink: "#284858"),
        .dark: placed(.dark, sky: ("#2c2430", "#40343c"), far: "#4c3c40", near: "#382c34", cap: ("#8c6848", "#b89068", "#5c402c"), earth: ("#6c4c38", "#8c6848", "#483024", "#54382c"), brick: ("#7c4c40", "#a06c58", "#503028", "#2c1c1c"), wood: ("#94683c", "#c89858", "#5c4024"), critter: ("#5c5070", "#9080b0", "#30283c"), ink: "#140e14", night: true),
        .newyear: placed(.newyear, sky: ("#0c1030", "#3c3468"), far: "#282858", near: "#1c1c40", cap: ("#687898", "#a8b8d8", "#404c6c"), earth: ("#505878", "#707c9c", "#34385c", "#2c3050"), stone: true, brick: ("#605880", "#8880a8", "#3c3458", "#201c38"), wood: ("#788098", "#b8c0d8", "#484c68"), water: ("#24407c", "#a8c8f4"), critter: ("#7088c0", "#b0c8f8", "#384c80"), ink: "#0c0c20", night: true),
    ]

    public static func theme(_ f: Tied.Floor) -> Theme { places[f.place] ?? theme(f.index) }

    /* ---------- the far wall, painted once and scrolled at half speed ---------- */

    nonisolated(unsafe) static var walls: [String: PixelBuffer] = [:]

    static func placeBackdrop(_ b: PixelBuffer, _ th: Theme, camY: Int, levelH: Int, clock: Double) {
        let tall = b.h + max(0, levelH - b.h) / 2 + 8, key = "\(th.id)|\(tall)"
        let wall: PixelBuffer
        if let w = walls[key] { wall = w } else {
            wall = PixelBuffer(b.w, tall)
            paintWall(wall, th)
            if walls.count > 4 { walls.removeAll() }
            walls[key] = wall
        }
        let from = max(0, min(tall - b.h, camY / 2)) * b.w * 4
        b.data.replaceSubrange(0..<b.data.count, with: wall.data[from..<(from + b.data.count)])
        let y0 = from / (b.w * 4)
        alive(b, th, y0: y0, tall: tall, clock: clock)
    }

    private static func sky(_ b: PixelBuffer, _ a: RGB, _ z: RGB, bands: Double = 12) {
        for y in 0..<b.h {
            let v = Double(y) / Double(b.h - 1) * bands, lo = v.rounded(.down)
            let c0 = mix(a, z, lo / bands), c1 = mix(a, z, min(1, (lo + 1) / bands))
            for x in 0..<b.w { b.set(x, y, v - lo > BAYER4[y & 3][x & 3] ? c1 : c0) }
        }
    }

    private static func house(_ b: PixelBuffer, _ x: Int, _ top: Int, _ w: Int, _ body: RGB, lit: RGB, _ n: Int) {
        b.rect(x, top, w, b.h - top, body); b.rect(x, top, w, 2, mix(body, white, 0.25)); b.rect(x + w - 2, top, 2, b.h - top, mix(body, RGB("#000000"), 0.2))
        var j = 0
        for y in stride(from: top + 9, to: b.h - 4, by: 15) {
            for (i, wx) in stride(from: x + 6, to: x + w - 9, by: 12).enumerated() {
                let on = h2(i + n * 7, j, n) > 0.5
                b.rect(wx, y, 6, 8, on ? lit : mix(body, RGB("#000000"), 0.35)); b.rect(wx, y + 3, 6, 1, mix(body, RGB("#000000"), 0.2))
            }
            j += 1
        }
    }

    private static func paintWall(_ b: PixelBuffer, _ th: Theme) {
        let W = b.w, H = b.h, dark = RGB("#000000")
        func fade(_ c: RGB, _ k: Double) -> RGB { mix(c, th.skyBottom, k) }
        sky(b, th.skyTop, th.skyBottom)
        switch th.place {
        case .balcony:
            // the flats across the way: washing on some balconies, plants on the rest
            disc(b, 150, 46, r: 13, RGB("#fff8d8"), glow: RGB("#ffedb0"))
            for (x, w, top, n) in [(-6, 62, H / 3, 1), (134, 70, H / 4, 2)] {
                let body = mix(n == 1 ? th.far : RGB("#f0c890"), th.skyBottom, 0.42)
                b.rect(x, top, w, H - top, body); b.rect(x - 2, top, w + 4, 4, mix(body, dark, 0.18))
                var j = 0
                for y in stride(from: top + 16, to: H, by: 38) {
                    for k in 0..<2 {
                        let wx = x + 9 + k * (w / 2 - 2)
                        b.rect(wx, y, 14, 18, mix(body, white, 0.35)); b.rect(wx + 1, y + 1, 12, 17, mix(RGB("#7fb4c8"), body, 0.35)); b.rect(wx + 7, y + 1, 1, 17, mix(body, white, 0.35))
                        if h2(j, k, n) > 0.5 { b.rect(wx + 1, y + 1, 5, 12, mix([RGB("#e88080"), RGB("#f0d080"), RGB("#90b8d8")][(j + k) % 3], body, 0.3)) }
                    }
                    let rail = mix(body, dark, 0.3)
                    b.rect(x + 4, y + 18, w - 8, 2, rail); b.rect(x + 4, y + 26, w - 8, 1, rail)
                    for i in stride(from: x + 4, to: x + w - 4, by: 5) { b.rect(i, y + 18, 1, 9, rail) }
                    for i in 0..<4 where h2(i, j, n + 4) > 0.35 { K.ellipse(b, x + 10 + i * 13, y + 17, 5, 3.4, mix(RGB("#5ca050"), body, 0.25)); b.set(x + 9 + i * 13, y + 15, RGB("#ffb0c0")) }
                    j += 1
                }
            }
            for i in 0..<6 { cloud(b, 96 + (i % 2 == 0 ? -14 : 16), 60 + i * H / 6, w: 34 - i, white: RGB("#fffaf0"), shade: RGB("#f4d8c0"), seed: i) }
        case .laundry:
            // rooftops, and other people's washing
            disc(b, 60, H * 2 / 5, r: 26, RGB("#fff4c8"), glow: RGB("#ffd890"))
            for i in 0..<5 { house(b, i * 42 - 10, H * 3 / 5 + Int(h2(i, 1) * 60), 38, fade(RGB("#c86c70"), 0.45), lit: RGB("#fff0b0"), i) }
            for i in 0..<4 { house(b, i * 56 - 20, H * 3 / 4 + Int(h2(i, 2) * 50), 50, fade(RGB("#9c4c64"), 0.18), lit: RGB("#ffe08a"), i + 9) }
            for (i, y) in stride(from: 50, to: H - 40, by: 74).enumerated() {
                let line = fade(RGB("#7a3c50"), 0.3)
                for x in 0..<W { let s = Double(x) / Double(W - 1); b.set(x, y + Int(36 * s * (1 - s)), line) }
                for k in 0..<7 where h2(k, i, 5) > 0.25 {
                    let x = 8 + k * 26, s = Double(x) / Double(W - 1), yy = y + Int(36 * s * (1 - s)) + 1, c = fade([RGB("#e8788c"), RGB("#fff0dc"), RGB("#78a8d0"), RGB("#f0c060"), RGB("#88b888")][(k + i * 2) % 5], 0.35)
                    switch (k + i) % 3 {
                    case 0: b.rect(x, yy, 14, 10, c); b.rect(x - 3, yy, 4, 5, c); b.rect(x + 13, yy, 4, 5, c)
                    case 1: b.rect(x, yy, 18, 14, c); b.rect(x, yy + 10, 18, 1, mix(c, white, 0.5))
                    default: b.rect(x, yy, 4, 9, c); b.rect(x + 2, yy + 7, 5, 3, c); b.rect(x + 9, yy, 4, 9, c); b.rect(x + 11, yy + 7, 5, 3, c)
                    }
                }
            }
        case .station:
            // an iron roof, a big clock, and the town going past
            for i in 0..<6 { house(b, i * 36 - 14, H / 2 + Int(h2(i, 3) * 90), 34, fade(RGB("#4c3c68"), 0.32), lit: RGB("#ffd890"), i + 3) }
            let iron = mix(th.near, dark, 0.15)
            for x in [14, 170] {
                b.rect(x, 0, 8, H, iron); b.rect(x + 1, 0, 1, H, mix(iron, white, 0.25))
                for y in stride(from: 10, to: H, by: 44) { b.rect(x - 2, y, 12, 4, mix(iron, white, 0.12)) }
            }
            for (n, y) in stride(from: 40, to: H, by: 132).enumerated() {
                for i in 0...148 { let s = Double(i) / 148, r = Int(34 * (1 - 4 * (s - 0.5) * (s - 0.5))); b.rect(22 + i, y - r + 34, 1, 4, iron); if i % 12 == 0 { b.rect(22 + i, y - r + 36, 1, r + 6, iron) } }
                b.rect(22, y + 40, 148, 3, iron)
                K.ellipse(b, 96, y + 62, 17, 17, iron); K.ellipse(b, 96, y + 62, 14, 14, RGB("#fff4d4")); b.rect(95, y + 43, 2, 4, iron)
                for h in 0..<12 { let a = Double(h) / 12 * 2 * .pi; b.rect(96 + Int(11 * sin(a)), y + 62 - Int(11 * cos(a)), 1, 1, iron) }
                // (twenty to ten, always)
                for r in 0..<8 { b.set(96 - r * 7 / 8, y + 62 + r / 2 - 2, RGB("#a83838")); b.set(96 - r, y + 62 + r / 3, iron) }
                _ = n
            }
        case .kitchen:
            // tiles, with the pans hung up and the jars out: you're about as tall as a teaspoon
            for y in 0..<H { for x in 0..<W {
                let i = x / 24, j = y / 24, e = x % 24 == 0 || y % 24 == 0
                b.set(x, y, e ? mix(th.far, white, 0.5) : (i + j) % 2 == 0 ? mix(th.skyTop, th.far, 0.35) : mix(th.skyBottom, th.far, 0.15))
            } }
            for (i, y) in stride(from: 30, to: H, by: 118).enumerated() {
                let x = i % 2 == 0 ? 34 : 146, pan = mix([RGB("#c87858"), RGB("#708ca0"), RGB("#d8a850")][i % 3], th.far, 0.3)
                b.rect(0, y, W, 3, mix(RGB("#a89078"), th.far, 0.3))
                b.rect(x - 2, y + 2, 4, 26, mix(pan, dark, 0.2)); K.ellipse(b, x, y + 48, 26, 24, mix(pan, dark, 0.2)); K.ellipse(b, x, y + 47, 24, 22, pan); K.ellipse(b, x - 4, y + 43, 15, 13, mix(pan, white, 0.25))
                let u = i % 2 == 0 ? 120 : 62
                b.rect(u, y + 2, 3, 34, mix(RGB("#a0a8b0"), th.far, 0.25)); K.ellipse(b, u + 1, y + 42, 8, 11, mix(RGB("#a0a8b0"), th.far, 0.25))
                b.rect(u + 26, y + 2, 2, 24, mix(RGB("#a0a8b0"), th.far, 0.25)); for k in 0..<4 { b.rect(u + 21 + k * 4, y + 26, 2, 18, mix(RGB("#a0a8b0"), th.far, 0.25)) }
            }
        case .moon:
            for i in 0..<(H / 3) { let x = Int(h2(i, 11) * Double(W)), y = Int(h2(i, 12) * Double(H)); b.set(x, y, h2(i, 13) > 0.8 ? RGB("#ffe8b0") : white, 90 + h2(i, 14) * 165) }
            for i in 0..<(H * 2) { let s = Double(i) / Double(H * 2), x = Int(s * 260 - 40 + (h2(i, 15) - 0.5) * 60), y = Int(Double(H) * (0.8 - s * 0.7) + (h2(i, 16) - 0.5) * 70); b.set(x, y, RGB("#8c80d8"), 34) }
            // home
            let ex = 138, ey = H / 5
            K.ellipse(b, ex, ey, 37, 37, RGB("#5c90f0"), 60); K.ellipse(b, ex, ey, 33, 33, RGB("#3c78d8")); K.ellipse(b, ex - 3, ey - 3, 29, 29, RGB("#5498ec"))
            for (dx, dy, rx, ry) in [(-14, -10, 11.0, 7.0), (-8, 2, 6.0, 9.0), (12, -4, 9.0, 11.0), (16, 12, 6.0, 5.0), (-18, 16, 5.0, 3.0)] { K.ellipse(b, ex + dx, ey + dy, rx, ry, RGB("#68b868")); K.ellipse(b, ex + dx - 1, ey + dy - 1, rx - 2, ry - 2, RGB("#90d080")) }
            for (dx, dy, w) in [(-24, -18, 26), (-6, 10, 32), (4, -22, 18)] { b.rect(ex + dx, ey + dy, w, 2, white, 220); b.rect(ex + dx + 4, ey + dy + 2, w - 9, 1, white, 170) }
            for i in 0..<9 { K.ellipse(b, i * 26 - 6, H - 12 + Int(h2(i, 5) * 10), 24, 22, mix(th.near, th.skyBottom, 0.35)) }
            for i in 0..<5 { K.ellipse(b, 18 + i * 40, H - 14 + i % 2 * 5, 9, 3, mix(th.near, dark, 0.1)) }
        case .fair:
            for i in 0..<70 { b.set(Int(h2(i, 21) * Double(W)), Int(h2(i, 22) * Double(H) * 0.7), white, 60 + h2(i, 23) * 120) }
            for (i, x) in [-8, 46, 112, 156].enumerated() {
                let top = H - 92 + i % 2 * 18, c = [RGB("#c84c68"), RGB("#4c78a8"), RGB("#d8a048"), RGB("#6c4c98")][i], w = 54
                for j in 0..<30 { let half = j * w / 60 + 1; for q in -half..<half { b.set(x + w / 2 + q, top + j, mix(((q + 100) / 5) % 2 == 0 ? c : RGB("#f0e0d0"), th.skyBottom, 0.45)) } }
                for q in 0..<w { b.rect(x + q, top + 30, 1, H - top, mix((q / 7) % 2 == 0 ? c : RGB("#f0e0d0"), th.skyBottom, 0.55)) }
                b.rect(x + w / 2, top - 8, 1, 8, c); b.rect(x + w / 2 + 1, top - 8, 6, 4, c)
            }
            for (i, y) in stride(from: 24, to: H - 90, by: 96).enumerated() {
                for x in 0..<W { let s = Double(x) / Double(W - 1); b.set(x, y + Int(80 * s * (1 - s)) + (i % 2 == 0 ? x / 9 : (W - x) / 9), mix(th.near, white, 0.15)) }
            }
        case .cat:
            // striped paper, a shelf of enormous books, and somebody who's noticed you
            for y in 0..<H { for x in 0..<W where (x / 12) % 2 == 0 { b.set(x, y, mix(th.far, th.skyTop, 0.35)) } }
            for (n, y) in stride(from: H - 60, to: 0, by: -190).enumerated() {
                b.rect(0, y, W, 7, mix(th.woodDark, th.near, 0.35)); b.rect(0, y, W, 2, mix(th.wood, th.near, 0.35))
                var x = 4 + n * 9, i = 0
                while x < W - 8 { let w = 9 + Int(h2(i, n, 31) * 9), h = 48 + Int(h2(i, n, 32) * 34); if h2(i, n, 34) > 0.22 { let c = mix([RGB("#a84c48"), RGB("#486c88"), RGB("#c89848"), RGB("#587c58"), RGB("#785888")][Int(h2(i, n, 33) * 5)], th.near, 0.45); b.rect(x, y - h, w, h, c); b.rect(x, y - h, 1, h, mix(c, white, 0.2)); b.rect(x + 2, y - h + 7, w - 4, 2, mix(c, RGB("#ffe0a0"), 0.5)); b.rect(x + 2, y - 12, w - 4, 1, mix(c, RGB("#ffe0a0"), 0.5)) }; x += w + 1; i += 1 }
            }
        case .bath:
            for y in 0..<H { for x in 0..<W { let e = (x + (y / 14 % 2) * 14) % 28 == 0 || y % 14 == 0; b.set(x, y, e ? mix(th.far, white, 0.55) : mix(th.skyTop, th.skyBottom, h2((x + (y / 14 % 2) * 14) / 28, y / 14, 41) * 0.8)) } }
            // the shower curtain down one side, bottles along the other
            for y in 0..<H { for x in 0..<30 { let f = (x + Int(2 * cosLite(Double(y) * 0.03))) % 10; b.set(x, y, mix(f < 4 ? RGB("#ffb8c4") : f < 8 ? RGB("#f498a8") : RGB("#d87c90"), th.far, 0.25)) } }
            for y in stride(from: 12, to: H, by: 30) { K.ellipse(b, 8 + (y / 30 % 2) * 12, y, 4, 4, RGB("#fff4f4"), 150) }
            for (n, y) in stride(from: H - 150, to: 30, by: -210).enumerated() {
                b.rect(126, y, 66, 5, mix(RGB("#ffffff"), th.far, 0.3)); b.rect(126, y + 5, 66, 1, th.near)
                for (i, (dx, w, h, c)) in [(6, 14, 34, "#f0a860"), (26, 10, 44, "#88b8e0"), (42, 16, 26, "#b0d890")].enumerated() { let q = mix(RGB(c), th.far, 0.3); b.rect(126 + dx, y - h, w, h, q); b.rect(126 + dx + 1, y - h, 2, h, mix(q, white, 0.5)); b.rect(126 + dx + w / 2 - 3, y - h - 6, 6, 6, mix(q, dark, 0.15)); b.rect(126 + dx + 2, y - h / 2, w - 4, 8, white, 190); _ = i + n }
            }
        case .dark:
            for y in 0..<H { for x in 0..<W { let p = x / 18; b.set(x, y, x % 18 == 0 ? th.near : mix(th.skyTop, th.far, h2(p, 51) * 0.7 + (h2(x, y / 9, 52) > 0.9 ? 0.2 : 0))) } }
            for (i, y) in stride(from: 60, to: H, by: 150).enumerated() {
                b.rect(0, y, W, 9, mix(th.near, dark, 0.15)); b.rect(0, y, W, 1, th.far)
                let x = i % 2 == 0 ? 120 : 30
                b.rect(x, y - 34, 36, 34, mix(RGB("#7c5c40"), th.near, 0.35)); b.rect(x + 2, y - 32, 32, 14, mix(RGB("#a08058"), th.near, 0.4)); b.rect(x + 16, y - 22, 5, 5, RGB("#c8a050"))
                K.ellipse(b, 176 - x, y - 26, 13, 17, mix(RGB("#c8a868"), th.near, 0.3)); K.ellipse(b, 176 - x, y - 26, 10, 14, mix(RGB("#8898b0"), th.near, 0.35)); for k in 0..<16 { b.set(170 - x + k / 2, y - 18 - k, white, 90) }
            }
        case .newyear:
            for i in 0..<7 { house(b, i * 30 - 12, H - 150 + Int(h2(i, 61) * 80), 27, mix(th.near, th.skyBottom, 0.2), lit: RGB("#ffd890"), i + 30) }
            // the town's clock, a minute to
            b.rect(76, H - 262, 42, 262, mix(th.near, dark, 0.2)); for j in 0..<26 { b.rect(97 - j * 21 / 26, H - 288 + j, j * 42 / 26 + 1, 1, mix(th.near, dark, 0.35)) }
            K.ellipse(b, 97, H - 236, 17, 17, RGB("#c8a050")); K.ellipse(b, 97, H - 236, 15, 15, RGB("#fff4d0")); b.rect(96, H - 249, 2, 14, th.ink); for r in 0..<12 { b.set(97 - r / 7, H - 236 - r, RGB("#a83838")) }
            for (i, y) in stride(from: 26, to: H - 200, by: 40).enumerated() { cloud(b, Int(h2(i, 62) * Double(W)), y, w: 60 + Int(h2(i, 63) * 40), white: mix(RGB("#5c5c90"), th.skyTop, 0.3), shade: mix(RGB("#383868"), th.skyTop, 0.3), seed: i) }
        case .tower: break
        }
    }

    /// what moves back there
    private static func alive(_ b: PixelBuffer, _ th: Theme, y0: Int, tall: Int, clock: Double) {
        let W = b.w, H = b.h
        switch th.place {
        case .moon:
            for i in 0..<10 where sin(clock * 2 + Double(i) * 1.7) > 0.55 { let x = Int(h2(i, 71) * 180) + 4, y = Int(h2(i, 72) * Double(tall)) - y0; b.rect(x - 1, y, 3, 1, white, 170); b.rect(x, y - 1, 1, 3, white, 170) }
        case .fair, .newyear:
            if th.place == .fair {
                // the bulbs along the strings
                for (i, y) in stride(from: 24, to: tall - 90, by: 96).enumerated() {
                    for k in 0..<13 { let x = 6 + k * 15, s = Double(x) / Double(W - 1), yy = y + Int(80 * s * (1 - s)) + (i % 2 == 0 ? x / 9 : (W - x) / 9) - y0; if yy < -4 || yy > H { continue }
                        let on = (k + Int(clock * 2)) % 3 != 0, c = [RGB("#ffd860"), RGB("#ff7890"), RGB("#70d8f0"), RGB("#90f0a0")][k % 4]; if on { K.ellipse(b, x, yy + 3, 4, 4, c, 60) }; b.rect(x - 1, yy + 1, 3, 4, on ? c : mix(c, th.near, 0.6)) }
                }
            }
            // fireworks
            for i in 0..<4 {
                let period = 3.2 + Double(i) * 0.7, u = (clock + Double(i) * 1.3) / period, n = Int(u), k = u - Double(n)
                let x = 20 + Int(h2(n, i, 81) * 150), y = 30 + Int(h2(n, i, 82) * Double(H - 150)), c = [RGB("#ffd860"), RGB("#ff7890"), RGB("#70d8f0"), RGB("#c090ff")][(n + i) % 4]
                if k < 0.2 { b.rect(x, y + Int((0.2 - k) * 500), 1, 5, RGB("#fff0c0"), 180) } else if k < 0.75 {
                    let q = (k - 0.2) / 0.55, r = 30 * (1 - (1 - q) * (1 - q)), a = 230 * (1 - q)
                    for s in 0..<18 { let an = Double(s) / 18 * 2 * .pi, rr = r * (s % 2 == 0 ? 1 : 0.62); b.rect(x + Int(cos(an) * rr), y + Int(sin(an) * rr + q * q * 10), 2, 2, s % 3 == 0 ? white : c, a) }
                }
            }
            if th.place == .newyear { for i in 0..<60 { let k = (clock * 1.9 + h2(i, 83)).part, x = Int(h2(i, 84) * 230 - k * 34), y = Int(k * Double(H + 20)) - 10; b.rect(x, y, 1, 5, RGB("#a8c0f0"), 90) } }
        case .cat:
            // two eyes over the top of the books, and they follow you about
            let y = H / 3 + Int(6 * cosLite(clock * 0.5)), shut = clock.truncatingRemainder(dividingBy: 5.3) < 0.18, look = Int(5 * cosLite(clock * 0.7)), fur = RGB("#d8843c"), dark = RGB("#a85c28")
            for (sx, f) in [(52, 1), (140, -1)] { for j in 0..<26 { b.rect(sx - (f > 0 ? j / 3 : j * 2 / 3), y - 54 + j, j, 1, j > 8 ? fur : dark) } }
            K.ellipse(b, 96, y, 68, 40, fur)
            for q in [-14, 0, 14] { for j in 0..<16 { b.rect(96 + q - 2, y - 38 + j + abs(q) / 5, 4 - j / 6, 1, dark) } }
            for ex in [66, 126] {
                if shut { b.rect(ex - 13, y, 26, 2, dark) } else { K.ellipse(b, ex, y, 14, 12, RGB("#2c1c18")); K.ellipse(b, ex, y, 12, 10, RGB("#c8e070")); K.ellipse(b, ex + look, y, 4, 9, RGB("#1c1414")); b.rect(ex + look - 5, y - 5, 3, 3, white) }
            }
            K.ellipse(b, 96, y + 22, 20, 12, RGB("#f4d8b0")); b.sprite(["ppppp", ".ppp.", "..p.."], ["p": RGB("#e87888")], 94, y + 13)
            for (sx, d) in [(76, -1), (116, 1)] { for l in 0..<3 { for i in 0..<34 { b.set(sx + d * i, y + 20 + l * 5 + i * (l - 1) / 7, RGB("#fff4e0"), 170) } } }
        case .bath:
            for i in 0..<12 { let k = (clock * 0.09 + h2(i, 91)).part, r = 2 + h2(i, 92) * 5, x = 34 + Int(h2(i, 93) * 150 + 5 * cosLite(clock + Double(i))), y = H - Int(k * Double(H + 20)) + 10; K.ellipse(b, x, y, r, r, white, 60); K.ellipse(b, x, y, r - 1.4, r - 1.4, th.skyTop, 90); b.rect(x - Int(r / 2), y - Int(r / 2), 2, 1, white) }
        case .laundry, .balcony:
            for i in 0..<3 { let k = (clock * (0.04 + 0.01 * Double(i)) + h2(i, 95)).part, x = Int(k * 230) - 20, y = Int(h2(i, 96) * Double(tall)) - y0, f = Int(clock * 5 + Double(i)) % 2; b.sprite(f == 0 ? ["k...k", ".k.k.", "..k.."] : [".....", "kk.kk", "..k.."], ["k": mix(th.ink, th.skyBottom, 0.35)], x, y) }
        default: break
        }
    }

    /* ---------- ledges ---------- */

    static func placeLedge(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, left: Bool, right: Bool) {
        let c = x / T, r = y / T, n = Int(h2(c, r, 7) * 10), x0 = left ? 1 : 0, x1 = right ? T - 1 : T, w = x1 - x0
        func slab(_ base: RGB, _ light: RGB, _ dark: RGB, _ h: Int = 6) {
            b.rect(x + x0, y, w, h, base); b.rect(x + x0, y, w, 1, th.ink); b.rect(x + x0, y + 1, w, 1, light); b.rect(x + x0, y + h - 2, w, 1, dark); b.rect(x + x0, y + h - 1, w, 1, th.ink)
            if left { b.rect(x, y + 1, 1, h - 2, th.ink) }; if right { b.rect(x + T - 1, y + 1, 1, h - 2, th.ink) }
        }
        switch th.place {
        case .balcony:
            // a window box, with something in flower along it
            for i in stride(from: x0 + 1, to: x1 - 3, by: 5) { let g = h2(x + i, r, 3); b.rect(x + i, y + 7, 1, 2 + Int(g * 5), RGB("#4c9444")); b.rect(x + i + 1, y + 7, 1, 1 + Int(g * 3), RGB("#78c058")) }
            slab(th.wood, th.woodLight, th.woodDark, 8); b.rect(x + x0, y + 3, w, 1, th.woodDark)
            if n > 5 { b.rect(x + 7, y + 9, 3, 3, [RGB("#ff8098"), RGB("#ffd058"), RGB("#ffffff")][n % 3]); b.set(x + 8, y + 10, RGB("#c86020")) }
        case .laundry:
            // a line with the wash on it: you run along the rope
            b.rect(x, y, T, 1, th.ink); b.rect(x, y + 1, T, 2, RGB("#f4ead8")); b.rect(x, y + 3, T, 1, th.ink)
            let q = [RGB("#e8788c"), RGB("#f8f0e0"), RGB("#78a8d8"), RGB("#f0c060"), RGB("#80b890")][n % 5], d = mix(q, RGB("#000000"), 0.25)
            switch n % 3 {
            case 0: b.rect(x + 1, y + 4, 14, 13, d); b.rect(x + 2, y + 4, 12, 12, q); b.rect(x + 2, y + 11, 12, 2, white, 150)
            case 1: b.rect(x + 3, y + 4, 10, 12, d); b.rect(x + 4, y + 4, 8, 11, q); b.rect(x + 0, y + 4, 4, 5, q); b.rect(x + 12, y + 4, 4, 5, q); b.rect(x + 6, y + 4, 4, 2, d)
            default: b.rect(x + 2, y + 4, 4, 10, q); b.rect(x + 3, y + 12, 5, 3, q); b.rect(x + 9, y + 4, 4, 8, d); b.rect(x + 10, y + 10, 5, 3, d)
            }
            b.rect(x + 3, y - 1, 1, 4, RGB("#c89060")); b.rect(x + 12, y - 1, 1, 4, RGB("#c89060"))
        case .station:
            slab(RGB("#8c8698"), RGB("#e0dce8"), RGB("#585068"), 8); b.rect(x + x0, y + 2, w, 2, c % 1 == 0 ? RGB("#f0c840") : th.wood)
            for i in stride(from: x0 + 2, to: x1 - 2, by: 4) { b.rect(x + i, y + 8, 1, 3, th.ink, 200) }
        case .kitchen:
            slab(th.wood, th.woodLight, th.woodDark, 7)
            if left || right { let bx = left ? x + 3 : x + T - 6; b.rect(bx, y + 7, 3, 7, RGB("#8c9498")); b.rect(bx + 1, y + 7, 1, 7, RGB("#c8d0d4")) }
            if n > 6 && !left && !right { b.rect(x + 6, y + 7, 4, 3, RGB("#c8d0d4")); b.rect(x + 7, y + 10, 2, 6, RGB("#a8b0b8")) }
        case .moon:
            slab(th.wood, white, th.woodDark, 8); b.rect(x + 3 + n % 6, y + 3, 4, 2, th.woodDark); for i in 0..<w where h2(x + i, r, 9) > 0.5 { b.set(x + x0 + i, y + 8, th.woodDark) }
        case .fair:
            slab(th.wood, th.woodLight, th.woodDark, 6)
            for i in 0..<T { let k = i % 8; let hh = k < 4 ? k + 1 : 8 - k; b.rect(x + i, y + 6, 1, hh + 1, (x + i) / 8 % 2 == 0 ? RGB("#d85070") : RGB("#fff0e0")) }
        case .cat:
            slab(th.wood, th.woodLight, th.woodDark, 8); b.rect(x + x0, y + 4, w, 1, th.woodDark)
            if left || right { let bx = left ? x + 2 : x + T - 6; b.rect(bx, y + 8, 4, 5, th.woodDark); b.rect(bx + (left ? 0 : 1), y + 13, 3, 3, th.woodDark) }
        case .bath:
            slab(RGB("#e4f4f8"), white, RGB("#a0c4d0"), 6); if n > 5 { b.rect(x + 3, y + 6, 10, 8, RGB("#ffc4cc")); b.rect(x + 3, y + 12, 10, 1, RGB("#e890a0")) }
        case .dark:
            slab(th.wood, th.woodLight, th.woodDark, 6); if n > 7 { b.rect(x + 7, y + 6, 1, 5, RGB("#a8a0a8")) }
        case .newyear:
            slab(th.wood, th.woodLight, th.woodDark, 6); for i in 0..<T { let k = (x + i) % 10; b.set(x + i, y + 6 + (k < 5 ? k : 10 - k), th.woodDark) }
        case .tower: break
        }
    }

    /* ---------- what you ride ---------- */

    static func placeMover(_ b: PixelBuffer, _ m: Platform.Mover, _ x: Int, _ y: Int, _ w: Int, _ th: Theme, t: Double) {
        func box(_ dx: Int, _ dy: Int, _ bw: Int, _ bh: Int, _ c: RGB) { b.rect(x + dx, y + dy, bw, bh, th.ink); b.rect(x + dx + 1, y + dy + 1, bw - 2, bh - 2, c) }
        switch m.kind {
        case .train where th.place == .newyear:
            for (i, k) in stride(from: 6, to: w - 4, by: 11).enumerated() { K.ellipse(b, x + k + 3, y + 8 + i % 2 * 2, 10, 8, RGB("#5c6498")) }
            for (i, k) in stride(from: 6, to: w - 4, by: 11).enumerated() { K.ellipse(b, x + k + 3, y + 6 + i % 2, 9, 5.4, RGB("#a4b0dc")) }
            b.rect(x + 3, y, w - 6, 3, RGB("#e0e8ff"))
        case .train:
            // a carriage: a flat roof to stand on, lit windows, wheels on the rail
            let c = m.dx > 0 ? RGB("#c84c48") : RGB("#3c7c78")
            box(0, 0, w, 27, c); b.rect(x + 1, y + 1, w - 2, 2, mix(c, white, 0.55)); b.rect(x + 1, y + 3, w - 2, 2, mix(c, RGB("#000000"), 0.35)); b.rect(x + 1, y + 20, w - 2, 2, RGB("#f4d890"))
            for k in stride(from: 6, to: w - 12, by: 14) { b.rect(x + k, y + 8, 9, 9, th.ink); b.rect(x + k + 1, y + 9, 7, 7, RGB("#ffe8a0")); if h2(k, Int(m.y), 5) > 0.5 { b.rect(x + k + 3, y + 11, 3, 5, RGB("#7c5048")) } }
            for k in stride(from: 6, to: w - 6, by: 16) { K.ellipse(b, x + k + 2, y + 27, 4, 4, th.ink); K.ellipse(b, x + k + 2, y + 27, 2, 2, RGB("#a8a4b4")) }
            let nose = m.dx > 0 ? x + w - 3 : x; b.rect(nose, y + 18, 3, 4, RGB("#fff8d0")); for i in 0..<22 { b.rect(m.dx > 0 ? x + w + i : x - 1 - i, y + 18 - i / 5, 1, 4 + i / 3, RGB("#fff0b0"), 90 - Double(i) * 4) }
        case .wheel:
            // a cabin hung from the rim, its floor to stand on
            let c = [RGB("#e85c78"), RGB("#f0b040"), RGB("#4ca8c8"), RGB("#70b860")][Int(m.phase * 4) % 4]
            b.rect(x + w / 2 - 1, y - 24, 2, 8, th.ink)
            for i in 0..<w { let k = abs(i - w / 2); b.rect(x + i, y - 18 + k / 5, 1, 5, (i / 5) % 2 == 0 ? c : RGB("#fff4e0")) }
            b.rect(x + 1, y - 12, 1, 12, th.ink); b.rect(x + w - 2, y - 12, 1, 12, th.ink)
            box(-1, 0, w + 2, 9, c); b.rect(x, y + 1, w, 2, mix(c, white, 0.6)); b.rect(x + w / 2 - 2, y + 4, 4, 2, RGB("#fff4b0"))
        case .once:
            // a duck, with the water carrying it
            let bob = Int((1.4 * cosLite(t * 3 + Double(x))).rounded()), yy = y + bob, f = m.x < 48 ? 1 : -1
            K.ellipse(b, x + w / 2, yy + 9, Double(w) / 2, 9, th.ink); K.ellipse(b, x + w / 2, yy + 9, Double(w) / 2 - 1.4, 7.8, RGB("#ffd040")); K.ellipse(b, x + w / 2 - f * 3, yy + 6, Double(w) / 2 - 6, 4, RGB("#ffe888"))
            let hx = f > 0 ? x + w - 3 : x + 3
            K.ellipse(b, hx, yy - 3, 8, 8, th.ink); K.ellipse(b, hx, yy - 3, 6.8, 6.8, RGB("#ffd040")); b.rect(hx + f * 2 - 1, yy - 6, 2, 3, th.ink); b.rect(f > 0 ? hx + 6 : hx - 11, yy - 3, 6, 3, RGB("#f08030")); b.rect(x + 5, y, w - 10, 2, RGB("#fff4b8"))
        case .slide:
            switch th.place {
            case .balcony:
                // a sunflower that's in a hurry (its stalk's in placeRigs, behind the ledges)
                for i in 0..<9 { K.ellipse(b, x + 3 + i * (w - 6) / 8, y + 5 + (i % 2) * 3, 5, 5, RGB("#f4a828")) }
                for i in 0..<8 { K.ellipse(b, x + 6 + i * (w - 12) / 7, y + 4, 4, 3.4, RGB("#ffd048")) }
                b.rect(x + 2, y, w - 4, 4, RGB("#7c4c28")); b.rect(x + 2, y, w - 4, 1, RGB("#b07840")); for i in stride(from: 4, to: w - 4, by: 4) { b.set(x + i, y + 2, RGB("#4c2c18")) }
            case .moon:
                // somebody's flying saucer
                K.ellipse(b, x + w / 2, y + 6, Double(w) / 2 + 3, 6, th.ink); K.ellipse(b, x + w / 2, y + 5, Double(w) / 2 + 2, 5, RGB("#a8b0d8")); b.rect(x, y, w, 2, RGB("#f0f4ff"))
                for i in 0..<4 { let on = (i + Int(t * 4)) % 4 == 0; b.rect(x + 2 + i * (w - 6) / 3, y + 6, 3, 2, on ? RGB("#fff080") : RGB("#58c090")) }
                for j in 0..<20 { let q = j / 2 + 4; b.rect(x + w / 2 - q, y + 12 + j, q * 2, 1, RGB("#a0ffc8"), 70 - Double(j) * 3) }
            case .cat:
                // a clockwork mouse
                b.rect(x, y, w, 2, RGB("#e4e0ec")); K.ellipse(b, x + w / 2, y + 7, Double(w) / 2, 8, th.ink); K.ellipse(b, x + w / 2, y + 7, Double(w) / 2 - 1.2, 6.8, RGB("#a8a4b4")); b.rect(x, y, w, 2, RGB("#e4e0ec"))
                K.ellipse(b, x + w - 6, y + 1, 4, 4, RGB("#e890a0")); b.rect(x + w - 5, y + 6, 2, 2, th.ink); b.rect(x + w, y + 8, 2, 2, RGB("#e87888")); for i in 0..<14 { b.set(x - i, y + 9 + Int(2 * cosLite(Double(i) * 0.7 + t * 6)), RGB("#e890a0")) }
                let k = Int(t * 6) % 2; b.rect(x + w / 2 - 3, y - 7, 1, 7, RGB("#f0c840")); b.rect(x + w / 2 - 6 + k, y - 9, 7 - 2 * k, 4, RGB("#f0c840"))
            case .dark:
                // a lantern on a pulley
                b.rect(x, y, w, 5, th.woodDark); b.rect(x, y, w, 1, th.ink); b.rect(x, y + 1, w, 2, th.woodLight); K.ellipse(b, x + w / 2, y + 12, 5, 6, RGB("#ffb840")); K.ellipse(b, x + w / 2, y + 12, 3, 4, RGB("#fff0a0"))
            default: mover(b, x, y, w, unplaced(th), t: t)
            }
        }
    }

    private static func unplaced(_ th: Theme) -> Theme { var t = th; t.place = .tower; return t }

    /// the sunflower's stalk, from its pot up to wherever the flower's got to. It stays where it is and grows: everything
    /// goes by its height in the level. (It went by the flower: the stripes swapped with every pixel it moved, and the
    /// whole stalk went as soon as the flower was off the top of the screen.)
    static func stalk(_ b: PixelBuffer, _ L: Platform.Level, _ m: Platform.Mover, camY: Int, t: Double) {
        let mid = Int((m.x + m.w / 2) * Double(S)), col = Int((m.x + m.w / 2) / Platform.tile)
        guard let row = (Int(m.y / Platform.tile)..<L.height).first(where: { L.at(col, $0) == Platform.ground }) else { return }
        let foot = row * T, head = Int((Platform.moverAt(m, t).y * Double(S)).rounded()) + 8
        func bend(_ y: Int) -> Int {
            // (straight at both ends, to meet the flower and the pot)
            let k = Swift.min(1, Double(Swift.min(y - head, foot - y)) / 26)
            return Int((3 * cosLite(Double(y) * 0.055) * Swift.max(0, k)).rounded())
        }
        let dark = RGB("#3c7c3c"), green = RGB("#5cac50"), light = RGB("#8cd06c")
        for y in Swift.max(head, camY)..<Swift.max(head, camY, Swift.min(foot - 8, camY + b.h)) {
            let x = mid + bend(y)
            b.rect(x - 2, y - camY, 5, 1, dark); b.rect(x - 1, y - camY, 3, 1, green); if y % 7 < 4 { b.rect(x - 1, y - camY, 1, 1, light) }
        }
        // leaves, each opening as the flower gets above it
        for (i, y) in stride(from: foot - 34, to: head, by: -30).enumerated() {
            let open = Swift.min(1, Double(y - head) / 30), len = Int((13 * open).rounded()), d = i % 2 == 0 ? 1 : -1, yy = y - camY
            if len < 2 || yy < -12 || yy > b.h + 12 { continue }
            for j in 0..<len {
                let h = Int((3.4 * sin(Double(j + 1) / Double(len + 1) * 3.1416)).rounded()), x = mid + bend(y) + d * (3 + j), up = j / 3
                b.rect(x, yy - up - h, 1, h * 2 + 1, dark); if h > 0 { b.rect(x, yy - up - h + 1, 1, h * 2 - 1, green); b.set(x, yy - up, light) }
            }
        }
        // the pot
        let py = foot - 14 - camY
        if py < b.h, py > -20 {
            let ink = RGB("#4c2418")
            b.rect(mid - 9, py, 19, 5, ink); b.rect(mid - 8, py + 1, 17, 3, RGB("#dc7c4c")); b.rect(mid - 8, py + 1, 17, 1, RGB("#f4a878"))
            for j in 0..<9 { let q = 7 - j / 4; b.rect(mid - q - 1, py + 5 + j, q * 2 + 3, 1, ink); b.rect(mid - q, py + 5 + j, q * 2 + 1, 1, RGB("#c4643c")); b.rect(mid - q + 1, py + 5 + j, 2, 1, RGB("#e89064")) }
            b.rect(mid - 6, py - 1, 13, 1, RGB("#5c3824"))
        }
    }

    /// what's behind the things you ride: the rails, and the wheels' spokes
    static func placeRigs(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, camY: Int, t: Double) {
        for m in L.movers {
            let y = Int(m.y) * S - camY
            if m.kind == .train, th.place != .newyear {
                b.rect(0, y + 30, b.w, 2, RGB("#b8b4c8")); b.rect(0, y + 32, b.w, 1, th.ink); for x in stride(from: 2, to: b.w, by: 9) { b.rect(x, y + 33, 5, 3, RGB("#6c4c40")) }
            }
        }
        if th.place == .balcony { for m in L.movers where m.kind == .slide { stalk(b, L, m, camY: camY, t: t) } }
        var done = Set<Int>()
        for m in L.movers where m.kind == .wheel {
            let key = Int(m.y); if done.contains(key) { continue }; done.insert(key)
            let cx = (m.x + m.w / 2) * Double(S), cy = m.y * Double(S) - Double(camY) - 24, R = abs(m.dx) * Double(S)
            // its legs, down to the ground if that's near (they stopped in mid-air)
            let hc = Int((m.x + m.w / 2) / Platform.tile), hr = Int(m.y / Platform.tile), floor = (hr..<Swift.max(hr + 1, L.height)).first { L.at(hc, $0) == Platform.ground }.map { $0 * T - camY - Int(cy) } ?? 999, legs = floor < 260 ? floor : 130
            if cy < -Swift.max(R, Double(legs)) - 20 || cy > Double(b.h) + R + 20 { continue }   // (its legs hang further down than it does)
            let rim = mix(th.near, RGB("#d8c8f0"), 0.45)
            let a0 = (t / m.period) * 2 * .pi * (m.dx < 0 ? -1 : 1)
            for i in 0..<360 { let a = Double(i) / 360 * 2 * .pi; for q in [0.0, 5.0] { b.set(Int(cx + cos(a) * (R - q)), Int(cy + sin(a) * (R - q)), rim) } }
            for s in 0..<12 { let a = a0 + Double(s) / 12 * 2 * .pi; for q in stride(from: 6.0, to: R, by: 1) { b.set(Int(cx + cos(a) * q), Int(cy + sin(a) * q), rim, 190) }; if (s + Int(t * 3)) % 2 == 0 { b.rect(Int(cx + cos(a) * R) - 1, Int(cy + sin(a) * R) - 1, 3, 3, RGB("#ffe080")) } }
            for j in 0..<legs { let y = Int(cy) + j; if y >= b.h { break }; b.rect(Int(cx) - 2 - j / 4, y, 3, 1, rim); b.rect(Int(cx) + j / 4, y, 3, 1, rim) }
            K.ellipse(b, Int(cx), Int(cy), 8, 8, th.ink); K.ellipse(b, Int(cx), Int(cy), 6, 6, RGB("#ffd860"))
        }
    }

    /* ---------- the wind, the steam, the rockets, and what comes through ---------- */

    static func placeZones(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, camY: Int, t: Double) {
        for (n, z) in L.zones.enumerated() {
            let x = z.c * T, y = z.r * T - camY, w = z.w * T, h = z.h * T, p = z.power(t)
            if y > b.h + 20 || y + h < -20 { continue }
            switch z.kind {
            case .wind:
                let d = z.push > 0 ? 1.0 : -1.0, a = p > 0 ? 210 * p : z.soon(t) ? 60 : 0
                if a <= 0 { continue }
                for i in 0..<22 {
                    let s = (t * (1.1 + 0.6 * h2(i, n, 101)) + h2(i, n, 102)).part, k = d > 0 ? s : 1 - s, len = 14 + Int(h2(i, n, 103) * 26)
                    let yy = y + Int(h2(i, n, 104) * Double(h)) + Int(3 * cosLite(k * 9 + Double(i))), xx = Int(k * Double(w + 60)) - 30
                    b.rect(xx, yy, len, 1, white, a * 0.75)
                    if i % 4 == 0 { b.sprite(["kk.", ".kk"], ["k": [RGB("#e8788c"), RGB("#f0c060"), RGB("#88b878")][i / 4 % 3]], xx, yy + 5) }
                }
            case .steam, .bubbles:
                let base = y + h
                // the spout it comes out of
                b.rect(x + 2, base - 5, w - 4, 5, th.ink); b.rect(x + 3, base - 4, w - 6, 4, RGB("#a8b4bc")); b.rect(x + 3, base - 4, w - 6, 1, white)
                if p <= 0 { if z.soon(t) { for i in 0..<5 { let k = (t * 1.6 + Double(i) / 5).part; K.ellipse(b, x + w / 2 + Int(6 * cosLite(Double(i) * 2 + t * 8)), base - 6 - Int(k * 16), 2.5, 2.5, white, 170 * Swift.min(1, k / 0.2, (1 - k) / 0.6)) } }; continue }
                // (each puff comes and goes gently: they used to stop dead half way through being seen, fifty a second)
                for i in 0..<11 {
                    let k = (t * 0.55 + (Double(i) + 0.5 * h2(i, n, 111)) / 11).part, r = 5 + k * 8.5, seen = Swift.min(1, k / 0.12, (1 - k) / 0.4)
                    K.ellipse(b, x + w / 2 + Int((h2(i, n, 112) - 0.5) * Double(w) * 0.7 + 3 * cosLite(t * 2.2 + Double(i) * 1.7)), base - 6 - Int(k * Double(h - 8)), r, r * 0.8, white, 150 * seen * p)
                }
            case .belt:
                b.rect(x, y + h, w, 5, RGB("#40444c")); let d = z.push > 0 ? 1 : -1; for i in 0..<(w / 8 + 1) { let xx = x + ((i * 8 + d * Int(t * 24)) % w + w) % w; b.rect(xx, y + h + 1, 3, 2, RGB("#f0c840")) }
            }
        }
    }

    static func placeRockets(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, camY: Int, t: Double, fuse: Double) {
        for k in L.rockets {
            let x = k.c * T, y = k.r * T - camY, w = k.w * T
            if y > b.h + 40 || y < -40 { continue }
            // a crate lid on a row of rockets
            for i in 0..<(w / 8) { let rx = x + i * 8 + 1, c = [RGB("#e85060"), RGB("#4ca0d8"), RGB("#f0b840")][i % 3]; b.rect(rx, y + 5, 6, 11, th.ink); b.rect(rx + 1, y + 5, 4, 10, c); b.rect(rx + 1, y + 8, 4, 2, white) }
            b.rect(x, y, w, 6, th.ink); b.rect(x + 1, y + 1, w - 2, 4, RGB("#c08850")); b.rect(x + 1, y + 1, w - 2, 1, RGB("#f0c080"))
            for i in stride(from: 4, to: w - 4, by: 8) { b.rect(x + i, y + 2, 3, 2, RGB("#8c5830")) }
            if fuse > 0 {
                let fx = x + w - Int(fuse * Double(w)), on = Int(t * 24) % 2
                for i in 0..<9 { let a = Double(i) * 0.7 + t * 20; b.rect(fx + Int(cos(a) * 7), y - 3 + Int(sin(a) * 6), 2, 2, i % 2 == on ? RGB("#fff4a0") : RGB("#ff9040")) }
                for i in 0..<10 { K.ellipse(b, x + Int(h2(i, Int(t * 12), 5) * Double(w)), y + 15, 4, 3, white, 120 * fuse) }
            } else if sin(t * 4) > 0 {
                b.sprite(["..k..", ".kkk.", "kkkkk", "..k..", "..k.."], ["k": RGB("#fff4a0")], x + w / 2 - 2, y - 12 - Int(2 * cosLite(t * 4)))
            }
        }
    }

    static func placeHazards(_ b: PixelBuffer, _ L: Platform.Level, _ th: Theme, camY: Int, t: Double, warned: Bool = true) {
        let s = Double(S), red = RGB("#ff5a4a")
        for z in L.hazards {
            if warned, let w = z.warning(t) {
                // (a pulse, coming up from nothing: it blinked, right across the screen)
                let beat = 0.5 - 0.5 * cosLite(w * z.warn * 2 * .pi * 2.5), up = Swift.min(1, w * z.warn / 0.15), on = beat > 0.5
                func a(_ lo: Double, _ hi: Double) -> Double { (lo + (hi - lo) * beat) * up }
                switch z.kind {
                case .paw:
                    let y = Int(z.y0 * s) - camY, h = Int(z.h * s), left = z.x0 < 0
                    // the shelf shakes, and there's an exclamation mark where it'll come in
                    b.rect(0, y, b.w, h, red, a(14, 36))
                    let x = left ? 5 : b.w - 13
                    b.rect(x, y + 1, 8, h - 2, th.ink); b.rect(x + 1, y + 2, 6, h - 4, on ? red : RGB("#ffd860")); b.rect(x + 3, y + 5, 2, 8, white); b.rect(x + 3, y + 15, 2, 2, white)
                case .meteor, .pot, .bird:
                    for i in stride(from: 0.0, to: 1, by: 0.07) { b.rect(Int((z.x0 + (z.x1 - z.x0) * i + z.w / 2) * s), Int((z.y0 + (z.y1 - z.y0) * i + z.h / 2) * s) - camY, 2, 2, red, a(70, 170)) }
                    let x = Int((z.x1 + z.w / 2) * s), y = Int((z.y1 + z.h / 2) * s) - camY; K.ellipse(b, x, y, 9, 4, red, a(50, 110))
                    // (a gumball swells out of its chute: it used to come out of thin air)
                    if z.kind == .pot, w > 0.4 { gumball(b, z, Int((z.x0 + z.w / 2) * s), Int((z.y0 + z.h / 2) * s) - camY, (w - 0.4) / 0.6) }
                case .dart:
                    let y = Int(z.y0 * s) - camY, h = Int(z.h * s), left = z.x0 < 0
                    for x in stride(from: 0, to: b.w, by: 6) { b.rect(x, y + h / 2, 3, 1, red, a(110, 230)) }
                    b.rect(left ? 0 : b.w - 6, y - 3, 6, h + 6, on ? red : RGB("#ffd860")); b.rect(left ? 1 : b.w - 5, y - 1, 4, h + 2, th.ink)
                case .bolt:
                    let x = Int(z.x0 * s), y = Int(z.y1 * s) - camY, h = Int(z.h * s); b.rect(x, y, Int(z.w * s), h, RGB("#fff4a0"), a(20, 60))
                    for i in 0..<7 { let k = (w * z.warn * 1.4 + h2(i, 6)).part; b.rect(x + Int(h2(i, 7) * z.w * s), y + h - Int(k * Double(h)), 1, 4, white, 230 * sin(k * 3.1416) * up) }
                }
            }
            if z.kind == .meteor || z.kind == .pot, let q = z.landed(t) { burst(b, z, Int((z.x1 + z.w / 2) * s), Int((z.y1 + z.h / 2) * s) - camY, q) }
            guard let p = z.at(t) else { continue }
            let x = Int(p.x * s), y = Int(p.y * s) - camY, w = Int(z.w * s), h = Int(z.h * s)
            if y > b.h + 60 || y + h < -60 { continue }
            switch z.kind {
            case .paw:
                let fur = RGB("#d8843c"), light = RGB("#f0a85c"), dark = RGB("#8c4a20"), left = z.x0 < 0
                // the leg, back to whoever it belongs to; then the paw
                let from = left ? -80 : x + 18, to = left ? x + w - 18 : b.w + 80
                b.rect(from, y + 2, to - from, h - 4, dark); b.rect(from, y + 4, to - from, h - 8, fur); b.rect(from, y + 4, to - from, 3, light)
                let px = left ? x + w - 16 : x + 16
                // (going by the paw, so they come with it)
                for i in 1..<9 { let q = px + (left ? -1 : 1) * (18 + i * 44); if q > from, q < to - 11 { b.rect(q, y + 4, 11, h - 12, dark, 110) } }
                K.ellipse(b, px, y + h / 2, 17, Double(h) / 2 + 2, dark); K.ellipse(b, px, y + h / 2, 15, Double(h) / 2, fur); K.ellipse(b, px + (left ? 4 : -4), y + h / 2 + 1, 9, Double(h) / 2 - 3, RGB("#fff0dc"))
                for q in 0..<3 { let cy = y + 4 + q * (h - 8) / 2; K.ellipse(b, px + (left ? 11 : -11), cy, 4, 3.4, RGB("#fff0dc")); b.rect(left ? px + 14 : px - 18, cy, 4, 1, white); }
                K.ellipse(b, px + (left ? 1 : -1), y + h / 2 + 1, 4, 4, RGB("#f090a0"))
            case .meteor:
                let dx = z.x1 - z.x0 < 0 ? 1.0 : -1.0
                for i in 0..<16 { let k = Double(i) / 16; K.ellipse(b, x + w / 2 + Int(dx * k * 34), y + h / 2 - Int(k * 40), 8 * (1 - k), 8 * (1 - k), i % 2 == 0 ? RGB("#ff9040") : RGB("#ffe080"), 190 * (1 - k)) }
                K.ellipse(b, x + w / 2, y + h / 2, 10, 10, th.ink); K.ellipse(b, x + w / 2, y + h / 2, 8.6, 8.6, RGB("#8c6c78")); K.ellipse(b, x + w / 2 - 2, y + h / 2 - 2, 5, 5, RGB("#b08c90")); b.rect(x + w / 2 + 2, y + h / 2 + 2, 3, 2, RGB("#5c4450"))
            case .pot, .bird:
                // a gumball, as big as you are
                gumball(b, z, x + w / 2, y + h / 2, 1)
            case .dart:
                let left = z.x0 < 0, q = left ? 1 : -1, tip = left ? x + w : x
                b.rect(x, y + h / 2 - 1, w, 3, th.ink); b.rect(x, y + h / 2, w, 1, RGB("#e8c078")); for i in 0..<6 { b.rect(tip - q * i - (left ? 1 : 0), y + h / 2 - i / 2, 1, i / 2 * 2 + 1, RGB("#dfe4ee")) }
                let tail = left ? x : x + w - 4; b.rect(tail, y + h / 2 - 3, 4, 7, RGB("#e84c50")); b.rect(tail, y + h / 2, 4, 1, th.ink); for i in 0..<14 { b.set(left ? x - i : x + w + i, y + h / 2, white, 120 - Double(i) * 8) }
            case .bolt:
                // one strike, and it dies away. (It was a new one thirty times a second, with the whole screen flashing
                // white: horrible to look at, and dangerous for some people. Nothing flashes the whole screen, ever.)
                let u = (t + z.phase) / z.period, n = Int(u.rounded(.down)), q = Swift.max(0, Swift.min(1, (u.part * z.period - z.warn) / z.takes)), a = q < 0.35 ? 1 : 1 - (q - 0.35) / 0.65
                for (e, g) in [(26, 10.0), (17, 14), (9, 20)] { b.rect(x + w / 2 - e, y, e * 2, h, RGB("#c8d4ff"), g * a * 1.6) }
                var bx = x + w / 2
                for k in 0...(h / 10) {
                    let nx = x + Int(h2(k, n, 8) * Double(w))
                    for j in 0..<10 where k * 10 + j < h { let q = bx + (nx - bx) * j / 10, yy = y + k * 10 + j; b.rect(q - 3, yy, 7, 1, RGB("#a0b8ff"), 120 * a); b.rect(q - 1, yy, 3, 1, white, 255 * a) }
                    bx = nx
                }
            }
        }
    }

    /// a gumball as big as you are, or `k` of the way to it
    private static func gumball(_ b: PixelBuffer, _ z: Platform.Hazard, _ x: Int, _ y: Int, _ k: Double) {
        let c = [RGB("#ff5a8c"), RGB("#4cc0e8"), RGB("#ffc040"), RGB("#70d070"), RGB("#b078f0")][Int(abs(z.phase) * 10) % 5], w = z.w * Double(S) * k, h = z.h * Double(S) * k
        if w < 3 || h < 3 || y < -30 || y > b.h + 30 { return }
        K.ellipse(b, x, y, w / 2 + 1, h / 2 + 1, RGB("#3a1828")); K.ellipse(b, x, y, w / 2 - 0.4, h / 2 - 0.4, c); K.ellipse(b, x - 2, y - 3, w / 4, h / 5, mix(c, white, 0.6)); if k > 0.7 { b.rect(x - 5, y - Int(h / 2) + 4, 3, 2, white) }
    }

    /// where something came down: dust going out from it (`q`, 0 to 1), so it doesn't just stop being there
    private static func burst(_ b: PixelBuffer, _ z: Platform.Hazard, _ x: Int, _ y: Int, _ q: Double) {
        if y < -40 || y > b.h + 40 { return }
        let c = z.kind == .meteor ? [RGB("#b08c90"), RGB("#ffb060")] : [RGB("#ffd0e4"), white]
        for i in 0..<10 {
            let a = Double(i) / 10 * 2 * .pi, far = 5 + 19 * (1 - (1 - q) * (1 - q)), r = 5 * (1 - q) + 0.8
            K.ellipse(b, x + Int(cos(a) * far), y + Int(sin(a) * far * 0.7), r, r, c[i % 2], 230 * (1 - q))
        }
    }

    /// Trap Swap's traps that lie in wait for a foot: a boxing glove on a spring, a puddle of jam, a mirror
    static func layTrap(_ b: PixelBuffer, _ x: Int, _ y: Int, _ t: UInt8) {
        let k = RGB("#3a1828")
        switch t {
        case Platform.glove: b.sprite(["......kkkk......", "....kkrrrrk.....", "...krrrwwrrk....", "...krrrrrwrrk...", "...krrrrrrrrk...", "...kkrrrrrrrk...", "..krrkrrrrrk....", "..krrrkrrrrk....", "...kkkrrrrk.....", ".....kwwwwk.....", "......ssss......", ".....s....s.....", "......ssss......", ".....s....s.....", "..kkkkkkkkkkkk..", "..kddddddddddk.."], ["k": k, "r": RGB("#f04058"), "w": white, "s": RGB("#a8b0c0"), "d": RGB("#806878")], x, y)
        case Platform.jam: b.sprite(["....kkk..........", "..kkpppkkk..kk..", ".kppwpppppkkppk.", "kpppppppppppppwk", "kppppPPpppppPppk", ".kkPPPPPPPPPPkk."], ["k": k, "p": RGB("#e83878"), "P": RGB("#b02058"), "w": RGB("#ffc0d8")], x, y + 10)
        case Platform.mirror: b.sprite(["....kkkkkkkk....", "...kyyyyyyyyk...", "..kykkkkkkkkyk..", "..kykbbbwbbkyk..", "..kykbbwbbbkyk..", "..kykbwbbbwkyk..", "..kykbbbbwbkyk..", "..kykbbbwbbkyk..", "..kykbbwbbbkyk..", "..kykbbbbbbkyk..", "..kykkkkkkkkyk..", "...kyyyyyyyyk...", "....kkkkkkkk....", "......kyyk......", "....kkkyykkk....", "....kyyyyyyk...."], ["k": k, "y": RGB("#ffd058"), "b": RGB("#90d8f0"), "w": white], x, y)
        default: break
        }
    }

    /// lava, coming up under you
    static func lava(_ b: PixelBuffer, surface: Int, t: Double) {
        if surface >= b.h + 6 { return }
        for y in max(0, surface - 6)..<b.h { for x in 0..<b.w {
            let w = surface + Int(2.5 * cosLite(Double(x) * 0.12 + t * 2.2)); if y < w { if y > w - 6 { b.set(x, y, RGB("#ff9040"), 60) }; continue }
            let d = y - w, n = h2(x / 5, (y - Int(t * 6)) / 4, 3); b.set(x, y, d < 2 ? RGB("#fff0a0") : d < 4 ? RGB("#ffb03a") : n > 0.82 ? RGB("#ffb03a") : n > 0.6 ? RGB("#e2541e") : RGB("#b83414"))
        } }
        for i in 0..<14 { let k = (t * 0.5 + h2(i, 121)).part; b.rect(Int(h2(i, 122) * Double(b.w)), surface - Int(k * 60), 2, 2, RGB("#ffc050"), 220 * (1 - k)) }
    }

    /// the lights are out: only what's round the two of you (and along the thread, and by a lamp) can be seen
    static func placeDark(_ b: PixelBuffer, _ lights: [(x: Double, y: Double, r: Double)], on: Double) {
        if on >= 1 { return }
        let W = b.w
        for y in 0..<b.h { for x in 0..<W {
            var k = 0.0
            for l in lights { let dx = Double(x) - l.x, dy = Double(y) - l.y, d = (dx * dx + dy * dy) / (l.r * l.r); if d < 1 { k = max(k, 1 - d) } }
            let v = min(1, 0.15 + 0.05 * Double((x + y) & 1) + k * 1.5 + on), i = (y * W + x) * 4
            b.data[i] = UInt8(min(255, Double(b.data[i]) * v + (k > 0 ? 14 * k : 0))); b.data[i + 1] = UInt8(min(255, Double(b.data[i + 1]) * v + (k > 0 ? 7 * k : 0))); b.data[i + 2] = UInt8(min(255, Double(b.data[i + 2]) * v + 5 * (1 - v)))
        } }
    }

    /* ---------- parcels, and keepsakes ---------- */

    /// a parcel (coins in it), or a present (a star), or one that's been opened
    static func parcel(_ b: PixelBuffer, _ x: Int, _ y: Int, star: Bool, empty: Bool, t: Double) {
        let ink = RGB("#3a2018"), c = empty ? RGB("#a08468") : star ? RGB("#9060c8") : RGB("#d8a060"), l = mix(c, white, 0.35), d = mix(c, RGB("#000000"), 0.28)
        b.rect(x, y, T, T, ink); b.rect(x + 1, y + 1, T - 2, T - 2, c); b.rect(x + 1, y + 1, T - 2, 2, l); b.rect(x + 1, y + T - 3, T - 2, 2, d)
        if empty { b.rect(x + 3, y + 3, T - 6, 4, ink); return }
        let r = star ? RGB("#ffd860") : RGB("#d83c50"), rd = mix(r, RGB("#000000"), 0.3)
        b.rect(x + 7, y + 1, 3, T - 2, r); b.rect(x + 1, y + 7, T - 2, 3, r); b.rect(x + 9, y + 1, 1, T - 2, rd); b.rect(x + 1, y + 9, T - 2, 1, rd)
        let hop = sin(t * 3) > 0.7 ? 1 : 0
        b.sprite(["kk...kk", "krk.krk", "kkrkrkk", ".kkrkk."], ["k": ink, "r": r], x + 5, y - 3 - hop)
        if !star { b.rect(x + 11, y + 11, 4, 3, RGB("#fff4e0")); b.set(x + 12, y + 12, RGB("#d83c50")) }
    }

    public static func keepsake(_ k: Tied.Keepsake) -> (rows: [String], pal: Palette) {
        let i = RGB("#2c1a18"), w = white
        switch k {
        case .none: return ([], [:])
        case .marigold: return (["...ooo...", "..oyyyo..", ".oyyryyo.", "..oyyyo..", "...ogo...", ".gg.g.gg.", "..ggggg..", ".kkkkkkk.", ".krrrrrk.", "..krrrk..", "..krrrk..", "...kkk..."], ["o": RGB("#f08828"), "y": RGB("#ffc040"), "r": RGB("#c86038"), "g": RGB("#5cac50"), "k": i])
        case .sock: return (["..kkkkkk.", "..kwrwrk.", "..kbbbbk.", "..kyyyyk.", "..kbbbbk.", "..kyyyyk.", ".kkbbbbk.", "krbyyyyk.", "krrbbbk..", ".kkkkk..."], ["k": i, "w": w, "r": RGB("#e85c70"), "b": RGB("#5c98d8"), "y": RGB("#ffd860")])
        case .tickets: return (["...kkkkkkkk", "...kyyyyyyk", "kkkkkkkkyyk", "kwwwwwwkyyk", "kwrrrrwkyyk", "kwwwwwwkkkk", "kwbbbwwk...", "kwwwwwwk...", "kkkkkkkk..."], ["k": i, "w": RGB("#fff4dc"), "y": RGB("#f0c860"), "r": RGB("#d84c50"), "b": RGB("#8c8ca0")])
        case .mug: return ([".kkkkkkk...", "kccccccck..", "kwwwwwwwkkk", "kwrwrwwwk.k", "kwrrrwwwk.k", "kwwrwwwwkkk", "kwwwwwwwk..", ".kwwwwwk...", "..kkkkk...."], ["k": i, "w": RGB("#fff8ec"), "c": RGB("#a86838"), "r": RGB("#e85c70")])
        case .moonrock: return (["...kkkk...", ".kkggwgk..", "kggdggggk.", "kgdddgggwk", "kggdggddgk", "kgggggddgk", ".kggdgggk.", "..kkkkkk.."], ["k": i, "g": RGB("#b8bcd8"), "w": w, "d": RGB("#7c80a4")])
        case .whale: return (["......b.b..", ".......b...", "..kkkk.b...", ".kbbbbkkk..", "kbbbbbbbbk.", "kbwbbbbbbkk", "kbbbbbbbbbk", "kwwwwwbbkk.", ".kkkkkkk..."], ["k": i, "b": RGB("#60a8e8"), "w": w])
        case .bell: return (["....kk....", "...kyyk...", "..kyyyyk..", ".kywyyyyk.", ".kywyyyyk.", "kyyyyyyyyk", "kddddddddk", ".kkkkkkkk.", "....kdk...", ".....k...."], ["k": i, "y": RGB("#ffd048"), "w": w, "d": RGB("#d09020")])
        case .duck: return ([".....kkk..", "....kyyyk.", "....kykyoo", "k...kyyyk.", "kykkyyyyk.", "kyyyywyyk.", "kyyywwyyk.", ".kyyyyyk..", "..kkkkk..."], ["k": i, "y": RGB("#ffd040"), "w": RGB("#fff0a0"), "o": RGB("#f08030")])
        case .fireflies: return (["..kkkkkk..", "..kccccck.", ".kkkkkkkk.", "kw......bk", "k..y....bk", "k.....y.bk", "k.y.....bk", "k....y..bk", "kbbbbbbbbk", ".kkkkkkkk."], ["k": i, "c": RGB("#c89048"), "w": w, "b": RGB("#88c0d0"), "y": RGB("#f8ff80")])
        case .sparkler: return (["w..y..w...", ".y.w.y....", "..yww.....", "ywwwwwy...", "..wwy.....", ".y.wkk....", "w..y.kk...", "......kk..", ".......kk.", "........kk"], ["k": RGB("#8c8ca0"), "w": w, "y": RGB("#ffd860")])
        }
    }
}

extension Double {
    /// what's after the point, 0 to 1, before zero too (the clock runs backwards to the start in the countdown)
    var part: Double { self - rounded(.down) }
}
