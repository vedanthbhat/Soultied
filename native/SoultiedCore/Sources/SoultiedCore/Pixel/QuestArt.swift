import Foundation

/*
 * The new escape rooms (Escape/Quest.swift), painted: 128 across and as tall as the phone, with `floor` where you stand.
 * Each half shows what's happened in it: the lights come on, the locker's open, a tree's grown out of a pot. You're your
 * own character off the couch, walking to whatever you tap; in Room 13 the other one's there too, a hundred years faint.
 */
public enum QuestArt {
    typealias G = GameScenes
    typealias K = KitchenArt
    public static let width = 128
    static let ink = RGB("#1c1420"), white = RGB("#ffffff"), black = RGB("#000000")

    /// someone in the scene: where their middle is, which way they're going, and whether they're walking
    public struct Who: Sendable {
        public var look: AvatarConfig
        public var x: Double
        public var left: Bool
        public var walking: Bool
        public init(look: AvatarConfig, x: Double, left: Bool = false, walking: Bool = false) { self.look = look; self.x = x; self.left = left; self.walking = walking }
    }

    /// how far below the scene the floor is, for a picture this tall
    public static func floor(_ H: Int) -> Int { H - 82 }

    /// `them` is nil when they're not about
    public static func paint(_ id: QuestId, _ side: Side, _ st: QuestState, H: Int, me: Who, them: Who?, clock: Double) -> PixelBuffer {
        let b = PixelBuffer(width, H), f = floor(H)
        switch (id, side) {
        case (.train, .a): platform1(b, st, f, them, clock)
        case (.train, .b): platform2(b, st, f, clock)
        case (.hotel, _): room13(b, st, f, now: side == .a, them, clock)
        }
        glints(b, Quest.of(id), side, st, f, clock)
        person(b, me, f + 10, clock)
        if id == .train { night(b, st, f, side, me, clock) }
        return b
    }

    private static func h(_ a: Int, _ c: Int, _ s: Int = 0) -> Double { PlatformArt.h2(a, c, s) }

    private static func person(_ b: PixelBuffer, _ w: Who, _ feet: Int, _ clock: Double, faint: Double = 0) {
        let step = w.walking ? abs(sin(clock * 9)) : 0
        G.person(b, w.look, Int(w.x), feet - Int(step * 3), clock: clock, flip: w.left, lean: w.walking ? (w.left ? -0.05 : 0.05) : 0)
    }

    /// a wink of light over each thing you can look at, one after another
    private static func glints(_ b: PixelBuffer, _ q: Quest, _ side: Side, _ st: QuestState, _ f: Int, _ clock: Double) {
        if st.done { return }
        let all = q.things.filter { $0.side == side }
        for (i, t) in all.enumerated() {
            let u = (clock * 0.32 + Double(i) / Double(all.count)), k = (u - u.rounded(.down)) * 7
            if k < 1 { PlatformArt.sparkleAt(b, Int(t.x + t.w * 0.3), f - Int(t.high) + 5, k: abs(2 * k - 1)) }
        }
    }

    private static func box(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ hh: Int, _ c: RGB, light: Double = 0.3, dark: Double = 0.25) {
        b.rect(x, y, w, hh, ink); b.rect(x + 1, y + 1, w - 2, hh - 2, c); b.rect(x + 1, y + 1, w - 2, 1, mix(c, white, light)); b.rect(x + 1, y + hh - 2, w - 2, 1, mix(c, black, dark))
    }

    private static func lamp(_ b: PixelBuffer, _ x: Int, _ f: Int, waving: Bool, _ clock: Double) {
        let dx = waving ? Int((5 * sin(clock * 6)).rounded()) : 0
        b.rect(x - 1, f - 26, 2, 30, ink); b.rect(x - 4, f + 2, 8, 3, ink)
        b.rect(x - 1 + dx / 2, f - 34, 2, 9, ink); box(b, x - 5 + dx, f - 42, 10, 13, RGB("#3a5c48")); b.rect(x - 3 + dx, f - 39, 6, 7, waving ? RGB("#a0ffb0") : RGB("#4c8c60")); b.rect(x - 2 + dx, f - 45, 4, 3, ink)
        if waving { K.ellipse(b, x + dx, f - 36, 17, 17, RGB("#70ff90"), 60); K.ellipse(b, x + dx, f - 36, 10, 10, RGB("#c0ffd0"), 70) }
    }

    /* ---------- The Last Train ---------- */

    private static func brickWall(_ b: PixelBuffer, _ y0: Int, _ y1: Int, _ c: RGB) {
        for y in max(0, y0)..<max(y0, y1) { for x in 0..<width { let r = y / 6, o = r % 2 == 0 ? 0 : 6, e = y % 6 == 5 || (x + o) % 12 == 11; b.set(x, y, e ? mix(c, black, 0.34) : mix(c, h((x + o) / 12, r, 3) > 0.7 ? white : black, h((x + o) / 12, r, 4) * 0.12)) } }
    }

