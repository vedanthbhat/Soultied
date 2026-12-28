import SwiftUI
import UIKit
import CallKit
import SoultiedCore

/*
 * On FaceTime with your person while you're in the app: FaceTime's little video window floats over a corner of
 * the screen, at its usual size in the top right. Apps can't move it or know where it is, so the app makes a place
 * for it there and works it into each screen (nothing else moves out of the way, so you keep the whole screen):
 *
 *   - Home: the room goes right up to the top, the place's name hangs on the wall as a little sign, and the
 *     window sits in a wooden picture frame on the room's wall: your person, hanging there live.
 *   - Letters, Watch, Play, Us and the wall: the heading grows to the window's height, with the title beside it,
 *     so the first thing on the page starts under it.
 *   - A game: the bar along the top stops short of it, and your person's name (and how they're doing) sits under
 *     it, so their video is their player card. The newer games' boards start under it.
 *
 * The frame says "Drag Rohan here" until the window's in it, blinks for a few seconds as you come into the app
 * during a call, and can be put away for the rest of the call.
 *
 * CXCallObserver only says a call's going on (FaceTime, a phone call, WhatsApp…), never who with or what's
 * said, and needs no permission.
 */

@Observable
final class CallWatch {
    static let shared = CallWatch()
    /// a call's connected right now
    private(set) var onCall = false
    /// the frame's asking to be noticed (a few seconds, as you come into the app during a call)
    private(set) var hint = false
    /// put away for the rest of this call
    var bandHidden = false

    private let observer = CXCallObserver()
    @ObservationIgnored private var delegate: Delegate?
    @ObservationIgnored private var hideHint: DispatchWorkItem?

    /// (CXCallObserver wants an NSObject to tell)
    private final class Delegate: NSObject, CXCallObserverDelegate {
        weak var owner: CallWatch?
        func callObserver(_ callObserver: CXCallObserver, callChanged call: CXCall) { owner?.refresh(flash: false) }
    }

    private init() {
        // (the screenshots: as if on FaceTime, the frame up the whole time)
        if Launch.onCall {
            onCall = true
            hint = true
            return
        }
        let d = Delegate()
        d.owner = self
        delegate = d
        observer.setDelegate(d, queue: .main)
        refresh(flash: false)
    }

    /// on coming back into the app (flash: show the frame again), and whenever a call starts or ends
    func refresh(flash: Bool) {
        guard !Launch.onCall else { return }
        let was = onCall
        onCall = observer.calls.contains { $0.hasConnected && !$0.hasEnded }
        if onCall && (flash || !was) { showHint() }
        if !onCall {
            hideHint?.cancel()
            hint = false
            bandHidden = false
        }
    }

    private func showHint() {
        hideHint?.cancel()
        withAnimation(.easeOut(duration: 0.3)) { hint = true }
        let w = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.5)) { self?.hint = false }
        }
        hideHint = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: w)
    }
}

/// FaceTime's little window at its usual size on an iPhone held upright: about a third of the way across, and taller
/// than it's wide, a little in from the top right corner
enum CallSize {
    static func slot(_ screenWidth: CGFloat) -> CGSize {
        let w = (min(max(screenWidth, 320), 500) * 0.31).rounded()
        return CGSize(width: w, height: (w * 1.6).rounded())
    }
    /// the gap FaceTime leaves round its window
    static let margin: CGFloat = 8
    /// the window on the screen (the screen's own coordinates)
    static func rect(screen: CGSize, top: CGFloat) -> CGRect {
        let s = slot(screen.width)
        return CGRect(x: screen.width - margin - s.width, y: top + margin, width: s.width, height: s.height)
    }
    /// how far down the screen's safe area starts (under the status bar or the Dynamic Island)
    static var screenTop: CGFloat { edges?.top ?? 47 }
    /// how far up its bottom edge ends (over the bar you swipe to go home). A game filling the screen has to ask here: inside
    /// `ignoresSafeArea`, a GeometryReader says 0, and buttons end up on the bar.
    static var screenBottom: CGFloat { edges?.bottom ?? 34 }
    private static var edges: UIEdgeInsets? {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return (scene?.windows.first(where: \.isKeyWindow) ?? scene?.windows.first)?.safeAreaInsets
    }
}

/// where FaceTime's window is while you're on a call, in the screen's coordinates (nil when you're not, or when the
/// frame's put away): the screens under `callAware` read it to make room
private struct CallSlotKey: EnvironmentKey {
    static let defaultValue: CGRect? = nil
}

extension EnvironmentValues {
    var callSlot: CGRect? {
        get { self[CallSlotKey.self] }
        set { self[CallSlotKey.self] = newValue }
    }
}

/// the frame round the window: wood (on the room's wall, by the headings), or a game's dark glass
enum CallFrameStyle { case wood, game }

extension View {
    /// while a call's on (and the screen's upright): FaceTime's place on this screen, framed
    func callAware(_ place: PlaceModel, style: CallFrameStyle = .wood) -> some View { modifier(CallAware(place: place, style: style)) }

    /// something put just under FaceTime's window (your person's name in a game), while a call's on
    func underCall<C: View>(@ViewBuilder _ c: @escaping () -> C) -> some View { modifier(UnderCall(c: c)) }
}

