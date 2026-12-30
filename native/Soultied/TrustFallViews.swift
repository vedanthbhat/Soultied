import SwiftUI
import SoultiedCore

/*
 * Trust Fall on the iPhone: the two of you climb a course full of mean traps, together, and only one of you can see
 * them (the rules are in SoultiedCore's TrustFall.swift, the little platformer under it in Platform.swift, and the
 * look in PlatformArt). The seer sees every trap outlined in pink and taps a tile to flash a warning on their
 * person's screen; the other one has to listen. You take turns, a level each.
 *
 * It's the climbing games' screen: the course fills the screen, the level and the falls along the top, and round
 * pads at the bottom. Each phone runs its own runner a hundred and twenty steps a second and says where it is about
 * fifteen times a second. A trap your runner sets off (a ledge that was only painted on, one that drops away, a
 * block you hit your head on, spikes springing up, a ledge you couldn't see, the door that isn't) goes to the host,
 * and from then on it shows for you both. If either of you gets hurt, you both start the level again.
 */

struct TrustFallGameView: View {
    let place: PlaceModel
    /// where the next climb starts (asked when each one starts)
    private let start: TrustStart

    init(place: PlaceModel) {
        self.place = place
        start = TrustStart(place: place)
    }

    var body: some View {
        let s = start
        LiveHost(place: place, kind: .trustfall, rules: TrustFall(plus: place.allOf(.trustfall), demo: { place.isDemo || place.practising != nil }, from: { s.level() })) { session, now in
            TrustBoard(place: place, session: session, now: now, start: s)
        }
    }
}

/// how far the two of you have got: the last climb's level, or (if it was cut short) this phone's best
@Observable
final class TrustStart {
    let place: PlaceModel
    init(place: PlaceModel) { self.place = place }

    // (the ten rooms are new in 2.3: how far you got in the old levels doesn't count towards them)
    private var key: String { "soultied_trust_rooms_\(place.sid)" }
    var picked: Int?

    var best: Int { Swift.max(place.bests.trust, UserDefaults.standard.integer(forKey: key)) }

    func isOpen(_ n: Int) -> Bool { n <= best + 1 && (n <= TrustFall.freeLevels || place.allOf(.trustfall)) }

    func reached(_ n: Int) {
        picked = nil
        place.noteTrust(n)
        if n > UserDefaults.standard.integer(forKey: key) { UserDefaults.standard.set(n, forKey: key) }
    }

    /// the level to start on (-trustLevel 2 starts on the second, for the screenshots)
    func level() -> Int {
        if let n = Launch.trustLevel { return Swift.max(0, n - 1) }
        if let p = picked, isOpen(p) { return p - 1 }
        return TrustFall.nextFrom(best, plus: place.allOf(.trustfall))
    }
}

extension TrustFall {
    /// its own look, an old stone temple: mossy for levels 1–4, ember for 5–7, tide for 8–10
    static func theme(_ level: Int) -> PlatformArt.Theme { PlatformArt.trustTheme(level) }
}

