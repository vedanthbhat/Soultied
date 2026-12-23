import SwiftUI
import SoultiedCore

/*
 * Coasters (air hockey on the coffee table) and Kitchen Rush (one chops, one cooks) on the iPhone: live, over
 * the same line as the website's, so a phone can play a laptop. Kitchen Rush fills the screen with one picture of
 * the kitchen (SoultiedCore's KitchenArt); you tap the things in it.
 */

/* ---------- a little pixel canvas ---------- */

/// RGBA pixels drawn the way the website's canvas draws them (whole pixels, colours laid over with alpha)
struct Raster {
    let w: Int
    let h: Int
    var data: [UInt8]

    init(_ w: Int, _ h: Int) {
        self.w = w
        self.h = h
        data = [UInt8](repeating: 0, count: w * h * 4)
    }

    mutating func fill(_ x: Int, _ y: Int, _ fw: Int, _ fh: Int, _ c: RGB, _ a: Double = 1) {
        let x0 = max(0, x), y0 = max(0, y), x1 = min(w, x + fw), y1 = min(h, y + fh)
        if x0 >= x1 || y0 >= y1 { return }
        for yy in y0..<y1 {
            for xx in x0..<x1 {
                let i = (yy * w + xx) * 4
                if a >= 1 {
                    data[i] = c.r
                    data[i + 1] = c.g
                    data[i + 2] = c.b
                    data[i + 3] = 255
                } else {
                    data[i] = UInt8((Double(data[i]) * (1 - a) + Double(c.r) * a).rounded())
                    data[i + 1] = UInt8((Double(data[i + 1]) * (1 - a) + Double(c.g) * a).rounded())
                    data[i + 2] = UInt8((Double(data[i + 2]) * (1 - a) + Double(c.b) * a).rounded())
                    data[i + 3] = 255
                }
            }
        }
    }

    /// a filled pixel circle, row by row (the website's disc)
    mutating func disc(_ cx: Double, _ cy: Double, _ r: Int, _ c: RGB, _ a: Double = 1) {
        let x0 = Int(jsRound(cx)), y0 = Int(jsRound(cy))
        for j in -r...r {
            let sj = j == 0 ? 0.0 : (j > 0 ? 0.5 : -0.5)
            let v = Double(r * r) - pow(Double(j) + sj, 2) + Double(r) * 0.6
            if v < 0 { continue }
            let ww = Int(v.squareRoot().rounded(.down))
            fill(x0 - ww, y0 + j, ww * 2 + 1, 1, c, a)
        }
    }

    mutating func ring(_ cx: Double, _ cy: Double, _ r: Double, _ c: RGB) {
        let x0 = Int(jsRound(cx)), y0 = Int(jsRound(cy))
        for k in 0..<40 {
            let t = Double(k) / 40 * .pi * 2
            fill(x0 + Int(jsRound(cos(t) * r)), y0 + Int(jsRound(sin(t) * r)), 1, 1, c)
        }
    }

    var image: CGImage? { Pixels.image(data, w, h) }
}

/* ---------- Coasters ---------- */

enum CoastersArt {
    static let W = Int(Coasters.w), H = Int(Coasters.h)

