import SwiftUI
import SoultiedCore

/*
 * Tied on the iPhone: the two of you, tied by a red thread, climbing a flooding tower floor by floor (the rules are
 * in SoultiedCore's Tied.swift, the little platformer under it in Platform.swift, and the look in PlatformArt). It
 * fills the screen: the tower behind everything, the floor, the stars and the coins along the top, and round pads
 * at the bottom (hold ◀ or ▶ to run, tap the big one to jump; hanging from the thread, tap it to climb up).
 *
 * Each phone runs its own climber a hundred and twenty steps a second and says where it is about fifteen times a
 * second; your person's climber is drawn where they last said, sliding there. The water, the moving ledges, the
 * critters and the cracked ledges go by the time since the try began (the host's clock), so both screens agree on
 * them. The coins, the stars, the bumped blocks and the squashed critters are the host's to keep: each screen says
 * what its climber did, and plays your person's as they arrive.
 */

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
        LiveHost(place: place, kind: .tied, rules: Tied(plus: place.allOf(.tied), demo: { place.isDemo || place.practising != nil }, from: { s.floor() })) { session, now in
            TiedBoard(place: place, session: session, now: now, start: s)
        }
    }
}

/// how high the two of you have got: the last climb's floor, or (if it was cut short) this phone's best
@Observable
final class TiedStart {
    let place: PlaceModel
    init(place: PlaceModel) { self.place = place }

    // (the ten places are new in 2.3: how high you got in the old tower doesn't count towards them)
    private var key: String { "soultied_tied_places_\(place.sid)" }
    /// a floor you've picked to start on, from the shelf (1 to 10)
    var picked: Int?

    var best: Int { Swift.max(place.bests.tied, UserDefaults.standard.integer(forKey: key)) }

    func reached(_ n: Int) {
        picked = nil
        if n > UserDefaults.standard.integer(forKey: key) { UserDefaults.standard.set(n, forKey: key) }
        place.noteTied(n)
    }

    /// whether you can start on a floor: you've been that high (and it's a free one, or you've Plus)
    func isOpen(_ n: Int) -> Bool { n <= best + 1 && (n <= Tied.freeFloors || place.allOf(.tied)) }

    /// the floor to start on (-tiedFloor 3 starts on the third, for the screenshots)
    func floor() -> Int {
        if let n = Launch.tiedFloor { return Swift.max(0, n - 1) }
        if let p = picked, isOpen(p) { return p - 1 }
        return Tied.nextFrom(best, plus: place.allOf(.tied))
    }
}

/// -reel in the demo room: your climber runs up the garden wall by itself (the clips GitHub records for the reels).
/// Each run is the floor's inputs, one a step (r/l run, R/L run and jump, J jump, . stand), counted in runs of the
/// same; found by searching the floor with the shared code's own steps, so it lands in the doorway.
enum TiedReel {
    private static let runs: [String: String] = [
        "a": "r80R1r39L1l59L1l19.20J1.29r10R1r9l30.10r10R1r19l20J1.29l10J1.9r20.20J1.29l10.10r10R1r39L1l109",
        "b": "r20R1r39R1r39l10L1l49L1l9.10l10.20J1.19r20J1.9l10.10l10J1.19r40J1.19l20L1l9.10r20R1r9l30.10r10R1r39L1l9.10l40L1l49",
    ]
    private static let made: [String: [Character]] = runs.mapValues { raw in
        var out: [Character] = []
        var ch: Character?
        var n = ""
        for c in raw + "$" {
            if c.isNumber { n.append(c); continue }
            if let k = ch, let count = Int(n) { out += Array(repeating: k, count: count) }
            ch = c
            n = ""
        }
        return out
    }

    static func run(_ floor: Int, _ seat: Side) -> [Character]? {
        guard Launch.reel, floor == 0 else { return nil }
        return made[seat.rawValue]
    }

    static func input(_ run: [Character], _ i: Int) -> Tied.Input {
        guard i >= 0, i < run.count else { return Tied.Input(dir: 0, jump: false) }
        let c = run[i]
        return Tied.Input(dir: c == "r" || c == "R" ? 1 : c == "l" || c == "L" ? -1 : 0, jump: c == "R" || c == "L" || c == "J")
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
    /// which way your thumb says: -1, 0 or 1 (always what it's doing now: RunPads)
    var dir = 0
    var jump = false
    /// you fell: waiting for the host to start the floor again
    var waiting = false
    var hurtAt: Double = -100_000
    /// (and whether it was the water)
    var splashed = false
    var ouch = "Ouch! Back to the start of the floor."
    /// what's been heard coming: each of the floor's hazards and gusts, once each time
    var heard = Set<Int>()
    var fizz: Double = 0
    /// how far the lights are up, where they've gone out
    var lit: Double = 0
    var cam: Double = .nan
    /// your person as drawn (sliding to where they last said)
    var shown: (x: Double, y: Double)?
    var walk: Double = 0
    var theirWalk: Double = 0
    var phase = ""
    let painter = PlatformArt.Painter()
    /// seconds into this try, as your climber has stepped it (kept in time with the host's clock)
    var simT: Double = 0
    /// the cracked ledges each of you has stood on (tileKey → seconds into the try)
    var touched: [Int: Double] = [:]
    /// what you've told the host you did (so it's shown before the host says so), and what the host had last time
    /// (so your person's finds play as they arrive)
    var sentStars = Set<Int>()
    var sentCoins = Set<Int>()
    var sentBumps = Set<Int>()
    var sentStomps = Set<Int>()
    var seenGot: [Int] = []
    var seenCoins: [Int] = []
    var seenBumped: [Int] = []
    var seenStomped: [Int] = []
    /// when (this screen's clock, in seconds) each block was bumped, each critter squashed, each spring bounced on
    var bumpAt: [Int: Double] = [:]
    var stompAt: [Int: Double] = [:]
    var springAt: [Int: Double] = [:]
    var pops: [PlatformArt.Pop] = []
    /// for the sounds: your middle in the doorway, the thread tight, the next note up the thread, footsteps, the
    /// water's warning, and whether it's started rising
    var inDoor = false
    var tight = false
    var reelN = 0
    var stepT: Double = 0
    var warnAt: Double = -100_000
    /// how close the water is, for the music (0 far off, 1 at your heels)
    var heat = 0.0
    var rising = false
    /// both at the door: when (this screen's clock), and where the two of you were
    var clearAt: Double = -1
    var clearFrom: (me: (x: Double, y: Double), them: (x: Double, y: Double)) = (me: (x: 0, y: 0), them: (x: 0, y: 0))
    var shut = false


    func pop(_ k: PlatformArt.Pop.Kind, x: Double, y: Double, at: Double) {
        pops.append(PlatformArt.Pop(k, x: x, y: y, at: at))
        if pops.count > 24 { pops.removeFirst(pops.count - 24) }
    }
}

private struct TiedBoard: View {
    /// on FaceTime: the line along the top stops short of its window (CallWatch.swift)
    @Environment(\.callSlot) private var call
    let place: PlaceModel
    let session: LiveSession<Tied>
    let now: Double
    let start: TiedStart
    @State private var memory = TiedMemory()