    private static func roof(_ b: PixelBuffer, _ y: Int) {
        // the canopy: glass and iron, with a toothed edge
        b.rect(0, 0, width, y, RGB("#2c2848")); for x in stride(from: 0, to: width, by: 16) { b.rect(x, 0, 2, y, ink) }; for q in stride(from: 6, to: y, by: 13) { b.rect(0, q, width, 1, RGB("#443c68")) }
        b.rect(0, y, width, 4, RGB("#4c4470")); b.rect(0, y, width, 1, RGB("#7c70a8")); for i in 0..<16 { for j in 0..<6 { b.rect(i * 8 + j / 2, y + 4 + j, 8 - j, 1, RGB("#4c4470")) } }
    }

    private static func deck(_ b: PixelBuffer, _ f: Int, _ c: RGB) {
        for y in (f - 8)..<b.h { for x in 0..<width { let r = (y - f + 40) / 9, o = r % 2 * 10; b.set(x, y, (y - f + 40) % 9 == 0 || (x + o) % 20 == 0 ? mix(c, black, 0.25) : mix(c, black, min(0.5, Double(max(0, y - f)) / 130) + h((x + o) / 20, r) * 0.05)) } }
    }

    private static func platform1(_ b: PixelBuffer, _ st: QuestState, _ f: Int, _ them: Who?, _ clock: Double) {
        let on = st.has("power")
        G.fade(b, 0, f - 60, [RGB("#0c1030"), RGB("#28285c"), RGB("#584878")], x1: width)
        for i in 0..<40 { b.set(Int(h(i, 1) * 128), Int(h(i, 2) * Double(f - 90)), white, 80 + h(i, 3) * 150) }
        for i in 0..<9 { let x = i * 16 - 6, t = f - 92 + Int(h(i, 5) * 26); b.rect(x, t, 15, f - 60 - t, RGB("#241e44")); for q in stride(from: t + 5, to: f - 64, by: 7) { for w in 0..<3 where h(i * 3 + w, q, 6) > 0.55 { b.rect(x + 3 + w * 4, q, 2, 3, RGB("#ffd890"), 200) } } }
        roof(b, max(8, f - 158))
        // Platform 2, over there
        brickWall(b, f - 72, f - 40, RGB("#5c3c4c")); b.rect(0, f - 74, width, 3, RGB("#8c80a0"))
        b.rect(0, f - 40, width, 5, RGB("#8c8498")); b.rect(0, f - 40, width, 1, RGB("#e8c850"))
        if st.has("beam") { K.ellipse(b, 66, f - 58, 17, 11, RGB("#fff4b0"), 120) }
        // (something's chalked there, but it's too far off to read: that's theirs to tell you)
        if st.has("beam") { for i in 0..<4 { b.rect(57 + i * 5, f - 59, 3, 1, RGB("#8c6c5c")); b.rect(58 + i * 5, f - 57, 2, 1, RGB("#8c6c5c")) } }
        for x in [22, 108] { b.rect(x, f - 66, 1, 26, ink); K.ellipse(b, x, f - 67, 3, 3, on ? RGB("#fff0a0") : RGB("#645878")); if on { K.ellipse(b, x, f - 64, 13, 13, RGB("#ffe890"), 50) } }
        if let t = them { small(b, t, f - 38, clock) }
        // the tracks
        b.rect(0, f - 35, width, 27, RGB("#1c1828")); for x in stride(from: -4, to: width, by: 11) { b.rect(x, f - 27, 7, 3, RGB("#4c3c38")); b.rect(x + 3, f - 15, 8, 4, RGB("#4c3c38")) }
        for y in [f - 28, f - 24, f - 16, f - 11] { b.rect(0, y, width, 1, RGB("#a8a4bc")) }
        if st.has("clock") { engine(b, f, st, clock) }
        deck(b, f, RGB("#a89cb0")); b.rect(0, f - 8, width, 2, RGB("#d8d0e0")); b.rect(0, f - 5, width, 2, RGB("#f0c840"))
        // the departures board, hung from the roof
        for x in [30, 94] { b.rect(x, max(8, f - 158), 1, 40, ink) }
        box(b, 23, f - 122, 78, 30, RGB("#282434")); b.rect(25, f - 120, 74, 8, RGB("#3c3850"))
        G3x5(b, "DEPARTURES", 28, f - 118, RGB("#e8e0f8"))
        if st.has("clock") { G3x5(b, "23:50 LAST TRAIN", 28, f - 108, RGB("#ffd050")); G3x5(b, "STOPPING", 28, f - 100, Int(clock * 3) % 2 == 0 ? RGB("#80ff90") : RGB("#3c8c50")) } else { G3x5(b, "23:5  L ST T AIN", 28, f - 108, RGB("#c89038")); G3x5(b, "NOT ST PPI G", 28, f - 100, RGB("#c84c40")); b.rect(84, f - 112, 12, 14, RGB("#fff4c0")); for q in 0..<4 { b.rect(86, f - 109 + q * 3, 8 - q, 1, RGB("#8c7c60")) } }
        // the clock, on its post
        b.rect(23, f - 66, 3, 70, ink); b.rect(24, f - 66, 1, 68, RGB("#5c5478")); face(b, 24, f - 78, 12, st.has("clock") ? (11, 50) : (4, 10), lit: on)
        // the bench, and whoever's coat it is
        for y in [f - 16, f - 11] { box(b, 10, y, 34, 4, RGB("#8c5c40")) }; box(b, 10, f - 5, 34, 5, RGB("#a86c48")); b.rect(13, f, 3, 9, ink); b.rect(38, f, 3, 9, ink)
        b.sprite(["....kkkkkk....", "..kkccccccck..", ".kccckccccccck", ".kcckccccccck.", "kcckcccckcccck", "kcckcccckcccck", "kcckccccckccck", ".kkcccccckkck.", "..kccccccckk..", "..kkkkkkkkk..."], ["k": ink, "c": RGB("#4c7068")], 18, f - 22)
        // the snack machine
        box(b, 90, f - 58, 32, 66, RGB("#c84c58")); box(b, 93, f - 53, 19, 40, st.has("paid") || on ? RGB("#ffecb0") : RGB("#4c4460")); for r in 0..<4 { b.rect(94, f - 44 + r * 9, 17, 1, ink); for c in 0..<3 where !(st.has("vend") && r == 1 && c == 2) { b.rect(95 + c * 5, f - 50 + r * 9, 4, 6, [RGB("#e8a040"), RGB("#4c98c8"), RGB("#70b058"), RGB("#d86098")][(r + c) % 4]) } }
        b.rect(114, f - 48, 5, 8, st.has("paid") ? RGB("#80ff90") : RGB("#3c3448")); b.rect(115, f - 36, 3, 5, ink); box(b, 94, f - 9, 22, 8, RGB("#382c40"))
        // the signal cabinet
        box(b, 62, f - 32, 24, 40, RGB("#4c6c8c")); if st.has("cabinet") { box(b, 64, f - 29, 20, 34, RGB("#241c30")); b.rect(66, f - 26, 12, 16, RGB("#fff4d8")); for q in 0..<5 { b.rect(68, f - 24 + q * 3, 8, 1, RGB("#8c7c60")) }; box(b, 84, f - 31, 8, 38, RGB("#5c7c9c")) } else { for i in 0..<4 { box(b, 65 + i * 5, f - 18, 5, 6, RGB("#f0d890")) }; b.rect(68, f - 28, 12, 6, RGB("#ffd050")); b.rect(70, f - 26, 8, 2, ink) }
        lamp(b, 8, f, waving: st.has("ready:a"), clock)
    }