    /// the coffee table, drawn once: planks, rails, the goal slots, the centre line and circle
    static let table: Raster = {
        var r = Raster(W, H)
        let wood = [RGB("#8a5a3c"), RGB("#83553a"), RGB("#8f5f40"), RGB("#7d5036")]
        for y in 0..<H {
            r.fill(0, y, W, 1, wood[(y / 10) % wood.count])
            if y % 10 == 0 { r.fill(0, y, W, 1, RGB("#5e3c28")) }
        }
        // grain
        for k in 0..<140 {
            let x = (k * 37) % W, y = (k * 53 + k / 3) % H
            if y % 10 != 0 { r.fill(x, y, 2 + k % 3, 1, RGB(60, 36, 24), 0.35) }
        }
        // the play markings
        let line = RGB("#efe3cb")
        let mid = Int(Coasters.mid)
        for x in stride(from: 2, to: W - 2, by: 4) { r.fill(x, mid, 2, 1, line, 0.55) }
        for a in stride(from: 0, to: 48, by: 2) {
            let t = Double(a) / 48 * .pi * 2
            r.fill(Int(jsRound(Double(W) / 2 + cos(t) * 13)), Int(jsRound(Coasters.mid + sin(t) * 13)), 1, 1, line, 0.55)
        }
        for a in 0...24 {
            let t = Double(a) / 24 * .pi
            let x = Int(jsRound(Double(W) / 2 + cos(t) * 20))
            r.fill(x, Int(jsRound(sin(t) * 18)), 1, 1, line, 0.3)
            r.fill(x, Int(jsRound(Double(H) - 1 - sin(t) * 18)), 1, 1, line, 0.3)
        }
        // rails, and the goal slots in the ends
        let rail = RGB("#3a2418")
        r.fill(0, 0, 2, H, rail)
        r.fill(W - 2, 0, 2, H, rail)
        r.fill(0, 0, W, 2, rail)
        r.fill(0, H - 2, W, 2, rail)
        // the rounded corners (the puck rolls round them: Coasters.cornerR)
        let cr = Coasters.cornerR
        for j in 0..<Int(cr) {
            let dy = cr - (Double(j) + 0.5)
            let w = Int((cr - (cr * cr - dy * dy).squareRoot()).rounded(.up)) + 1
            r.fill(0, j, w, 1, rail)
            r.fill(W - w, j, w, 1, rail)
            r.fill(0, H - 1 - j, w, 1, rail)
            r.fill(W - w, H - 1 - j, w, 1, rail)
        }
        let g0 = Int(Coasters.goalX0), g1 = Int(Coasters.goalX1)
        r.fill(g0, 0, g1 - g0, 3, RGB("#140c0e"))
        r.fill(g0, H - 3, g1 - g0, 3, RGB("#140c0e"))
        for (x, y) in [(g0 - 1, 0), (g1, 0), (g0 - 1, H - 4), (g1, H - 4)] { r.fill(x, y, 1, 4, RGB("#e2b359")) }
        return r
    }()

    static func coaster(_ r: inout Raster, _ x: Double, _ y: Double, _ band: RGB) {
        let R = Int(Coasters.malletR)
        r.disc(x + 1, y + 1, R, RGB(20, 10, 8), 0.45)
        r.disc(x, y, R, RGB("#6b4a2f"))
        r.disc(x, y, R - 1, RGB("#c89a5c"))
        r.ring(x, y, Coasters.malletR - 3, band)
        let xi = Int(jsRound(x)), yi = Int(jsRound(y))
        for (dx, dy) in [(-4, 2), (3, -4), (2, 4)] { r.fill(xi + dx, yi + dy, 1, 1, RGB("#a87a44")) }
        r.disc(x, y, 1, band)
    }

    static func cap(_ r: inout Raster, _ x: Double, _ y: Double, radius: Double = Coasters.puckR) {
        let R = Int(radius)
        r.disc(x + 1, y + 1, R, RGB(20, 10, 8), 0.45)
        r.disc(x, y, R, RGB("#8f2f2b"))
        r.disc(x, y, R - 1, RGB("#c4453f"))
        r.fill(Int(jsRound(x)) - 1, Int(jsRound(y)) - 2, 2, 1, RGB("#f08a80"))
    }

    static let mine = RGB("#b8674f")
    static let theirs = RGB("#8a9a72")
}

struct CoastersGameView: View {
    let place: PlaceModel
    var body: some View {
        LiveHost(place: place, kind: .coasters, rules: Coasters()) { session, now in CoastersBoard(place: place, session: session, now: now) }
    }
}

/// what the table last showed (CoastersBoard): kept from one frame to the next, without redrawing anything
private final class TableMemory {
    /// your own coaster, where your finger's taking it
    var mine: (x: Double, y: Double)?
    /// the last frame's time
    var at: Double = 0
    /// the host's time of the last word drawn
    var heard: Double = .nan
    /// the cap and their coaster as last drawn, and how far the latest word moved them (shrinking to nothing)
    var shown: [String: (x: Double, y: Double)] = [:]
    var miss: [String: (x: Double, y: Double)] = [:]
}

