import SwiftUI
import SoultiedCore

/*
 * Tied on the iPhone: the two of you, tied by a red thread, climbing a tower floor by floor (the rules are in
 * SoultiedCore's Tied.swift). Each phone runs its own climber a hundred and twenty steps a second and says where
 * it is about fifteen times a second; your person's climber is drawn where they last said, sliding there.
 *
 * Under the tower: hold ◀ or ▶ to run, tap JUMP to jump. Hanging from the thread, tap JUMP to climb up it.
 */

/* ---------- the art ---------- */

enum TiedArt {
    static let W = Tied.cols * 8

    static let wall = RGB("#241a17")
    static let mortar = RGB("#1a1311")
    static let stone = RGB("#6b5a50")
    static let stoneHi = RGB("#8f7a6c")
    static let stoneLo = RGB("#4a3d36")
    static let stoneLine = RGB("#3d322c")
    static let plank = RGB("#9a6540")
    static let plankHi = RGB("#c48a5a")
    static let plankLo = RGB("#5e3d24")
    static let spike = RGB("#cfcac2")
    static let spikeLo = RGB("#7d7873")
    static let thread = RGB("#d0393c")
    static let gold = RGB("#e2b359")
    static let glass = RGB("#22304a")
    static let moon = RGB("#f4e7c9")

    /// a floor's walls, ledges, spikes, door and windows, drawn once
    static func floor(_ f: Tied.Floor) -> Raster {
        let H = f.height * 8
        var r = Raster(W, H)
        // the tower's inside wall: dark bricks
        r.fill(0, 0, W, H, wall)
        for y in stride(from: 0, to: H, by: 5) {
            r.fill(0, y, W, 1, mortar)
            let off = (y / 5) % 2 == 0 ? 0 : 6
            for x in stride(from: off, to: W, by: 12) { r.fill(x, y, 1, 5, mortar) }
        }
        // windows on the night, here and there (where there's room)
        var k = 0
        for tr in stride(from: 3, to: f.height - 4, by: 7) {
            let tc = k % 2 == 0 ? 4 : 14
            k += 1
            var clear = true
            for dr in -1...2 { for dc in -1...1 where f.at(tc + dc, tr + dr) != Tied.air { clear = false } }
            guard clear else { continue }
            let x = tc * 8 - 4, y = tr * 8 - 4
            r.fill(x - 1, y - 1, 10, 15, RGB("#140e0c"))
            r.fill(x, y, 8, 13, glass)
            r.fill(x + 1, y, 6, 1, glass)
            r.fill(x + 3, y + 1, 2, 12, RGB("#140e0c"))
            r.fill(x, y + 6, 8, 1, RGB("#140e0c"))
            r.fill(x + 5, y + 2, 2, 2, moon, 0.85)
            r.fill(x + 1, y + 9, 1, 1, moon, 0.6)
        }
        // the tiles
        for row in 0..<f.height {
            for col in 0..<Tied.cols {
                let t = f.at(col, row)
                let x = col * 8, y = row * 8
                switch t {
                case Tied.wall:
                    r.fill(x, y, 8, 8, stone)
                    if f.at(col, row - 1) != Tied.wall { r.fill(x, y, 8, 1, stoneHi) }
                    if f.at(col, row + 1) != Tied.wall { r.fill(x, y + 7, 8, 1, stoneLo) }
                    r.fill(x + ((row % 2) == 0 ? 0 : 4), y + 1, 1, 6, stoneLine)
                    if row % 2 == 0 { r.fill(x, y + 4, 8, 1, stoneLine, 0.6) }
                case Tied.ledge:
                    r.fill(x, y, 8, 1, plankHi)
                    r.fill(x, y + 1, 8, 2, plank)
                    r.fill(x, y + 3, 8, 1, plankLo)
                    if col % 3 == 0 { r.fill(x + 3, y + 1, 1, 2, plankLo) }
                case Tied.spikes:
                    for i in 0..<4 {
                        let sx = x + i * 2
                        r.fill(sx, y + 6, 2, 2, spikeLo)
                        r.fill(sx, y + 5, 2, 1, spike)
                        r.fill(sx, y + 4, 1, 1, spike)
                    }
                case Tied.spring:
                    r.fill(x + 1, y + 5, 6, 3, RGB("#5a4a40"))
                    for i in 0..<3 { r.fill(x + 2, y + 2 + i, 4, 1, i % 2 == 0 ? RGB("#c8373a") : RGB("#8a252b")) }
                    r.fill(x, y + 1, 8, 1, gold)
                default:
                    break
                }
            }
        }
        // the door: a little arched door with warm light round it
        let d = f.door
        if d.x0.isFinite {
            let x0 = Int(d.x0), y0 = Int(d.y0), dw = Int(d.x1 - d.x0), dh = Int(d.y1 - d.y0)
            r.fill(x0 - 2, y0 - 2, dw + 4, dh + 2, RGB("#ffd76a"), 0.18)
            r.fill(x0, y0 + 2, dw, dh - 2, RGB("#7a4a2c"))
            r.fill(x0 + 2, y0, dw - 4, 2, RGB("#7a4a2c"))
            r.fill(x0 + 1, y0 + 1, dw - 2, 1, RGB("#7a4a2c"))
            r.fill(x0 + dw / 2, y0 + 1, 1, dh - 1, RGB("#5a341e"))
            r.fill(x0 + dw - 4, y0 + dh / 2 + 1, 1, 1, gold)
            r.fill(x0 + 3, y0 + 4, dw - 6, 3, RGB("#ffd76a"), 0.55)
        }
        return r
    }

