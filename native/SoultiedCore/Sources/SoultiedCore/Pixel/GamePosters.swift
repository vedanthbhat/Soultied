import Foundation

/*
 * The flagship games' posters: a little scene from each, drawn with the climbing games' own art (PlatformArt) and
 * the two of you in it, as your own characters. They go on the games page (the showcase along the top, and the
 * games' tiles) and on each game's start screen, with the name and the two or three things to know over them.
 *
 *   Tied        the two of you tied by the red thread, half way up a giant cat's bookshelf: one's made the shelf,
 *               the other's dangling off it
 *   Trap Swap   a race through the candy factory: one leaping a row of candy corn, the other close behind, melted
 *               chocolate rising below
 *   Trust Fall  in the stone temple, one of you (the pink eye) sees the ledge that isn't there; the other is
 *               jumping for it
 *
 *   Ludo        the middle of the town, one of you hopping round it and the other coming the other way
 *
 * Twelve tiles by seven (192 × 112 pixels), so a scene reads at a glance on a card the width of the phone. `clock`
 * (seconds) turns the coins and moves the glints, for a poster that's gently alive.
 */

public enum GamePosters {
    /// art pixels: wide, and short enough for a card
    public static let width = 12 * PlatformArt.T
    public static let height = 7 * PlatformArt.T

    /// the games that have a poster
    public static let kinds: [GameKind] = [.tied, .kitchen, .trustfall, .trapswap]

    private static let painter = PlatformArt.Painter()

    /// a game's poster with the two of you in it (`me` on the left, doing the main thing), or nil for a game without one
    public static func art(_ kind: GameKind, me: AvatarConfig, them: AvatarConfig, clock: Double = 0.6) -> PixelBuffer? {
        let clock = max(0, clock)
        switch kind {
        case .tied: return tied(me, them, clock)
        case .trapswap: return trapSwap(me, them, clock)
        case .trustfall: return trustFall(me, them, clock)
        case .kitchen: return KitchenArt.poster(me, them, clock)
        case .ludo: return ludo(me, them, clock)
        default: return GameScenes.paint(kind, me, them, clock)
        }
    }

    /// the best moment for a still one: the lantern lit, the die in the air, the last strokes of the cat
    public static func moment(_ kind: GameKind) -> Double {
        switch kind {
        case .doodle: return 3.3
        case .quickdraw: return 1.75
        case .rps: return 1.7
        case .ludo, .carrom, .chess: return 0.35
        case .guesswho: return 2.4
        case .halfway: return 3.7
        case .boats, .coasters, .copyme, .lanterns: return 1.1
        default: return 0.6
        }
    }

    /// the escape rooms' poster: the dark door, ajar
    public static func escape(me: AvatarConfig, them: AvatarConfig, clock: Double = 0.6) -> PixelBuffer { GameScenes.escapeRooms(me, them, clock) }

    private static func level(_ name: String, _ rows: [String]) -> Platform.Level {
        Platform.Level(name: "poster-\(name)", line: "", rows: rows, movers: [])
    }

    /// feet on row r (its top), at column c (plus a fraction)
    private static func at(_ c: Double, feet r: Double, lift: Double = 0) -> (x: Double, y: Double) {
        (c * Platform.tile + (Platform.tile - Platform.cw) / 2, r * Platform.tile - Platform.ch - lift)
    }

    /* ---------- Tied: past the cat ---------- */

    /// a moment from a real floor (the cat's bookshelf): one of you's made the shelf, and the other's hanging off the
    /// end of it by the thread, under the cat's nose
    static func tied(_ me: AvatarConfig, _ them: AvatarConfig, _ clock: Double) -> PixelBuffer {
        let f = Tied.floor(6)
        var fr = PlatformArt.Frame(level: f.level, theme: PlatformArt.theme(f), top: 118, height: height, t: clock + 3, clock: clock)
        let sway = PlatformArt.cosLite(clock * 1.7)
        let a = at(3, feet: 19), b = at(8.3 + 0.35 * sway, feet: 21.1)
        fr.runners = [
            PlatformArt.Runner(look: me, x: a.x, y: a.y, g: true, f: 1),
            PlatformArt.Runner(look: them, x: b.x, y: b.y, vy: 30, g: false, f: -1),
        ]
        fr.rope = Tied.rope
        return painter.paint(fr)
    }

    /* ---------- Ludo: the town ---------- */