private struct CoastersBoard: View {
    let place: PlaceModel
    let session: LiveSession<Coasters>
    let now: Double
    /// where your finger is, on the table
    @State private var aim: (x: Double, y: Double)?
    @State private var memory = TableMemory()
    @State private var flash: (who: Side, at: Double)?
    @State private var goals = -1

    var body: some View {
        let s = session.state
        let me = place.mySeat, them = me.other
        let partner = place.theirName
        let live = session.stage(now: now) == .play && s != nil && s?.winner == nil
        let serving = s.map { now < session.local($0.serveAt) && ($0.score[.a] ?? 0) + ($0.score[.b] ?? 0) > 0 } ?? false
        LiveFrame(place: place, session: session, title: "Coasters",
                  points: ["Drag your coaster around your half.", "Knock the bottle cap into \(place.theirName)’s goal.", "First to \(Coasters.toWin) wins."],
                  playing: say(("You \(s?.score[me] ?? 0) · \(s?.score[them] ?? 0) \(partner)", true), (serving ? " · next serve in a moment…" : "", false)), now: now,
                  // (someone's one goal away)
                  heat: s.map { max($0.score[.a] ?? 0, $0.score[.b] ?? 0) >= $0.toWin - 1 } == true ? 1 : 0) {
            table(nil, live: false).frame(height: 180).frame(maxWidth: .infinity)
        } content: {
            VStack(spacing: 10) {
                HStack {
                    HStack(spacing: 8) { Text(partner).lineLimit(1).fixedSize(); Pips(won: s?.score[them] ?? 0, of: s?.toWin ?? Coasters.toWin) }
                    Spacer()
                    Text("their goal ↑").font(.pxSmall).opacity(0.7)
                }
                ZStack {
                    // (as big as the screen allows: the table keeps its shape)
                    table(s, live: live).frame(maxWidth: .infinity, maxHeight: .infinity)
                    if let f = flash, now - f.at < 1000 {
                        Text(f.who == me ? "Goal!" : "\(partner) scores").font(.px(30, 700)).foregroundStyle(Color.inkSoft).padding(.horizontal, 20).padding(.vertical, 8).pxCard()
                    }
                }
                HStack {
                    HStack(spacing: 8) { Text("You"); Pips(won: s?.score[me] ?? 0, of: s?.toWin ?? Coasters.toWin) }
                    Spacer()
                    Text("your goal ↓").font(.pxSmall).opacity(0.7)
                }
            }
            .font(.px(16, 700))
            .foregroundStyle(Color.paper)
            .onChange(of: s.map { ($0.score[.a] ?? 0) + ($0.score[.b] ?? 0) }) { _, total in
                guard let total, let s else { return }
                if goals >= 0 && total > goals, let who = s.lastGoal {
                    flash = (who, now)
                    if who == me { Haptics.success() } else { Haptics.soft() }
                    Chiptune.shared.game(who == me ? .goal : .miss)
                }
                goals = total
            }
            .onChange(of: s?.hits) { _, _ in
                UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.5)
                Chiptune.shared.game(.hit)
            }
        }
    }

    /// the table as you see it: your own goal at the bottom
    private func table(_ s: Coasters.State?, live: Bool) -> some View {
        let me = place.mySeat
        let flip = me == .b
        func view(_ x: Double, _ y: Double) -> (Double, Double) { flip ? (Coasters.w - x, Coasters.h - y) : (x, y) }
        var r = CoastersArt.table
        if let s {
            let mem = memory
            let dt = max(0, min(0.1, (now - mem.at) / 1000))
            mem.at = now
            let fresh = s.t != mem.heard
            mem.heard = s.t
            let age = max(0, (now - session.local(s.t)) / 1000)
            let p = now < session.local(s.serveAt) ? s.puck : Coasters.glide(s.puck, age, rule: s.rule)
            let mine = s.mal[me]!, other = s.mal[me.other]!
            // your own coaster goes where your finger takes it straight away (as it will on the host's screen),
            // rather than waiting to hear back where it got to
            var m1 = Coasters.towards(mine.x, mine.y, mine.tx, mine.ty, age + 0.05)
            if live, let aim {
                let from = mem.mine ?? (x: mine.x, y: mine.y)
                m1 = Coasters.towards(from.x, from.y, aim.x, aim.y, dt)
                mem.mine = m1
            } else {
                mem.mine = nil
            }
            // on the other screen, the cap and their coaster are the host's last word moved on to now; when a new
            // word puts them somewhere a little different, they slide there quickly rather than jump
            let serving = now < session.local(s.serveAt)
            func smooth(_ key: String, _ at: (x: Double, y: Double), still: Bool = false) -> (x: Double, y: Double) {
                if session.host { return at }
                var miss = mem.miss[key] ?? (x: 0, y: 0)
                if fresh, let last = mem.shown[key] {
                    miss = (x: last.x - at.x, y: last.y - at.y)
                    // a jump that big is a real one
                    if miss.x * miss.x + miss.y * miss.y > 80 * 80 { miss = (x: 0, y: 0) }
                }
                // (the cap waiting to be served sits exactly where it is)
                if still { miss = (x: 0, y: 0) }
                let keep = exp(-dt / 0.1)
                miss = (x: miss.x * keep, y: miss.y * keep)
                mem.miss[key] = miss
                let out = (x: at.x + miss.x, y: at.y + miss.y)
                mem.shown[key] = out
                return out
            }
            let cap = smooth("cap", (x: p.x, y: p.y), still: serving)
            let m2 = smooth("them", Coasters.towards(other.x, other.y, other.tx, other.ty, age))
            let pv = view(cap.x, cap.y), v1 = view(m1.x, m1.y), v2 = view(m2.x, m2.y)
            CoastersArt.cap(&r, pv.0, pv.1, radius: s.tune.r)
            CoastersArt.coaster(&r, v2.0, v2.1, CoastersArt.theirs)
            CoastersArt.coaster(&r, v1.0, v1.1, CoastersArt.mine)
        } else {
            let a = view(Coasters.w / 2, Coasters.h - 22), b = view(Coasters.w / 2, 22)
            CoastersArt.coaster(&r, (me == .a ? a : b).0, (me == .a ? a : b).1, CoastersArt.mine)
            CoastersArt.coaster(&r, (me == .a ? b : a).0, (me == .a ? b : a).1, CoastersArt.theirs)
            let p = view(Coasters.w / 2, Coasters.mid)
            CoastersArt.cap(&r, p.0, p.1)
        }
        let image = r.image
        return GeometryReader { g in
            Group {
                if let image { Image(decorative: image, scale: 1).resizable().interpolation(.none) } else { Color(hex: "#8a5a3c") }
            }
            .contentShape(Rectangle())
            // (ahead of the page scrolling: a finger on the table moves your coaster)
            .highPriorityGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        guard live else { return }
                        let vx = v.location.x / g.size.width * Coasters.w, vy = v.location.y / g.size.height * Coasters.h
                        let t = view(vx, vy)
                        let a = Coasters.reach(me, t.0, t.1)
                        aim = a
                        session.act(Coasters.Act(x: a.x, y: a.y), fast: true)
                    }
            )
        }
        .aspectRatio(Coasters.w / Coasters.h, contentMode: .fit)
        .overlay(Rectangle().strokeBorder(Color(hex: "#1b1411"), lineWidth: 4))
        .accessibilityLabel("The coffee table. Move your finger on your half to move your coaster.")
    }
}