    private static func engine(_ b: PixelBuffer, _ f: Int, _ st: QuestState, _ clock: Double) {
        // its lights, a long way down the line; and once you've both waved, it's here
        if !st.done { K.ellipse(b, 124, f - 22, 5, 4, RGB("#fff8d0"), 160 + 60 * sin(clock * 4)); for i in 0..<30 { b.rect(124 - i, f - 22 - i / 7, 1, 2 + i / 3, RGB("#fff0b0"), 70 - Double(i) * 2) }; return }
        let since = min(1, max(0, (Values.nowMs() - (st.finishedAt ?? 0)) / 2600)), x = 132 - Int((1 - (1 - since) * (1 - since)) * 140)
        box(b, x, f - 62, 170, 50, RGB("#c84c48")); b.rect(x + 1, f - 60, 168, 3, RGB("#f08c80")); b.rect(x + 1, f - 26, 168, 4, RGB("#ffe8b0"))
        for q in stride(from: 8, to: 160, by: 26) { box(b, x + q, f - 52, 20, 18, RGB("#ffe898")); b.rect(x + q + 9, f - 52, 2, 18, ink) }
    }

    private static func small(_ b: PixelBuffer, _ w: Who, _ feet: Int, _ clock: Double) {
        let big = PixelBuffer(48, 64); G.person(big, w.look, 24, 58, clock: clock, flip: w.left, shadow: false)
        for y in 0..<32 { for x in 0..<24 { let i = ((y * 2 + 1) * 48 + x * 2) * 4; if big.data[i + 3] > 0 { b.set(Int(w.x) - 12 + x, feet - 29 + y - (w.walking ? Int(abs(sin(clock * 9)) * 2) : 0), RGB(big.data[i], big.data[i + 1], big.data[i + 2])) } } }
    }