    private var me: Side { place.mySeat }
    /// the painter's clock, in seconds
    private var clock: Double { now / 1000 }

    var body: some View {
        let s = session.state
        let partner = place.theirName
        let f = s?.here ?? Tied.floor(start.floor())
        LiveFrame(place: place, session: session, title: "Tied",
                  points: ["Run with your left thumb, jump with your right.", "You’re tied by a red thread: if one of you slips, the other holds on.",
                           "Ten floors, and something to bring home from every one."],
                  playing: playing(s, f, partner), now: now,
                  outcome: { r in outcome(r, s) },
                  coop: { side in note(side, s, f) },
                  fullBleed: true, setup: AnyView(VStack(spacing: 10) { KeepsakeShelf(start: start); RunPicker() }), heat: memory.heat) {
            GeometryReader { g in
                let top = Swift.max(CallSize.screenTop, 44)
                let bottom = Swift.max(CallSize.screenBottom, 12)
                ZStack(alignment: .top) {
                    tower(s, f, size: g.size, padBottom: bottom + 104)
                    hud(s, f, partner)
                        .padding(.top, top + 54)
                        .padding(.trailing, call.map { $0.width + 4 } ?? 0)
                        .padding(.horizontal, 12)
                    if let s, s.phase == "clear", now - memory.clearAt > 1100 { cleared(s).frame(maxHeight: .infinity) }
                    controls(live: session.stage(now: now) == .play && s?.phase == "climb")
                        .padding(.horizontal, 18)
                        .padding(.bottom, bottom + 8)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .frame(width: g.size.width, height: g.size.height)
            }
        }
        .onChange(of: now) { _, t in advance(t) }
    }

    /* ---------- what's said ---------- */

    /// the status line (before the game, and in the result)
    private func playing(_ s: Tied.State?, _ f: Tied.Floor, _ partner: String) -> Text {
        say(("Floor \(f.index + 1) of \(Tied.floorCount) · \(f.name). ", true), (hint(s, f, partner) ?? f.line, false))
    }

    /// a line over the tower, when there's something to say
    private func hint(_ s: Tied.State?, _ f: Tied.Floor, _ partner: String) -> String? {
        let mem = memory
        guard let s, s.phase == "climb" else { return nil }
        if now - mem.hurtAt < 1500 { return mem.splashed ? "Splash! Back to the start of the floor." : mem.ouch }
        let gap = Tied.tideAt(f, mem.simT) - (mem.me.y + Tied.ch)
        if mem.rising && gap < 40 { return "The water’s right behind you! Climb!" }
        if let them = s.at[me.other], them.tries == s.tries {
            if Platform.hanging(mem.me, them.other, rope: Tied.rope) { return "Hanging from the thread: tap jump to climb up it." }
            let mine = Tied.Other(x: mem.me.x, y: mem.me.y, g: mem.me.g)
            let theirs = Tied.Climber(x: them.x, y: them.y, vx: them.vx, vy: them.vy, g: them.g, f: them.f)
            if Platform.hanging(theirs, mine, rope: Tied.rope) { return "Hold on! \(partner)’s hanging from the thread. Walk away from the edge." }
            if Tied.inDoor(f, them) && !mem.inDoor { return "\(partner)’s at the door. Come on up!" }
            if !f.level.plates.isEmpty && f.dark == false && session.hostTime(now) - s.tryAt > 6000 && !Platform.gatesOpen(f.level, mine, them.other) && mem.simT < 25 {
                return "Stand on a gold plate to open the gate."
            }
        }
        if Platform.deckUnder(f.level, Tied.Other(x: mem.me.x, y: mem.me.y, g: mem.me.g)) != nil, mem.me.fuse <= 0 { return "Get \(partner) onto the rocket with you!" }
        // the floor's own line for the first few seconds, then quiet
        if session.hostTime(now) - s.tryAt < 5000 { return f.line }
        return nil
    }

    private func outcome(_ r: LiveResult, _ s: Tied.State?) -> Text {
        if s?.phase == "locked" {
            return say(("Well climbed!", true), (" You \(r.line). Floors \(Tied.freeFloors + 1) to \(Tied.floorCount) come with Soultied Plus.", false))
        }
        let more = place.plusOpen ? "" : PlusRules.moreLine(.tied).map { " " + $0 } ?? ""
        if s?.phase == "top" { return say((s.map { $0.levels < 2 } ?? false ? "The top of the tower!" : "All ten keepsakes!", true), (" You \(r.line).\(more)", false)) }
        return say(("Rest stop.", true), (" You \(r.line). Next time you’ll carry on from there.\(more)", false))
    }

    private func note(_ side: Side, _ s: Tied.State?, _ f: Tied.Floor) -> String {
        guard let s else { return "" }
        if s.phase != "climb" { return "floor \(s.reached)" }
        let p: Tied.Pos? = side == me ? Tied.Pos(memory.me, tries: s.tries) : s.at[side]
        guard let p, p.tries == s.tries else { return "climbing" }
        if Tied.inDoor(f, p) { return "at the door" }
        return p.g ? "climbing" : "in the air"
    }

    /* ---------- over the tower ---------- */

    static let starGlyph = Glyph([".....k.....", "....kyk....", "...kyyyk...", "kkkkyyykkkk", "kyyyyyyyyyk", ".kyyyyyyyk.", "..kyyyyyk..", "..kyykyyk..", ".kyyk.kyyk.", ".kkk...kkk."], ["k": "#5e3606", "y": "#ffd23c"])
    static let starDim = Glyph([".....k.....", "....k.k....", "...k...k...", "kkkk...kkkk", "k.........k", ".k.......k.", "..k.....k..", "..k..k..k..", ".k..k.k..k.", ".kkk...kkk."], ["k": "#ffffff"])
    static let coinGlyph = Glyph(["..kkkk..", ".kyyyyk.", "kyywyyyk", "kywyyyyk", "kyyyyyok", "kyyyyyok", ".kyyook.", "..kkkk.."], ["k": "#5e3606", "y": "#f6be2e", "w": "#fff09a", "o": "#c07a10"])

    /// the floor, the stars found and the coins, and a line when there's something to say
    private func hud(_ s: Tied.State?, _ f: Tied.Floor, _ partner: String) -> some View {
        VStack(spacing: 8) {
            HudRow {
                Text("\(f.index + 1) · \(f.name)")
                    .font(.px(14, 700))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(Capsule().fill(Color.black.opacity(0.42)))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
            } trailing: {
                HStack(spacing: 4) {
                    ForEach(0..<f.level.stars.count, id: \.self) { i in
                        GlyphView(glyph: (s?.got.contains(i) ?? false) || memory.sentStars.contains(i) ? Self.starGlyph : Self.starDim, scale: 1.6)
                            .opacity((s?.got.contains(i) ?? false) || memory.sentStars.contains(i) ? 1 : 0.55)
                    }
                    GlyphView(glyph: Self.coinGlyph, scale: 2).padding(.leading, 6)
                    Text("\(Swift.max(s?.coinCount ?? 0, 0))")
                        .font(.px(15, 700))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                }
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(Capsule().fill(Color.black.opacity(0.42)))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(s?.got.count ?? 0) of \(f.level.stars.count) stars, \(s?.coinCount ?? 0) coins")
            }
            if let h = hint(s, f, partner) {
                Text(h)
                    .font(.px(13, 600))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.42)))
                    .frame(maxWidth: 320)
                    .transition(.asymmetric(insertion: .opacity, removal: .identity))
                    .id(h)
            }
        }
        .animation(.easeOut(duration: 0.2), value: hint(s, f, partner))
    }

    /// both at the door: on to the next floor (or stop here)
    private func cleared(_ s: Tied.State) -> some View {
        let hostNow = session.hostTime(now)
        let secs = Swift.max(0, Int(((Tied.clearMs - (hostNow - s.phaseAt)) / 1000).rounded(.up)))
        let lastFree = s.floor + 1 >= Tied.freeFloors && !s.plus
        let found = s.got.count
        return VStack(spacing: 10) {
            Text("Floor \(s.floor + 1) done!").font(.px(24, 700)).foregroundStyle(Color.inkSoft)
            if s.here.keepsake != .none {
                VStack(spacing: 6) {
                    KeepsakeView(keepsake: s.here.keepsake, scale: 5)
                    Text("You’re bringing home \(s.here.keepsake.name).").font(.px(15, 600)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center)
                }
                .padding(.vertical, 4)
            }
            HStack(spacing: 10) {
                if found > 0 {
                    HStack(spacing: 3) {
                        ForEach(0..<found, id: \.self) { _ in GlyphView(glyph: Self.starGlyph, scale: 1.6) }
                    }
                    Text("\(found) of \(s.here.level.stars.count)").font(.px(15, 700)).foregroundStyle(Color(hex: "#b8892f"))
                }
                if s.coinCount > 0 {
                    GlyphView(glyph: Self.coinGlyph, scale: 2)
                    Text("\(s.coinCount)").font(.px(15, 700)).foregroundStyle(Color(hex: "#b8892f"))
                }
            }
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
        HStack(alignment: .bottom, spacing: 14) {
            RunControl(dim: !live) { memory.dir = $0 }
            Spacer(minLength: 8)
            GamePad(glyph: GamePad.up, label: "Jump", size: 88, dim: !live) { down in if down { memory.jump = true } }
                .padding(.bottom, 10)
        }
    }

    /* ---------- a frame of the game ---------- */

    private func advance(_ t: Double) {
        let mem = memory
        let dt = Swift.max(0, Swift.min(0.1, (t - mem.at) / 1000))
        mem.at = t
        guard let s = session.state else { return }
        Probe.climber(x: mem.me.x, y: mem.me.y, dir: mem.dir, live: session.stage(now: t) == .play && s.phase == "climb", floor: s.floor)
        let f = s.here
        let L = f.level
        let ck = t / 1000
        // seconds into this try, by the host's clock (the water and the moving ledges go by it)
        var clock = (session.hostTime(t) - s.tryAt) / 1000
        // (the screenshots: the water held a little way below where you start, in view)
        if Launch.tiedShot && Tied.floods(f) {
            let base = Double(f.height) * Tied.tile + Tied.tideBelow
            clock = Swift.min(clock, f.tide.wait + (base - (shotStart(f).y + Tied.ch + 64)) / f.tide.speed)
        }
        if mem.floor != s.floor {
            mem.cam = .nan
            mem.sentStars = []
            mem.sentCoins = []
            mem.sentBumps = []
            mem.seenGot = s.got
            mem.seenCoins = s.coins
            mem.seenBumped = s.bumped
            mem.bumpAt = [:]
            mem.pops = []
        }
        if mem.floor != s.floor || mem.tries != s.tries {
            mem.floor = s.floor
            mem.tries = s.tries
            mem.me = Launch.tiedShot ? shotStart(f) : Tied.spawn(f, me)
            mem.acc = 0
            mem.waiting = false
            mem.shown = nil
            mem.simT = clock
            mem.touched = [:]
            mem.sentStomps = []
            mem.seenStomped = s.stomped
            mem.stompAt = [:]
            mem.springAt = [:]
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
            mem.pop(.sparkle, x: (f.door.x0 + f.door.x1) / 2, y: (f.door.y0 + f.door.y1) / 2, at: ck)
        }
        theirFinds(s, L, ck)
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
            if p.g { touch(L, x: p.x, y: p.y) }
        }
        guard session.stage(now: t) == .play, s.phase == "climb", !mem.waiting else {
            mem.acc = 0
            // (a jump from before doesn't count; a thumb still on an arrow does)
            if s.phase != "climb" {
                mem.jump = false
            }
            return
        }
        // the water starts to rise
        if Tied.floods(f) && !mem.rising && clock >= f.tide.wait {
            mem.rising = true
            Chiptune.shared.game(.rise)
        }
        let other = them?.other
        mem.acc += dt
        // (kept in time with the host: a phone that fell behind catches up, one ahead waits)
        if abs(mem.simT + mem.acc - clock) > 0.25 { mem.simT = clock - mem.acc }
        let stomped = Set(s.stomped).union(mem.sentStomps)
        var steps = 0
        while mem.acc >= Tied.step && steps < 24 {
            mem.simT += Tied.step
            let before = mem.me
            let open = Platform.gatesOpen(L, Tied.Other(x: mem.me.x, y: mem.me.y, g: mem.me.g), other)
            let env = Tied.env(f, mem.simT, gone: Platform.crumbled(mem.touched, mem.simT), stomped: stomped.union(mem.sentStomps))
            // (-reel: the first floor climbs itself, step for step, for the clips GitHub records)
            let reel = s.levels < 2 ? TiedReel.run(f.index, me) : nil
            let input = reel.map { TiedReel.input($0, Int((mem.simT / Tied.step).rounded()) - 1) } ?? Tied.Input(dir: mem.dir, jump: mem.jump)
            let o = Tied.stepClimber(f, mem.me, input, reel == nil ? other : nil, open: open, env: env)
            mem.jump = false
            mem.me = o.c
            mem.acc -= Tied.step
            steps += 1
            mem.walk += abs(o.c.vx) * Tied.step
            sounds(o, other, before: before, L: L, ck: ck)
            for k in o.stand where crackable(k) {
                mem.touched[k] = mem.simT
                Chiptune.shared.game(.crackle)
            }
            found(o, s, L, ck)
            if o.hurt {
                mem.waiting = true
                mem.hurtAt = t
                mem.splashed = o.under
                if o.under {
                    mem.pop(.splash, x: o.c.x + Tied.cw / 2, y: Tied.tideAt(f, mem.simT), at: ck)
                    Chiptune.shared.game(.splash)
                } else {
                    mem.pop(.puff, x: o.c.x + Tied.cw / 2, y: o.c.y + Tied.ch / 2, at: ck)
                    mem.ouch = ouch(L, mem.simT)
                    Chiptune.shared.game(.ouch)
                }
                mem.me = Tied.spawn(f, me)
                Haptics.soft()
                session.act(.fall(tries: s.tries))
                return
            }
        }
        if mem.acc > Tied.step * 4 { mem.acc = 0 }
        weather(L, mem.simT)
        mem.heat = mem.rising ? max(0, min(1, 1.3 - (Tied.tideAt(f, mem.simT) - (mem.me.y + Tied.ch)) / 90)) : 0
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

    /// what your climber found this step: a star, a coin, a block bumped, a critter squashed
    private func found(_ o: Tied.StepOut, _ s: Tied.State, _ L: Platform.Level, _ ck: Double) {
        let mem = memory
        if o.star >= 0 && !s.got.contains(o.star) && !mem.sentStars.contains(o.star) {
            mem.sentStars.insert(o.star)
            session.act(.star(o.star, tries: s.tries))
            let it = L.stars[o.star]
            mem.pop(.star, x: Double(it.c) * Tied.tile + 4, y: Double(it.r) * Tied.tile + 4, at: ck)
            Chiptune.shared.game(.star)
            Haptics.tap()
        }
        if o.coin >= 0 && !s.coins.contains(o.coin) && !mem.sentCoins.contains(o.coin) {
            mem.sentCoins.insert(o.coin)
            session.act(.coin(o.coin, tries: s.tries))
            let it = L.coins[o.coin]
            mem.pop(.coin, x: Double(it.c) * Tied.tile + 4, y: Double(it.r) * Tied.tile + 4, at: ck)
            Chiptune.shared.game(.coin)
        }
        if o.bump >= 0 {
            let c = o.bump % 64, r = o.bump / 64
            let t = L.at(c, r)
            Chiptune.shared.game(.bonk)
            Haptics.tap()
            if (t == Platform.coinBlock || t == Platform.starBlock) && !s.bumped.contains(o.bump) && !mem.sentBumps.contains(o.bump) {
                mem.sentBumps.insert(o.bump)
                mem.bumpAt[o.bump] = ck
                session.act(.bump(o.bump, tries: s.tries))
                blockPop(t, c: c, r: r, ck: ck)
                if let i = L.coins.firstIndex(where: { $0.block == o.bump }) { mem.sentCoins.insert(i) }
                if let i = L.stars.firstIndex(where: { $0.block == o.bump }) { mem.sentStars.insert(i) }
            }
        }
        if o.stomp >= 0 && !s.stomped.contains(o.stomp) && !mem.sentStomps.contains(o.stomp) {
            mem.sentStomps.insert(o.stomp)
            mem.stompAt[o.stomp] = ck
            session.act(.stomp(o.stomp, tries: s.tries))
            let k = Platform.critterAt(L.critters[o.stomp], mem.simT)
            mem.pop(.puff, x: k.x + Platform.kw / 2, y: k.y + Platform.kh / 2, at: ck)
            Chiptune.shared.game(.stomp)
            Haptics.tap()
        }
    }

    /// what comes out of a block, bumped
    private func blockPop(_ t: UInt8, c: Int, r: Int, ck: Double) {
        let x = Double(c) * Tied.tile + 4, y = Double(r) * Tied.tile - 2
        if t == Platform.starBlock {
            memory.pop(.star, x: x, y: y - 8, at: ck)
            Chiptune.shared.game(.sprout)
            Chiptune.shared.game(.star)
        } else {
            memory.pop(.coin, x: x, y: y, at: ck)
            Chiptune.shared.game(.coin)
        }
    }

    /// your person's finds, as the host's game tells of them
    private func theirFinds(_ s: Tied.State, _ L: Platform.Level, _ ck: Double) {
        let mem = memory
        for k in s.bumped where !mem.seenBumped.contains(k) && !mem.sentBumps.contains(k) {
            mem.bumpAt[k] = ck
            let c = k % 64, r = k / 64
            blockPop(L.at(c, r), c: c, r: r, ck: ck)
            Chiptune.shared.game(.bonk)
        }
        for i in s.coins where !mem.seenCoins.contains(i) && !mem.sentCoins.contains(i) && i < L.coins.count && L.coins[i].block < 0 {
            let it = L.coins[i]
            mem.pop(.coin, x: Double(it.c) * Tied.tile + 4, y: Double(it.r) * Tied.tile + 4, at: ck)
            Chiptune.shared.game(.theirCoin)
        }
        for i in s.got where !mem.seenGot.contains(i) && !mem.sentStars.contains(i) && i < L.stars.count && L.stars[i].block < 0 {
            let it = L.stars[i]
            mem.pop(.star, x: Double(it.c) * Tied.tile + 4, y: Double(it.r) * Tied.tile + 4, at: ck)
            Chiptune.shared.game(.star)
        }
        for i in s.stomped where !mem.seenStomped.contains(i) && !mem.sentStomps.contains(i) && i < L.critters.count {
            mem.stompAt[i] = ck
            let k = Platform.critterAt(L.critters[i], mem.simT)
            mem.pop(.puff, x: k.x + Platform.kw / 2, y: k.y + Platform.kh / 2, at: ck)
            Chiptune.shared.game(.stomp)
        }
        mem.seenBumped = s.bumped
        mem.seenCoins = s.coins
        mem.seenGot = s.got
        mem.seenStomped = s.stomped
    }

    /// for the screenshots: standing on the fixed ledge nearest two-thirds of the way up
    private func shotStart(_ f: Tied.Floor) -> Tied.Climber {
        let L = f.level
        let want = f.height * 2 / 3
        var best: (c: Int, r: Int)?
        for r in 2..<f.height {
            for c in 0..<(L.cols - 1) where L.at(c, r) == Platform.ledge && L.at(c, r - 1) == Platform.air && L.at(c, r - 2) == Platform.air {
                if best == nil || abs(r - want) < abs(best!.r - want) { best = (c, r) }
            }
        }
        guard let b = best else { return Tied.spawn(f, me) }
        return Tied.Climber(x: Double(b.c) * Tied.tile + 1, y: Double(b.r) * Tied.tile - Tied.ch, f: me == .a ? 1 : -1)
    }

    /// whether a cracked ledge can start to go (it's not going already)
    private func crackable(_ k: Int) -> Bool {
        guard let at = memory.touched[k] else { return true }
        return memory.simT - at >= Platform.crumbleAfter + Platform.crumbleBack
    }

    /// your person standing on cracked ledges: they start to go on this screen too
    private func touch(_ L: Platform.Level, x: Double, y: Double) {
        let row = Int(((y + Tied.ch + 0.5) / Tied.tile).rounded(.down))
        let c0 = Int((x / Tied.tile).rounded(.down)), c1 = Int(((x + Tied.cw - 0.01) / Tied.tile).rounded(.down))
        guard c0 <= c1 else { return }
        for c in c0...c1 where L.at(c, row) == Platform.crumble {
            let k = Platform.tileKey(c, row)
            if crackable(k) { memory.touched[k] = memory.simT }
        }
    }

    /// what got you
    private func ouch(_ L: Platform.Level, _ t: Double) -> String {
        guard let z = L.hazards.first(where: { $0.at(t) != nil }) else { return "Ouch! Back to the start of the floor." }
        switch z.kind {
        case .paw: return "Batted off the shelf! Back to the start."
        case .meteor: return "Bonked by a rock! Back to the start."
        case .bolt: return "Zapped! Watch for the light. Back to the start."
        case .pot, .bird, .dart: return "Ouch! Back to the start of the floor."
        }
    }

    /// the gusts, the steam, and whatever's about to swoop in: you hear them coming, when they're near
    private func weather(_ L: Platform.Level, _ t: Double) {
        let mem = memory
        func near(_ y: Double) -> Bool { abs(y - mem.me.y) < 90 }
        for (i, z) in L.hazards.enumerated() where near(z.y1) {
            if z.warning(t) != nil { if mem.heard.insert(i * 2).inserted { Chiptune.shared.game(.warn) } } else { mem.heard.remove(i * 2) }
            if z.at(t) != nil { if mem.heard.insert(i * 2 + 1).inserted { Chiptune.shared.game(.whoosh) } } else { mem.heard.remove(i * 2 + 1) }
        }
        for (i, z) in L.zones.enumerated() where z.on < z.period && near(Double(z.r + z.h / 2) * Tied.tile) {
            if z.power(t) > 0 { if mem.heard.insert(1000 + i).inserted { Chiptune.shared.game(.gust) } } else { mem.heard.remove(1000 + i) }
        }
        if mem.me.fuse > 0, t - mem.fizz > 0.09 || t < mem.fizz { mem.fizz = t; Chiptune.shared.game(.crackle) }
    }

    /// what a step sounds like (and the little puffs that go with it)
    private func sounds(_ o: Tied.StepOut, _ other: Tied.Other?, before: Tied.Climber, L: Platform.Level, ck: Double) {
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
            if o.head { Chiptune.shared.game(.boop) } else { mem.pop(.dust, x: o.c.x + Tied.cw / 2, y: o.c.y + Tied.ch, at: ck) }
        }
        if o.launched {
            Chiptune.shared.game(.rocket)
            Haptics.success()
            for i in 0..<5 { mem.pop(.puff, x: o.c.x + Double(i * 6) - 9, y: o.c.y + Tied.ch, at: ck + Double(i) * 0.03) }
        }
        if o.c.fly > 0, Int(o.c.fly / Tied.step) % 9 == 0 { mem.pop(.sparkle, x: o.c.x + Tied.cw / 2, y: o.c.y + Tied.ch + 3, at: ck) }
        if o.sprang {
            Chiptune.shared.game(.boing)
            Haptics.tap()
            // the spring you were standing on squashes
            let feet = Int(((before.y + Tied.ch + 0.5) / Tied.tile).rounded(.down))
            let c0 = Int((before.x / Tied.tile).rounded(.down)), c1 = Int(((before.x + Tied.cw - 0.01) / Tied.tile).rounded(.down))
            search: for r in (feet - 1)...(feet + 1) {
                for c in c0...Swift.max(c0, c1) where L.at(c, r) == Platform.spring {
                    mem.springAt[Platform.tileKey(c, r)] = ck
                    break search
                }
            }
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
        let tight = other.map { Platform.thread(o.c.x, o.c.y, $0, len: Tied.rope - o.c.reel).excess > 1 && (!o.c.g || !$0.g) } ?? false
        if tight && !mem.tight {
            Chiptune.shared.game(.twang)
            Haptics.soft()
        }
        mem.tight = tight
    }

    /// the tower, edge to edge: a level of tiles twelve wide, scaled to the screen's width
    private func tower(_ s: Tied.State?, _ f: Tied.Floor, size: CGSize, padBottom: CGFloat) -> some View {
        let W = CGFloat(f.level.cols * PlatformArt.T)
        let scale = Swift.max(1, size.width / W)
        let viewH = Swift.max(120, Int((size.height / scale).rounded(.up)))
        // (the pads cover the bottom of the screen: the camera keeps you above them)
        let padUnits = Double(padBottom / scale) / Double(PlatformArt.S)
        let image = picture(s, f, viewH: viewH, padUnits: padUnits)
        return Group {
            if let image { Image(decorative: image, scale: 1).resizable().interpolation(.none) } else { Color(hex: "#241a17") }
        }
        .frame(width: size.width, height: CGFloat(viewH) * scale)
        .frame(width: size.width, height: size.height, alignment: .top)
        .clipped()
        .accessibilityLabel(Tied.floods(f) ? "The tower. You and \(place.theirName), tied together by a red thread, with the water rising below." : "The tower. You and \(place.theirName), tied together by a red thread.")
    }

    private func picture(_ s: Tied.State?, _ f: Tied.Floor, viewH: Int, padUnits: Double) -> CGImage? {
        let mem = memory
        let L = f.level
        let t = mem.simT
        let ck = clock
        let fresh = s == nil || mem.floor != f.index
        var my = fresh ? Tied.spawn(f, me) : mem.me
        let theirSpawn = Tied.spawn(f, me.other)
        let them = s.flatMap { st in st.at[me.other].flatMap { $0.tries == st.tries ? $0 : nil } }
        var their = mem.shown.map { (x: $0.x, y: $0.y) } ?? (x: theirSpawn.x, y: theirSpawn.y)
        // (on a moving ledge: on it, not where it was when they said so)
        their.y = Platform.riding(L, x: their.x, y: their.y, g: them?.g ?? false, t: t)
        // going in through the door: the two of you walk to the middle of it, then the door shuts
        let clearing = mem.clearAt >= 0 && s.map { $0.phase != "climb" } == true
        let walkIn = clearing ? Swift.min(1, (now - mem.clearAt) / 650) : 0
        if clearing {
            let dx = (f.door.x0 + f.door.x1) / 2 - Tied.cw / 2, dy = f.door.y1 - Tied.ch
            my.x = mem.clearFrom.me.x + (dx - 2 - mem.clearFrom.me.x) * walkIn
            my.y = mem.clearFrom.me.y + (dy - mem.clearFrom.me.y) * walkIn
            my.g = true
            their = (x: mem.clearFrom.them.x + (dx + 2 - mem.clearFrom.them.x) * walkIn, y: mem.clearFrom.them.y + (dy - mem.clearFrom.them.y) * walkIn)
        }
        // the camera: a little above you, leaning towards your person (and the water in sight when it's close)
        let viewU = Double(viewH) / Double(PlatformArt.S)
        let tide = Tied.tideAt(f, t)
        var want = (my.y * 0.7 + their.y * 0.3) - (viewU - padUnits) * 0.55
        if Tied.floods(f) && tide - my.y < viewU * 0.6 { want = Swift.max(want, tide - (viewU - padUnits) * 0.95) }
        let maxTop = Swift.max(0, Double(f.height) * Tied.tile - viewU + padUnits)
        let target = Swift.max(0, Swift.min(maxTop, want))
        if mem.cam.isNaN { mem.cam = target } else { mem.cam += (target - mem.cam) * 0.12 }
        var fr = PlatformArt.Frame(level: L, theme: PlatformArt.theme(f), top: mem.cam, height: viewH, t: t, clock: ck)
        fr.touched = mem.touched
        if let s {
            for k in s.bumped { fr.bumped[k] = mem.bumpAt[k] ?? -1 }
            fr.coinsTaken = Set(s.coins)
            fr.starsTaken = Set(s.got)
            for i in s.stomped { fr.stomped[i] = mem.stompAt[i] ?? -10 }
        }
        for k in mem.sentBumps { fr.bumped[k] = mem.bumpAt[k] ?? -1 }
        fr.coinsTaken.formUnion(mem.sentCoins)
        fr.starsTaken.formUnion(mem.sentStars)
        for i in mem.sentStomps { fr.stomped[i] = mem.stompAt[i] ?? -10 }
        fr.springs = mem.springAt
        // the plates and gates, as they are now
        let mine = Tied.Other(x: my.x, y: my.y, g: my.g)
        let open = Platform.gatesOpen(L, mine, them?.other)
        for (i, p) in L.plates.enumerated() {
            func on(_ o: Tied.Other) -> Bool { Platform.onPlate(L, o) && Int(((o.x + Tied.cw / 2) / Tied.tile).rounded(.down)) == p.c }
            if on(mine) || (them.map { on($0.other) } ?? false) { fr.plates.insert(i) }
        }
        fr.gates = open ? 1 : 0
        // the door: open while you go in, shut behind you; standing open while one of you waits in it
        if clearing {
            fr.door = now - mem.clearAt < 750 ? 1 : 0
        } else if let st = s, st.phase == "climb", mem.inDoor || (them.map { Tied.inDoor(f, $0) } ?? false) {
            fr.door = 0.6
        }
        fr.water = Tied.floods(f) ? tide : nil
        fr.rope = Tied.rope
        fr.fuse = Swift.min(1, my.fuse / Platform.fuse)
        fr.keepsake = clearing ? .none : f.keepsake
        if f.dark {
            mem.lit += ((open ? 1 : 0) - mem.lit) * 0.12
            fr.lit = clearing ? 1 : mem.lit
        }
        // the two of you (gone through the door once it shuts); you blink after a fall
        let inside = clearing && now - mem.clearAt > 700
        let myLook = place.seatLook(me) ?? (me == .a ? Wardrobe.defaultA : Wardrobe.defaultB)
        let theirLook = place.seatLook(me.other) ?? (me == .a ? Wardrobe.defaultB : Wardrobe.defaultA)
        let theirBody = Tied.Climber(x: their.x, y: their.y, vx: them?.vx ?? 0, vy: them?.vy ?? 0, g: clearing ? true : them?.g ?? true, f: them?.f ?? theirSpawn.f)
        var mine2 = PlatformArt.Runner(look: myLook, x: my.x, y: my.y, vx: clearing ? 30 : my.vx, vy: my.vy, g: my.g, f: my.f, walk: clearing ? now / 40 : mem.walk)
        mine2.hanging = !my.g && them != nil && Platform.hanging(my, them!.other, rope: Tied.rope)
        mine2.hidden = inside || (now - mem.hurtAt < 600 && Int(now / 90) % 2 == 1)
        var theirs2 = PlatformArt.Runner(look: theirLook, x: their.x, y: their.y, vx: clearing ? 30 : theirBody.vx, vy: theirBody.vy, g: theirBody.g, f: theirBody.f, walk: clearing ? now / 40 : mem.theirWalk)
        theirs2.hanging = !theirBody.g && Platform.hanging(theirBody, mine, rope: Tied.rope)
        theirs2.hidden = inside
        fr.runners = [mine2, theirs2]
        mem.pops.removeAll { ck - $0.at > $0.life + 0.1 }
        fr.pops = mem.pops
        return Pixels.image(mem.painter.paint(fr))
    }
}