struct CallAware: ViewModifier {
    let place: PlaceModel
    let style: CallFrameStyle
    @State private var call = CallWatch.shared
    @State private var screen: CGSize = .zero
    @State private var origin: CGPoint = .zero
    @Environment(\.verticalSizeClass) private var vertical
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let on = call.onCall && !call.bandHidden && vertical != .compact && screen.width > 0
        let slot: CGRect? = on ? CallSize.rect(screen: screen, top: CallSize.screenTop) : nil
        content
            .environment(\.callSlot, slot)
            .background {
                GeometryReader { g in
                    Color.clear
                        .onAppear { measure(g) }
                        .onChange(of: g.size) { _, _ in measure(g) }
                }
            }
            .overlay(alignment: .topLeading) {
                if let r = slot {
                    CallPicture(name: place.theirName, style: style, size: r.size, hint: call.hint) {
                        Haptics.tap()
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) { call.bandHidden = true }
                    }
                    .offset(x: r.minX - origin.x - CallPicture.pad, y: r.minY - origin.y - CallPicture.pad)
                    .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: on)
    }

    private func measure(_ g: GeometryProxy) {
        let f = g.frame(in: .global)
        origin = f.origin
        // (the screen: this view's width, which runs edge to edge)
        screen = CGSize(width: f.maxX, height: f.maxY)
    }
}

/// a game's two chips up top (the level, and the score): side by side, or one under the other while FaceTime's
/// window takes the corner, so neither gets squeezed
struct HudRow<A: View, B: View>: View {
    @Environment(\.callSlot) private var call
    let a: A
    let b: B

    init(@ViewBuilder _ a: () -> A, @ViewBuilder trailing b: () -> B) {
        self.a = a()
        self.b = b()
    }

    var body: some View {
        if call == nil {
            HStack(spacing: 8) {
                a
                Spacer(minLength: 4)
                b
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                a
                b.fixedSize()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// puts something just under FaceTime's window (in this view's coordinates)
struct UnderCall<C: View>: ViewModifier {
    let c: () -> C
    @Environment(\.callSlot) private var slot

    func body(content: Content) -> some View {
        content.overlay(alignment: .topLeading) {
            if let r = slot {
                GeometryReader { g in
                    let o = g.frame(in: .global).origin
                    c()
                        .frame(width: r.width + 16)
                        .position(x: r.midX - o.x, y: r.maxY + CallPicture.pad + 18 - o.y)
                }
                .allowsHitTesting(false)
            }
        }
    }
}

/// the frame round FaceTime's window: "Drag Rohan here" until the window's in it (it covers the words), and a little
/// way to put it away under it
struct CallPicture: View {
    let name: String
    let style: CallFrameStyle
    let size: CGSize
    var hint = false
    let hide: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// the frame's width round the window
    static let pad: CGFloat = 9

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                inside
                    .frame(width: size.width, height: size.height)
                TimelineView(.animation(minimumInterval: 0.5, paused: !hint || reduceMotion)) { ctx in
                    let dim = hint && !reduceMotion && Int(ctx.date.timeIntervalSinceReferenceDate * 2) % 2 == 0
                    RoundedRectangle(cornerRadius: style == .game ? 18 : 2)
                        .strokeBorder(Color(hex: "#f2d48a").opacity(dim ? 0.3 : 0.9), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                        .frame(width: size.width - 8, height: size.height - 8)
                }
            }
            .padding(Self.pad)
            .background(border)
            if style == .wood {
                Button(action: hide) {
                    HStack(spacing: 4) {
                        Text(name).font(.px(12, 700)).foregroundStyle(Color.inkSoft).lineLimit(1)
                        Text("· hide").font(.px(11, 500)).foregroundStyle(Color.muted)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.paper)
                    .overlay(Rectangle().stroke(Color.ink, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Put the frame for \(name)’s video away for the rest of the call")
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// what shows before the window's in place (the window covers it once it is)
    private var inside: some View {
        VStack(spacing: 6) {
            Text("ON FACETIME?").font(.px(10, 700)).kerning(1).foregroundStyle(Color(hex: "#f2d48a"))
            Text("Drag \(name) here").font(.px(14, 700)).foregroundStyle(Color(hex: "#fbf3e2")).multilineTextAlignment(.center)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: "#2a2124").opacity(style == .game ? 0.55 : 0.85))
        .clipShape(RoundedRectangle(cornerRadius: style == .game ? 16 : 0))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("On FaceTime? Drag \(name)’s video here.")
    }

    @ViewBuilder
    private var border: some View {
        switch style {
        case .wood:
            // a wooden picture frame, like the ones over the couch
            ZStack {
                Rectangle().fill(Color.ink).padding(-3)
                Rectangle().fill(Color(hex: "#7a4a2c"))
                VStack(spacing: 0) {
                    Rectangle().fill(Color(hex: "#a8714a")).frame(height: 3)
                    Spacer(minLength: 0)
                    Rectangle().fill(Color(hex: "#4e2e1c")).frame(height: 3)
                }
                HStack(spacing: 0) {
                    Rectangle().fill(Color(hex: "#a8714a")).frame(width: 3)
                    Spacer(minLength: 0)
                    Rectangle().fill(Color(hex: "#4e2e1c")).frame(width: 3)
                }
            }
        case .game:
            RoundedRectangle(cornerRadius: 24)
                .fill(Color.black.opacity(0.35))
                .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Color.white.opacity(0.35), lineWidth: 1.5))
        }
    }
}

/// a few touches, small, in a row (on the headings while a call's on)
struct CallTouches: View {
    let place: PlaceModel
    @State private var busy: TouchKind?

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(TOUCHES.prefix(3)), id: \.id) { t in
                Button {
                    guard busy == nil else { return }
                    busy = t.id
                    Haptics.touch(t.id)
                    place.sendTouch(t.id)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { busy = nil }
                } label: {
                    GlyphView(glyph: t.glyph, scale: 2).frame(height: 16).opacity(busy == t.id ? 0.5 : 1)
                }
                .buttonStyle(ChipStyle(on: busy == t.id))
                .accessibilityLabel("Send \(t.one)")
            }
        }
    }
}