    /// the middle of the town, you on your way round it, your person coming the other way, and the die in the air
    static func ludo(_ me: AvatarConfig, _ them: AvatarConfig, _ clock: Double) -> PixelBuffer {
        let town = LudoTownArt.paint(me: .a, clock: clock), b = PixelBuffer(width, height), ox = 24, oy = 62
        for y in 0..<height { for x in 0..<width { let i = ((y + oy) * town.w + x + ox) * 4; b.set(x, y, RGB(town.data[i], town.data[i + 1], town.data[i + 2])) } }
        // (a step along the pavement, a breath, another step)
        let hop = clock * 1.4, part = hop - floor(hop), on = Double(Int(hop) % 4) + min(1, part / 0.6), lift = part < 0.6 ? 5 * sin(part / 0.6 * 3.1416) : 0
        b.blit(LudoTownArt.person(them, .b, painter: painter, clock: clock, left: true), 146 - 15, 42 - 27)
        b.blit(LudoTownArt.person(me, .a, painter: painter, walking: part < 0.6, clock: clock), Int(on * 16) - 15, 74 - 27 - Int(lift))
        // the die, thrown
        let t = (clock / 2.6 - floor(clock / 2.6)), up = t < 0.6 ? abs(sin(t / 0.6 * 6.283)) * (t < 0.3 ? 26 : 9) : 0
        KitchenArt.ellipse(b, 161, 104, 12, 3, RGB("#000000"), 80)
        GameScenes.die(b, 160, 86 - Int(up), t < 0.6 ? Int(clock * 12) % 6 : 5)
        return b
    }

    /* ---------- Trap Swap: a race at night, spikes and all ---------- */

    private static let trapLevel = level("trap", [
        ".DD.........",
        ".DD.........",
        "#####.......",
        "......^^..c.",
        "..==========",
        "............",
        "############",
    ])

    static func trapSwap(_ me: AvatarConfig, _ them: AvatarConfig, _ clock: Double) -> PixelBuffer {
        let L = trapLevel
        var fr = PlatformArt.Frame(level: L, theme: PlatformArt.candyStrawberry, top: 0, height: height, t: 1.2, clock: clock)
        // you, leaping the spikes; your person right behind
        let a = at(6.4, feet: 4, lift: 13), b = at(3.4, feet: 4)
        fr.runners = [
            PlatformArt.Runner(look: me, x: a.x, y: a.y, vx: 60, vy: -40, g: false, f: 1),
            PlatformArt.Runner(look: them, x: b.x, y: b.y, vx: 60, g: true, f: 1, walk: clock * 60, marker: RGB("#ff7ad0")),
        ]
        // a trapdoor gone off at the end of the ledge, and one of your own traps, set and waiting (only you see it)
        fr.over[Platform.tileKey(11, 4)] = Platform.air
        fr.ghosts[Platform.tileKey(8, 2)] = Platform.bricks
        // the floor closing in from below
        fr.rising = 6.25 * Platform.tile + 0.6 * PlatformArt.cosLite(clock * 2)
        return painter.paint(fr)
    }

    /* ---------- Trust Fall: one of you sees what's really there ---------- */

    private static let trustDef = TrustFall.LevelDef(name: "poster-trust", line: "", movers: [], rows: [
        "..DD....FF..",
        "..DD....FF..",
        ".####..#####",
        "............",
        "...==ff==...",
        "............",
        "############",
    ])
    private static let trustLevel = TrustFall.Level(0, trustDef)

    /// the seer's eye, over their head
    static let eye: [String] = ["..kkkk..", ".kwwwwk.", "kwwppwwk", "kwpkkpwk", "kwwppwwk", ".kwwwwk.", "..kkkk.."]

    static func trustFall(_ me: AvatarConfig, _ them: AvatarConfig, _ clock: Double) -> PixelBuffer {
        let TL = trustLevel
        var fr = PlatformArt.Frame(level: TL.level, theme: PlatformArt.templeMoss, top: 0, height: height, t: 1.2, clock: clock)
        fr.trust = TL
        fr.seer = true
        // the seer's warning on the ledge that's only painted on
        fr.pings[Platform.tileKey(5, 4)] = floor(clock / 2.2) * 2.2
        // you see the traps (down here, watching); your person is jumping for the ledge
        let a = at(1.1, feet: 6), b = at(4.2, feet: 6, lift: 18)
        fr.runners = [
            PlatformArt.Runner(look: me, x: a.x, y: a.y, g: true, f: 1),
            PlatformArt.Runner(look: them, x: b.x, y: b.y, vx: 50, vy: -70, g: false, f: 1),
        ]
        let buf = painter.paint(fr)
        // the pink eye over the seer's head, bobbing
        let ex = Int((a.x + Platform.cw / 2) * Double(PlatformArt.S)) - 8
        let ey = Int(a.y * Double(PlatformArt.S)) - 20 + Int((1.5 * PlatformArt.cosLite(clock * 3)).rounded())
        let pal: [Character: RGB] = ["k": RGB("#5a1f3c"), "w": RGB("#fbf6ec"), "p": RGB("#ff4fa3")]
        for (j, row) in eye.enumerated() {
            for (i, ch) in row.enumerated() {
                guard let c = pal[ch] else { continue }
                buf.rect(ex + i * 2, ey + j * 2, 2, 2, c)
            }
        }
        return buf
    }
}