    /// a climber: 6 × 12 pixels in their own colours (standing, mid-step, or in the air)
    static func climber(_ r: inout Raster, _ x: Int, _ y: Int, look: AvatarConfig?, facing: Double, pose: Int) {
        let skin = look.flatMap { l in Wardrobe.skinTones.first { $0.id == l.skin } }?.base ?? RGB("#dca77c")
        let hair = look.flatMap { l in Wardrobe.hairColors.first { $0.id == l.hairColor } }?.base ?? RGB("#4a3129")
        let top = look.flatMap { l in Wardrobe.clothColors.first { $0.id == l.topColor } }?.base ?? RGB("#b8674f")
        let bottom = look.flatMap { l in Wardrobe.clothColors.first { $0.id == l.bottomColor } }?.base ?? RGB("#4f6583")
        let shoes = look.flatMap { l in Wardrobe.clothColors.first { $0.id == l.shoesColor } }?.base ?? RGB("#4a4548")
        let legs: [String]
        switch pose {
        case 1: legs = [".bbbb.", "..bb..", "..bb..", "..kk.."]
        case 2: legs = [".bbbb.", "b....b", "b....b", "k....k"]
        default: legs = [".bbbb.", ".b..b.", ".b..b.", ".k..k."]
        }
        let rows = ["..hh..", ".hhhh.", ".hsss.", ".hsEs.", "..ss..", ".tttt.", "tttttt", "s.tt.s"] + legs
        let pal: [Character: RGB] = ["h": hair, "s": skin, "E": RGB("#2b1e1c"), "t": top, "b": bottom, "k": shoes]
        // a dark edge so they stand out from the wall
        for (j, row) in rows.enumerated() {
            for (i, ch) in row.enumerated() where ch != "." {
                let xx = facing < 0 ? 5 - i : i
                r.fill(x + xx - 1, y + j, 1, 1, RGB("#120c0a"), 0.35)
                r.fill(x + xx + 1, y + j, 1, 1, RGB("#120c0a"), 0.35)
            }
        }
        for (j, row) in rows.enumerated() {
            for (i, ch) in row.enumerated() {
                guard let c = pal[ch] else { continue }
                let xx = facing < 0 ? 5 - i : i
                r.fill(x + xx, y + j, 1, 1, c)
            }
        }
    }