/* ---------- Kitchen Rush ---------- */

/// the shift the next game starts on: the one you picked, or the newest that's open
@Observable
final class KitchenStart {
    let place: PlaceModel
    var picked: Int?
    init(place: PlaceModel) { self.place = place }

    /// -shift 3   that shift, whatever's open (the screenshots)
    private static var forced: Int? { Launch.number("-shift") }
    var newest: Int { Kitchen.newest(place.bests.shifts) }
    func isOpen(_ n: Int) -> Bool { n <= newest || place.isDemo }
    var shift: Int { Self.forced ?? picked.flatMap { isOpen($0) ? $0 : nil } ?? newest }
}

struct KitchenGameView: View {
    let place: PlaceModel
    @State private var start: KitchenStart

    init(place: PlaceModel) {
        self.place = place
        _start = State(initialValue: KitchenStart(place: place))
    }

    var body: some View {
        let s = start
        LiveHost(place: place, kind: .kitchen, rules: Kitchen(from: { s.shift })) { session, now in KitchenBoard(place: place, session: session, now: now, start: s) }
    }
}

/// kept from one picture to the next (KitchenArt.swift)
private final class KitchenMemory {
    var stage = KitchenStage()
    var startAt: Double = 0
    var layout = KitchenArt.Layout(height: 390, top: 45, bottom: 8)
    /// the last news heard, and the last thing worth a sound
    var news: Double = 0
    var pot = Kitchen.Pot.empty
}

