import SwiftUI
import SoultiedCore

/*
 * The games' little sounds, made on the fly by Chiptune like the rest of the app's (no sound files), and the button
 * that turns their music off. The music itself is GameMusic.swift.
 */

enum GameSound {
    /// you put something down (a firefly, a nought, a fence, a lantern, a shot)
    case move
    /// your person did
    case theirMove
    case win, lose, draw
    /// a round, or a point, to you; or to them, or a slip
    case point, miss
    /// three, two, one, and go
    case count, go
    /// Tug of War's pad
    case tap
    /// Coasters: the cap off a coaster, and a goal
    case hit, goal
    /// Quick Draw: the lantern lights
    case bell
    /// Kitchen Rush
    case pick, chop, plop, cook, serve
    /// Tied: a jump, a landing, a footstep, a spring, climbing the thread (each pull a note higher), the thread
    /// going tight, a star, a cracked ledge going, the water rising (and too close), a splash, the spikes, your
    /// middle in the doorway, and the door shutting behind you both
    case hop, land, footstep, boing, reel(Int), twang, star, crackle, rise, warn, splash, ouch, chime, shut
    /// the climbing games: a coin (and your person's, softer), a block bonked from underneath, something popping
    /// out of it, a critter squashed, landing on your person's head, being knocked dizzy, a trap set, and one
    /// sprung
    case coin, theirCoin, bonk, sprout, stomp, boop, dizzy, setTrap, trapped
    /// Trust Fall: the seer's warning, a ledge that wasn't (painted on, or dropping away), spikes springing up, a
    /// ledge you couldn't see, and the door that isn't
    case ping, whoosh, shing, glint, nope
    /// Tied's places: a gust (or steam), and a rocket going off with the two of you on it
    case gust, rocket
    /// Copy Me: each beat has its own note; Tug of War: the call to heave
    case note(Int), heave
}