    /// the red thread between your middles: slack, it sags; tight, it's straight. It never sags below the
    /// lower one's feet: standing close, the slack lies on the floor between you rather than through it.
    static func thread(_ r: inout Raster, _ ax: Double, _ ay: Double, _ bx: Double, _ by: Double, top: Double) {
        let dx = bx - ax, dy = by - ay
        let d = (dx * dx + dy * dy).squareRoot()
        let sag = Swift.max(0, Tied.rope - d) * 0.55
        let cx = (ax + bx) / 2, cy = (ay + by) / 2 + sag
        let feet = Swift.max(ay, by) + Tied.ch / 2 - 1
        let n = Int(d) + 12
        for i in 0...n {
            let t = Double(i) / Double(n)
            let u = 1 - t
            let x = u * u * ax + 2 * u * t * cx + t * t * bx
            let y = Swift.min(feet, u * u * ay + 2 * u * t * cy + t * t * by)
            r.fill(Int(x.rounded(.down)), Int((y - top).rounded(.down)), 1, 1, thread)
        }
    }

    /// a plate: raised, or pressed flat
    static func plate(_ r: inout Raster, _ c: Int, _ row: Int, pressed: Bool, top: Int) {
        let x = c * 8, y = (row + 1) * 8 - top
        if pressed {
            r.fill(x + 1, y - 1, 6, 1, gold)
        } else {
            r.fill(x + 1, y - 2, 6, 2, gold)
            r.fill(x + 1, y - 2, 6, 1, RGB("#f3d488"))
        }
    }

    /// a gate: iron bars, or (open) just their shadow
    static func gate(_ r: inout Raster, _ c: Int, _ row: Int, open: Bool, top: Int) {
        let x = c * 8, y = row * 8 - top
        if open {
            r.fill(x, y, 8, 1, RGB("#4a4548"), 0.5)
            r.fill(x, y + 7, 8, 1, RGB("#4a4548"), 0.5)
        } else {
            r.fill(x, y, 8, 8, RGB("#2e2a2a"))
            for i in stride(from: 1, to: 8, by: 3) { r.fill(x + i, y, 1, 8, RGB("#7d7873")) }
            r.fill(x, y + 1, 8, 1, RGB("#9a958f"))
            r.fill(x, y + 6, 8, 1, RGB("#5a5555"))
        }
    }
}

/* ---------- the screen ---------- */

struct TiedGameView: View {
    let place: PlaceModel
    /// where the next climb starts (asked when each one starts)
    private let start: TiedStart

    init(place: PlaceModel) {
        self.place = place
        start = TiedStart(place: place)
    }

    var body: some View {
        let s = start
        LiveHost(place: place, kind: .tied, rules: Tied(plus: place.plusOpen, demo: place.isDemo, from: { s.floor() })) { session, now in
            TiedBoard(place: place, session: session, now: now, start: s)
        }
    }
}

/// how high the two of you have got: the last climb's floor, or (if it was cut short) this phone's best
final class TiedStart {
    let place: PlaceModel
    init(place: PlaceModel) { self.place = place }

    private var key: String { "soultied_tied_best_\(place.sid)" }

    var best: Int {
        let last = place.games[.tied].flatMap { $0.status == .over ? Play.liveResult($0)?.score?[place.mySeat] : nil } ?? 0
        return Swift.max(last, UserDefaults.standard.integer(forKey: key))
    }

    func reached(_ n: Int) {
        if n > UserDefaults.standard.integer(forKey: key) { UserDefaults.standard.set(n, forKey: key) }
    }

    /// the floor to start on (-tiedFloor 3 starts on the third, for the screenshots)
    func floor() -> Int {
        if let n = Launch.tiedFloor { return Swift.max(0, n - 1) }
        return Tied.nextFrom(best, plus: place.plusOpen)
    }
}