/* ---------- a round pad you hold (the climbing games share it) ---------- */

struct GamePad: View {
    let glyph: Glyph
    let label: String
    var size: CGFloat = 68
    /// the game's own look (Trap Swap's candy factory, Trust Fall's temple)
    var chrome: GameChrome = .classic
    /// a word under it ("Turn", "Drop"), for the ones that aren't obvious from their arrow
    var caption: String?
    /// greyed (only its face: see RunPads)
    var dim = false
    let on: (Bool) -> Void
    @State private var down = false

    init(glyph: Glyph, label: String, size: CGFloat = 68, chrome: GameChrome = .classic, caption: String? = nil, dim: Bool = false, on: @escaping (Bool) -> Void) {
        self.glyph = glyph
        self.label = label
        self.size = size
        self.chrome = chrome
        self.caption = caption
        self.dim = dim
        self.on = on
    }

    static let left = Glyph(["...k", "..kk", ".kkk", "kkkk", ".kkk", "..kk", "...k"], ["k": "#fbf6ec"])
    static let right = Glyph(["k...", "kk..", "kkk.", "kkkk", "kkk.", "kk..", "k..."], ["k": "#fbf6ec"])
    static let up = Glyph(["...k...", "..kkk..", ".kkkkk.", "kkkkkkk"], ["k": "#fbf6ec"])
    static let leftInk = Glyph(["...k", "..kk", ".kkk", "kkkk", ".kkk", "..kk", "...k"], ["k": "#5a3a2e"])
    static let rightInk = Glyph(["k...", "kk..", "kkk.", "kkkk", "kkk.", "kk..", "k..."], ["k": "#5a3a2e"])
    static let upInk = Glyph(["...k...", "..kkk..", ".kkkkk.", "kkkkkkk"], ["k": "#5a3a2e"])
    static let down = Glyph(["kkkkkkk", ".kkkkk.", "..kkk..", "...k..."], ["k": "#fbf6ec"])
    static let downInk = Glyph(["kkkkkkk", ".kkkkk.", "..kkk..", "...k..."], ["k": "#5a3a2e"])

