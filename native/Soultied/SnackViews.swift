import SwiftUI
import SoultiedCore

/*
 * Midnight Snack on the iPhone (the rules are SoultiedCore's Snack.swift, the picture SnackArt): the house at night
 * fills the screen, lit only where your lanterns shine, with four pads under it (or swipe on the house) to choose
 * which way to go next. Each phone runs its own person round the hallways and says where they are, what they ate, and
 * when something caught them; the host moves the things in the dark, and they glide between its updates here.
 */

struct SnackGameView: View {
    let place: PlaceModel
    var body: some View {
        LiveHost(place: place, kind: .snack, rules: Snack(plus: place.allOf(.snack), start: (Launch.number("-snackHouse") ?? 1) - 1)) { session, now in
            SnackBoard(place: place, session: session, now: now)
        }
    }
}

private final class SnackMemory {
    /// where the last swipe turned you (SnackBoard.swipe)
    var swipeFrom: CGPoint?
    var swipeStart: CGPoint?
    var tries = -1
    var me = Snack.Body(x: 0, y: 0)
    var want = -1
    var at: Double = 0
    var sent: Double = 0
    var ate = Set<Int>()
    var hurtAt: Double = -100_000
    var walk: Double = 0
    var lastX: Double = 1
    var them: Snack.Body?
    var theirWalk: Double = 0
    var theirLastX: Double = -1
    var chasers: [Snack.Chaser] = []
    var clearAt: Double = -1
    let painter = PlatformArt.Painter()
}

private struct SnackBoard: View {
    /// on FaceTime: the board starts under its window, with the line along the top beside it (CallWatch.swift)
    @Environment(\.callSlot) private var call
    let place: PlaceModel
    let session: LiveSession<Snack>
    let now: Double
    @State private var memory = SnackMemory()

    private var me: Side { place.mySeat }
    static let heart = Glyph([".rr.rr.", "rrrrrrr", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."], ["r": "#e0485f"])
    static let heartOff = Glyph([".kk.kk.", "k..k..k", "k.....k", ".k...k.", "..k.k..", "...k..."], ["k": "#ffffff"])

    var body: some View {
        let s = session.state
        let partner = place.theirName
        let H = Snack.house(s?.house ?? 0)
        LiveFrame(place: place, session: session, title: "Midnight Snack",
                  points: ["Find every snack in the dark house. Swipe or tap the pads to turn.", "Your lantern freezes whatever’s chasing, but only down the hallway you face.", "Stand together for one big glow; split up to clear the house."],
                  playing: say(("\(H.name).", true)), now: now,
                  outcome: { r in outcome(r, s) },
                  coop: { side in note(side, s) },
                  fullBleed: true) {
            poster
        } content: {
            GeometryReader { g in
                let top = max(CallSize.screenTop, 44) + 52
                let bottom = max(g.safeAreaInsets.bottom, 12) + 186
                let boardTop: CGFloat = call.map { max(top + 40, $0.maxY - g.frame(in: .global).minY + 40) } ?? top + 40
                let scale = min(g.size.width / CGFloat(SnackArt.width), (g.size.height - boardTop - bottom) / CGFloat(SnackArt.height))
                ZStack(alignment: .top) {
                    Color(hex: "#100e1a").ignoresSafeArea()
                        .contentShape(Rectangle())
                        .gesture(swipe)
                    house(s, H, scale: scale)
                            .gesture(swipe)
                        .padding(.top, boardTop)
                    // (over the board: the line under the name comes and goes, and was hidden behind it)
                    hud(s, H, partner)
                        .padding(.top, top)
                        .padding(.trailing, call.map { $0.width + 8 } ?? 0)
                        .allowsHitTesting(false)
                    if let s, s.phase == "clear", now - memory.clearAt > 600 { cleared(s).frame(maxHeight: .infinity) }
                    pads(live: session.stage(now: now) == .play && s?.phase == "play")
                        .padding(.bottom, max(g.safeAreaInsets.bottom, 12) + 8)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .frame(width: g.size.width, height: g.size.height)
            }
        }
        .onChange(of: now) { _, t in advance(t) }
    }

    private var poster: some View {
        let H = Snack.house(0)
        var a = Snack.spawn(H, .a)
        a.x = 3.5; a.y = 11.5; a.face = 0
        var b = Snack.spawn(H, .b)
        b.x = 11.5; b.y = 3.5; b.face = 2
        let ch = [Snack.Chaser(x: 7.5, y: 11.5, d: 2, still: true), Snack.Chaser(x: 7.5, y: 7.5, d: 1, still: false)]
        let img = Pixels.image(SnackArt.paint(H, eaten: Set(0..<30), chasers: ch, people: [SnackArt.Who(look: place.myLook, b: a), SnackArt.Who(look: place.theirLook ?? Wardrobe.defaultB, b: b, f: -1)], flare: false, clock: 1, painter: memory.painter))
        return PixelImage(image: img, scale: 0.75).frame(height: 170).clipped()
    }

    /* ---------- the house ---------- */

    private func house(_ s: Snack.State?, _ H: Snack.House, scale: CGFloat) -> some View {
        let mem = memory
        let clock = now / 1000
        var people: [SnackArt.Who] = []
        let moving = mem.me.d >= 0
        people.append(SnackArt.Who(look: place.myLook, b: s == nil ? Snack.spawn(H, me) : mem.me, f: mem.lastX, hurt: (now - mem.hurtAt) / 1000, walk: mem.walk, moving: moving, marker: RGB("#ffc94a")))
        let theirs = mem.them ?? Snack.spawn(H, me.other)
        people.append(SnackArt.Who(look: place.theirLook ?? Wardrobe.defaultB, b: theirs, f: mem.theirLastX, walk: mem.theirWalk, moving: theirs.d >= 0))
        let eaten = Set(s?.eaten ?? []).union(mem.ate)
        let flare = s.map { $0.flaring(session.hostTime(now)) } ?? false
        let img = Pixels.image(SnackArt.paint(H, eaten: eaten, chasers: mem.chasers, people: people, flare: flare, clock: clock, painter: mem.painter))
        return Group {
            if let img { Image(decorative: img, scale: 1).resizable().interpolation(.none) } else { Color(hex: "#100e1a") }
        }
        .frame(width: CGFloat(SnackArt.width) * scale, height: CGFloat(SnackArt.height) * scale)
        .accessibilityLabel("The house at night. Your lantern lights the hallway ahead of you.")
    }

    private func hud(_ s: Snack.State?, _ H: Snack.House, _ partner: String) -> some View {
        let left = H.snacks.count - Set(s?.eaten ?? []).union(memory.ate).count
        return VStack(spacing: 6) {
            HudRow {
                Text("\(H.index + 1) · \(H.name)")
                    .font(.px(14, 700)).foregroundStyle(.white).lineLimit(1)
                    .padding(.horizontal, 12).frame(height: 28)
                    .background(Capsule().fill(Color.black.opacity(0.5)))
            } trailing: {
                HStack(spacing: 4) {
                    ForEach(0..<Snack.hearts, id: \.self) { i in GlyphView(glyph: i < (s?.hearts ?? Snack.hearts) ? Self.heart : Self.heartOff, scale: 2) }
                    Text("\(max(0, left)) left").font(.px(13, 700)).foregroundStyle(.white).padding(.leading, 6).monospacedDigit()
                }
                .padding(.horizontal, 10).frame(height: 28)
                .background(Capsule().fill(Color.black.opacity(0.5)))
            }
            .padding(.horizontal, 12)
            if let h = hint(s, partner) {
                Text(h).font(.px(13, 600)).foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.5)))
                    .id(h)
            }
        }
    }