    private static func platform2(_ b: PixelBuffer, _ st: QuestState, _ f: Int, _ clock: Double) {
        brickWall(b, 0, f, RGB("#7c4c58")); roof(b, max(8, f - 158))
        for x in [0, 84] { b.rect(x, max(18, f - 148), 5, 150, RGB("#4c4470")); b.rect(x, max(18, f - 148), 1, 150, RGB("#7c70a8")) }
        box(b, 40, f - 122, 58, 15, RGB("#285078")); G3x5(b, "PLATFORM 2", 50, f - 117, white)
        for y in (f - 10)..<f { b.rect(0, y, width, 1, RGB("#5c3844")) }; b.rect(0, f - 11, width, 1, RGB("#a87080"))
        deck(b, f, RGB("#a89cb0"))
        // the poster
        box(b, 10, f - 88, 28, 38, RGB("#f8e0a0")); b.rect(12, f - 86, 24, 9, RGB("#d84c50")); G3x5(b, "SNAX!", 14, f - 84, white); for i in 0..<2 { box(b, 16 + i * 9, f - 73, 7, 13, RGB("#3c4c70")); b.rect(18 + i * 9, f - 75, 3, 2, RGB("#ffce3a")) }; G3x5(b, "B4", 20, f - 57, ink)
        // the dark bit of the wall, and what's chalked on it
        if st.has("beam") { K.ellipse(b, 64, f - 61, 23, 20, RGB("#fff4b0"), 150); for (i, g) in [EscapeGlyph.moon, .bird, .rose, .crown].enumerated() { for (j, r) in g.rows.enumerated() { for (q, c) in r.enumerated() where c == "#" { b.set(48 + i * 8 + q, f - 65 + j, RGB("#6c3c58")) } } } } else { K.ellipse(b, 64, f - 61, 21, 18, RGB("#241824"), 190); for i in 0..<4 { b.rect(50 + i * 8, f - 62, 4, 2, RGB("#5c4454")) } }
        // the signal box
        box(b, 30, f - 34, 28, 42, RGB("#48785c")); box(b, 32, f - 31, 24, 7, RGB("#24382c")); for i in 0..<3 { b.rect(35 + i * 7, f - 29, 3, 3, st.has("power") ? [RGB("#80ff90"), RGB("#ffe060"), RGB("#80ff90")][i] : RGB("#4c5c50")) }
        for i in 0..<6 where i != 3 || st.has("levered") { let up = st.has("power") ? [true, false, false, true, false, true][i] : i % 2 == 0, x = 34 + i * 4; b.rect(x, up ? f - 18 : f - 12, 1, 9, RGB("#c8d0e0")); b.rect(x - 1, up ? f - 20 : f - 4, 3, 3, RGB("#e8455a")) }; if !st.has("levered") { b.rect(46, f - 12, 1, 4, ink) }
        // the telephone
        let ring = st.has("power") && !st.has("clock") && Int(clock * 1.2) % 2 == 0, j = ring ? Int(sin(clock * 50) * 1.5) : 0
        box(b, 66, f - 46, 17, 54, RGB("#c83c48")); box(b, 68, f - 40, 13, 34, st.has("power") ? RGB("#ffe8a0") : RGB("#38303c")); b.rect(68, f - 24, 13, 1, ink); b.rect(74, f - 40, 1, 34, ink); box(b, 71 + j, f - 34, 7, 9, ink); b.rect(72 + j, f - 36, 5, 2, ink)
        if ring { for (dx, dy) in [(-6, -52), (0, -55), (6, -52)] { b.rect(74 + dx, f + dy, 1, 3, RGB("#ffe060")) } }
        // lost property
        for r in 0..<3 { for c in 0..<3 { let x = 84 + c * 12, y = f - 48 + r * 18, hot = r == 1 && c == 1; if hot && st.has("locker") { box(b, x, y, 13, 19, RGB("#241c30")); b.rect(x + 3, y + 11, 7, 5, RGB("#8c5470")); b.rect(x - 4, y + 1, 5, 17, RGB("#6c98a8")) } else { box(b, x, y, 13, 19, hot ? RGB("#78b0c0") : RGB("#5c8494")); b.rect(x + 3, y + 3, 7, 1, ink); b.rect(x + 3, y + 5, 7, 1, ink); b.rect(x + 9, y + 10, 2, 2, hot ? RGB("#ffd050") : ink) } } }
        G3x5(b, "LOST", 94, f - 56, RGB("#f0e0c0"))
        // the flower stall
        box(b, 0, f - 14, 21, 22, RGB("#a87048")); for i in 0..<21 { b.rect(i, f - 34, 1, 8 + (i % 6 < 3 ? 2 : 0), (i / 3) % 2 == 0 ? RGB("#70a868") : RGB("#fff4e0")) }; b.rect(1, f - 26, 1, 14, ink); b.rect(19, f - 26, 1, 14, ink); b.rect(9, f - 20, 1, 6, RGB("#5c9c50")); K.ellipse(b, 10, f - 21, 2, 2, RGB("#e8455a"))
        lamp(b, 121, f, waving: st.has("ready:b"), clock)
        if st.done { let k = min(1, max(0, (Values.nowMs() - (st.finishedAt ?? 0)) / 2600)); for y in max(0, f - 150)..<(f + 12) { for x in 0..<Int(k * 128) where (x / 3 + y / 2) % 3 != 0 { b.set(127 - x, y, RGB("#ffe8a0"), 90) } } }
    }

    /// it's nearly midnight: dark, but for the lamps, until the power's back
    private static func night(_ b: PixelBuffer, _ st: QuestState, _ f: Int, _ side: Side, _ me: Who, _ clock: Double) {
        let on = st.has("power")
        var lights: [(Double, Double, Double)] = [(me.x, Double(f - 14), 34)]
        if side == .a { lights += [(24, Double(f - 78), on ? 40 : 18), (62, Double(f - 106), 46)]; if st.has("paid") { lights.append((104, Double(f - 32), 36)) } } else { if st.has("beam") { lights.append((64, Double(f - 60), 36)) }; lights.append((69, Double(f - 114), 30)); if on { lights.append((74, Double(f - 24), 30)) } }
        for y in 0..<b.h { for x in 0..<width {
            var k = 0.0; for l in lights { let dx = Double(x) - l.0, dy = Double(y) - l.1, d = (dx * dx + dy * dy) / (l.2 * l.2); if d < 1 { k = max(k, 1 - d) } }
            k = ((k * 5) + ((x + y) % 2 == 0 ? 0.35 : 0)).rounded(.down) / 5
            let v = on ? 0.92 + 0.08 * k : 0.62 + 0.38 * k, i = (y * width + x) * 4
            b.data[i] = UInt8(min(255, Double(b.data[i]) * v)); b.data[i + 1] = UInt8(min(255, Double(b.data[i + 1]) * v)); b.data[i + 2] = UInt8(min(255, Double(b.data[i + 2]) * min(1, v + 0.1)))
        } }
    }