private struct KitchenBoard: View {
    let place: PlaceModel
    let session: LiveSession<Kitchen>
    let now: Double
    let start: KitchenStart
    @State private var memory = KitchenMemory()
    @State private var toast: (text: String, at: Double)?
    /// on FaceTime: the line along the top stops short of its window (CallWatch.swift)
    @Environment(\.callSlot) private var call

    private var live: Bool {
        guard let s = session.state else { return false }
        return session.stage(now: now) == .play && !s.over && session.hostTime(now) < s.endsAt
    }

    var body: some View {
        let s = session.state
        // the times in the game are by the host's clock: this screen's now, on the host's terms
        let hostNow = session.hostTime(now)
        let partner = place.theirName
        LiveFrame(place: place, session: session, title: "Kitchen Rush",
                  points: ["One of you chops, the other cooks.", "Give each customer what’s over their head, before they give up.", "Ninety seconds. Make enough for a star, and the next shift opens."],
                  playing: say(("Shift \(s?.shift ?? start.shift)", true)), now: now,
                  outcome: { r in outcome(r, s) },
                  coop: { side in note(side, s, hostNow) }, fullBleed: true, setup: AnyView(ShiftPicker(start: start)), heat: heat(s, hostNow)) {
            GamePosterArt(kind: .kitchen, place: place)
        } content: {
            GeometryReader { g in
                // (edge to edge, the safe area reads as nothing here: ask the window)
                let top = Swift.max(CallSize.screenTop, 44), bottom = Swift.max(g.safeAreaInsets.bottom, 10)
                let scale = g.size.width / CGFloat(KitchenArt.W)
                let layout = KitchenArt.Layout(height: Int((g.size.height / scale).rounded(.up)), top: Int((top + 62) / scale), bottom: Int(bottom / scale))
                ZStack(alignment: .topLeading) {
                    Color(hex: "#33211e")
                    if let s, let image = picture(s, layout, hostNow) {
                        Image(decorative: image, scale: 1).resizable().interpolation(.none)
                            .frame(width: g.size.width, height: CGFloat(layout.H) * scale)
                            // (a tap counts the moment it lands: chopping's quick)
                            .overlay { TapPad { p in tap(Int(p.x / scale), Int(p.y / scale), layout) } }
                        hud(s, hostNow)
                            .padding(.horizontal, 12)
                            .padding(.trailing, call.map { $0.width + 4 } ?? 0)
                            .padding(.top, top + 44)
                        prompt(s, hostNow, partner)
                            .frame(maxWidth: .infinity)
                            .offset(y: CGFloat(layout.station + 1) * scale)
                    }
                }
                .frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
                .clipped()
            }
        }
        .onChange(of: s?.news?.at) { _, at in hear(s, at) }
        .onChange(of: s?.pass.count) { was, n in if let was, let n, n > was { Chiptune.shared.game(.pick) } }
        .onChange(of: s.map { Kitchen.potState($0, now: hostNow) }) { was, p in
            guard live, s?.cook == place.mySeat else { return }
            if p == .done, was == .cooking {
                Haptics.success()
                Chiptune.shared.game(.win)
            }
            if p == .burning { Haptics.soft() }
        }
        .onChange(of: s?.over) { _, over in
            // (either of you may write it down; practice doesn't count)
            guard over == true, let s else { return }
            let n = Kitchen.stars(s.shift, coins: s.coins)
            if !session.practising { place.noteShift(s.shift, stars: n) }
            // Play again: on to the next one, once you've had a star on this
            start.picked = n > 0 ? min(s.shift + 1, Kitchen.shifts.count) : s.shift
        }
        .onAppear { memory.news = s?.news?.at ?? 1 }
    }