    var body: some View {
        VStack(spacing: 4) {
            pad
            if let caption {
                Text(caption).font(.px(11, 700)).foregroundStyle(chrome.text).shadow(color: .black.opacity(chrome == .classic ? 0.5 : 0), radius: 0, x: 1, y: 1)
                    .opacity(dim ? 0.45 : 1)
                    .accessibilityHidden(true)
            }
        }
    }

    private var pad: some View {
        PadFace(glyph: glyph, size: size, chrome: chrome, down: down)
            .opacity(dim ? 0.45 : 1)
            .overlay {
                TouchZone(onChange: { at in
                    guard down == at.isEmpty else { return }
                    down = !at.isEmpty
                    if down { Haptics.tap() }
                    on(down)
                })
                // (a thumb that lands a little outside still counts)
                .padding(-6)
            }
            .accessibilityElement()
            .accessibilityAction {
                on(true)
                on(false)
            }
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
    }
}

/// four ways in one cross, the way a game controller has it: up on top, down underneath, left and right either
/// side. Press a way, or slide your thumb round to another without lifting it. Ways are numbered as Midnight Snack
/// has them: 0 right, 1 down, 2 left, 3 up.
struct DPad: View {
    /// the whole cross, side to side
    var size: CGFloat = 176
    var chrome: GameChrome = .classic
    /// greyed (only its face: see RunPads)
    var dim = false
    /// labels for VoiceOver, by way
    var labels = ["Right", "Down", "Left", "Up"]
    let on: (_ way: Int) -> Void
    @State private var way: Int?