/// what the course last showed, and your own runner: kept from one frame to the next
private final class TrustMemory {
    var level = -1
    var tries = -1
    var me = TrustFall.spawn(TrustFall.level(0), .a)
    var acc: Double = 0
    var at: Double = 0
    var sent: Double = 0
    /// which way your thumb says: -1, 0 or 1 (always what it's doing now: RunPads)
    var dir = 0
    var jump = false
    /// you got hurt: waiting for the host to start the level again
    var waiting = false
    var hurtAt: Double = -100_000
    var hurtWhy = ""
    var heard = Set<Int>()
    /// your person got hurt (the level started again without you falling)
    var theirFallAt: Double = -100_000
    var cam: Double = .nan
    /// your person as drawn (sliding to where they last said)
    var shown: (x: Double, y: Double)?
    var walk: Double = 0
    var theirWalk: Double = 0
    var phase = ""
    let painter = PlatformArt.Painter()
    /// seconds into this try, as your runner has stepped it (kept in time with the host's clock)
    var simT: Double = 0
    /// the ledges stood on this try (tileKey → seconds into the try): a drop-away one goes soon after
    var touched: [Int: Double] = [:]
    /// the traps you've told the host went off (shown before the host says so), and what the host had last time
    var sentReveals = Set<Int>()
    var seenRevealed = Set<Int>()
    /// the last trap to go off: which, and when (this screen's clock, in ms), for the line over the course
    var lastTrap: TrustFall.Kind?
    var lastTrapAt: Double = -100_000
    var lastTrapMine = false
    /// the seer's warnings: when this screen first showed each (tileKey → clock, in seconds), and the host's time
    /// for each (so a warning on the same tile again shows again)
    var pingAt: [Int: Double] = [:]
    var pingHost: [Int: Double] = [:]
    /// the loose coins picked up on this level (just for fun: this screen's)
    var coins = Set<Int>()
    var pops: [PlatformArt.Pop] = []
    var inDoor = false
    var stepT: Double = 0
    /// both at the door: when (this screen's clock), and where the two of you were
    var clearAt: Double = -1
    var clearFrom: (me: (x: Double, y: Double), them: (x: Double, y: Double)) = (me: (x: 0, y: 0), them: (x: 0, y: 0))
    var shut = false


    func pop(_ k: PlatformArt.Pop.Kind, x: Double, y: Double, at: Double) {
        pops.append(PlatformArt.Pop(k, x: x, y: y, at: at))
        if pops.count > 24 { pops.removeFirst(pops.count - 24) }
    }
}

private struct TrustBoard: View {
    /// on FaceTime: the line along the top stops short of its window (CallWatch.swift)
    @Environment(\.callSlot) private var call
    let place: PlaceModel
    let session: LiveSession<TrustFall>
    let now: Double
    let start: TrustStart
    @State private var memory = TrustMemory()

    private var me: Side { place.mySeat }
    /// the painter's clock, in seconds
    private var clock: Double { now / 1000 }

