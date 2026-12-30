import Foundation

/*
 * The end of a game (Vedanth, 29 Dec: "show the character with a crown and confetti", and something to put on a story).
 * Whoever's won is up on the box with a crown on, jumping about; whoever hasn't is next to it under a small raincloud,
 * waving a white flag. When it was the two of you against the game, you're both up there. 108 wide; 192 tall is
 * a story's shape, and a phone's is a bit more (`H`, with the boards they stand on at `floor`). The words go over the top (VictoryViews.swift).
 */
public enum VictoryArt {
    typealias G = GameScenes
    typealias K = KitchenArt
    public static let width = 108, height = 192

    public enum Who: Sendable { case me, them, both, nobody }

    static let crown = [
        ".r.....r.....r.",
        "kyk...kyk...kyk",
        "kyyk.kyyyk.kyyk",
        "kylyykylyykylyk",
        "kyyyyyyyyyyyyyk",
        "kyyryybbyyryyyk",
        "kyyyyyyyyyyyyyk",
        "kdddddddddddddk",
        ".kkkkkkkkkkkkk.",
    ]
    static let crownPal: Palette = ["k": RGB("#4a2a12"), "y": RGB("#ffce3a"), "l": RGB("#fff3b0"), "d": RGB("#d18a1e"), "r": RGB("#e8455a"), "b": RGB("#5fc8e8")]
    static let star = ["...k...", "..kyk..", "kkkykkk", "kyylyyk", ".kyyyk.", "kyykyyk", "kkk.kkk"]
    static let bits: [RGB] = ["#ffce3a", "#e8455a", "#5fc8e8", "#7fe0a0", "#ff9ac0", "#fff3d0"].map { RGB($0) }

    /// `H`: how tall, and `floor`: how far down the boards start. `tint`: the game's own colour. `stars`: how many of three, when it was the two of you (nil: none shown)
    public static func paint(won: Who, me: AvatarConfig, them: AvatarConfig, tint: RGB, stars: Int? = nil, H: Int = height, floor: Int = 152, clock: Double) -> PixelBuffer {
        let b = PixelBuffer(width, H)
        let deep = mix(tint, RGB("#140c1c"), 0.62), mid = mix(tint, RGB("#2a1630"), 0.3), ray = mix(tint, RGB("#fff0c0"), 0.22)
        // the light behind them, going slowly round
        let cx = 54.0, cy = Double(floor) - 54, turn = clock * 0.16
        for y in 0..<H {
            for x in 0..<width {
                let dx = Double(x) - cx + 0.5, dy = Double(y) - cy + 0.5, d = (dx * dx + dy * dy).squareRoot()
                let a = (atan2(dy, dx) + turn) / (2 * .pi) * 14, on = a - a.rounded(.down) < 0.5
                let k = max(0, 1 - d / 122), dither = (x + y) % 2 == 0 ? 0.04 : -0.04
                b.set(x, y, won == .nobody ? mix(deep, mid, k) : on ? mix(deep, ray, min(1, ((k + dither) * 6).rounded(.down) / 5)) : mix(deep, mid, min(1, ((k + dither) * 6).rounded(.down) / 6)))
            }
        }
        // the stage
        for y in floor..<H {
            for x in 0..<width { b.set(x, y, mix(RGB("#8a5232"), RGB("#3a1e18"), Double(y - floor) / 40 + ((x + y * 3) % 23 == 0 ? 0.12 : 0))) }
        }
        b.rect(0, floor, width, 2, RGB("#d99a5c"))
        for x in stride(from: 10, to: width, by: 22) { for y in (floor + 2)..<H { b.set(x + (x - 54) * (y - floor) / 60, y, RGB("#4a281c")) } }

        if won != .nobody { paper(b, H, 0..<52, clock) }
        switch won {
        case .both, .nobody:
            let even = won == .nobody
            box(b, floor, 18, 72, even ? 10 : 20, "")
            person(b, me, 38, floor - (even ? 10 : 20), clock, 0, crowned: !even, side: 1)
            person(b, them, 70, floor - (even ? 10 : 20), clock, 0.4, crowned: !even, side: -1)
            if let n = stars {
                for i in 0..<3 {
                    let y = floor - 88 - (i == 1 ? 5 : 0), pop = Int((sin(clock * 3 + Double(i) * 0.9) * 1.5).rounded())
                    big(b, star, i < n ? ["k": RGB("#4a2a12"), "y": RGB("#ffce3a"), "l": RGB("#fff3b0")] : ["k": RGB("#1a1020"), "y": RGB("#4a3a52"), "l": RGB("#5a4a62")], 54 - 25 + i * 18, y - 3 + (i < n ? pop : 0), 2)
                }
            }
        case .me, .them:
            let w = won == .me ? me : them, l = won == .me ? them : me
            box(b, floor, 20, 44, 26, "1")
            box(b, floor, 70, 26, 9, "2")
            // the one who didn't: head down, a flag, and weather
            let lx = 84, ly = floor - 9
            let f = G.person(b, l, lx, ly, clock: clock, seed: 5, flip: true, lean: -0.05, dim: (RGB("#4a5478"), 0.28), free: [1])
            let wave = sin(clock * 5)
            let h = G.reach(b, f, 1, lx + 10, f.y - 3)
            for j in 0..<17 { b.rect(h.x + 1, h.y + 1 - j, 1, 1, RGB("#c9a070")) }
            for j in 0..<8 { for i in 0..<11 { b.set(h.x + 2 + i, h.y - 15 + j + Int((sin(Double(i) * 0.7 + clock * 6) * 1.2 * wave.magnitude).rounded()), j == 7 || i == 10 ? RGB("#b8bcd0") : RGB("#f4f6ff")) } }
            let top = ly - 58 + Int((sin(clock * 1.4) * 1.5).rounded())
            G.cloud(b, lx - 13, top, 27, RGB("#8a93b8"), RGB("#5a6288"))
            for i in 0..<7 {
                let q = (clock * 1.7 + Double(i) * 0.37).truncatingRemainder(dividingBy: 1)
                b.rect(lx - 10 + i * 3, top + 7 + Int(q * 14), 1, 3, RGB("#8fc4f0"), 230 * (1 - q * 0.5))
            }
            person(b, w, 42, floor - 26, clock, 0, crowned: true, side: 0)
        }

        // (and some of it's in front of them)
        if won != .nobody { paper(b, H, 52..<70, clock) }
        return b
    }