    var body: some View {
        let arm = size / 3
        ZStack {
            // the cross itself
            ZStack {
                RoundedRectangle(cornerRadius: arm * 0.3).frame(width: size, height: arm)
                RoundedRectangle(cornerRadius: arm * 0.3).frame(width: arm, height: size)
            }
            .foregroundStyle(chrome.pad(false))
            ZStack {
                RoundedRectangle(cornerRadius: arm * 0.3).strokeBorder(chrome.ring(false), lineWidth: 2.5).frame(width: size, height: arm)
                RoundedRectangle(cornerRadius: arm * 0.3).strokeBorder(chrome.ring(false), lineWidth: 2.5).frame(width: arm, height: size)
                // (the middle, without the lines crossing it)
                Rectangle().fill(chrome.pad(false)).frame(width: arm - 5, height: arm - 5)
            }
            // each way's arm: lit while it's pressed, its arrow
            ForEach(0..<4, id: \.self) { w in
                let o = offset(w, arm)
                RoundedRectangle(cornerRadius: arm * 0.25)
                    .fill(way == w ? chrome.pad(true) : Color.clear)
                    .overlay(RoundedRectangle(cornerRadius: arm * 0.25).strokeBorder(way == w ? chrome.ring(true) : Color.clear, lineWidth: 2.5))
                    .frame(width: arm - 4, height: arm - 4)
                    .overlay(GlyphView(glyph: chrome.glyph([GamePad.right, GamePad.down, GamePad.left, GamePad.up][w]), scale: 4))
                    .scaleEffect(way == w ? 0.92 : 1)
                    .offset(x: o.width, y: o.height)
                    .accessibilityElement()
                    .accessibilityLabel(labels[w])
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { on(w) }
            }
        }
        .frame(width: size, height: size)
        .animation(.easeOut(duration: 0.08), value: way)
        .opacity(dim ? 0.45 : 1)
        .overlay {
            TouchZone(onChange: { at in
                guard let p = at.last else {
                    way = nil
                    return
                }
                let dx = p.x - size / 2, dy = p.y - size / 2
                // (the very middle doesn't count: it's between the ways)
                guard dx * dx + dy * dy > (arm * 0.3) * (arm * 0.3) else { return }
                let w = abs(dx) > abs(dy) ? (dx > 0 ? 0 : 2) : (dy > 0 ? 1 : 3)
                if w != way {
                    way = w
                    Haptics.tap()
                    on(w)
                }
            })
        }
    }

