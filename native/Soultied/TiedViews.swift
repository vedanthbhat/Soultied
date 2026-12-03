import SwiftUI
import SoultiedCore

/*
 * Tied on the iPhone: the two of you, tied by a red thread, climbing a flooding tower floor by floor (the rules are
 * in SoultiedCore's Tied.swift). Each phone runs its own climber a hundred and twenty steps a second and says where
 * it is about fifteen times a second; your person's climber is drawn where they last said, sliding there. The
 * water, the moving ledges and the cracked ones go by the time since the try began (the host's clock), so both
 * screens agree on them.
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
    static let crack = RGB("#8c7a66")
    static let crackHi = RGB("#b39c82")
    static let crackLo = RGB("#4e4136")
    static let iron = RGB("#7d7873")
    static let ironHi = RGB("#b4aea6")
    static let spike = RGB("#cfcac2")
    static let spikeLo = RGB("#7d7873")
    static let thread = RGB("#d0393c")
    static let gold = RGB("#e2b359")
    static let goldHi = RGB("#fff1b8")
    static let glass = RGB("#22304a")
    static let moon = RGB("#f4e7c9")
    static let water = RGB("#1d5f78")
    static let waterDeep = RGB("#123e52")
    static let foam = RGB("#b8e4ef")
    static let warm = RGB("#ffd76a")

    /// a floor's walls, fixed ledges, spikes, springs, door and windows, drawn once (the cracked ledges, the
    /// moving ones and the stars are drawn each frame)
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
        // the moving ledges' tracks: a rail under a slider, a chain beside a lift
        for m in f.movers {
            if m.dy == 0 {
                let y = Int(m.y) + 6
                r.fill(Int(m.x) + 2, y, Int(m.w + m.dx) - 4, 1, RGB("#3a2e28"))
                r.fill(Int(m.x) + 1, y - 1, 1, 3, RGB("#4a3d36"))
                r.fill(Int(m.x + m.dx + m.w) - 2, y - 1, 1, 3, RGB("#4a3d36"))
            } else {
                let x = Int(m.x + m.w / 2)
                let y0 = Int(Swift.min(m.y, m.y + m.dy)), y1 = Int(Swift.max(m.y, m.y + m.dy)) + 4
                for y in stride(from: y0, to: y1, by: 3) { r.fill(x, y, 1, 2, RGB("#3d3a38")) }
            }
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
                    plank(&r, x, y, 8, col)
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
        door(&r, f, top: 0, open: 0)
        return r
    }

    /// a ledge's planks
    static func plank(_ r: inout Raster, _ x: Int, _ y: Int, _ w: Int, _ col: Int) {
        r.fill(x, y, w, 1, plankHi)
        r.fill(x, y + 1, w, 2, plank)
        r.fill(x, y + 3, w, 1, plankLo)
        for i in stride(from: 3 - (col % 3) * 2 + 3, to: w, by: 6) where i >= 0 { r.fill(x + i, y + 1, 1, 2, plankLo) }
    }

    /// the door: shut (open 0), or open with warm light inside (open 1), `top` rows scrolled away
    static func door(_ r: inout Raster, _ f: Tied.Floor, top: Int, open: Double) {
        let d = f.door
        guard d.x0.isFinite else { return }
        let x0 = Int(d.x0), y0 = Int(d.y0) - top, dw = Int(d.x1 - d.x0), dh = Int(d.y1 - d.y0)
        r.fill(x0 - 2, y0 - 2, dw + 4, dh + 2, warm, 0.18)
        if open > 0 {
            r.fill(x0, y0 + 2, dw, dh - 2, warm, Swift.min(1, 0.4 + open * 0.6))
            r.fill(x0 + 2, y0, dw - 4, 2, warm, Swift.min(1, 0.4 + open * 0.6))
            // the door swung back against the wall
            r.fill(x0 + dw - 2, y0 + 2, 2, dh - 2, RGB("#5a341e"))
            r.fill(x0 - 4, y0 - 4, dw + 8, dh + 6, warm, 0.12 * open)
            return
        }
        r.fill(x0, y0 + 2, dw, dh - 2, RGB("#7a4a2c"))
        r.fill(x0 + 2, y0, dw - 4, 2, RGB("#7a4a2c"))
        r.fill(x0 + 1, y0 + 1, dw - 2, 1, RGB("#7a4a2c"))
        r.fill(x0 + dw / 2, y0 + 1, 1, dh - 1, RGB("#5a341e"))
        r.fill(x0 + dw - 4, y0 + dh / 2 + 1, 1, 1, gold)
        r.fill(x0 + 3, y0 + 4, dw - 6, 3, warm, 0.55)
    }

    /// a cracked ledge: whole, shaking (about to go), or gone
    static func crumble(_ r: inout Raster, _ c: Int, _ row: Int, top: Int, shake: Int) {
        let x = c * 8 + shake, y = row * 8 - top
        r.fill(x, y, 8, 1, crackHi)
        r.fill(x, y + 1, 8, 2, crack)
        r.fill(x, y + 3, 8, 1, crackLo)
        r.fill(x + 2 + (c % 2) * 3, y + 1, 1, 1, crackLo)
        r.fill(x + 3 + (c % 2) * 3, y + 2, 1, 1, crackLo)
    }

    /// bits of a ledge falling away, `k` (0 to 1) of the way down
    static func debris(_ r: inout Raster, _ c: Int, _ row: Int, top: Int, k: Double) {
        let x = c * 8, y = row * 8 - top + Int(k * 14)
        for i in 0..<4 { r.fill(x + i * 2 + (i % 2), y + (i * 3) % 4, 1, 1, crack, 1 - k) }
    }

    /// a moving ledge: planks on an iron frame
    static func mover(_ r: inout Raster, _ x: Int, _ y: Int, _ w: Int) {
        plank(&r, x, y, w, 0)
        r.fill(x, y + 3, w, 1, iron)
        r.fill(x, y, 1, 4, ironHi)
        r.fill(x + w - 1, y, 1, 4, ironHi)
        r.fill(x + w / 2, y + 4, 1, 2, iron)
    }

    /// a star, twinkling (frame counts on)
    static func star(_ r: inout Raster, _ cx: Int, _ cy: Int, frame: Int) {
        let big = frame % 6 < 3
        r.fill(cx - 2, cy - 2, 5, 5, warm, 0.18)
        r.fill(cx, cy - 2, 1, 5, gold)
        r.fill(cx - 2, cy, 5, 1, gold)
        r.fill(cx - 1, cy - 1, 3, 3, gold)
        r.fill(cx, cy, 1, 1, goldHi)
        if big {
            r.fill(cx, cy - 3, 1, 1, goldHi, 0.8)
            r.fill(cx, cy + 3, 1, 1, goldHi, 0.8)
            r.fill(cx - 3, cy, 1, 1, goldHi, 0.8)
            r.fill(cx + 3, cy, 1, 1, goldHi, 0.8)
        }
    }

    /// sparkles bursting out from a point, `k` (0 to 1) of the way through
    static func burst(_ r: inout Raster, _ cx: Int, _ cy: Int, k: Double) {
        let d = Int(4 + k * 16)
        let a = Swift.max(0, 1 - k)
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1)] {
            let far = dx != 0 && dy != 0 ? d * 3 / 4 : d
            r.fill(cx + dx * far, cy + dy * far, 1, 1, goldHi, a)
            r.fill(cx + dx * (far - 2), cy + dy * (far - 2), 1, 1, gold, a * 0.7)
        }
    }

    /// the water from its surface (`surface`, in the view's rows) down: see-through blue, darker below, with a
    /// bobbing line of foam and a few bubbles (frame counts on)
    static func water(_ r: inout Raster, surface: Int, frame: Int) {
        guard surface < r.h else { return }
        let s = Swift.max(0, surface)
        r.fill(0, s, r.w, r.h - s, water, 0.5)
        if r.h - s > 10 { r.fill(0, s + 10, r.w, r.h - s - 10, waterDeep, 0.35) }
        if surface >= 0 {
            for x in 0..<r.w {
                let bob = ((x + frame / 2) / 5) % 2
                r.fill(x, surface - bob, 1, 1, foam, 0.9)
                if (x + frame) % 11 == 0 { r.fill(x, surface + 2, 1, 1, foam, 0.5) }
            }
        }
        for i in 0..<6 {
            let bx = (i * 37 + 11) % r.w
            let by = surface + 6 + ((i * 53 + 1000 - frame) % 40)
            if by > surface + 2 && by < r.h { r.fill(bx, by, 1, 1, foam, 0.55) }
        }
    }

    /// a splash where you went in
    static func splash(_ r: inout Raster, _ x: Int, surface: Int, k: Double) {
        let h = Int((1 - abs(2 * k - 1)) * 10)
        for (i, dx) in [-4, -2, 0, 2, 4].enumerated() {
            let up = h - abs(dx) - (i % 2)
            if up > 0 { r.fill(x + dx, surface - up, 1, up, foam, 0.85) }
        }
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
    /// (and where, if it was the water)
    var splashAt: Double = -100_000
    var splashX: Double = 0
    var cam: Double = .nan
    /// your person as drawn (sliding to where they last said)
    var shown: (x: Double, y: Double)?
    var walk: Double = 0
    var theirWalk: Double = 0
    var phase = ""
    var arts: [Int: Raster] = [:]
    /// seconds into this try, as your climber has stepped it (kept in time with the host's clock)
    var simT: Double = 0
    /// the cracked ledges each of you has stood on (tileKey → seconds into the try)
    var touched: [Int: Double] = [:]
    /// the stars you've said you found, and the ones the host has (to hear your person's)
    var sentStars = Set<Int>()
    var seenGot: [Int] = []
    /// for the sounds: your middle in the doorway, the thread tight, the next note up the thread, footsteps, the
    /// water's warning, and whether it's started rising
    var inDoor = false
    var tight = false
    var reelN = 0
    var stepT: Double = 0
    var warnAt: Double = -100_000
    var rising = false
    /// both at the door: when (this screen's clock), and where the two of you were
    var clearAt: Double = -1
    var clearFrom: (me: (x: Double, y: Double), them: (x: Double, y: Double)) = (me: (x: 0, y: 0), them: (x: 0, y: 0))
    var shut = false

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
                  howTo: "Climb the flooding tower together, tied by a red thread. Hold ◀ ▶ to run and tap JUMP to jump. If one of you slips, the other holds the thread: tap JUMP to climb back up it. Find the stars, beat the water, reach the door together.",
                  playing: playing(s, f, partner), now: now,
                  outcome: { r in outcome(r, s) },
                  coop: { side in note(side, s, f) }) {
            poster(f)
        } content: {
            VStack(spacing: 8) {
                ZStack(alignment: .top) {
                    tower(s, f).frame(maxWidth: .infinity, maxHeight: .infinity)
                    if let s { starsFound(s, f) }
                    if let s, s.phase == "clear", now - memory.clearAt > 1100 { cleared(s) }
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
        if now - mem.splashAt < 1500 { return say(head, ("Splash! The water got you: back to the start of the floor.", false)) }
        if now - mem.hurtAt < 1500 { return say(head, ("Ouch! Back to the start of the floor.", false)) }
        if let s, s.phase == "climb" {
            let gap = Tied.tideAt(f, mem.simT) - (mem.me.y + Tied.ch)
            if mem.rising && gap < 40 { return say(head, ("The water’s right behind you! Climb!", false)) }
        }
        if let s, let them = s.at[me.other], them.tries == s.tries {
            if Tied.hanging(mem.me, them.other) { return say(head, ("You’re hanging from the thread: tap JUMP to climb up it.", false)) }
            let mine = Tied.Other(x: mem.me.x, y: mem.me.y, g: mem.me.g)
            let theirs = Tied.Climber(x: them.x, y: them.y, vx: them.vx, vy: them.vy, g: them.g, f: them.f)
            if Tied.hanging(theirs, mine) { return say(head, ("Hold on! \(partner)’s hanging from the thread. Walk away from the edge.", false)) }
            if !f.plates.isEmpty && !Tied.gatesOpen(f, mine, them.other) {
                return say(head, ("Stand on a gold plate to open the gate.", false))
            }
        }
        if !mem.rising, let s, s.phase == "climb" { return say(head, ("The water rises in a moment. ", false), (f.line, false)) }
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

    /// the stars on this floor: found, or not yet
    private func starsFound(_ s: Tied.State, _ f: Tied.Floor) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<f.stars.count, id: \.self) { i in
                Text("★").font(.px(16, 700)).foregroundStyle(s.got.contains(i) ? Color(hex: "#e2b359") : Color.white.opacity(0.25))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.black.opacity(0.35))
        .padding(.top, 8)
        .accessibilityLabel("\(s.got.count) of \(f.stars.count) stars found on this floor")
    }

    /// before the game: the floor you'll start on
    private func poster(_ f: Tied.Floor) -> some View {
        VStack(spacing: 10) {
            if let image = posterArt(f).image {
                Image(decorative: image, scale: 1).resizable().interpolation(.none)
                    .aspectRatio(CGFloat(TiedArt.W) / CGFloat(f.height * 8), contentMode: .fit)
                    .frame(maxHeight: 320)
                    .overlay(Rectangle().strokeBorder(Color(hex: "#1b1411"), lineWidth: 4))
            }
            Text(f.index == 0 ? "Floor 1 of \(Tied.floorCount): \(f.name)" : "Carrying on from floor \(f.index + 1) of \(Tied.floorCount): \(f.name)")
                .font(.px(15, 700)).foregroundStyle(Color.paper)
            Text(place.plusOpen ? "\(Tied.floorCount) floors to the top, and the water’s rising." : "The first \(Tied.freeFloors) floors are free; the rest come with Plus.")
                .font(.pxSmall).foregroundStyle(Color.paper.opacity(0.75))
        }
        .padding(.vertical, 6)
    }

    /// the whole floor for the poster: its cracked and moving ledges and its stars too
    private func posterArt(_ f: Tied.Floor) -> Raster {
        var r = memory.art(f)
        for row in 0..<f.height { for c in 0..<Tied.cols where f.at(c, row) == Tied.crumble { TiedArt.crumble(&r, c, row, top: 0, shake: 0) } }
        for m in f.movers { TiedArt.mover(&r, Int(m.x), Int(m.y), Int(m.w)) }
        for st in f.stars { TiedArt.star(&r, st.c * 8 + 4, st.r * 8 + 4, frame: 0) }
        return r
    }

    /// both at the door: on to the next floor (or stop here)
    private func cleared(_ s: Tied.State) -> some View {
        let hostNow = session.hostTime(now)
        let secs = Swift.max(0, Int(((Tied.clearMs - (hostNow - s.phaseAt)) / 1000).rounded(.up)))
        let lastFree = s.floor + 1 >= Tied.freeFloors && !s.plus
        let found = s.got.count
        return VStack(spacing: 10) {
            Text("Floor \(s.floor + 1) done!").font(.px(24, 700)).foregroundStyle(Color.inkSoft)
            if found > 0 { Text(String(repeating: "★", count: found) + " \(found) of \(Tied.floor(s.floor).stars.count) stars").font(.px(15, 700)).foregroundStyle(Color(hex: "#b8892f")) }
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
        .padding(.top, 60)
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
        // seconds into this try, by the host's clock (the water and the moving ledges go by it)
        var clock = (session.hostTime(t) - s.tryAt) / 1000
        // (the screenshots: the water held a little way below where you start, in view)
        if Launch.tiedShot {
            let base = Double(f.height) * 8 + Tied.tideBelow
            clock = Swift.min(clock, f.tide.wait + (base - (shotStart(f).y + Tied.ch + 64)) / f.tide.speed)
        }
        if mem.floor != s.floor || mem.tries != s.tries {
            if mem.floor != s.floor { mem.cam = .nan }
            mem.floor = s.floor
            mem.tries = s.tries
            mem.me = Launch.tiedShot ? shotStart(f) : Tied.spawn(f, me)
            mem.acc = 0
            mem.waiting = false
            mem.shown = nil
            mem.simT = clock
            mem.touched = [:]
            mem.sentStars = []
            mem.inDoor = false
            mem.tight = false
            mem.reelN = 0
            mem.rising = false
        }
        // a floor done, or the top: the two of you go in, the door shuts behind you
        if s.phase != mem.phase {
            if mem.phase == "climb" && (s.phase == "clear" || s.phase == "top") {
                mem.clearAt = t
                mem.clearFrom = (me: (x: mem.me.x, y: mem.me.y), them: mem.shown ?? (x: mem.me.x, y: mem.me.y))
                mem.shut = false
                Haptics.success()
                Chiptune.shared.game(.chime)
            }
            if s.phase == "climb" { mem.clearAt = -1 }
            if s.phase != "climb" { start.reached(s.reached) }
            mem.phase = s.phase
        }
        if mem.clearAt >= 0 && !mem.shut && t - mem.clearAt > 750 {
            mem.shut = true
            Chiptune.shared.game(.shut)
            Chiptune.shared.game(.goal)
            Haptics.tap()
        }
        // a star your person found
        for i in s.got where !mem.seenGot.contains(i) && !mem.sentStars.contains(i) { Chiptune.shared.game(.star) }
        mem.seenGot = s.got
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
            // the cracked ledges under them start to go too
            if p.g { touch(f, x: p.x, y: p.y) }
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
        // the water starts to rise
        if !mem.rising && clock >= f.tide.wait {
            mem.rising = true
            Chiptune.shared.game(.rise)
        }
        let other = them?.other
        mem.acc += dt
        // (kept in time with the host: a phone that fell behind catches up, one ahead waits)
        if abs(mem.simT + mem.acc - clock) > 0.25 { mem.simT = clock - mem.acc }
        var steps = 0
        while mem.acc >= Tied.step && steps < 24 {
            mem.simT += Tied.step
            let open = Tied.gatesOpen(f, Tied.Other(x: mem.me.x, y: mem.me.y, g: mem.me.g), other)
            let env = Tied.Env(t: mem.simT, gone: Tied.crumbled(mem.touched, mem.simT))
            let o = Tied.stepClimber(f, mem.me, Tied.Input(dir: mem.dir, jump: mem.jump), other, open: open, env: env)
            mem.jump = false
            mem.me = o.c
            mem.acc -= Tied.step
            steps += 1
            mem.walk += abs(o.c.vx) * Tied.step
            sounds(o, other)
            for k in o.stand where crackable(k) {
                mem.touched[k] = mem.simT
                Chiptune.shared.game(.crackle)
            }
            if o.star >= 0 && !s.got.contains(o.star) && !mem.sentStars.contains(o.star) {
                mem.sentStars.insert(o.star)
                session.act(.star(o.star, tries: s.tries))
                Chiptune.shared.game(.star)
                Haptics.tap()
            }
            if o.hurt {
                mem.waiting = true
                mem.hurtAt = t
                if o.drowned {
                    mem.splashAt = t
                    mem.splashX = o.c.x
                    Chiptune.shared.game(.splash)
                } else {
                    Chiptune.shared.game(.ouch)
                }
                mem.me = Tied.spawn(f, me)
                Haptics.soft()
                session.act(.fall(tries: s.tries))
                return
            }
        }
        if mem.acc > Tied.step * 4 { mem.acc = 0 }
        // the water close behind you: a low warning
        if mem.rising && Tied.tideAt(f, mem.simT) - (mem.me.y + Tied.ch) < 28 && t - mem.warnAt > 560 {
            mem.warnAt = t
            Chiptune.shared.game(.warn)
            Haptics.soft()
        }
        if t - mem.sent >= 66 {
            mem.sent = t
            session.act(.pos(Tied.Pos(mem.me, tries: s.tries)), fast: true)
        }
    }

    /// for the screenshots: standing on the fixed ledge nearest two-thirds of the way up, near a star if there is one
    private func shotStart(_ f: Tied.Floor) -> Tied.Climber {
        let want = f.height * 2 / 3
        var best: (c: Int, r: Int)?
        for r in 2..<f.height {
            for c in 1..<(Tied.cols - 1) where f.at(c, r) == Tied.ledge && f.at(c, r - 1) == Tied.air && f.at(c, r - 2) == Tied.air {
                if best == nil || abs(r - want) < abs(best!.r - want) { best = (c, r) }
            }
        }
        guard let b = best else { return Tied.spawn(f, me) }
        return Tied.Climber(x: Double(b.c) * 8 + 1, y: Double(b.r) * 8 - Tied.ch, f: me == .a ? 1 : -1)
    }

    /// whether a cracked ledge can start to go (it's not going already)
    private func crackable(_ k: Int) -> Bool {
        guard let at = memory.touched[k] else { return true }
        return memory.simT - at >= Tied.crumbleAfter + Tied.crumbleBack
    }

    /// your person standing on cracked ledges: they start to go on this screen too
    private func touch(_ f: Tied.Floor, x: Double, y: Double) {
        let row = Int(((y + Tied.ch + 0.5) / 8).rounded(.down))
        let c0 = Int((x / 8).rounded(.down)), c1 = Int(((x + Tied.cw - 0.01) / 8).rounded(.down))
        guard c0 <= c1 else { return }
        for c in c0...c1 where f.at(c, row) == Tied.crumble {
            let k = Tied.tileKey(c, row)
            if crackable(k) { memory.touched[k] = memory.simT }
        }
    }

    /// what a step sounds like
    private func sounds(_ o: Tied.StepOut, _ other: Tied.Other?) {
        let mem = memory
        if o.reeled {
            Chiptune.shared.game(.reel(mem.reelN))
            mem.reelN += 1
        } else if o.jumped {
            Chiptune.shared.game(.hop)
        }
        if o.landed {
            Chiptune.shared.game(.land)
            mem.reelN = 0
        }
        if o.sprang {
            Chiptune.shared.game(.boing)
            Haptics.tap()
        }
        if o.door && !mem.inDoor { Chiptune.shared.game(.chime) }
        mem.inDoor = o.door
        if o.c.g && abs(o.c.vx) > 20 {
            mem.stepT += Tied.step
            if mem.stepT > 0.2 {
                mem.stepT = 0
                Chiptune.shared.game(.footstep)
            }
        } else {
            mem.stepT = 0.15
        }
        // the thread going tight with someone on the end of it
        let tight = other.map { Tied.thread(o.c.x, o.c.y, $0, len: Tied.rope - o.c.reel).excess > 1 && (!o.c.g || !$0.g) } ?? false
        if tight && !mem.tight {
            Chiptune.shared.game(.twang)
            Haptics.soft()
        }
        mem.tight = tight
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
        .accessibilityLabel("The tower. You and \(place.theirName), tied together by a red thread, with the water rising below.")
    }

    private func picture(_ s: Tied.State?, _ f: Tied.Floor, viewH: Int, mem: TiedMemory) -> CGImage? {
        let art = mem.art(f)
        let H = art.h, W = art.w
        let frame = Int(now / 60)
        let t = mem.simT
        var my = s == nil || mem.floor != f.index ? Tied.spawn(f, me) : mem.me
        let theirSpawn = Tied.spawn(f, me.other)
        var their = mem.shown.map { (x: $0.x, y: $0.y) } ?? (x: theirSpawn.x, y: theirSpawn.y)
        // going in through the door: the two of you walk to the middle of it, then the door shuts
        let clearing = mem.clearAt >= 0 && s.map { $0.phase != "climb" } == true
        let walkIn = clearing ? Swift.min(1, (now - mem.clearAt) / 650) : 0
        if clearing {
            let dx = (f.door.x0 + f.door.x1) / 2 - Tied.cw / 2, dy = f.door.y1 - Tied.ch
            my.x = mem.clearFrom.me.x + (dx - 2 - mem.clearFrom.me.x) * walkIn
            my.y = mem.clearFrom.me.y + (dy - mem.clearFrom.me.y) * walkIn
            their = (x: mem.clearFrom.them.x + (dx + 2 - mem.clearFrom.them.x) * walkIn, y: mem.clearFrom.them.y + (dy - mem.clearFrom.them.y) * walkIn)
        }
        // the camera: a little above you, between the two of you (and the water in sight when it's close)
        let tide = Tied.tideAt(f, t)
        var want = (my.y * 0.7 + their.y * 0.3) - Double(viewH) * 0.55
        if tide - my.y < Double(viewH) * 0.6 { want = Swift.max(want, tide - Double(viewH) * 0.82) }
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
        // the cracked ledges: whole, shaking, falling away, or gone (and back again)
        for row in 0..<f.height where row * 8 - off > -8 && row * 8 - off < viewH {
            for c in 0..<Tied.cols where f.at(c, row) == Tied.crumble {
                let k = Tied.tileKey(c, row)
                let since = mem.touched[k].map { t - $0 } ?? -1
                if since < 0 || since >= Tied.crumbleAfter + Tied.crumbleBack {
                    TiedArt.crumble(&r, c, row, top: off, shake: 0)
                } else if since < Tied.crumbleAfter {
                    TiedArt.crumble(&r, c, row, top: off, shake: frame % 2 == 0 ? 1 : -1)
                } else if since < Tied.crumbleAfter + 0.35 {
                    TiedArt.debris(&r, c, row, top: off, k: (since - Tied.crumbleAfter) / 0.35)
                }
            }
        }
        // the moving ledges
        for m in f.movers {
            let p = Tied.moverAt(m, t)
            TiedArt.mover(&r, Int(p.x.rounded()), Int(p.y.rounded()) - off, Int(m.w))
        }
        // the stars not found yet
        for (i, st) in f.stars.enumerated() where !(s?.got.contains(i) ?? false) && !mem.sentStars.contains(i) {
            TiedArt.star(&r, st.c * 8 + 4, st.r * 8 + 4 - off, frame: frame + i * 2)
        }
        // the plates and gates, as they are now
        let them = s.flatMap { st in st.at[me.other].flatMap { $0.tries == st.tries ? $0 : nil } }
        let open = Tied.gatesOpen(f, Tied.Other(x: my.x, y: my.y, g: my.g), them?.other)
        for p in f.plates {
            let on = Tied.onPlate(f, x: my.x, y: my.y, g: my.g) && Int(((my.x + Tied.cw / 2) / 8).rounded(.down)) == p.c
                || (them.map { Tied.onPlate(f, x: $0.x, y: $0.y, g: $0.g) && Int((($0.x + Tied.cw / 2) / 8).rounded(.down)) == p.c } ?? false)
            TiedArt.plate(&r, p.c, p.r, pressed: on, top: off)
        }
        for gt in f.gates { TiedArt.gate(&r, gt.c, gt.r, open: open, top: off) }
        // the door: open while you go in, shut behind you with a burst of sparkles
        if clearing {
            let since = now - mem.clearAt
            TiedArt.door(&r, f, top: off, open: since < 750 ? 1 : 0)
            if since > 700 && since < 1500 {
                TiedArt.burst(&r, Int((f.door.x0 + f.door.x1) / 2), Int((f.door.y0 + f.door.y1) / 2) - off, k: (since - 700) / 800)
            }
        } else if let st = s, st.phase == "climb", mem.inDoor || (them.map { Tied.inDoor(f, $0) } ?? false) {
            // one of you is there: the door stands open, waiting
            TiedArt.door(&r, f, top: off, open: 0.6)
        }
        // the thread, then your person, then you (gone through the door once it shuts)
        let inside = clearing && now - mem.clearAt > 700
        if !inside {
            TiedArt.thread(&r, my.x + Tied.cw / 2, my.y + 6, their.x + Tied.cw / 2, their.y + 6, top: Double(off))
            let theirPose = clearing ? (Int(now / 120) % 2) : them.map { $0.g ? (abs($0.vx) > 5 ? (Int(mem.theirWalk / 5) % 2 == 0 ? 1 : 0) : 0) : 2 } ?? 0
            TiedArt.climber(&r, Int(their.x.rounded()), Int(their.y.rounded()) - off, look: place.seatLook(me.other), facing: them?.f ?? theirSpawn.f, pose: theirPose)
            let myPose = clearing ? (Int(now / 120) % 2) : my.g ? (abs(my.vx) > 5 ? (Int(mem.walk / 5) % 2 == 0 ? 1 : 0) : 0) : 2
            // (a blink after a fall)
            if now - mem.hurtAt > 600 || Int(now / 90) % 2 == 0 {
                TiedArt.climber(&r, Int(my.x.rounded()), Int(my.y.rounded()) - off, look: place.seatLook(me), facing: my.f, pose: myPose)
            }
        }
        // the water, over everything below its surface
        let surface = Int(tide.rounded()) - off
        TiedArt.water(&r, surface: surface, frame: frame)
        if now - mem.splashAt < 600 { TiedArt.splash(&r, Int(mem.splashX) + 3, surface: surface, k: (now - mem.splashAt) / 600) }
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