/// what the tower last showed, and your own climber: kept from one frame to the next
private final class TiedMemory {
    var floor = -1
    var tries = -1
    var me = Tied.Climber(x: 0, y: 0)
    var acc: Double = 0
    var at: Double = 0
    var sent: Double = 0
    var left = false
    var right = false
    var jump = false
    /// you fell: waiting for the host to start the floor again
    var waiting = false
    var hurtAt: Double = -100_000
    var cam: Double = .nan
    /// your person as drawn (sliding to where they last said)
    var shown: (x: Double, y: Double)?
    var walk: Double = 0
    var theirWalk: Double = 0
    var phase = ""
    var arts: [Int: Raster] = [:]

    var dir: Int { (right ? 1 : 0) - (left ? 1 : 0) }

    func art(_ f: Tied.Floor) -> Raster {
        if let a = arts[f.index] { return a }
        let a = TiedArt.floor(f)
        arts[f.index] = a
        return a
    }
}

private struct TiedBoard: View {
    let place: PlaceModel
    let session: LiveSession<Tied>
    let now: Double
    let start: TiedStart
    @State private var memory = TiedMemory()

    private var me: Side { place.mySeat }

    var body: some View {
        let s = session.state
        let partner = place.theirName
        let f = Tied.floor(s?.floor ?? start.floor())
        LiveFrame(place: place, session: session, title: "Tied",
                  howTo: "Climb the tower together, tied by a red thread. Hold ◀ ▶ to run and tap JUMP to jump. If one of you slips, the other holds the thread: tap JUMP to climb back up it. Reach the door together.",
                  playing: playing(s, f, partner), now: now,
                  outcome: { r in outcome(r, s) },
                  coop: { side in note(side, s, f) }) {
            poster(f)
        } content: {
            VStack(spacing: 8) {
                ZStack {
                    tower(s, f).frame(maxWidth: .infinity, maxHeight: .infinity)
                    if let s, s.phase == "clear" { cleared(s) }
                }
                controls(live: session.stage(now: now) == .play && s?.phase == "climb")
            }
        }
        .onChange(of: now) { _, t in advance(t) }
    }

    /* ---------- what's said ---------- */

    private func playing(_ s: Tied.State?, _ f: Tied.Floor, _ partner: String) -> Text {
        let head = ("Floor \(f.index + 1) of \(Tied.floorCount) · \(f.name). ", true)
        let mem = memory
        if now - mem.hurtAt < 1500 { return say(head, ("Ouch! Back to the start of the floor.", false)) }
        if let s, let them = s.at[me.other], them.tries == s.tries {
            if Tied.hanging(mem.me, them.other) { return say(head, ("You’re hanging from the thread: tap JUMP to climb up it.", false)) }
            let mine = Tied.Other(x: mem.me.x, y: mem.me.y, g: mem.me.g)
            let theirs = Tied.Climber(x: them.x, y: them.y, vx: them.vx, vy: them.vy, g: them.g, f: them.f)
            if Tied.hanging(theirs, mine) { return say(head, ("Hold on! \(partner)’s hanging from the thread. Walk away from the edge.", false)) }
            if !f.plates.isEmpty && !Tied.gatesOpen(f, mine, them.other) {
                return say(head, ("Stand on a gold plate to open the hatch.", false))
            }
        }
        return say(head, (f.line, false))
    }

    private func outcome(_ r: LiveResult, _ s: Tied.State?) -> Text {
        if s?.phase == "top" { return say(("The top of the tower!", true), (" You \(r.line).", false)) }
        if s?.phase == "locked" {
            return say(("Well climbed!", true), (" You \(r.line). Floors \(Tied.freeFloors + 1) to \(Tied.floorCount) come with Soultied Plus.", false))
        }
        return say(("Rest stop.", true), (" You \(r.line). Next time you’ll carry on from there.", false))
    }

    private func note(_ side: Side, _ s: Tied.State?, _ f: Tied.Floor) -> String {
        guard let s else { return "" }
        if s.phase != "climb" { return "floor \(s.reached)" }
        let p: Tied.Pos? = side == me ? Tied.Pos(memory.me, tries: s.tries) : s.at[side]
        guard let p, p.tries == s.tries else { return "climbing" }
        if Tied.inDoor(f, p) { return "at the door" }
        return p.g ? "climbing" : "in the air"
    }