    /// the last twenty-five seconds, a fire, or a pot about to catch
    private func heat(_ s: Kitchen.State?, _ hostNow: Double) -> Double {
        guard let s else { return 0 }
        return s.fire > 0 || s.endsAt - hostNow < 25_000 || Kitchen.potState(s, now: hostNow) == .burning ? 1 : 0
    }

    /* ---------- the picture ---------- */

    private func picture(_ s: Kitchen.State, _ l: KitchenArt.Layout, _ hostNow: Double) -> CGImage? {
        let m = memory
        if m.startAt != s.startAt {
            m.stage = KitchenStage()
            m.startAt = s.startAt
        }
        let looks: [Side: AvatarConfig] = [
            .a: place.seatLook(.a) ?? Wardrobe.defaultA,
            .b: place.seatLook(.b) ?? Wardrobe.defaultB,
        ]
        return Pixels.image(m.stage.paint(s, now: hostNow, clock: now / 1000, layout: l, mine: place.mySeat, looks: looks))
    }

    /// what a tap does: whatever it lands on knows what's next (the pot goes on, gets stirred, gets served)
    private func tap(_ x: Int, _ y: Int, _ l: KitchenArt.Layout) {
        guard live, let s = session.state else { return }
        let chopping = s.chop == place.mySeat
        if s.fire > 0 {
            if y > l.hatch {
                UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.6)
                Chiptune.shared.game(.plop)
                session.act(.douse)
            }
            return
        }
        switch KitchenStage.hit(x, y, l, chopping: chopping) {
        case .crate(let i):
            if s.board == nil {
                Haptics.tap()
                Chiptune.shared.game(.pick)
                session.act(.take(i))
            } else if s.board?.chops == 0, s.board?.ing != i {
                // (changed your mind before the first chop)
                Haptics.tap()
                session.act(.toss)
                session.act(.take(i))
            }
        case .board:
            guard let b = s.board, b.chops < Kitchen.chops else { return }
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.7)
            Chiptune.shared.game(.chop)
            session.act(.chop)
        case .pass(let k):
            guard k < s.pass.count, s.cookStart == nil, s.pot.count < Kitchen.potMax else { return }
            Haptics.tap()
            Chiptune.shared.game(.plop)
            session.act(.add(k))
        case .pot:
            switch Kitchen.potState(s, now: session.hostTime(now)) {
            case .filling:
                Haptics.tap()
                Chiptune.shared.game(.cook)
                session.act(.cook)
            case .cooking:
                Haptics.tap()
                Chiptune.shared.tick()
                session.act(.stir)
            case .done, .burning:
                Haptics.tap()
                session.act(.serve)
            case .empty: break
            }
        case .bin:
            guard !s.pot.isEmpty || s.cookStart != nil else { return }
            Haptics.soft()
            session.act(.bin)
        case nil: break
        }
    }

    /* ---------- what's said ---------- */

    /// the time left, what you've made, and the stars it's worth so far
    private func hud(_ s: Kitchen.State, _ hostNow: Double) -> some View {
        let left = hostNow < s.startAt ? Kitchen.shiftMs : Swift.max(0, s.endsAt - hostNow)
        let secs = Int((left / 1000).rounded(.up))
        let goal = Kitchen.shift(s.shift).stars
        let have = Kitchen.stars(s.shift, coins: s.coins)
        return HStack(spacing: 8) {
            Text("\(secs / 60):\(String(format: "%02d", secs % 60))")
                .font(.px(17, 700)).monospacedDigit()
                .foregroundStyle(secs <= 10 && live ? Color(hex: "#ff9a8a") : Color.paper)
            Spacer(minLength: 0)
            if s.streak > 1 { Text("\(s.streak) in a row!").font(.px(13, 700)).foregroundStyle(Color(hex: "#ffe08a")) }
            Text("\(s.coins)").font(.px(17, 700)).monospacedDigit().foregroundStyle(Color(hex: "#ffd76a")).contentTransition(.numericText()).animation(.snappy, value: s.coins)
            Text(have < 3 ? "of \(goal[have])" : "coins").font(.px(13)).foregroundStyle(Color.paper.opacity(0.75))
            HStack(spacing: 3) { ForEach(0..<3, id: \.self) { k in ShiftStar(on: k < have, scale: 2) } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(secs) seconds left. \(s.coins) coins, \(have) of 3 stars.")
        .allowsHitTesting(false)
    }

    /// what to do next, over your station; what just happened, for a moment
    private func prompt(_ s: Kitchen.State, _ hostNow: Double, _ partner: String) -> some View {
        let said: String = {
            if let t = toast, now - t.at < 1800 { return t.text }
            return next(s, hostNow, partner)
        }()
        return Text(said)
            .font(.px(15, 700))
            .foregroundStyle(s.fire > 0 ? Color.cream : Color(hex: "#2b1e1c"))
            .lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 12).padding(.vertical, 4)
            .background(s.fire > 0 ? Color(hex: "#c4453f") : Color(hex: "#fbf3e2"))
            .overlay(Rectangle().strokeBorder(Color(hex: "#2b1e1c"), lineWidth: 2))
            .opacity(said.isEmpty ? 0 : 1)
            .allowsHitTesting(false)
    }

    private func next(_ s: Kitchen.State, _ hostNow: Double, _ partner: String) -> String {
        if s.fire > 0 { return "FIRE! Both of you: tap to put it out" }
        if s.chop == place.mySeat {
            guard let b = s.board else {
                if s.pass.count >= Kitchen.passMax { return "The pass is full. Tell \(partner)!" }
                return s.served == 0 && s.pass.isEmpty ? "You’re chopping: tap a crate" : "Tap a crate"
            }
            return b.chops >= Kitchen.chops ? "No room on the pass. Tell \(partner)!" : "Chop, chop: tap the board"
        }
        switch Kitchen.potState(s, now: hostNow) {
        case .empty: return s.pass.isEmpty ? "You’re cooking: wait for \(partner)’s chopping" : "Tap a plate to fill the pot"
        case .filling:
            if s.orders.contains(where: { Kitchen.sameDish($0.dish.needs, s.pot) }) { return "That’s an order! Tap the pot to cook it" }
            if !s.orders.contains(where: { Kitchen.fitsDish(s.pot, $0.dish) }) { return "Nobody wants that. Bin it" }
            return s.pass.isEmpty ? "Needs more. Ask \(partner)!" : "Keep filling it"
        case .cooking: return "Stir! Tap, tap, tap"
        case .done: return "Ready! Tap to serve it"
        case .burning: return "Quick, serve it!"
        }
    }

    private func outcome(_ r: LiveResult, _ s: Kitchen.State?) -> Text {
        guard let s else { return say(("Shift over!", true), (" You \(r.line).", false)) }
        let n = Kitchen.stars(s.shift, coins: s.coins)
        let tail = s.missed + s.burnt > 0 ? " (\(s.missed) gave up, \(s.burnt) burnt.)" : ""
        let head = ["Closing time.", "One star!", "Two stars!", "Three stars!"][n]
        let then: String = {
            if n == 0 { return "\n\(Kitchen.shift(s.shift).stars[0] - s.coins) more coins for a star." }
            if n < 3 { return "\n\(Kitchen.shift(s.shift).stars[n] - s.coins) more for the next one." }
            return s.shift < Kitchen.shifts.count ? "\nOn to \(Kitchen.shift(s.shift + 1).name)?" : "\nNobody runs a kitchen like you two."
        }()
        return say((head, true), (" You \(r.line).\(tail)\(then)", false))
    }

    private func hear(_ s: Kitchen.State?, _ at: Double?) {
        guard let at, let n = s?.news, at != memory.news else { return }
        memory.news = at
        switch n.kind {
        case "served":
            toast = ("\(n.dish?.name ?? "That"), served!", now)
            Haptics.success()
            Chiptune.shared.game(.serve)
        case "wrong":
            toast = ("Nobody ordered that!", now)
            Haptics.soft()
            Chiptune.shared.game(.miss)
        case "burnt":
            Haptics.soft()
            Chiptune.shared.game(.miss)
        case "out":
            toast = ("Phew. Back to work!", now)
            Haptics.success()
            Chiptune.shared.game(.go)
        case "missed":
            toast = ("Someone gave up on their \(n.dish?.name.lowercased() ?? "order")", now)
            Haptics.soft()
            Chiptune.shared.game(.miss)
        default: break
        }
    }

    private func note(_ side: Side, _ s: Kitchen.State?, _ hostNow: Double) -> String {
        guard let s else { return "" }
        if side == s.chop { return s.board.map { $0.chops >= Kitchen.chops ? "Waiting" : "Chopping" } ?? "Chopping" }
        switch Kitchen.potState(s, now: hostNow) {
        case .cooking: return "Stirring"
        case .done: return "Serving"
        case .burning: return "It’s burning!"
        default: return "Cooking"
        }
    }
}