extension Chiptune {
    func game(_ s: GameSound) {
        switch s {
        case .move:
            tone(784, 0.05, 0, .triangle, 0.03)
            tone(1047, 0.07, 0.04, .triangle, 0.022)
        case .theirMove:
            tone(659, 0.06, 0, .triangle, 0.026)
            tone(523, 0.09, 0.05, .triangle, 0.02)
        case .win:
            for (i, f) in [523.25, 659.25, 783.99, 1046.5].enumerated() { tone(f, 0.16, Double(i) * 0.09, .square, 0.03) }
            tone(1318.5, 0.4, 0.36, .triangle, 0.035)
            tone(523.25, 0.5, 0.36, .triangle, 0.03)
        case .lose:
            for (i, f) in [523.25, 466.16, 392.0].enumerated() { tone(f, 0.2, Double(i) * 0.14, .triangle, 0.03) }
            tone(330, 0.45, 0.42, .triangle, 0.026)
        case .draw:
            tone(523.25, 0.14, 0, .triangle, 0.028)
            tone(523.25, 0.24, 0.16, .triangle, 0.028)
        case .point:
            tone(880, 0.06, 0, .square, 0.022)
            tone(1318.5, 0.12, 0.06, .square, 0.02)
        case .miss:
            slide(392, 262, 0.22, 0, .triangle, 0.03)
        case .count:
            tone(660, 0.09, 0, .square, 0.026)
        case .go:
            tone(1320, 0.2, 0, .square, 0.026)
            tone(660, 0.2, 0, .triangle, 0.03)
        case .tap:
            tone(220 + Double.random(in: 0..<60), 0.03, 0, .square, 0.012)
        case .hit:
            tone(1900, 0.018, 0, .square, 0.016)
            tone(950, 0.03, 0.01, .triangle, 0.02)
        case .goal:
            for (i, f) in [784.0, 988, 1175, 1568].enumerated() { tone(f, 0.1, Double(i) * 0.06, .square, 0.022) }
        case .bell:
            tone(1568, 0.5, 0, .triangle, 0.04)
            tone(2093, 0.4, 0.01, .triangle, 0.018)
        case .pick:
            tone(1175, 0.04, 0, .triangle, 0.022)
        case .chop:
            tone(180, 0.04, 0, .square, 0.02)
            tone(2400, 0.015, 0, .square, 0.008)
        case .plop:
            slide(300, 620, 0.09, 0, .triangle, 0.03)
        case .cook:
            for i in 0..<6 { tone(2600 + Double((i * 377) % 1100), 0.02, Double(i) * 0.05, .square, 0.006) }
        case .serve:
            tone(1047, 0.08, 0, .triangle, 0.03)
            tone(1319, 0.08, 0.07, .triangle, 0.03)
            tone(1568, 0.18, 0.14, .triangle, 0.03)
        case .hop:
            slide(330, 560, 0.08, 0, .triangle, 0.022)
        case .land:
            tone(150, 0.035, 0, .square, 0.012)
            tone(95, 0.05, 0.005, .triangle, 0.02)
        case .footstep:
            tone(170 + Double.random(in: 0..<40), 0.014, 0, .square, 0.005)
        case .boing:
            slide(220, 880, 0.2, 0, .triangle, 0.032)
            slide(440, 1320, 0.12, 0.03, .square, 0.009)
        case .reel(let n):
            let notes = [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5]
            let f = notes[((n % notes.count) + notes.count) % notes.count]
            tone(f, 0.07, 0, .triangle, 0.026)
            tone(f * 2, 0.03, 0, .square, 0.006)
        case .twang:
            slide(196, 147, 0.16, 0, .sawtooth, 0.014)
        case .star:
            for (i, f) in [1568.0, 2093, 2637, 3136].enumerated() { tone(f, 0.08, Double(i) * 0.05, .triangle, 0.022) }
        case .crackle:
            for i in 0..<4 { tone(2200 + Double((i * 331) % 900), 0.015, Double(i) * 0.03, .square, 0.006) }
            tone(110, 0.06, 0.1, .square, 0.012)
        case .rise:
            slide(80, 140, 0.7, 0, .triangle, 0.034)
            slide(120, 210, 0.7, 0.05, .triangle, 0.016)
        case .warn:
            tone(110, 0.12, 0, .square, 0.016)
            tone(104, 0.12, 0.14, .square, 0.012)
        case .splash:
            for i in 0..<8 { tone(1700 + Double((i * 613) % 1500), 0.025, Double(i) * 0.018, .square, 0.006) }
            slide(520, 150, 0.32, 0, .triangle, 0.03)
        case .ouch:
            slide(520, 200, 0.25, 0, .square, 0.016)
        case .chime:
            tone(1318.5, 0.25, 0, .triangle, 0.03)
            tone(1975.5, 0.3, 0.06, .triangle, 0.018)
        case .shut:
            tone(98, 0.1, 0, .square, 0.028)
            tone(65, 0.2, 0.04, .triangle, 0.034)
        case .coin:
            tone(987.77, 0.05, 0, .square, 0.02)
            tone(1318.5, 0.22, 0.05, .square, 0.018)
        case .theirCoin:
            tone(987.77, 0.04, 0, .triangle, 0.014)
            tone(1318.5, 0.12, 0.04, .triangle, 0.012)
        case .bonk:
            tone(140, 0.05, 0, .square, 0.026)
            tone(95, 0.08, 0.02, .triangle, 0.03)
        case .sprout:
            slide(392, 784, 0.16, 0.02, .square, 0.012)
        case .stomp:
            slide(700, 180, 0.09, 0, .square, 0.02)
            tone(120, 0.06, 0.05, .triangle, 0.026)
        case .boop:
            slide(440, 700, 0.07, 0, .triangle, 0.024)
        case .dizzy:
            for i in 0..<5 { tone(i % 2 == 0 ? 1568 : 1175, 0.05, Double(i) * 0.06, .triangle, 0.016) }
        case .setTrap:
            tone(330, 0.05, 0, .square, 0.016)
            tone(440, 0.05, 0.05, .square, 0.016)
            tone(660, 0.1, 0.1, .triangle, 0.02)
        case .trapped:
            slide(880, 220, 0.3, 0, .sawtooth, 0.014)
            tone(110, 0.15, 0.05, .square, 0.02)
        case .ping:
            tone(1318.5, 0.06, 0, .square, 0.016)
            tone(1318.5, 0.06, 0.1, .square, 0.016)
            tone(1760, 0.14, 0.2, .triangle, 0.02)
        case .whoosh:
            slide(620, 140, 0.32, 0, .triangle, 0.026)
            slide(310, 70, 0.32, 0.03, .square, 0.01)
        case .shing:
            slide(1800, 2600, 0.05, 0, .sawtooth, 0.012)
            tone(2093, 0.18, 0.05, .square, 0.01)
        case .glint:
            for (i, f) in [1046.5, 1318.5, 1568, 2093].enumerated() { tone(f, 0.07, Double(i) * 0.05, .triangle, 0.016) }
        case .gust:
            for i in 0..<14 { tone(700 + Double((i * 467) % 900), 0.05, Double(i) * 0.05, .sawtooth, 0.0022) }
            slide(260, 420, 0.5, 0, .triangle, 0.008)
            slide(420, 230, 0.6, 0.45, .triangle, 0.008)
        case .rocket:
            slide(180, 1500, 0.9, 0, .square, 0.014)
            slide(90, 700, 0.9, 0, .triangle, 0.035)
            for i in 0..<12 { tone(300 + Double((i * 719) % 1300), 0.04, Double(i) * 0.05, .square, 0.007) }
            for (i, f) in [1568.0, 2093, 1760, 2637].enumerated() { tone(f, 0.1, 0.85 + Double(i) * 0.07, .triangle, 0.02) }
        case .note(let n):
            // (a scale with no wrong notes in it, so every chain's a tune)
            let f = [392.0, 440, 523.25, 587.33, 659.25, 783.99][((n % 6) + 6) % 6]
            tone(f, 0.2, 0, .triangle, 0.05)
            tone(f * 2, 0.1, 0, .square, 0.012)
        case .heave:
            tone(196, 0.16, 0, .square, 0.03)
            tone(392, 0.22, 0.07, .square, 0.03)
            tone(587, 0.26, 0.07, .triangle, 0.035)
        case .nope:
            tone(196, 0.12, 0, .square, 0.022)
            tone(147, 0.24, 0.13, .square, 0.022)
        }
    }
}