    /// before the game: the floor you'll start on
    private func poster(_ f: Tied.Floor) -> some View {
        VStack(spacing: 10) {
            if let image = memory.art(f).image {
                Image(decorative: image, scale: 1).resizable().interpolation(.none)
                    .aspectRatio(CGFloat(TiedArt.W) / CGFloat(f.height * 8), contentMode: .fit)
                    .frame(maxHeight: 320)
                    .overlay(Rectangle().strokeBorder(Color(hex: "#1b1411"), lineWidth: 4))
            }
            Text(f.index == 0 ? "Floor 1 of \(Tied.floorCount): \(f.name)" : "Carrying on from floor \(f.index + 1) of \(Tied.floorCount): \(f.name)")
                .font(.px(15, 700)).foregroundStyle(Color.paper)
            Text(place.plusOpen ? "\(Tied.floorCount) floors to the top." : "The first \(Tied.freeFloors) floors are free; the rest come with Plus.")
                .font(.pxSmall).foregroundStyle(Color.paper.opacity(0.75))
        }
        .padding(.vertical, 6)
    }

    /// both at the door: on to the next floor (or stop here)
    private func cleared(_ s: Tied.State) -> some View {
        let hostNow = session.hostTime(now)
        let secs = Swift.max(0, Int(((Tied.clearMs - (hostNow - s.phaseAt)) / 1000).rounded(.up)))
        let lastFree = s.floor + 1 >= Tied.freeFloors && !s.plus
        return VStack(spacing: 10) {
            Text("Floor \(s.floor + 1) done!").font(.px(24, 700)).foregroundStyle(Color.inkSoft)
            Text(lastFree ? "That’s the last free floor. Floors \(Tied.freeFloors + 1) to \(Tied.floorCount) come with Soultied Plus." : "Up to floor \(s.floor + 2) in \(secs)…")
                .font(.pxSmall).foregroundStyle(Color.muted).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                if !lastFree {
                    Button("Keep climbing") {
                        Haptics.tap()
                        session.act(.on)
                    }
                    .buttonStyle(.px(.sage, small: true, wide: true))
                }
                Button(lastFree ? "Finish" : "Rest here") {
                    Haptics.tap()
                    session.act(.rest)
                }
                .buttonStyle(.px(.paper, small: true, wide: true))
            }
            .evenRow()
        }
        .padding(16)
        .pxBox(.paper, shadow: true)
        .padding(.horizontal, 24)
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    /* ---------- the controls ---------- */

    private func controls(live: Bool) -> some View {
        HStack(spacing: 10) {
            TiedPad(glyph: TiedPad.left, label: "Run left") { memory.left = $0 }
            TiedPad(glyph: TiedPad.right, label: "Run right") { memory.right = $0 }
            Spacer(minLength: 8)
            TiedPad(glyph: TiedPad.up, word: "JUMP", label: "Jump", wide: true) { down in if down { memory.jump = true } }
        }
        .opacity(live ? 1 : 0.5)
        .allowsHitTesting(live)
        .frame(height: 76)
    }

    /* ---------- a frame of the game ---------- */