    /// it's snowing paper
    private static func paper(_ b: PixelBuffer, _ H: Int, _ which: Range<Int>, _ clock: Double) {
        for i in which {
            let r = scatter(i, 1), q = scatter(i, 2)
            let t = (clock * (0.10 + 0.10 * q) + r).truncatingRemainder(dividingBy: 1)
            let x = Int(q * Double(width) + sin(clock * 2 + Double(i)) * 3), y = Int(t * Double(H + 6)) - 4
            let flat = (clock * 3 + Double(i) * 0.7).truncatingRemainder(dividingBy: 1) < 0.5
            b.rect(x, y, flat ? 2 : 1, flat ? 1 : 2, bits[i % bits.count])
        }
    }

    private static func scatter(_ i: Int, _ k: Int) -> Double { let v = sin(Double(i) * 12.9898 + Double(k) * 78.233) * 43758.5453; return v - v.rounded(.down) }

    /// a sprite, `k` times the size
    private static func big(_ b: PixelBuffer, _ rows: [String], _ pal: Palette, _ x: Int, _ y: Int, _ k: Int) {
        for (j, r) in rows.enumerated() { for (i, ch) in r.enumerated() { if let c = pal[ch] { b.rect(x + i * k, y + j * k, k, k, c) } } }
    }

    /// something to stand on, with a number on the front
    private static func box(_ b: PixelBuffer, _ floor: Int, _ x: Int, _ w: Int, _ h: Int, _ n: String) {
        let y = floor - h
        K.ellipse(b, x + w / 2, floor + 1, Double(w) / 2 + 3, 3, RGB("#000000"), 70)
        b.rect(x, y, w, h + 2, RGB("#3a1e18"))
        b.rect(x + 1, y + 1, w - 2, h, RGB("#c9503f"))
        b.rect(x + 1, y + 1, w - 2, 2, RGB("#ffb38a"))
        b.rect(x + 1, y + 3, w - 2, 1, RGB("#7a2a26"))
        b.rect(x + 1, floor - 2, w - 2, 2, RGB("#8f3a30"))
        let s = n == "1" ? ["..yy.", ".yyy.", "yyyy.", "..yy.", "..yy.", "..yy.", "yyyyy"] : n == "2" ? ["yyy", "..y", "yyy", "y..", "yyy"] : []
        if !s.isEmpty { big(b, s, ["y": RGB("#ffe08a")], x + w / 2 - s[0].count * (n == "1" ? 2 : 1) / 2, y + (n == "1" ? 7 : 4), n == "1" ? 2 : 1) }
    }

    /// jumping for joy, both arms up (`side`: the one next to you, to throw that arm round)
    private static func person(_ b: PixelBuffer, _ look: AvatarConfig, _ x: Int, _ feet: Int, _ clock: Double, _ phase: Double, crowned: Bool, side: Int) {
        let hop = crowned ? abs(sin((clock + phase) * 4.2)) : 0, y = feet - Int((hop * 6).rounded())
        K.ellipse(b, x, feet, 9 - 3 * hop, 2, RGB("#000000"), 80)
        let f = G.person(b, look, x, y, clock: clock, seed: phase * 4, flip: side < 0, shadow: false, free: crowned ? [-1, 1] : [])
        if crowned {
            let s = Int((sin(clock * 8 + phase) * 1.4).rounded())
            G.reach(b, f, -1, f.x - 10 - s, f.y - 10)
            G.reach(b, f, 1, f.x + 10 + s, f.y - 10)
            let r = renderCharacter(look, .stand, CharacterFrame())
            // (it comes down a beat after they do)
            let late = Int((abs(sin((clock + phase) * 4.2 - 0.5)) * 7).rounded()) - Int((hop * 6).rounded())
            b.sprite(crown, crownPal, x - 7, y - r.anchor.y + r.headTop - 7 - max(0, late))
        }
    }
}