    private static func face(_ b: PixelBuffer, _ cx: Int, _ cy: Int, _ r: Int, _ t: (Int, Int)?, lit: Bool) {
        K.ellipse(b, cx, cy, Double(r), Double(r), ink); K.ellipse(b, cx, cy, Double(r) - 1.4, Double(r) - 1.4, lit ? RGB("#fff8dc") : RGB("#d8d0c0"))
        for i in 0..<12 { let a = Double(i) / 12 * 2 * .pi; b.set(cx + Int((Double(r - 3) * sin(a)).rounded()), cy - Int((Double(r - 3) * cos(a)).rounded()), ink) }
        guard let t else { return }
        for (a, l) in [(Double(t.1) / 60, Double(r - 4)), ((Double(t.0 % 12) + Double(t.1) / 60) / 12, Double(r - 6))] { for i in 0...Int(l * 2) { let q = Double(i) / 2; b.set(cx + Int((q * sin(a * 2 * .pi)).rounded()), cy - Int((q * cos(a * 2 * .pi)).rounded()), l > Double(r - 5) ? ink : RGB("#a83840")) } }
    }

    /* ---------- Room 13, Twice ---------- */

    private static func room13(_ b: PixelBuffer, _ st: QuestState, _ f: Int, now: Bool, _ them: Who?, _ clock: Double) {
        // the paper: roses on cream, or what a hundred years leaves of it
        let base = now ? RGB("#8c8478") : RGB("#c84c5c"), alt = now ? RGB("#7c766c") : RGB("#d8606c")
        for y in 0..<f { for x in 0..<width { b.set(x, y, (x / 8) % 2 == 0 ? base : alt) } }
        for r in 0..<(f / 18) { for c in 0..<9 { let x = c * 16 + (r % 2) * 8 - 4, y = r * 18 + 4; if now && h(c, r, 7) > 0.45 { continue }; b.sprite([".pp.", "pPPp", "pPpp", ".pp.", "gg.g", ".gg."], ["p": now ? RGB("#a89488") : RGB("#ffc0a8"), "P": now ? RGB("#b8a498") : RGB("#fff0d8"), "g": now ? RGB("#70786c") : RGB("#70a870")], x, y) } }
        if now { for i in 0..<7 { let x = Int(h(i, 11) * 120), y = Int(h(i, 12) * Double(f - 60)), w = 10 + Int(h(i, 13) * 20); for j in 0..<(10 + Int(h(i, 14) * 24)) { b.rect(x + Int(h(j, i) * 3), y + j, w - Int(h(j, i, 2) * 5), 1, mix(RGB("#a8a090"), RGB("#989080"), h(j / 4, i))) } } }
        // the rail and the skirting, the floor
        b.rect(0, f - 34, width, 3, now ? RGB("#5c4c40") : RGB("#fff0d8")); b.rect(0, f - 34, width, 1, now ? RGB("#7c6c5c") : white)
        for y in (f - 31)..<f { for x in 0..<width { b.set(x, y, x % 16 == 0 ? (now ? RGB("#4c4038") : RGB("#a8705c")) : now ? RGB("#6c5c50") : RGB("#c88870")) } }
        b.rect(0, f - 4, width, 4, now ? RGB("#4c3c34") : RGB("#fff0d8"))
        for y in f..<b.h { for x in 0..<width { let c = now ? RGB("#6c5444") : RGB("#b8784c"), r = (y - f) / 7; b.set(x, y, (y - f) % 7 == 0 || (x + r * 23) % 46 == 0 ? mix(c, black, 0.35) : mix(c, black, Double(y - f) / 170 + h((x + r * 23) / 46, r) * 0.08)) } }
        if !now { K.ellipse(b, 50, f + 14, 38, 9, RGB("#7c2c44")); K.ellipse(b, 50, f + 14, 34, 7.4, RGB("#a83c54")); K.ellipse(b, 50, f + 14, 26, 5, RGB("#e8b060")); K.ellipse(b, 50, f + 14, 23, 4, RGB("#a83c54")) } else { for i in 0..<14 { b.rect(Int(h(i, 21) * 124), f + 4 + Int(h(i, 22) * 26), 2 + i % 4, 1, RGB("#8c7c6c")) } }
        window(b, st, f, now: now, clock)
        // the tall clock
        let open = now ? st.has("hid") : st.has("clockB")
        box(b, 67, f - 66, 18, 72, now ? RGB("#5c4438") : RGB("#8c4c30")); for j in 0..<6 { b.rect(69 + j, f - 71 + 5 - j, 14 - j * 2, 1, ink) }; face(b, 76, f - 55, 8, now ? nil : st.has("clockB") ? (7, 25) : st.has("wound") ? (2, 40) : (12, 0), lit: !now)
        box(b, 70, f - 42, 12, 42, open ? RGB("#1c1218") : now ? RGB("#4c382c") : RGB("#a86440")); if open { b.rect(82, f - 41, 4, 40, now ? RGB("#4c382c") : RGB("#a86440")); if (now && !st.has("tookrusty")) || (!now && st.has("hid")) { b.sprite(QuestRooms.hammer.rows, now ? ["k": ink, "g": RGB("#a86c48"), "b": RGB("#6c5444")] : ["k": ink, "g": RGB("#c0c8d8"), "b": RGB("#b87c4c")], 71, f - 12) } }
        if !now, !open { let s = st.has("wound") ? Int((3 * sin(clock * 3)).rounded()) : 0; b.rect(76 + s / 2, f - 38, 1, 22, RGB("#f0c050")); K.ellipse(b, 76 + s, f - 14, 3, 3, RGB("#f0c050")) }
        if now {
            // what's left: a bookcase, the safe, the cracked wall, a music box on its table
            box(b, 3, f - 62, 30, 68, RGB("#4c382c")); for r in 0..<4 { b.rect(5, f - 58 + r * 16, 26, 13, RGB("#241a18")); var x = 6; while x < 28 { let w = 2 + Int(h(x, r, 31) * 3), t = 7 + Int(h(x, r, 32) * 5); if h(x, r, 33) > 0.25 { b.rect(x, f - 45 + r * 16 - t, w, t, mix([RGB("#8c5048"), RGB("#4c6478"), RGB("#8c7844"), RGB("#56704c")][Int(h(x, r, 34) * 4)], RGB("#6c645c"), 0.3)) }; x += w + 1 } }
            if !st.has("books") { b.rect(14, f - 54, 5, 13, RGB("#6cb060")); b.rect(15, f - 51, 3, 1, RGB("#f0e8b0")) } else { b.sprite(["wwwkwww", "wllklllw", "wwwkwww"].map { String($0.prefix(7)) }, ["w": RGB("#fff0d0"), "l": RGB("#a89c80"), "k": ink], 12, f - 46) }
            b.rect(41, f - 96, 30, 1, RGB("#6c645c")); box(b, 46, f - 80, 21, 21, RGB("#5c6474")); if st.has("safe") { box(b, 48, f - 78, 17, 17, RGB("#181420")); box(b, 65, f - 79, 6, 19, RGB("#6c7484")) } else { K.ellipse(b, 56, f - 70, 5.4, 5.4, ink); K.ellipse(b, 56, f - 70, 4, 4, RGB("#a8b0c0")); b.rect(56, f - 74, 1, 4, ink); b.rect(63, f - 72, 2, 5, RGB("#d8a848")) }
            if st.has("hole") { K.ellipse(b, 36, f - 50, 9, 12, RGB("#1c1418")); for (j, r) in ["#.#", ".#.", "##."].enumerated() { for (i, c) in r.enumerated() { box(b, 30 + i * 4, f - 57 + j * 4, 4, 4, c == "#" ? RGB("#c8a0f0") : RGB("#4c4058")) } }; for i in 0..<6 { b.rect(28 + i * 3, f - 3 + i % 2, 3, 3, RGB("#b8b0a0")) } } else { b.rect(28, f - 62, 16, 26, RGB("#b8b0a0"), 120); for (x, y, n) in [(35, 60, 9), (37, 51, 8), (32, 53, 7)] { for i in 0..<n { b.set(x + (i % 3 == 0 ? 1 : 0) + i / 3 * (x == 32 ? -1 : 1), f - y + i, ink) } } }
            b.rect(42, f - 14, 18, 3, ink); b.rect(43, f - 13, 16, 1, RGB("#8c7058")); b.rect(44, f - 11, 2, 15, ink); b.rect(56, f - 11, 2, 15, ink); box(b, 45, f - 23, 13, 10, RGB("#a86c98")); b.rect(50, f - 19, 3, 2, RGB("#ffd050")); if st.has("music") { box(b, 45, f - 32, 13, 9, RGB("#c890b8")); b.rect(48, f - 30, 7, 5, RGB("#fff0d8")); for i in 0..<3 { let k = (clock * 0.5 + Double(i) / 3), u = k - k.rounded(.down); b.sprite([".kk", ".k.", "kk.", "kk."], ["k": RGB("#ffe0a0")], 46 + i * 5 + Int(3 * sin(u * 6)), f - 34 - Int(u * 22)) } }
        } else {
            // everything new: a desk, a piano, somebody's toolbox, and pencil on the paper
            box(b, 6, f - 28, 34, 6, RGB("#a8643c")); b.rect(8, f - 22, 3, 28, ink); b.rect(35, f - 22, 3, 28, ink); box(b, 14, f - 23, 18, 8, st.has("desk") ? RGB("#4c2c1c") : RGB("#c07c4c")); b.rect(22, f - 20, 2, 2, RGB("#ffd050")); box(b, 10, f - 38, 7, 10, RGB("#3c5c88")); b.rect(13, f - 47, 1, 10, white); b.rect(22, f - 30, 12, 2, RGB("#fff4dc"))
            b.rect(29, f - 41, 1, 12, ink); for j in 0..<7 { b.rect(29 - j / 2 - 2, f - 47 + j, 5 + j, 1, RGB("#ffe090")) }; K.ellipse(b, 29, f - 38, 12, 10, RGB("#fff0a0"), 60)
            box(b, 42, f - 36, 25, 42, RGB("#3c2430")); b.rect(43, f - 35, 23, 1, RGB("#7c5464")); box(b, 41, f - 18, 27, 6, RGB("#fff8ec")); for i in 0..<7 where i % 3 != 2 { b.rect(44 + i * 3, f - 17, 2, 3, ink) }; if st.has("desk"), st.items["score"] == "used" { box(b, 48, f - 34, 13, 12, RGB("#fff4dc")); for (i, c) in ["#4c78b8", "#e8b040", "#e8b040", "#d84c50", "#5c9c50"].enumerated() { b.rect(49 + i * 2, f - 26 - [0, 2, 2, 4, 1][i], 2, 2, RGB(c)) } }
            b.rect(46, f - 84, 22, 26, RGB("#e07880"), 90); for q in 0..<4 { b.rect(49, f - 78 + q * 5, 15 - q * 2, 1, RGB("#5c2434")) }
            if !st.has("tools") { b.sprite(["....gg......", "....gg..bb..", "..kkkkkkkk..", ".k........k.", "kkkkkkkkkkkk", "krrrrrrrrrrk", "krrrryyrrrrk", "krrrrrrrrrrk", "kkkkkkkkkkkk"], ["k": ink, "r": RGB("#d85048"), "y": RGB("#ffd050"), "g": RGB("#c0c8d8"), "b": RGB("#b87c4c")], 1, f - 1) } else { b.sprite(["..kkkkkkkk..", ".k........k.", "kkkkkkkkkkkk", "krrrrrrrrrrk", "krrrryyrrrrk", "krrrrrrrrrrk", "kkkkkkkkkkkk"], ["k": ink, "r": RGB("#d85048"), "y": RGB("#ffd050")], 1, f + 1) }
            for (j, r) in ["#.#", ".#.", "##."].enumerated() { for (i, c) in r.enumerated() { let down = st.has("tiles") && c == "#"; box(b, 78 + i * 9 - j, f + 2 + j * 5, 9, 6, down ? RGB("#7c5ca8") : (i + j) % 2 == 0 ? RGB("#f0e0d0") : RGB("#c8a8d8")) } }
        }
        // the door
        let ajar = st.has("tiles"), held = st.has(now ? "ready:a" : "ready:b")
        box(b, 111, f - 60, 17, 66, now ? RGB("#4c3c34") : RGB("#fff0d8")); box(b, 113, f - 57, 15, 62, st.done ? RGB("#fff4b0") : now ? RGB("#5c5c50") : RGB("#2c6c70")); if !st.done { box(b, 116, f - 52, 9, 18, now ? RGB("#686858") : RGB("#3c8488")); box(b, 116, f - 28, 9, 22, now ? RGB("#686858") : RGB("#3c8488")); b.rect(114, f - 31, 2, 4, held ? RGB("#80ff90") : RGB("#ffd050")); G3x5(b, "13", 117, f - 48, RGB("#ffd050")) }
        if ajar { for i in 0..<5 { b.rect(112 - i * 3, f - 56 + i, 2, 60 - i * 2, RGB("#fff4b0"), 90 - Double(i) * 16) } }
        // them, a hundred years away
        if let t = them {
            let g = PixelBuffer(48, 70); G.person(g, t.look, 24, 64, clock: clock, flip: t.left, shadow: false)
            let a = 128 + 34 * sin(clock * 1.7), up = t.walking ? Int(abs(sin(clock * 9)) * 3) : 0
            for y in 0..<70 { for x in 0..<48 { let i = (y * 48 + x) * 4; if g.data[i + 3] > 0, (y + Int(clock * 8)) % 5 != 0 { b.set(Int(t.x) - 24 + x, f + 4 - 64 + y - up, mix(RGB(g.data[i], g.data[i + 1], g.data[i + 2]), now ? RGB("#ffd890") : RGB("#a8d8ff"), 0.55), a) } } }
        }
        if now { for i in 0..<16 { let k = clock * 0.05 + h(i, 41), u = k - k.rounded(.down); b.set(Int(h(i, 42) * 128 + 4 * sin(clock * 0.6 + Double(i))), Int(u * Double(f)), RGB("#fff4d0"), 120) } }
    }