    var body: some View {
        let s = session.state
        let partner = place.theirName
        let L = s?.here ?? TrustFall.level(start.level())
        LiveFrame(place: place, session: session, title: "Trust Fall",
                  points: [TrustFall.seerOf(L.index) == me ? "You see the traps first (in pink). \(partner) can’t: talk them up." : "\(partner) sees the traps first. You can’t: listen!",
                           "The seer taps a tile to warn the other. You swap each level.",
                           "Ten rooms, and one of you is blind in every one. Best on a call."],
                  playing: playing(s, L, partner), now: now,
                  outcome: { r in outcome(r, s) },
                  coop: { side in note(side, s, L) },
                  fullBleed: true, setup: AnyView(VStack(spacing: 10) { RoomPicker(start: start); RunPicker() })) {
            GeometryReader { g in
                let top = Swift.max(CallSize.screenTop, 44)
                let bottom = Swift.max(CallSize.screenBottom, 12)
                ZStack(alignment: .top) {
                    course(s, L, size: g.size, padBottom: bottom + 104)
                    hud(s, L, partner)
                        .padding(.top, top + 54)
                        .padding(.trailing, call.map { $0.width + 4 } ?? 0)
                        .padding(.horizontal, 12)
                    if let s, s.phase == "clear", now - memory.clearAt > 1100 { cleared(s, partner).frame(maxHeight: .infinity) }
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

    private func playing(_ s: TrustFall.State?, _ L: TrustFall.Level, _ partner: String) -> Text {
        say(("Level \(L.index + 1) of \(TrustFall.levelCount) · \(L.name). ", true), (hint(s, L, partner) ?? L.line, false))
    }

    private func seer(_ s: TrustFall.State?, _ L: TrustFall.Level) -> Side { s?.seer ?? TrustFall.seerOf(L.index) }

    /// what a trap going off looks like, in a line
    static func line(_ k: TrustFall.Kind) -> String {
        switch k {
        case .hidden: return "A hidden block! It wasn’t there until someone’s head found it."
        case .fake: return "That ledge was only painted on!"
        case .drop: return "That ledge dropped away!"
        case .pop: return "Spikes, springing up out of nowhere!"
        case .invisible: return "There’s a ledge here you can’t see!"
        case .door: return "Not that door! It’s a fake."
        }
    }

    /// a line over the course, when there's something to say
    private func hint(_ s: TrustFall.State?, _ L: TrustFall.Level, _ partner: String) -> String? {
        let mem = memory
        guard let s, s.phase == "climb" else { return nil }
        if now - mem.hurtAt < 2000 { return mem.hurtWhy }
        if now - mem.theirFallAt < 2000 { return "\(partner) got caught! Back to the start, both of you." }
        if let k = mem.lastTrap, now - mem.lastTrapAt < 2200 { return Self.line(k) + (mem.lastTrapMine ? "" : " (\(partner) found it.)") }
        let iSee = seer(s, L) == me
        // a warning just in
        if !iSee, let fresh = mem.pingAt.values.max(), clock - fresh < 1.6 { return "\(partner) says: careful there!" }
        if let them = s.at[me.other], them.tries == s.tries {
            if TrustFall.inDoor(L, them) && !mem.inDoor { return "\(partner)’s at the door. Come on up!" }
            if mem.inDoor && !TrustFall.inDoor(L, them) { return "Wait at the door for \(partner)." }
        }
        // the level's own line, then who sees the traps, then quiet
        let since = session.hostTime(now) - s.tryAt
        if since < 4500 && s.falls == 0 { return L.line }
        if since < 9000 {
            return iSee ? "You can see the traps (in pink). Tap a tile to warn \(partner)." : "\(partner) can see the traps. Ask before you jump!"
        }
        return nil
    }

    private func outcome(_ r: LiveResult, _ s: TrustFall.State?) -> Text {
        if s?.phase == "top" { return say(("All the way up!", true), (" You \(r.line).", false)) }
        if s?.phase == "locked" {
            return say(("Nicely trusted!", true), (" You \(r.line). Levels \(TrustFall.freeLevels + 1) to \(TrustFall.levelCount) come with Soultied Plus.", false))
        }
        return say(("Rest stop.", true), (" You \(r.line). Next time you’ll carry on from there.", false))
    }

    private func note(_ side: Side, _ s: TrustFall.State?, _ L: TrustFall.Level) -> String {
        guard let s else { return "" }
        if s.phase != "climb" { return "level \(s.reached)" }
        let p: TrustFall.Pos? = side == me ? TrustFall.Pos(memory.me, tries: s.tries) : s.at[side]
        if let p, p.tries == s.tries, TrustFall.inDoor(L, p) { return "at the door" }
        return side == s.seer ? "sees the traps" : "trusting"
    }

    /* ---------- over the course ---------- */

    static let eyeGlyph = Glyph(["..kkkk..", ".kwwwwk.", "kwwppwwk", "kwpkkpwk", "kwwppwwk", ".kwwwwk.", "..kkkk.."], ["k": "#5a1f3c", "w": "#fbf6ec", "p": "#ff4fa3"])
    static let fallGlyph = Glyph(["..kk..", "..kk..", "..kk..", "kkkkkk", ".kkkk.", "..kk.."], ["k": "#d9488c"])
    /// Trust Fall's paper HUD and pads
    private let chrome = GameChrome.temple

    /// the level, the falls, who sees the traps, and a line when there's something to say
    private func hud(_ s: TrustFall.State?, _ L: TrustFall.Level, _ partner: String) -> some View {
        let iSee = seer(s, L) == me
        return VStack(spacing: 8) {
            HudRow {
                Text("\(L.index + 1) · \(L.name)")
                    .font(.px(14, 700))
                    .foregroundStyle(chrome.text)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(Capsule().fill(chrome.fill))
                    .overlay(Capsule().strokeBorder(chrome.stroke, lineWidth: 1))
            } trailing: {
                HStack(spacing: 6) {
                    GlyphView(glyph: Self.fallGlyph, scale: 2)
                    Text("\(s?.falls ?? 0)")
                        .font(.px(15, 700))
                        .foregroundStyle(chrome.text)
                        .monospacedDigit()
                }
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(Capsule().fill(chrome.fill))
                .overlay(Capsule().strokeBorder(chrome.stroke, lineWidth: 1))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(s?.falls ?? 0) falls on this level")
            }
            HStack(spacing: 6) {
                GlyphView(glyph: Self.eyeGlyph, scale: 2)
                Text(iSee ? "You see the traps · tap to warn \(partner)" : "\(partner) sees the traps")
                    .font(.px(12, 700))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(Capsule().fill(Color(hex: iSee ? "#a8246a" : "#4a2440").opacity(0.78)))
            .overlay(Capsule().strokeBorder(Color(hex: "#ff8cc6").opacity(0.6), lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(iSee ? "You can see the traps. Tap a tile to warn \(partner)." : "\(partner) can see the traps.")
            if let h = hint(s, L, partner) {
                Text(h)
                    .font(.px(13, 600))
                    .foregroundStyle(chrome.text)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 10).fill(chrome.fill))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(chrome.stroke.opacity(0.6), lineWidth: 1))
                    .frame(maxWidth: 320)
                    .transition(.asymmetric(insertion: .opacity, removal: .identity))
                    .id(h)
            }
        }
        .animation(.easeOut(duration: 0.2), value: hint(s, L, partner))
    }

    /// both at the door: on to the next level (or stop here)
    private func cleared(_ s: TrustFall.State, _ partner: String) -> some View {
        let hostNow = session.hostTime(now)
        let secs = Swift.max(0, Int(((TrustFall.clearMs - (hostNow - s.phaseAt)) / 1000).rounded(.up)))
        let lastFree = s.level + 1 >= TrustFall.freeLevels && !s.plus
        let nextSeer = TrustFall.seerOf(s.level + 1) == me ? "you see" : "\(partner) sees"
        return VStack(spacing: 10) {
            Text("Level \(s.level + 1) done!").font(.px(24, 700)).foregroundStyle(Color.inkSoft)
            Text(s.falls == 0 ? "Not a single fall. That’s trust." : "\(s.falls) \(s.falls == 1 ? "fall" : "falls") on that one, \(s.totalFalls) in all.")
                .font(.px(14, 700)).foregroundStyle(Color(hex: "#a8246a"))
            Text(lastFree ? "That’s the last free level. Levels \(TrustFall.freeLevels + 1) to \(TrustFall.levelCount) come with Soultied Plus." : "Up to level \(s.level + 2) in \(secs)… and this time \(nextSeer) the traps.")
                .font(.pxSmall).foregroundStyle(Color.muted).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                if !lastFree {
                    Button("Keep going") {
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
            RunControl(chrome: .temple, dim: !live) { memory.dir = $0 }
            Spacer(minLength: 8)
            GamePad(glyph: GamePad.up, label: "Jump", size: 88, chrome: .temple, dim: !live) { down in if down { memory.jump = true } }
                .padding(.bottom, 10)
        }
    }

    /// the seer taps a tile: a warning on it, on both screens
    private func warn(_ s: TrustFall.State?, _ L: TrustFall.Level, unitX: Double, unitY: Double) {
        guard let s, s.phase == "climb", s.seer == me, session.stage(now: now) == .play else { return }
        let c = Int((unitX / Platform.tile).rounded(.down)), r = Int((unitY / Platform.tile).rounded(.down))
        guard c >= 0, c < L.cols, r >= 0, r < L.height else { return }
        let k = Platform.tileKey(c, r)
        memory.pingAt[k] = clock
        Chiptune.shared.game(.ping)
        Haptics.tap()
        session.act(.ping(k))
    }

    /* ---------- a frame of the game ---------- */

    private func advance(_ t: Double) {
        let mem = memory
        let dt = Swift.max(0, Swift.min(0.1, (t - mem.at) / 1000))
        mem.at = t
        guard let s = session.state else { return }
        Probe.climber(x: mem.me.x, y: mem.me.y, dir: mem.dir, live: session.stage(now: t) == .play && s.phase == "climb", floor: s.level)
        let TL = s.here
        let L = TL.level
        let ck = t / 1000
        // seconds into this try, by the host's clock (the moving ledges go by it)
        let clock = (session.hostTime(t) - s.tryAt) / 1000
        if mem.level != s.level {
            mem.cam = .nan
            mem.sentReveals = []
            mem.seenRevealed = Set(s.revealed)
            mem.lastTrap = nil
            mem.pingAt = [:]
            mem.pingHost = [:]
            mem.coins = []
            mem.pops = []
        }
        if mem.level != s.level || mem.tries != s.tries {
            // a fresh try: if your person fell (not you), say so
            if mem.level == s.level && mem.tries >= 0 && s.tries > mem.tries && !mem.waiting && s.phase == "climb" {
                mem.theirFallAt = t
                Chiptune.shared.game(.ouch)
                Haptics.soft()
            }
            mem.level = s.level
            mem.tries = s.tries
            mem.me = TrustFall.spawn(TL, me)
            mem.acc = 0
            mem.waiting = false
            mem.shown = nil
            mem.simT = clock
            mem.touched = [:]
            mem.inDoor = false
        }
        // a level done, or the top: the two of you go in, the door shuts behind you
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
            mem.pop(.sparkle, x: (TL.door.x0 + TL.door.x1) / 2, y: (TL.door.y0 + TL.door.y1) / 2, at: ck)
        }
        theirFinds(s, TL, t: t, ck: ck)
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
            // the drop-away ledges under them start to go too
            if p.g { touch(L, x: p.x, y: p.y) }
        }
        guard session.stage(now: t) == .play, s.phase == "climb", !mem.waiting else {
            mem.acc = 0
            if s.phase != "climb" {
                mem.jump = false
            }
            return
        }
        let other = them?.other
        mem.acc += dt
        // (kept in time with the host: a phone that fell behind catches up, one ahead waits)
        if abs(mem.simT + mem.acc - clock) > 0.25 { mem.simT = clock - mem.acc }
        var steps = 0
        while mem.acc >= Platform.step && steps < 24 {
            mem.simT += Platform.step
            let before = mem.me
            let known = Set(s.revealed).union(mem.sentReveals)
            let o = TrustFall.step(TL, mem.me, TrustFall.Input(dir: mem.dir, jump: mem.jump), other, t: mem.simT, touched: mem.touched, revealed: known.sorted())
            let fresh = TrustFall.sprung(TL, before, o, touched: mem.touched, t: mem.simT).filter { !known.contains($0) }
            for k in o.stand where mem.touched[k] == nil && L.at(k % 64, k / 64) == Platform.dropAway { Chiptune.shared.game(.crackle) }
            TrustFall.touch(&mem.touched, o.stand, t: mem.simT)
            mem.jump = false
            mem.me = o.c
            mem.acc -= Platform.step
            steps += 1
            mem.walk += abs(o.c.vx) * Platform.step
            sounds(o, L: L, ck: ck)
            // a loose coin (just for the fun of it)
            if o.coin >= 0 && !mem.coins.contains(o.coin) {
                mem.coins.insert(o.coin)
                let it = L.coins[o.coin]
                mem.pop(.coin, x: Double(it.c) * Platform.tile + 4, y: Double(it.r) * Platform.tile + 4, at: ck)
                Chiptune.shared.game(.coin)
            }
            for k in fresh {
                mem.sentReveals.insert(k)
                session.act(.reveal(k, tries: s.tries))
                sprung(k, TL, t: t, ck: ck, mine: true)
            }
            if o.hurt || TrustFall.inFakeDoor(TL, o.c.x, o.c.y) {
                mem.waiting = true
                mem.hurtAt = t
                let door = TrustFall.inFakeDoor(TL, o.c.x, o.c.y)
                mem.hurtWhy = o.under ? "Too slow for the lava! Back to the start, both of you." : TL.level.hazards.contains { $0.at(mem.simT) != nil } && o.c.g ? "Thwip! Back to the start, both of you." : door ? "Not that door! Back to the start, both of you." : "Ouch! Back to the start, both of you."
                mem.pop(.puff, x: o.c.x + Platform.cw / 2, y: o.c.y + Platform.ch / 2, at: ck)
                Chiptune.shared.game(door ? .nope : .ouch)
                mem.me = TrustFall.spawn(TL, me)
                Haptics.soft()
                session.act(.fall(tries: s.tries))
                return
            }
        }
        if mem.acc > Platform.step * 4 { mem.acc = 0 }
        // (the click before a dart is only for the seer; you both hear it fly)
        for (i, z) in L.hazards.enumerated() where abs(z.y0 - mem.me.y) < 80 {
            if z.warning(mem.simT) != nil { if s.seer == me, mem.heard.insert(i * 2).inserted { Chiptune.shared.game(.warn) } } else { mem.heard.remove(i * 2) }
            if z.at(mem.simT) != nil { if mem.heard.insert(i * 2 + 1).inserted { Chiptune.shared.game(.shing) } } else { mem.heard.remove(i * 2 + 1) }
        }
        if t - mem.sent >= 66 {
            mem.sent = t
            session.act(.pos(TrustFall.Pos(mem.me, tries: s.tries)), fast: true)
        }
    }

    /// a trap going off: a little burst where it is, its sound, and the line over the course
    private func sprung(_ k: Int, _ TL: TrustFall.Level, t: Double, ck: Double, mine: Bool) {
        guard let trap = TL.trap(k) else { return }
        let mem = memory
        mem.lastTrap = trap.kind
        mem.lastTrapAt = t
        mem.lastTrapMine = mine
        let x = Double(trap.c) * Platform.tile + 4, y = Double(trap.r) * Platform.tile + 4
        switch trap.kind {
        case .hidden:
            mem.pop(.puff, x: x, y: y, at: ck)
            Chiptune.shared.game(.bonk)
        case .fake, .drop:
            mem.pop(.dust, x: x, y: y - 2, at: ck)
            Chiptune.shared.game(.whoosh)
        case .pop:
            mem.pop(.puff, x: x, y: y + 2, at: ck)
            Chiptune.shared.game(.shing)
        case .invisible:
            mem.pop(.sparkle, x: x, y: y - 2, at: ck)
            Chiptune.shared.game(.glint)
        case .door:
            mem.pop(.puff, x: (TL.fakeDoor.x0 + TL.fakeDoor.x1) / 2, y: (TL.fakeDoor.y0 + TL.fakeDoor.y1) / 2, at: ck)
        }
        if mine { Haptics.tap() }
    }

    /// what the host says your person set off, and the seer's warnings
    private func theirFinds(_ s: TrustFall.State, _ TL: TrustFall.Level, t: Double, ck: Double) {
        let mem = memory
        for k in s.revealed where !mem.seenRevealed.contains(k) && !mem.sentReveals.contains(k) {
            sprung(k, TL, t: t, ck: ck, mine: false)
        }
        mem.seenRevealed = Set(s.revealed)
        let iSee = s.seer == me
        for p in s.pings where mem.pingHost[p.key] != p.at {
            mem.pingHost[p.key] = p.at
            // (the seer's own warning is already showing)
            if iSee && mem.pingAt[p.key].map({ ck - $0 < 1 }) == true { continue }
            mem.pingAt[p.key] = ck
            if !iSee {
                Chiptune.shared.game(.ping)
                Haptics.soft()
            }
        }
        let life = TrustFall.pingMs / 1000
        mem.pingAt = mem.pingAt.filter { ck - $0.value < life }
    }

    /// your person standing on drop-away ledges: they start to go on this screen too
    private func touch(_ L: Platform.Level, x: Double, y: Double) {
        let row = Int(((y + Platform.ch + 0.5) / Platform.tile).rounded(.down))
        let c0 = Int((x / Platform.tile).rounded(.down)), c1 = Int(((x + Platform.cw - 0.01) / Platform.tile).rounded(.down))
        guard c0 <= c1 else { return }
        for c in c0...c1 where L.at(c, row) == Platform.dropAway {
            let k = Platform.tileKey(c, row)
            if memory.touched[k] == nil {
                memory.touched[k] = memory.simT
                Chiptune.shared.game(.crackle)
            }
        }
    }

    /// what a step sounds like (and the little puffs that go with it)
    private func sounds(_ o: TrustFall.StepOut, L: Platform.Level, ck: Double) {
        let mem = memory
        if o.jumped { Chiptune.shared.game(.hop) }
        if o.landed {
            Chiptune.shared.game(.land)
            if o.head { Chiptune.shared.game(.boop) } else { mem.pop(.dust, x: o.c.x + Platform.cw / 2, y: o.c.y + Platform.ch, at: ck) }
        }
        if o.bump >= 0 { Chiptune.shared.game(.bonk) }
        if o.door && !mem.inDoor { Chiptune.shared.game(.chime) }
        mem.inDoor = o.door
        if o.c.g && abs(o.c.vx) > 20 {
            mem.stepT += Platform.step
            if mem.stepT > 0.2 {
                mem.stepT = 0
                Chiptune.shared.game(.footstep)
            }
        } else {
            mem.stepT = 0.15
        }
    }

    /// the course, edge to edge: a level of tiles twelve wide, scaled to the screen's width (the seer taps it)
    private func course(_ s: TrustFall.State?, _ L: TrustFall.Level, size: CGSize, padBottom: CGFloat) -> some View {
        let W = CGFloat(L.cols * PlatformArt.T)
        let scale = Swift.max(1, size.width / W)
        let viewH = Swift.max(120, Int((size.height / scale).rounded(.up)))
        // (the pads cover the bottom of the screen: the camera keeps you above them)
        let padUnits = Double(padBottom / scale) / Double(PlatformArt.S)
        let image = picture(s, L, viewH: viewH, padUnits: padUnits)
        let cam = memory.cam.isNaN ? 0 : memory.cam
        let iSee = seer(s, L) == me
        return Group {
            if let image { Image(decorative: image, scale: 1).resizable().interpolation(.none) } else { Color(hex: "#241a17") }
        }
        .frame(width: size.width, height: CGFloat(viewH) * scale)
        .contentShape(Rectangle())
        .gesture(SpatialTapGesture().onEnded { tap in
            let u = Double(scale) * Double(PlatformArt.S)
            warn(s, L, unitX: Double(tap.location.x) / u, unitY: cam + Double(tap.location.y) / u)
        })
        .frame(width: size.width, height: size.height, alignment: .top)
        .clipped()
        .accessibilityLabel(iSee ? "The course, with every trap outlined in pink. Tap a tile to warn \(place.theirName)." : "The course. \(place.theirName) can see its traps; you can’t.")
    }

    private func picture(_ s: TrustFall.State?, _ TL: TrustFall.Level, viewH: Int, padUnits: Double) -> CGImage? {
        let mem = memory
        let L = TL.level
        let t = mem.simT
        let ck = clock
        let fresh = s == nil || mem.level != TL.index
        var my = fresh ? TrustFall.spawn(TL, me) : mem.me
        let theirSpawn = TrustFall.spawn(TL, me.other)
        let them = s.flatMap { st in st.at[me.other].flatMap { $0.tries == st.tries ? $0 : nil } }
        var their = mem.shown.map { (x: $0.x, y: $0.y) } ?? (x: theirSpawn.x, y: theirSpawn.y)
        their.y = Platform.riding(L, x: their.x, y: their.y, g: them?.g ?? false, t: t)
        // going in through the door: the two of you walk to the middle of it, then the door shuts
        let clearing = mem.clearAt >= 0 && s.map { $0.phase != "climb" } == true
        let walkIn = clearing ? Swift.min(1, (now - mem.clearAt) / 650) : 0
        if clearing {
            let dx = (TL.door.x0 + TL.door.x1) / 2 - Platform.cw / 2, dy = TL.door.y1 - Platform.ch
            my.x = mem.clearFrom.me.x + (dx - 2 - mem.clearFrom.me.x) * walkIn
            my.y = mem.clearFrom.me.y + (dy - mem.clearFrom.me.y) * walkIn
            my.g = true
            their = (x: mem.clearFrom.them.x + (dx + 2 - mem.clearFrom.them.x) * walkIn, y: mem.clearFrom.them.y + (dy - mem.clearFrom.them.y) * walkIn)
        }
        // the camera: a little above you, leaning towards your person
        let viewU = Double(viewH) / Double(PlatformArt.S)
        let want = (my.y * 0.7 + their.y * 0.3) - (viewU - padUnits) * 0.55
        let maxTop = Swift.max(0, Double(TL.height) * Platform.tile - viewU + padUnits)
        let target = Swift.max(0, Swift.min(maxTop, want))
        if mem.cam.isNaN { mem.cam = target } else { mem.cam += (target - mem.cam) * 0.12 }
        var fr = PlatformArt.Frame(level: L, theme: TrustFall.theme(TL.index), top: mem.cam, height: viewH, t: t, clock: ck)
        fr.trust = TL
        fr.touched = mem.touched
        fr.revealed = Set(s?.revealed ?? []).union(mem.sentReveals)
        fr.seer = seer(s, TL) == me
        fr.pings = mem.pingAt
        if TL.rise > 0 { fr.rising = TL.lava(t) }
        // (in the dark, only the seer has a light)
        if TL.dark && !clearing { fr.lit = fr.seer ? 1 : 0 }
        fr.coinsTaken = mem.coins
        // the door: open while you go in, shut behind you; standing open while one of you waits in it
        if clearing {
            fr.door = now - mem.clearAt < 750 ? 1 : 0
        } else if let st = s, st.phase == "climb", mem.inDoor || (them.map { TrustFall.inDoor(TL, $0) } ?? false) {
            fr.door = 0.6
        }
        // the two of you (gone through the door once it shuts); you blink after a fall
        let inside = clearing && now - mem.clearAt > 700
        let myLook = place.seatLook(me) ?? (me == .a ? Wardrobe.defaultA : Wardrobe.defaultB)
        let theirLook = place.seatLook(me.other) ?? (me == .a ? Wardrobe.defaultB : Wardrobe.defaultA)
        var mine = PlatformArt.Runner(look: myLook, x: my.x, y: my.y, vx: clearing ? 30 : my.vx, vy: my.vy, g: my.g, f: my.f, walk: clearing ? now / 40 : mem.walk)
        mine.hidden = inside || (now - mem.hurtAt < 600 && Int(now / 90) % 2 == 1)
        var theirs = PlatformArt.Runner(look: theirLook, x: their.x, y: their.y, vx: clearing ? 30 : them?.vx ?? 0, vy: them?.vy ?? 0, g: clearing ? true : them?.g ?? true, f: them?.f ?? theirSpawn.f, walk: clearing ? now / 40 : mem.theirWalk)
        theirs.hidden = inside
        fr.runners = [mine, theirs]
        mem.pops.removeAll { ck - $0.at > $0.life + 0.1 }
        fr.pops = mem.pops
        return Pixels.image(mem.painter.paint(fr))
    }
}

/// which of Trust Fall's rooms to start in: any you've been to
private struct RoomPicker: View {
    let start: TrustStart
    var body: some View {
        let on = start.level() + 1, best = start.best
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Room \(on): \(TrustFall.level(on - 1).name)").font(.px(16, 700)).foregroundStyle(Color.inkSoft).lineLimit(1).minimumScaleFactor(0.8)
                Spacer()
                Text("\(Swift.min(best, 10)) of 10 cleared").font(.px(13, 700)).foregroundStyle(Color.muted)
            }
            HStack(spacing: 4) {
                ForEach(1...TrustFall.levelCount, id: \.self) { n in
                    let open = start.isOpen(n)
                    Button {
                        Haptics.select()
                        start.picked = n
                    } label: {
                        Text("\(n)").font(.px(14, 700)).foregroundStyle(open ? Color.inkSoft : Color.muted.opacity(0.6))
                            .frame(maxWidth: .infinity).frame(height: 32)
                            .background(n <= best ? Color(hex: "#dbe6c4") : open ? Color.paperHi : Color.paper2)
                            .overlay(Rectangle().strokeBorder(n == on ? Color.terracotta : Color.ink.opacity(open ? 0.8 : 0.3), lineWidth: n == on ? 3 : 2))
                    }
                    .buttonStyle(.press)
                    .disabled(!open)
                    .accessibilityLabel("Room \(n), \(TrustFall.level(n - 1).name). \(open ? "" : "Locked")")
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .pxBox()
    }
}
