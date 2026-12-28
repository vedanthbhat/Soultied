import SwiftUI
import SoultiedCore

/*
 * Meet Me Halfway on the iPhone (the rules are SoultiedCore's Halfway.swift, the picture HalfwayArt): the strip of
 * roads and rivers fills the screen with your side at the bottom, and a cross of arrows under it to hop with (or tap
 * the strip to hop forward, and swipe on it to hop any way). Each phone hops its own person and says where they are; the cars and logs go by the level's clock, so
 * both screens agree on them.
 */

/// which level the next game starts on: the one you've picked, or the newest you've got to
@Observable
final class HalfwayStart {
    let place: PlaceModel
    var picked: Int?
    init(place: PlaceModel) { self.place = place }
    /// a star on one opens the next (the first three are free, the rest are Plus's)
    var newest: Int {
        var n = 1
        while n < Halfway.levelCount, (place.bests.halfway[n] ?? 0) >= 1, place.allOf(.halfway) || n < Halfway.freeLevels { n += 1 }
        return n
    }
    func isOpen(_ n: Int) -> Bool { n <= newest || place.isDemo }
    var level: Int { Launch.number("-halfwayLevel") ?? picked.flatMap { isOpen($0) ? $0 : nil } ?? newest }
}

struct HalfwayGameView: View {
    let place: PlaceModel
    @State private var start: HalfwayStart

    init(place: PlaceModel) {
        self.place = place
        _start = State(initialValue: HalfwayStart(place: place))
    }

    private var rules: Halfway {
        let s = start
        var r = Halfway(plus: place.allOf(.halfway))
        r.from = { s.level - 1 }
        return r
    }

    var body: some View {
        let s = start
        LiveHost(place: place, kind: .halfway, rules: rules) { session, now in
            HalfwayBoard(place: place, session: session, now: now, start: s)
        }
    }
}

private final class HalfwayMemory {
    var tries = -1
    var me = Halfway.start(.a)
    var hopAt: Double = -100_000
    var hurtAt: Double = -100_000
    var splashed = false
    var at: Double = 0
    var sent: Double = 0
    var shownCol: Double?
    var metAt: Double = -1
    /// the lane whose bells are ringing (so they ring once)
    var bells = false
    let painter = PlatformArt.Painter()
}

private struct HalfwayBoard: View {
    /// on FaceTime: the board starts under its window, with the line along the top beside it (CallWatch.swift)
    @Environment(\.callSlot) private var call
    let place: PlaceModel
    let session: LiveSession<Halfway>
    let now: Double
    let start: HalfwayStart
    @State private var memory = HalfwayMemory()

    private var me: Side { place.mySeat }