    private func offset(_ w: Int, _ arm: CGFloat) -> CGSize {
        switch w {
        case 0: return CGSize(width: arm, height: 0)
        case 1: return CGSize(width: 0, height: arm)
        case 2: return CGSize(width: -arm, height: 0)
        default: return CGSize(width: 0, height: -arm)
        }
    }
}

/* ---------- the keepsakes ---------- */

/// something you've brought home from a floor (a shape in the dark, until you have)
struct KeepsakeView: View {
    let keepsake: Tied.Keepsake
    var scale: CGFloat = 2.4
    var have = true

    var body: some View {
        let k = PlatformArt.keepsake(keepsake)
        GlyphView(glyph: Glyph(rows: k.rows, pal: have ? k.pal : k.pal.mapValues { _ in RGB("#cdbfa8") }), scale: scale)
            .accessibilityLabel(have ? keepsake.name : "Not found yet")
    }
}

/// what you've brought back so far, on Tied's start screen; tap one to climb that floor again
private struct KeepsakeShelf: View {
    let start: TiedStart

    var body: some View {
        let on = start.floor() + 1, best = start.best
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Floor \(on): \(Tied.floor(on - 1).name)").font(.px(16, 700)).foregroundStyle(Color.inkSoft).lineLimit(1).minimumScaleFactor(0.8)
                Spacer()
                Text(best == 0 ? "10 keepsakes to find" : "\(Swift.min(best, 10)) of 10 brought home").font(.px(13, 700)).foregroundStyle(Color.muted)
            }
            ScrollViewReader { scroller in
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(1...Tied.floorCount, id: \.self) { n in
                            let open = start.isOpen(n)
                            Button {
                                Haptics.select()
                                start.picked = n
                            } label: {
                                ZStack(alignment: .topLeading) {
                                    KeepsakeView(keepsake: Tied.floor(n - 1).keepsake, scale: 3, have: n <= best).frame(width: 52, height: 50)
                                    Text("\(n)").font(.px(11, 700)).foregroundStyle(Color.muted).padding(3)
                                }
                                .background(n == on ? Color(hex: "#fff1dc") : open ? Color.paperHi : Color.paper2)
                                .overlay(Rectangle().strokeBorder(n == on ? Color.terracotta : Color.ink.opacity(open ? 0.8 : 0.3), lineWidth: n == on ? 3 : 2))
                            }
                            .buttonStyle(.press)
                            .disabled(!open)
                            .id(n)
                            .accessibilityLabel("Floor \(n), \(Tied.floor(n - 1).name). \(open ? "" : "Locked")")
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