    private func advance(_ t: Double) {
        let mem = memory
        let dt = Swift.max(0, Swift.min(0.1, (t - mem.at) / 1000))
        mem.at = t
        guard let s = session.state else { return }
        let f = Tied.floor(s.floor)
        if mem.floor != s.floor || mem.tries != s.tries {
            if mem.floor != s.floor { mem.cam = .nan }
            mem.floor = s.floor
            mem.tries = s.tries
            mem.me = Tied.spawn(f, me)
            mem.acc = 0
            mem.waiting = false
            mem.shown = nil
        }
        // a floor done, or the top
        if s.phase != mem.phase {
            if mem.phase == "climb" && (s.phase == "clear" || s.phase == "top") {
                Haptics.success()
                Chiptune.shared.game(.goal)
            }
            if s.phase != "climb" { start.reached(s.reached) }
            mem.phase = s.phase
        }
        let them = s.at[me.other].flatMap { $0.tries == s.tries ? $0 : nil }
        // your person, sliding to where they last said
        if let p = them {
            if let sh = mem.shown {
                let k = 1 - exp(-dt / 0.06)
                let far = abs(p.x - sh.x) > 40 || abs(p.y - sh.y) > 40
                mem.shown = far ? (x: p.x, y: p.y) : (x: sh.x + (p.x - sh.x) * k, y: sh.y + (p.y - sh.y) * k)
            } else {
                mem.shown = (x: p.x, y: p.y)
            }
            mem.theirWalk += abs(p.vx) * dt
        }
        guard session.stage(now: t) == .play, s.phase == "climb", !mem.waiting else {
            mem.acc = 0
            // (the pads are off: a finger still on one doesn't keep you running later)
            if s.phase != "climb" {
                mem.left = false
                mem.right = false
                mem.jump = false
            }
            return
        }
        let other = them?.other
        mem.acc += dt
        var steps = 0
        while mem.acc >= Tied.step && steps < 24 {
            let open = Tied.gatesOpen(f, Tied.Other(x: mem.me.x, y: mem.me.y, g: mem.me.g), other)
            let o = Tied.stepClimber(f, mem.me, Tied.Input(dir: mem.dir, jump: mem.jump), other, open: open)
            mem.jump = false
            mem.me = o.c
            mem.acc -= Tied.step
            steps += 1
            mem.walk += abs(o.c.vx) * Tied.step
            if o.jumped { Chiptune.shared.game(.move) }
            if o.sprang {
                Chiptune.shared.game(.hit)
                Haptics.tap()
            }
            if o.hurt {
                mem.waiting = true
                mem.hurtAt = t
                mem.me = Tied.spawn(f, me)
                Haptics.soft()
                Chiptune.shared.game(.miss)
                session.act(.fall(tries: s.tries))
                return
            }
        }
        if mem.acc > Tied.step * 4 { mem.acc = 0 }
        if t - mem.sent >= 66 {
            mem.sent = t
            session.act(.pos(Tied.Pos(mem.me, tries: s.tries)), fast: true)
        }
    }