    var body: some View {
        let s = session.state
        let partner = place.theirName
        let L = Halfway.level(s?.level ?? 0)
        LiveFrame(place: place, session: session, title: "Meet Me Halfway",
                  points: ["You start on your side, \(partner) on theirs. Hop toward each other.", "Cars knock you back to your side; stand on the logs, not in the river.", "Land on the same square to meet. Be quick and don’t get squashed for three stars."],
                  playing: say(("Level \(L.index + 1) · \(L.name).", true)), now: now,
                  outcome: { r in outcome(r, s) },
                  coop: { side in note(side, s) },
                  fullBleed: true,
                  setup: AnyView(LevelPicker(word: "Level", count: Halfway.levelCount, on: start.level, stars: place.bests.halfway, name: { Halfway.level($0 - 1).name }, isOpen: { start.isOpen($0) }) { start.picked = $0 })) {
            GeometryReader { g in
                let top = max(CallSize.screenTop, 44) + 52
                let bottom = max(g.safeAreaInsets.bottom, 12) + 186
                let boardTop: CGFloat = call.map { max(top + 40, $0.maxY - g.frame(in: .global).minY + 40) } ?? top + 40
                let scale = min(g.size.width / CGFloat(HalfwayArt.width), (g.size.height - boardTop - bottom) / CGFloat(HalfwayArt.height))
                ZStack(alignment: .top) {
                    Color(hex: "#3e6a32").ignoresSafeArea()
                    strip(s, L, scale: scale)
                            // (a tap hops forward, the way Crossy Road does; a swipe hops that way)
                            .gesture(DragGesture(minimumDistance: 0).onEnded { v in
                                let dx = v.translation.width, dy = v.translation.height
                                if dx * dx + dy * dy < 14 * 14 { hop(.up) } else if abs(dx) > abs(dy) { hop(dx > 0 ? .right : .left) } else { hop(dy < 0 ? .up : .down) }
                            })
                        .padding(.top, boardTop)
                    // (over the board: the line under the name comes and goes, and was hidden behind it)
                    hud(s, L, partner)
                        .padding(.top, top)
                        .padding(.trailing, call.map { $0.width + 8 } ?? 0)
                        .allowsHitTesting(false)
                    if let s, s.phase == "clear", now - memory.metAt > 700 { met(s).frame(maxHeight: .infinity) }
                    pads(live: session.stage(now: now) == .play && s?.phase == "play")
                        .padding(.bottom, max(g.safeAreaInsets.bottom, 12) + 8)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .frame(width: g.size.width, height: g.size.height)
            }
        }
        .onChange(of: now) { _, t in advance(t) }
    }

    /* ---------- the strip ---------- */

    private func strip(_ s: Halfway.State?, _ L: Halfway.Level, scale: CGFloat) -> some View {
        let mem = memory
        let laneT = s.map { max(0, (session.hostTime(now) - $0.levelAt) / 1000) } ?? 0
        let clock = now / 1000
        let mine = HalfwayArt.Who(look: place.myLook, pos: mem.me, hop: (now - mem.hopAt) / 1000, hurt: (now - mem.hurtAt) / 1000, marker: RGB("#ffc94a"))
        var theirs: HalfwayArt.Who?
        if let s, let p = s.at[me.other], p.tries == s.tries {
            var q = p
            q.col = mem.shownCol ?? p.col
            theirs = HalfwayArt.Who(look: place.theirLook ?? Wardrobe.defaultB, pos: q)
        } else if let s {
            var q = Halfway.start(me.other)
            q.tries = s.tries
            theirs = HalfwayArt.Who(look: place.theirLook ?? Wardrobe.defaultB, pos: q)
        }
        var met: (col: Double, row: Int, age: Double)?
        if let st = s, st.phase != "play", st.met.count == 2 { met = (col: st.met[0], row: Int(st.met[1]), age: (now - mem.metAt) / 1000) }
        let img = Pixels.image(HalfwayArt.paint(L, t: laneT, me: mine, them: theirs, flip: me == .b, clock: clock, painter: mem.painter, met: met))
        return Group {
            if let img { Image(decorative: img, scale: 1).resizable().interpolation(.none) } else { Color(hex: "#3e6a32") }
        }
        .frame(width: CGFloat(HalfwayArt.width) * scale, height: CGFloat(HalfwayArt.height) * scale)
        .overlay(Rectangle().stroke(Color.black.opacity(0.4), lineWidth: 2))
        .accessibilityLabel("Roads and rivers between you and \(place.theirName). You’re at the bottom.")
    }

    private func hud(_ s: Halfway.State?, _ L: Halfway.Level, _ partner: String) -> some View {
        // (one line, over the board: what's happening when there's something to say, and otherwise where you are and how
        // long it's been against good time)
        let secs = s.map { max(0, Int((session.hostTime(now) - $0.levelAt) / 1000)) } ?? 0, par = Int(Halfway.par(L.index))
        return Group {
            if let h = hint(s, L, partner) { Text(h) } else {
                HStack(spacing: 8) {
                    Text("\(L.index + 1) · \(L.name)")
                    if s?.phase == "play", session.stage(now: now) == .play {
                        Text("\(secs)s of \(par)").foregroundStyle(secs <= par ? Color(hex: "#ffe08a") : Color.white.opacity(0.6)).monospacedDigit()
                    }
                }
            }
        }
        .font(.px(14, 700)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.75)
        .padding(.horizontal, 12).frame(height: 30)
        .background(Color.black.opacity(0.5))
        .padding(.horizontal, 10)
    }

    private func hint(_ s: Halfway.State?, _ L: Halfway.Level, _ partner: String) -> String? {
        guard let s, s.phase == "play" else { return nil }
        if memory.bells { return "Train coming! Off the rails." }
        if now - memory.hurtAt < 1400 { return memory.splashed ? "Splash! Back to your side." : "Bonk! Back to your side." }
        if session.hostTime(now) - s.levelAt < 4000 { return "Tap to hop. Meet \(partner) on the same square." }
        if Halfway.spot(s, me.other).row == memory.me.row { return "Same row as \(partner)! Walk over." }
        return nil
    }

    private func met(_ s: Halfway.State) -> some View {
        let secs = max(0, Int(((Halfway.clearMs - (session.hostTime(now) - s.phaseAt)) / 1000).rounded(.up)))
        let last = s.level + 1 >= s.count
        let lastFree = s.level + 1 >= Halfway.freeLevels && !s.plus
        return VStack(spacing: 10) {
            Text("You met halfway!").font(.px(24, 700)).foregroundStyle(Color.inkSoft)
            HStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { k in
                    ShiftStar(on: k < s.stars && now - memory.metAt > 900 + Double(k) * 260, scale: 5)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(s.stars) of 3 stars")
            Text("\(Int(s.secs.rounded()))s (good time is \(Int(Halfway.par(s.level)))s) · sent back \(s.falls == 0 ? "never" : s.falls == 1 ? "once" : "\(s.falls) times")")
                .font(.px(13, 600)).foregroundStyle(Color.inkSoft)
            Text(last && s.old ? "\(place.theirName)’s app needs an update for the last four levels." : last ? "That was the last level." : lastFree ? "Levels \(Halfway.freeLevels + 1) to \(Halfway.levelCount) come with Soultied Plus." : "Level \(s.level + 2) in \(secs)…")
                .font(.pxSmall).foregroundStyle(Color.muted).multilineTextAlignment(.center)
            if !last && !lastFree {
                Button("Stop here") {
                    Haptics.tap()
                    session.act(.rest)
                }
                .buttonStyle(.px(.paper, small: true))
            }
        }
        .padding(16)
        .pxBox(.paper, shadow: true)
        .padding(.horizontal, 24)
    }

    /* ---------- hopping ---------- */

    enum Way { case up, down, left, right }

    /// the arrows: a cross, forward on top (a press is one hop)
    private func pads(live: Bool) -> some View {
        DPad(size: 168, dim: !live, labels: ["Hop right", "Hop back", "Hop left", "Hop forward"]) { w in
            hop([Way.right, .down, .left, .up][w])
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(live)
    }

    private func hop(_ way: Way) {
        guard let s = session.state, s.phase == "play", session.stage(now: now) == .play else { return }
        let mem = memory
        // (not until the level's clock starts, the moment after the last one: the cars aren't going yet)
        if now - mem.hurtAt < Halfway.hurtMs || session.hostTime(now) < s.levelAt { return }
        let L = Halfway.level(s.level)
        var p = mem.me
        let ahead = Halfway.ahead(me)
        switch way {
        case .up: p.row += ahead
        case .down: p.row -= ahead
        case .left:
            p.col -= 1
            p.f = -1
        case .right:
            p.col += 1
            p.f = 1
        }
        guard p.row >= 0, p.row < Halfway.rows else { return }
        p.col = max(0, min(Double(Halfway.cols - 1), p.col))
        // on land you stand in the middle of a square; on a log, wherever it's carrying you
        if L.lanes[p.row].kind != .water { p.col = p.col.rounded() }
        mem.me = p
        mem.hopAt = now
        Haptics.tap()
        send(force: true)
    }

    /* ---------- a frame ---------- */

    private func advance(_ t: Double) {
        let mem = memory
        let dt = max(0, min(0.1, (t - mem.at) / 1000))
        mem.at = t
        guard let s = session.state else { return }
        if s.tries != mem.tries {
            mem.tries = s.tries
            mem.me = Halfway.start(me)
            mem.me.tries = s.tries
            mem.shownCol = nil
            mem.metAt = -1
        }
        if s.phase != "play" {
            if mem.metAt < 0 {
                mem.metAt = t
                Haptics.success()
                Chiptune.shared.game(.star)
                // (either of you may write it down; practice doesn't count)
                if !session.practising, s.phase == "clear" { place.noteHalfway(s.level + 1, stars: s.stars) }
                start.picked = s.stars > 0 ? min(s.level + 2, Halfway.levelCount) : s.level + 1
            }
            return
        }
        // your person, sliding to where they last said
        if let p = s.at[me.other], p.tries == s.tries {
            let cur = mem.shownCol ?? p.col
            mem.shownCol = abs(p.col - cur) > 2 ? p.col : cur + (p.col - cur) * min(1, dt * 14)
        }
        guard session.stage(now: t) == .play else { return }
        let L = Halfway.level(s.level)
        let laneT = (session.hostTime(t) - s.levelAt) / 1000
        // a train's on its way, on the line you're on or the one next to it
        let row = mem.me.row, bells = L.lanes.indices.contains { abs($0 - row) <= 1 && L.lanes[$0].bells(laneT) }
        if bells != mem.bells {
            mem.bells = bells
            if bells { Chiptune.shared.game(.warn) }
        }
        if laneT < 0 || t - mem.hurtAt < Halfway.hurtMs { return }
        let here = Halfway.check(L, col: mem.me.col, row: mem.me.row, t: laneT)
        var p = mem.me
        p.col += here.carry * dt
        let off = p.col < -0.4 || p.col > Double(Halfway.cols) - 0.6
        if here.fate != .fine || off {
            mem.splashed = here.fate == .splash || off
            mem.hurtAt = t
            var back = Halfway.start(me)
            back.tries = s.tries
            back.falls = p.falls + 1
            mem.me = back
            Haptics.soft()
            send(force: true)
            return
        }
        mem.me = p
        if here.carry != 0 { send(force: false) }
    }

    private func send(force: Bool) {
        let mem = memory
        guard force || now - mem.sent > 70 else { return }
        mem.sent = now
        session.act(.pos(mem.me), fast: true)
    }

    /* ---------- what's said ---------- */

    private func outcome(_ r: LiveResult, _ s: Halfway.State?) -> Text {
        if s?.phase == "locked" { return say(("Well met!", true), (" You \(r.line). Levels \(Halfway.freeLevels + 1) to \(Halfway.levelCount) come with Soultied Plus.", false)) }
        let more = place.plusOpen ? "" : PlusRules.moreLine(.halfway).map { " " + $0 } ?? ""
        if s?.phase == "top" { return say(("Every level!", true), (" You \(r.line).\(more)", false)) }
        return say(("See you in the middle.", true), (" You \(r.line).\(more)", false))
    }

    private func note(_ side: Side, _ s: Halfway.State?) -> String {
        guard let s else { return "" }
        if s.phase != "play" { return "level \(s.reached)" }
        let row = side == me ? memory.me.row : s.at[side]?.row ?? Halfway.start(side).row
        let fromHome = side == .a ? row : Halfway.rows - 1 - row
        return fromHome == 0 ? "at home" : "\(fromHome) out"
    }
}