/* ---------- each game's tune ---------- */

/// the note in a game's corner: the music on or off (the sounds stay)
struct MusicToggle: View {
    @State private var off = GameMusic.shared.off

    var body: some View {
        Button {
            Haptics.select()
            off.toggle()
            GameMusic.shared.off = off
        } label: {
            GlyphView(glyph: Self.note, scale: 2)
                .opacity(off ? 0.35 : 1)
                .overlay { if off { Rectangle().fill(Color.thread).frame(width: 22, height: 3).rotationEffect(.degrees(-40)) } }
                .frame(width: 34, height: 30)
                .pxBox()
        }
        .buttonStyle(.press)
        .accessibilityLabel(off ? "Turn the music on" : "Turn the music off")
    }

    private static let note = Glyph(["...kkk", "...kkk", "...k..", "...k..", "...k..", ".kkk..", "kkkk..", ".kk..."], ["k": "#3a2a26"])
}

/* ---------- a win: a little confetti ---------- */

/// pixel confetti falling over the board for a couple of seconds
struct Confetti: View {
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let colors: [Color] = [Color(hex: "#e2b359"), Color(hex: "#b8674f"), Color(hex: "#8a9a72"), Color(hex: "#6e56a8"), Color(hex: "#f4e8d0"), Color(hex: "#c4453f")]
    private static let bits: [(x: Double, delay: Double, speed: Double, sway: Double, c: Int)] = (0..<46).map { i in
        let r = Double((i * 7919) % 1000) / 1000
        let q = Double((i * 104_729) % 1000) / 1000
        return (x: r, delay: q * 0.5, speed: 0.55 + 0.4 * Double((i * 31) % 10) / 10, sway: q * 2 - 1, c: i % colors.count)
    }

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { ctx in
                let t = max(0, ctx.date.timeIntervalSince(start))
                Canvas { g, size in
                    for b in Self.bits {
                        let k = (t - b.delay) * b.speed
                        guard k > 0, k < 1.25 else { continue }
                        let y = CGFloat(k * 1.1 - 0.1) * size.height
                        let x = CGFloat(b.x) * size.width + CGFloat(sin(k * 9 + b.sway * 3) * 10 * b.sway)
                        let s: CGFloat = 5
                        // (they flutter: flat, then face on)
                        let h: CGFloat = k.truncatingRemainder(dividingBy: 0.2) < 0.1 ? s : s / 2
                        g.fill(Path(CGRect(x: (x / 3).rounded() * 3, y: (y / 3).rounded() * 3, width: s, height: h)),
                               with: .color(Self.colors[b.c].opacity(k > 1 ? max(0, 1.25 - k) * 4 : 1)))
                    }
                }
            }
        }
    }
}