struct ShiftStar: View {
    let on: Bool
    var scale: CGFloat = 2
    var body: some View {
        GlyphView(glyph: on ? Self.full : Self.empty, scale: scale)
    }
    static let rows = ["...x...", "...x...", "xxxxxxx", ".xxxxx.", ".xx.xx.", ".x...x."]
    static let full = Glyph(rows, ["x": "#f3c04f"])
    static let empty = Glyph(rows, ["x": "#6d5a50"])
}

/// the ten shifts, on the poster: the stars you've had on each, and the one you'll start on
private struct ShiftPicker: View {
    let start: KitchenStart
    var body: some View {
        let on = start.shift, info = Kitchen.shift(on)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Shift \(on): \(info.name)").font(.px(16, 700)).foregroundStyle(Color.inkSoft).lineLimit(1).minimumScaleFactor(0.8)
                Spacer()
                Text("\(start.place.bests.shifts.values.reduce(0, +)) of 30").font(.px(13, 700)).foregroundStyle(Color.muted)
                ShiftStar(on: true)
            }
            ScrollViewReader { scroller in
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(1...Kitchen.shifts.count, id: \.self) { n in
                            let open = start.isOpen(n), have = start.place.bests.shifts[n] ?? 0
                            Button {
                                Haptics.select()
                                start.picked = n
                            } label: {
                                VStack(spacing: 4) {
                                    if open { Text("\(n)").font(.px(17, 700)).foregroundStyle(Color.inkSoft) } else { GlyphView(glyph: Icons.lock, scale: 1.8).frame(height: 20) }
                                    HStack(spacing: 1) { ForEach(0..<3, id: \.self) { k in ShiftStar(on: k < have, scale: 1.3) } }
                                }
                                .frame(width: 48, height: 46)
                                .background(n == on ? Color(hex: "#fff1dc") : open ? Color.paperHi : Color.paper2)
                                .overlay(Rectangle().strokeBorder(n == on ? Color.terracotta : Color.ink.opacity(open ? 0.8 : 0.3), lineWidth: n == on ? 3 : 2))
                            }
                            .buttonStyle(.press)
                            .disabled(!open)
                            .id(n)
                            .accessibilityLabel("Shift \(n), \(Kitchen.shift(n).name). \(open ? "\(have) of 3 stars" : "Locked")")
                            .accessibilityAddTraits(n == on ? .isSelected : [])
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .onAppear { scroller.scrollTo(on, anchor: .center) }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .pxBox()
    }
}

/// says where each finger lands, the moment it does (a tap gesture waits for it to lift)
struct TapPad: UIViewRepresentable {
    let onDown: (CGPoint) -> Void

    final class Pad: UIView {
        var onDown: (CGPoint) -> Void = { _ in }
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { touches.forEach { onDown($0.location(in: self)) } }
    }

    func makeUIView(context: Context) -> Pad {
        let v = Pad()
        v.isMultipleTouchEnabled = true
        v.backgroundColor = .clear
        return v
    }
    func updateUIView(_ v: Pad, context: Context) { v.onDown = onDown }
}
