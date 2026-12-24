import SwiftUI
import UIKit
import SoultiedCore

/*
 * The fingers on a game's buttons. SwiftUI's drag gesture let the climbing games down: when iOS takes a touch away
 * (a call, the edge of the screen, the button greying out for a moment) the gesture just stops, without saying your
 * thumb has gone, so an arrow could stay pressed for good, or ignore the next press. A plain view is told about every
 * touch, taken away or not, and about several thumbs at once.
 */

/// where the fingers on this view are, every time that changes (the newest last; none when they've all gone)
struct TouchZone: UIViewRepresentable {
    var onDown: (CGPoint) -> Void = { _ in }
    var onChange: ([CGPoint]) -> Void = { _ in }

    final class Zone: UIView {
        var onDown: (CGPoint) -> Void = { _ in }
        var onChange: ([CGPoint]) -> Void = { _ in }
        private var fingers: [UITouch] = []

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            fingers += touches
            Probe.touch("down")
            touches.forEach { onDown($0.location(in: self)) }
            tell()
        }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { tell() }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            Probe.touch("up")
            lift(touches)
        }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            Probe.touch("taken")
            lift(touches)
        }
        // (off the screen with a thumb still down: nobody's pressing it any more)
        override func willMove(toWindow w: UIWindow?) {
            super.willMove(toWindow: w)
            if w == nil, !fingers.isEmpty {
                Probe.touch("gone")
                fingers = []
                onChange([])
            }
        }

        private func lift(_ touches: Set<UITouch>) {
            fingers.removeAll { touches.contains($0) }
            tell()
        }
        private func tell() { onChange(fingers.map { $0.location(in: self) }) }
    }

    func makeUIView(context: Context) -> Zone {
        let v = Zone()
        v.isMultipleTouchEnabled = true
        v.backgroundColor = .clear
        return v
    }

    func updateUIView(_ v: Zone, context: Context) {
        v.onDown = onDown
        v.onChange = onChange
    }
}

/// a round button's face: the arrow, and how it looks pressed
struct PadFace: View {
    let glyph: Glyph
    let size: CGFloat
    var chrome: GameChrome = .classic
    let down: Bool

    var body: some View {
        GlyphView(glyph: chrome.glyph(glyph), scale: size > 80 ? 5 : 4)
            .frame(width: size, height: size)
            .background(Circle().fill(chrome.pad(down)))
            .overlay(Circle().strokeBorder(chrome.ring(down), lineWidth: 2.5))
            .scaleEffect(down ? 0.93 : 1)
            .animation(.easeOut(duration: 0.08), value: down)
    }
}

/// ◀ and ▶ for the climbing games: hold one to run that way, let go to stop. A thumb that lands a little outside
/// still counts, and rolling from one to the other turns you round.
struct RunPads: View {
    var size: CGFloat = 68
    var gap: CGFloat = 14
    var chrome: GameChrome = .classic
    /// greyed, while there's nothing to run for yet (a thumb already down counts the moment there is). It fades only the
    /// faces: fading the part that feels touches swaps it for another, and drops the thumb that's on it.
    var dim = false
    /// -1 left, 0 neither, 1 right
    let onDir: (Int) -> Void
    @State private var dir = 0

    /// how far outside the buttons still counts
    private static let slop: CGFloat = 18

    var body: some View {
        HStack(spacing: gap) {
            face(GamePad.left, "Run left", -1)
            face(GamePad.right, "Run right", 1)
        }
        .opacity(dim ? 0.45 : 1)
        .overlay {
            TouchZone(onChange: { at in
                // (two thumbs down: the newest says which way)
                guard let p = at.last else { return set(0) }
                set(p.x < Self.slop + size + gap / 2 ? -1 : 1)
            })
            .padding(-Self.slop)
        }
    }

    private func face(_ g: Glyph, _ label: String, _ d: Int) -> some View {
        PadFace(glyph: g, size: size, chrome: chrome, down: dir == d)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            // (VoiceOver can't hold a button: a double tap runs a little way)
            .accessibilityAction {
                onDir(d)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { onDir(0) }
            }
    }

    private func set(_ d: Int) {
        guard d != dir else { return }
        dir = d
        if d != 0 { Haptics.tap() }
        onDir(d)
    }
}