    private static func window(_ b: PixelBuffer, _ st: QuestState, _ f: Int, now: Bool, _ clock: Double) {
        let x = 82, y = f - 92
        box(b, x, y, 28, 54, now ? RGB("#5c4c40") : RGB("#fff0d8"))
        G.fade(b, y + 3, y + 50, now ? [RGB("#8cb0c8"), RGB("#d8dcd0")] : [RGB("#ff9c78"), RGB("#ffe0a0")], x0: x + 3, x1: x + 25)
        if now { for i in 0..<5 { b.rect(x + 4 + i * 4, y + 24 + Int(h(i, 51) * 14), 4, 30, RGB("#687c8c")) }; b.rect(x + 15, y + 14, 3, 32, RGB("#506878")) } else { b.rect(x + 4, y + 40, 20, 10, RGB("#8c5c78")); for i in 0..<3 { b.rect(x + 5 + i * 7, y + 33 + i % 2 * 3, 6, 12, RGB("#a87088")); for j in 0..<4 { b.set(x + 6 + i * 7 - j + 2, y + 33 + i % 2 * 3 - 4 + j, RGB("#7c4860")); b.set(x + 8 + i * 7 + j, y + 33 + i % 2 * 3 - 4 + j, RGB("#7c4860")) } } }
        b.rect(x + 3, y + 26, 22, 2, now ? RGB("#5c4c40") : RGB("#fff0d8")); b.rect(x + 13, y + 3, 2, 48, now ? RGB("#5c4c40") : RGB("#fff0d8"))
        if now { b.rect(x + 17, y + 9, 1, 8, white, 200); b.rect(x + 18, y + 12, 4, 1, white, 200); for (i, c) in [0, 1].enumerated() { for j in 0..<58 where h(j / 7, i, 52) > 0.3 { b.rect(x - 4 + c * 31, y - 2 + j, 4 + Int(h(j, i) * 3), 1, RGB("#7c6858")) } } } else { for c in [0, 1] { for j in 0..<60 { b.rect(x - 5 + c * 31 + Int(1.4 * sin(Double(j) * 0.2)), y - 3 + j, 7, 1, j % 9 == 0 ? RGB("#28788c") : RGB("#3c98a8")) } }; b.rect(x - 7, y - 5, 43, 3, RGB("#e8b050")) }
        b.rect(x - 2, f - 39, 32, 4, now ? RGB("#6c5c4c") : white); b.rect(x - 2, f - 36, 32, 1, ink)
        // the pot, and a hundred years of what was planted in it
        let px = 96, py = f - 39
        if now, st.has("planted") {
            for j in 0..<52 { let w = 6 - j / 12, dx = Int(4 * sin(Double(j) * 0.09)); b.rect(px - w / 2 + dx, py - 8 - j, w, 1, j % 3 == 0 ? RGB("#6c4830") : RGB("#8c6040")) }
            for (dx, dy, r) in [(-14, -58, 11.0), (2, -68, 14.0), (17, -56, 11.0), (-22, -44, 8.0), (24, -42, 8.0), (4, -50, 12.0)] { K.ellipse(b, px + dx, py + dy, r + 1, r, RGB("#24482c")); K.ellipse(b, px + dx, py + dy, r, r - 1, RGB("#4c9450")); K.ellipse(b, px + dx - 2, py + dy - 3, r * 0.6, r * 0.5, RGB("#7cc068")) }
            for i in 0..<12 { b.rect(px - 24 + Int(h(i, 61) * 50), py - 78 + Int(h(i, 62) * 44), 2, 2, RGB("#ffb0c8")) }
            if !st.has("key") { let s = Int((2 * sin(clock * 2)).rounded()); b.rect(px + 12 + s / 2, py - 40, 1, 9, RGB("#e84c50")); b.sprite(QuestRooms.key.rows, ["k": RGB("#4a2a12"), "y": RGB("#ffd050")], px + 8 + s, py - 31) }
        } else if !now, st.has("planted") { b.rect(px, py - 12, 1, 5, RGB("#5cac50")); b.rect(px - 2, py - 13, 2, 1, RGB("#7cc868")); b.rect(px + 1, py - 12, 2, 1, RGB("#7cc868")) }
        b.sprite(["kkkkkkkkkkkk", "ktttttttttLk", "kkkkkkkkkkkk", ".kttttttLLk.", ".kttttttLLk.", "..kttttLLk..", "..kttttLLk..", "..kkkkkkkk.."], ["k": ink, "t": now ? RGB("#8c6458") : RGB("#d8784c"), "L": now ? RGB("#a07868") : RGB("#f0a070")], px - 6, py - 8)
    }