    /// the part of the tower you're in, with the two of you, the thread, the plates and the gates
    private func tower(_ s: Tied.State?, _ f: Tied.Floor) -> some View {
        GeometryReader { g in
            let mem = memory
            let scale = g.size.width / CGFloat(TiedArt.W)
            let viewH = Swift.max(80, Int((g.size.height / Swift.max(1, scale)).rounded(.down)))
            let image = picture(s, f, viewH: viewH, mem: mem)
            Group {
                if let image { Image(decorative: image, scale: 1).resizable().interpolation(.none) } else { Color(hex: "#241a17") }
            }
            .frame(width: g.size.width, height: CGFloat(viewH) * scale)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .overlay(Rectangle().strokeBorder(Color(hex: "#1b1411"), lineWidth: 4))
        .accessibilityLabel("The tower. You and \(place.theirName), tied together by a red thread.")
    }

    private func picture(_ s: Tied.State?, _ f: Tied.Floor, viewH: Int, mem: TiedMemory) -> CGImage? {
        let art = mem.art(f)
        let H = art.h, W = art.w
        let my = s == nil || mem.floor != f.index ? Tied.spawn(f, me) : mem.me
        let theirSpawn = Tied.spawn(f, me.other)
        let their = mem.shown.map { (x: $0.x, y: $0.y) } ?? (x: theirSpawn.x, y: theirSpawn.y)
        // the camera: a little above you, between the two of you
        let want = (my.y * 0.7 + their.y * 0.3) - Double(viewH) * 0.55
        let maxTop = Double(Swift.max(0, H - viewH))
        let target = Swift.max(0, Swift.min(maxTop, want))
        if mem.cam.isNaN { mem.cam = target } else { mem.cam += (target - mem.cam) * 0.12 }
        let top = H <= viewH ? 0 : Int(mem.cam.rounded())
        var r = Raster(W, viewH)
        // (a floor shorter than the screen sits at the bottom, with the dark above)
        let pad = Swift.max(0, viewH - H)
        r.fill(0, 0, W, viewH, TiedArt.mortar)
        let rows = Swift.min(viewH - pad, H - top)
        if rows > 0 {
            let from = top * W * 4, to = pad * W * 4
            r.data.replaceSubrange(to..<(to + rows * W * 4), with: art.data[from..<(from + rows * W * 4)])
        }
        let off = top - pad
        // the plates and gates, as they are now
        let them = s.flatMap { st in st.at[me.other].flatMap { $0.tries == st.tries ? $0 : nil } }
        let open = Tied.gatesOpen(f, Tied.Other(x: my.x, y: my.y, g: my.g), them?.other)
        for p in f.plates {
            let on = Tied.onPlate(f, x: my.x, y: my.y, g: my.g) && Int(((my.x + Tied.cw / 2) / 8).rounded(.down)) == p.c
                || (them.map { Tied.onPlate(f, x: $0.x, y: $0.y, g: $0.g) && Int((($0.x + Tied.cw / 2) / 8).rounded(.down)) == p.c } ?? false)
            TiedArt.plate(&r, p.c, p.r, pressed: on, top: off)
        }
        for gt in f.gates { TiedArt.gate(&r, gt.c, gt.r, open: open, top: off) }
        // the thread, then your person, then you
        TiedArt.thread(&r, my.x + Tied.cw / 2, my.y + 6, their.x + Tied.cw / 2, their.y + 6, top: Double(off))
        let theirPose = them.map { $0.g ? (abs($0.vx) > 5 ? (Int(mem.theirWalk / 5) % 2 == 0 ? 1 : 0) : 0) : 2 } ?? 0
        TiedArt.climber(&r, Int(their.x.rounded()), Int(their.y.rounded()) - off, look: place.seatLook(me.other), facing: them?.f ?? theirSpawn.f, pose: theirPose)
        let myPose = my.g ? (abs(my.vx) > 5 ? (Int(mem.walk / 5) % 2 == 0 ? 1 : 0) : 0) : 2
        // (a blink after a fall)
        if now - mem.hurtAt > 600 || Int(now / 90) % 2 == 0 {
            TiedArt.climber(&r, Int(my.x.rounded()), Int(my.y.rounded()) - off, look: place.seatLook(me), facing: my.f, pose: myPose)
        }
        return r.image
    }
}

/* ---------- a pad you hold ---------- */

private struct TiedPad: View {
    let glyph: Glyph
    var word: String? = nil
    let label: String
    var wide = false
    let on: (Bool) -> Void
    @State private var down = false

    static let left = Glyph(["...k", "..kk", ".kkk", "kkkk", ".kkk", "..kk", "...k"], ["k": "#2b1e1c"])
    static let right = Glyph(["k...", "kk..", "kkk.", "kkkk", "kkk.", "kk..", "k..."], ["k": "#2b1e1c"])
    static let up = Glyph(["...k...", "..kkk..", ".kkkkk.", "kkkkkkk"], ["k": "#2b1e1c"])

    var body: some View {
        HStack(spacing: 8) {
            GlyphView(glyph: glyph, scale: 4)
            if let word { Text(word).font(.px(18, 700)).foregroundStyle(Color.inkSoft) }
        }
        .frame(width: wide ? 132 : 72, height: 64)
        .background(down ? Color.paper2 : Color.paperHi)
        .overlay(Rectangle().strokeBorder(Color.ink, lineWidth: 3))
        .offset(y: down ? 2 : 0)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !down {
                        down = true
                        Haptics.tap()
                        on(true)
                    }
                }
                .onEnded { _ in
                    down = false
                    on(false)
                }
        )
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
    }
}
