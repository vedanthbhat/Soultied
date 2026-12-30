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

/* ---------- the joystick ---------- */

/// which you run with in the climbing games: a joystick (from 2.3), or the two arrows
@Observable
final class RunWith {
    static let shared = RunWith()
    var stick = UserDefaults.standard.string(forKey: "runWith") != "arrows" {
        didSet { UserDefaults.standard.set(stick ? "stick" : "arrows", forKey: "runWith") }
    }
}

/// whichever you've picked, where your left thumb is
struct RunControl: View {
    var chrome: GameChrome = .classic
    var dim = false
    let onDir: (Int) -> Void
    @State private var with = RunWith.shared

    var body: some View {
        // (leaving one for the other with a thumb down: you stop)
        if with.stick { RunStick(chrome: chrome, dim: dim, onDir: onDir) } else { RunPads(chrome: chrome, dim: dim, onDir: onDir) }
    }
}

/// A joystick that comes to your thumb: put it down anywhere in the corner and that's the middle. Push a little either
/// way to run, let go to stop. Slide too far and the stick comes along, so turning round is always a short push back.
struct RunStick: View {
    var size: CGFloat = 116
    var chrome: GameChrome = .classic
    var dim = false
    let onDir: (Int) -> Void
    /// where your thumb went down (nil: it's resting in the corner), and where it is
    @State private var middle: CGPoint?
    @State private var thumb = CGPoint.zero
    @State private var dir = 0

    /// where it feels a thumb, and how far you push before you run (less to keep going than to start)
    private static let zone = CGSize(width: 214, height: 188)
    private static let start: CGFloat = 9, keep: CGFloat = 4

    var body: some View {
        let reach = size / 2 - 14, rest = CGPoint(x: size / 2 + 6, y: Self.zone.height - size / 2 - 6)
        let c = middle ?? rest
        let far = max(1, hypot(thumb.x - c.x, thumb.y - c.y)), k = middle == nil ? 0 : min(1, reach / far)
        ZStack {
            Color.clear
            ZStack {
                Circle().fill(chrome.pad(false).opacity(middle == nil ? 0.8 : 1))
                Circle().strokeBorder(chrome.ring(false), lineWidth: 2.5)
                HStack {
                    GlyphView(glyph: chrome.glyph(GamePad.left), scale: 2.4).opacity(dir < 0 ? 1 : 0.5)
                    Spacer()
                    GlyphView(glyph: chrome.glyph(GamePad.right), scale: 2.4).opacity(dir > 0 ? 1 : 0.5)
                }
                .padding(.horizontal, 10)
            }
            .frame(width: size, height: size)
            .position(c)
            Circle()
                .fill(chrome.ring(dir != 0))
                .overlay(Circle().strokeBorder(Color.ink.opacity(0.55), lineWidth: 2.5))
                .overlay(Circle().fill(Color.white.opacity(0.35)).frame(width: 14, height: 14).offset(x: -8, y: -9))
                .frame(width: 54, height: 54)
                .position(x: c.x + (middle == nil ? 0 : (thumb.x - c.x) * k), y: c.y + (middle == nil ? 0 : (thumb.y - c.y) * k * 0.5))
        }
        .frame(width: Self.zone.width, height: Self.zone.height)
        .opacity(dim ? 0.45 : 1)
        .overlay { TouchZone(onChange: { at in move(at.last, reach) }) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Joystick")
        .accessibilityAdjustableAction { way in
            onDir(way == .increment ? 1 : -1)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { onDir(0) }
        }
        .onDisappear { onDir(0) }
    }

    private func move(_ p: CGPoint?, _ reach: CGFloat) {
        guard let p else {
            middle = nil
            return set(0)
        }
        // (its middle's exactly where your thumb went down, so putting it down never sets you off)
        var c = middle ?? p
        let dx = p.x - c.x
        if abs(dx) > reach { c.x += dx - (dx < 0 ? -reach : reach) }
        middle = c
        thumb = p
        let d = p.x - c.x
        set(d > (dir > 0 ? Self.keep : Self.start) ? 1 : d < -(dir < 0 ? Self.keep : Self.start) ? -1 : 0)
    }

    private func set(_ d: Int) {
        guard d != dir else { return }
        dir = d
        if d != 0 { Haptics.tap() }
        onDir(d)
    }
}

/// joystick or arrows, on a climbing game's start screen
struct RunPicker: View {
    @State private var with = RunWith.shared

    var body: some View {
        HStack(spacing: 10) {
            Text("Run with").font(.px(14, 700)).foregroundStyle(Color.inkSoft)
            Spacer(minLength: 0)
            Button("Joystick") { Haptics.tap(); with.stick = true }.buttonStyle(.px(with.stick ? .sage : .paper, small: true))
            Button("Arrows") { Haptics.tap(); with.stick = false }.buttonStyle(.px(with.stick ? .paper : .sage, small: true))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .pxBox()
    }
}