    /* ---------- small print ---------- */

    private static let font: [Character: [String]] = [
        "A": ["###", "#.#", "###", "#.#", "#.#"], "B": ["##.", "#.#", "##.", "#.#", "##."], "D": ["##.", "#.#", "#.#", "#.#", "##."], "E": ["###", "#..", "##.", "#..", "###"], "F": ["###", "#..", "##.", "#..", "#.."],
        "G": ["###", "#..", "#.#", "#.#", "###"], "I": ["###", ".#.", ".#.", ".#.", "###"], "L": ["#..", "#..", "#..", "#..", "###"], "M": ["#.#", "###", "###", "#.#", "#.#"], "N": ["##.", "#.#", "#.#", "#.#", "#.#"], "O": ["###", "#.#", "#.#", "#.#", "###"],
        "P": ["###", "#.#", "###", "#..", "#.."], "R": ["##.", "#.#", "##.", "#.#", "#.#"], "S": ["###", "#..", "###", "..#", "###"], "T": ["###", ".#.", ".#.", ".#.", ".#."], "U": ["#.#", "#.#", "#.#", "#.#", "###"], "X": ["#.#", "#.#", ".#.", "#.#", "#.#"],
        "0": ["###", "#.#", "#.#", "#.#", "###"], "1": [".#.", "##.", ".#.", ".#.", "###"], "2": ["###", "..#", "###", "#..", "###"], "3": ["###", "..#", "###", "..#", "###"], "4": ["#.#", "#.#", "###", "..#", "..#"], "5": ["###", "#..", "###", "..#", "###"], ":": ["...", ".#.", "...", ".#.", "..."], "!": [".#.", ".#.", ".#.", "...", ".#."],
    ]
    private static func G3x5(_ b: PixelBuffer, _ s: String, _ x: Int, _ y: Int, _ c: RGB) {
        for (i, ch) in s.enumerated() { for (j, r) in (font[ch] ?? []).enumerated() { for (q, d) in r.enumerated() where d == "#" { b.set(x + i * 4 + q, y + j, c) } } }
    }
}