    private func hint(_ s: Snack.State?, _ partner: String) -> String? {
        guard let s, s.phase == "play" else { return nil }
        if now - memory.hurtAt < 1600 { return "Got you! Back to the door." }
        if s.flaring(session.hostTime(now)) { return "Warm milk! Your lanterns flare." }
        if let them = memory.them, Snack.close(memory.me, them) { return "Together: nothing can touch you here." }
        if session.hostTime(now) - s.houseAt < 4500 { return "Split up: you take one side, \(partner) the other." }
        return nil
    }

    private func cleared(_ s: Snack.State) -> some View {
        let secs = max(0, Int(((Snack.clearMs - (session.hostTime(now) - s.phaseAt)) / 1000).rounded(.up)))
        let last = s.house + 1 >= Snack.houseCount
        let lastFree = s.house + 1 >= Snack.freeHouses && !s.plus
        return VStack(spacing: 10) {
            Text("House cleared!").font(.px(24, 700)).foregroundStyle(Color.inkSoft)
            Text(last ? "That was the last house." : lastFree ? "Houses \(Snack.freeHouses + 1) to \(Snack.houseCount) come with Soultied Plus." : "Next house in \(secs)…")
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

    /* ---------- turning ---------- */

    /// the arrows: a cross, the way a game controller has it
    private func pads(live: Bool) -> some View {
        DPad(size: 168, labels: ["Go right", "Go down", "Go left", "Go up"]) { w in turn(w) }
            .frame(maxWidth: .infinity)
            .opacity(live ? 1 : 0.45)
            .allowsHitTesting(live)
    }

    /// a swipe anywhere turns you: as soon as your finger's gone far enough one way, and again if it carries on
    /// another way without lifting
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { v in
                let mem = memory
                // (a new finger: iOS may have taken the last one away without its swipe ending)
                if mem.swipeStart != v.startLocation {
                    mem.swipeStart = v.startLocation
                    mem.swipeFrom = nil
                }
                let from = mem.swipeFrom ?? v.startLocation
                let dx = v.location.x - from.x, dy = v.location.y - from.y
                guard dx * dx + dy * dy > 18 * 18 else { return }
                let w = abs(dx) > abs(dy) ? (dx > 0 ? 0 : 2) : (dy > 0 ? 1 : 3)
                mem.swipeFrom = v.location
                if w != mem.want { turn(w) }
            }
            .onEnded { _ in memory.swipeFrom = nil }
    }

    private func turn(_ d: Int) {
        memory.want = d
        if d == 0 { memory.lastX = 1 }
        if d == 2 { memory.lastX = -1 }
    }

    /* ---------- a frame ---------- */

    private func advance(_ t: Double) {
        let mem = memory
        let dt = max(0, min(0.08, (t - mem.at) / 1000))
        mem.at = t
        guard let s = session.state else { return }
        let H = Snack.house(s.house)
        if s.tries != mem.tries {
            mem.tries = s.tries
            mem.me = Snack.spawn(H, me)
            mem.want = -1
            mem.ate = []
            mem.them = nil
            mem.chasers = s.chasers
            mem.clearAt = -1
        }
        // the things in the dark, gliding to where the host last said
        if mem.chasers.count != s.chasers.count { mem.chasers = s.chasers }
        for i in mem.chasers.indices {
            let to = s.chasers[i]
            var c = mem.chasers[i]
            let gap = hypot(to.x - c.x, to.y - c.y)
            if gap > 1.5 {
                c = to
            } else {
                let k = min(1, dt * 12)
                c.x += (to.x - c.x) * k
                c.y += (to.y - c.y) * k
                c.d = to.d
                c.still = to.still
            }
            mem.chasers[i] = c
        }
        // your person
        if let p = s.at[me.other], p.tries == s.tries {
            var cur = mem.them ?? p.b
            if hypot(p.b.x - cur.x, p.b.y - cur.y) > 1.5 { cur = p.b } else {
                let k = min(1, dt * 14)
                cur.x += (p.b.x - cur.x) * k
                cur.y += (p.b.y - cur.y) * k
            }
            cur.d = p.b.d
            cur.face = p.b.face
            if p.b.face == 0 { mem.theirLastX = 1 } else if p.b.face == 2 { mem.theirLastX = -1 }
            if p.b.d >= 0 { mem.theirWalk += dt * 30 }
            mem.them = cur
        }
        if s.phase != "play" {
            if s.phase == "clear", mem.clearAt < 0 {
                mem.clearAt = t
                Haptics.success()
            }
            return
        }
        guard session.stage(now: t) == .play, session.hostTime(t) >= s.houseAt else { return }
        if t - mem.hurtAt < 900 { return }
        let before = mem.me
        mem.me = Snack.step(H, mem.me, want: mem.want, dt: dt)
        if mem.me.d >= 0 { mem.walk += hypot(mem.me.x - before.x, mem.me.y - before.y) * 16 }
        // a snack under you
        let sq = mem.me.row * Snack.cols + mem.me.col
        if let i = H.snacks.firstIndex(of: sq), !s.eaten.contains(i), !mem.ate.contains(i),
           abs(mem.me.x - Double(mem.me.col) - 0.5) < 0.35, abs(mem.me.y - Double(mem.me.row) - 0.5) < 0.35 {
            mem.ate.insert(i)
            session.act(.eat(i, tries: s.tries))
            if H.milk.contains(i) { Haptics.success() } else if mem.ate.count % 3 == 0 { Haptics.soft() }
        }
        // caught?
        let safeUntil = session.local(s.safe[me] ?? 0)
        if t > safeUntil, t - mem.hurtAt > Snack.safeMs, Snack.caughtBy(mem.chasers, mem.me) {
            session.act(.caught(count: s.caught[me] ?? 0, tries: s.tries))
            mem.hurtAt = t
            mem.me = Snack.spawn(H, me)
            mem.want = -1
            Haptics.soft()
        }
        if t - mem.sent > 66 {
            mem.sent = t
            session.act(.pos(Snack.Pos(mem.me, tries: s.tries)), fast: true)
        }
    }

    /* ---------- what's said ---------- */

    private func outcome(_ r: LiveResult, _ s: Snack.State?) -> Text {
        switch s?.phase {
        case "top": return say(("Every house!", true), (" You \(r.line).", false))
        case "locked": return say(("Midnight feast!", true), (" You \(r.line). Houses \(Snack.freeHouses + 1) to \(Snack.houseCount) come with Soultied Plus.", false))
        case "out": return say(("Out of hearts.", true), (" You \(r.line).", false))
        default: return say(("Full up.", true), (" You \(r.line).", false))
        }
    }

    private func note(_ side: Side, _ s: Snack.State?) -> String {
        guard let s else { return "" }
        if s.phase != "play" { return "house \(s.reached)" }
        return "\(s.hearts) \(s.hearts == 1 ? "heart" : "hearts")"
    }
}
