import SwiftUI
import SoultiedCore

/*
 * Trap Swap on the iPhone (the rules are SoultiedCore's TrapSwap.swift, the platformer under it Platform.swift, the
 * look PlatformArt): a race up a tall course, best of three rounds.
 *
 * Each round opens on the course with twenty seconds to set your three traps: pick spikes, a trapdoor or a block
 * along the bottom, then tap a tile (the ones that will take it are marked; tap a trap again to take it back) and
 * drag to look up and down the course. Then the race, full screen with the round pads: the floor closes in from
 * below, and whoever it catches first loses the round; the door at the top wins it. Your traps show to you, faint;
 * your person's are hidden until they go off. Land on your person's head and you bounce off it, and they're dizzy
 * for a moment; spikes and critters knock you back, dizzy too.
 */

struct TrapSwapGameView: View {
    let place: PlaceModel

    var body: some View {
        LiveHost(place: place, kind: .trapswap, rules: TrapSwap()) { session, now in
            TrapSwapBoard(place: place, session: session, now: now)
        }
    }
}

/// what the course last showed, and your own runner: kept from one frame to the next
private final class TrapMemory {
    var round = -1
    var phase = ""
    var me = TrapSwap.Runner(x: 0, y: 0)
    var acc: Double = 0
    var at: Double = 0
    var sent: Double = 0
    var left = false
    var right = false
    var jump = false
    /// seconds into the race, as your runner has stepped it (kept in time with the host's clock)
    var simT: Double = 0
    /// dizzy for this many seconds more (no running or jumping)
    var dizzy: Double = 0
    /// the host's last "landed on" time for you that's been felt
    var seenBonk: Double = 0
    /// caught, or through the door: your runner stops, and it's been said
    var out = false
    var touched: [Int: Double] = [:]
    var stomped = Set<Int>()
    var sentCoins = Set<Int>()
    var sentBumps = Set<Int>()
    var sentSprung = Set<Int>()
    var seenCoins: [Int] = []
    var seenBumped: [Int] = []
    var seenSprung: [Int] = []
    var bumpAt: [Int: Double] = [:]
    var stompAt: [Int: Double] = [:]
    var springAt: [Int: Double] = [:]
    var pops: [PlatformArt.Pop] = []
    var cam: Double = .nan
    /// setting traps: where you're looking (level units from the top), the kind picked, and a word when a tile won't take it
    var setCam: Double = .nan
    var dragFrom: Double?
    var kind: TrapSwap.TrapKind = .spikes
    var nopeAt: Double = -100_000
    /// your person as drawn (sliding to where they last said)
    var shown: (x: Double, y: Double)?
    var walk: Double = 0
    var theirWalk: Double = 0
    var stepT: Double = 0
    var warnAt: Double = -100_000
    var lastCount = -1
    var autoSet = false
    let painter = PlatformArt.Painter()

    var dir: Int { (right ? 1 : 0) - (left ? 1 : 0) }

    func pop(_ k: PlatformArt.Pop.Kind, x: Double, y: Double, at: Double) {
        pops.append(PlatformArt.Pop(k, x: x, y: y, at: at))
        if pops.count > 24 { pops.removeFirst(pops.count - 24) }
    }
}

private struct TrapSwapBoard: View {
    let place: PlaceModel
    let session: LiveSession<TrapSwap>
    let now: Double
    @State private var memory = TrapMemory()

    private var me: Side { place.mySeat }
    private var clock: Double { now / 1000 }

    var body: some View {
        let s = session.state
        let partner = place.theirName
        LiveFrame(place: place, session: session, title: "Trap Swap",
                  howTo: "Best of three rounds. Each round, set three traps for \(partner) on the course: spikes, a trapdoor or a hidden block. Then race to the door at the top while the floor closes in from below. Whoever it catches first loses the round. Land on \(partner)’s head to make them dizzy.",
                  playing: playing(s, partner), now: now, fullBleed: true) {
            poster()
        } content: {
            GeometryReader { g in
                let top = Swift.max(g.safeAreaInsets.top, 44)
                let bottom = Swift.max(g.safeAreaInsets.bottom, 12)
                ZStack(alignment: .top) {
                    if let s {
                        course(s, size: g.size, padBottom: s.phase == "set" ? bottom + 118 : bottom + 104)
                        hud(s, partner)
                            .padding(.top, top + 54)
                            .padding(.horizontal, 12)
                        if s.phase == "set" {
                            tray(s, partner)
                                .padding(.horizontal, 14)
                                .padding(.bottom, bottom + 8)
                                .frame(maxHeight: .infinity, alignment: .bottom)
                        } else {
                            controls(live: s.phase == "race" && session.hostTime(now) >= s.raceAt && !memory.out && session.stage(now: now) == .play)
                                .padding(.horizontal, 18)
                                .padding(.bottom, bottom + 8)
                                .frame(maxHeight: .infinity, alignment: .bottom)
                        }
                        if s.phase == "race" && session.hostTime(now) < s.raceAt + 700 { raceCount(s).frame(maxHeight: .infinity) }
                        if s.phase == "done" || (s.phase == "over" && session.end == nil) { roundCard(s, partner).frame(maxHeight: .infinity) }
                    } else {
                        Color(hex: "#1e2a3a")
                    }
                }
                .frame(width: g.size.width, height: g.size.height)
            }
        }
        .onChange(of: now) { _, t in advance(t) }
    }

    /* ---------- what's said ---------- */

    private func playing(_ s: TrapSwap.State?, _ partner: String) -> Text {
        guard let s else { return say(("Best of three. ", true), ("Set your traps, then race \(partner) up the course.", false)) }
        let score = "You \(s.winsOf(me)), \(partner) \(s.winsOf(me.other)). "
        switch s.phase {
        case "set": return say(("Round \(s.round + 1): set your traps. ", true), (score, false))
        case "race": return say(("Round \(s.round + 1): race! ", true), (score, false))
        default: return say((score, false))
        }
    }

    /// the round's line along the top: the round, the score, the time to set traps, and a word when needed
    private func hud(_ s: TrapSwap.State, _ partner: String) -> some View {
        let L = s.course
        let hostNow = session.hostTime(now)
        var hint: String?
        if s.phase == "set" {
            let secs = Swift.max(0, Int(((s.phaseAt + TrapSwap.setMs - hostNow) / 1000).rounded(.up)))
            if hostNow < s.phaseAt { hint = nil }
            else if now - memory.nopeAt < 1400 { hint = "A \(name(memory.kind)) can’t go there." }
            else if s.ready[me] ?? false { hint = "Waiting for \(partner) to finish their traps… \(secs)s" }
            else { hint = "Set \(TrapSwap.trapsEach) traps for \(partner): \(secs)s left. Drag to look up and down." }
        } else if s.phase == "race" {
            let t = (hostNow - s.raceAt) / 1000
            if memory.out { hint = nil }
            else if memory.dizzy > 0 { hint = "Dizzy!" }
            else if t >= 0 && t < 4 { hint = L.line }
            else if t >= 0 && TrapSwap.edgeAt(L, memory.simT) - (memory.me.y + Platform.ch) < 30 { hint = "The floor’s right behind you!" }
        }
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                chip("Round \(s.round + 1) · \(L.name)")
                Spacer(minLength: 4)
                chip("You \(s.winsOf(me)) – \(s.winsOf(me.other)) \(partner)")
            }
            if let h = hint {
                Text(h)
                    .font(.px(13, 600))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.45)))
                    .frame(maxWidth: 320)
            }
        }
    }

    private func chip(_ text: String) -> some View {
        Text(text)
            .font(.px(14, 700))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(Capsule().fill(Color.black.opacity(0.42)))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
    }

    private func name(_ k: TrapSwap.TrapKind) -> String {
        switch k {
        case .spikes: return "spike"
        case .drop: return "trapdoor"
        case .block: return "block"
        }
    }

    /* ---------- setting traps ---------- */

    static let spikeGlyph = Glyph(["...k...", "..kwk..", "..kwk..", ".kwwwk.", ".kwwwk.", "kwwwwwk", "kkkkkkk"], ["k": "#3c4254", "w": "#dfe4ee"])
    static let dropGlyph = Glyph(["kkkkkkkk", "b......b", ".b....b.", ".b....b.", "..b..b..", "........"], ["k": "#8c5a2c", "b": "#c98a4b"])
    static let blockGlyph = Glyph(["kkkkkkk", "kbbkbbk", "kkkkkkk", "kbkbbbk", "kkkkkkk"], ["k": "#5e2a1c", "b": "#cf6a3f"])

    /// the three kinds of trap, how many are left, and ready
    private func tray(_ s: TrapSwap.State, _ partner: String) -> some View {
        let mine = s.trapsOf(me).count
        let ready = s.ready[me] ?? false
        let open = session.hostTime(now) >= s.phaseAt && !ready
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                ForEach(TrapSwap.TrapKind.allCases, id: \.self) { k in
                    Button {
                        memory.kind = k
                        Haptics.select()
                    } label: {
                        VStack(spacing: 4) {
                            GlyphView(glyph: k == .spikes ? Self.spikeGlyph : k == .drop ? Self.dropGlyph : Self.blockGlyph, scale: 3)
                                .frame(height: 24)
                            Text(k == .spikes ? "Spikes" : k == .drop ? "Trapdoor" : "Block").font(.px(12, 700))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 58)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(memory.kind == k ? 0.6 : 0.35)))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.white.opacity(memory.kind == k ? 0.9 : 0.3), lineWidth: memory.kind == k ? 2.5 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(k == .spikes ? "Spikes" : k == .drop ? "Trapdoor" : "Block")\(memory.kind == k ? ", picked" : "")")
                }
            }
            HStack(spacing: 10) {
                HStack(spacing: 5) {
                    ForEach(0..<TrapSwap.trapsEach, id: \.self) { i in
                        Circle().fill(i < mine ? Color(hex: "#ff7ad0") : Color.white.opacity(0.25)).frame(width: 12, height: 12)
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(Capsule().fill(Color.black.opacity(0.42)))
                .accessibilityLabel("\(mine) of \(TrapSwap.trapsEach) traps set")
                Button(ready ? "Ready!" : mine < TrapSwap.trapsEach ? "Ready (\(TrapSwap.trapsEach - mine) unset)" : "Ready") {
                    Haptics.tap()
                    session.act(.ready)
                }
                .buttonStyle(.px(ready ? .paper : .sage, small: true, wide: true))
                .disabled(!open)
            }
        }
        .opacity(open || ready ? 1 : 0.5)
    }

    /// a tap on the course while setting traps: set one there, or take yours back
    private func tapped(_ s: TrapSwap.State, at p: CGPoint, scale: CGFloat) {
        guard s.phase == "set", session.hostTime(now) >= s.phaseAt, !(s.ready[me] ?? false) else { return }
        let L = s.course
        let ux = Double(p.x / scale) / Double(PlatformArt.S)
        let uy = Double(p.y / scale) / Double(PlatformArt.S) + (memory.setCam.isNaN ? 0 : memory.setCam)
        let c = Int((ux / Platform.tile).rounded(.down)), r = Int((uy / Platform.tile).rounded(.down))
        guard c >= 0, c < L.cols, r >= 0, r < L.height else { return }
        let key = Platform.tileKey(c, r)
        if s.trapsOf(me).contains(where: { $0.key == key }) {
            session.act(.unplace(key))
            Haptics.tap()
            return
        }
        let all = s.trapsOf(.a) + s.trapsOf(.b)
        if s.trapsOf(me).count < TrapSwap.trapsEach && TrapSwap.canTrap(L, memory.kind, key, all) {
            session.act(.place(key, memory.kind))
            Chiptune.shared.game(.setTrap)
            Haptics.tap()
        } else {
            memory.nopeAt = now
            Haptics.soft()
        }
    }

    /* ---------- the race ---------- */

    private func controls(live: Bool) -> some View {
        HStack(alignment: .bottom, spacing: 14) {
            GamePad(glyph: GamePad.left, label: "Run left", size: 68) { memory.left = $0 }
            GamePad(glyph: GamePad.right, label: "Run right", size: 68) { memory.right = $0 }
            Spacer(minLength: 8)
            GamePad(glyph: GamePad.up, label: "Jump", size: 88) { down in if down { memory.jump = true } }
                .padding(.bottom, 10)
        }
        .opacity(live ? 1 : 0.45)
        .allowsHitTesting(live)
    }

    /// three, two, one, go: before the race
    private func raceCount(_ s: TrapSwap.State) -> some View {
        let left = (s.raceAt - session.hostTime(now)) / 1000
        let n = Int(left.rounded(.up))
        return Text(n > 0 ? "\(n)" : "GO!")
            .font(.px(n > 0 ? 72 : 60, 700))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.6), radius: 0, x: 3, y: 3)
            .contentTransition(.numericText(countsDown: true))
            .animation(.snappy(duration: 0.2), value: n)
            .allowsHitTesting(false)
    }

    /// the round's end: who won it, and how
    private func roundCard(_ s: TrapSwap.State, _ partner: String) -> some View {
        let last = s.last
        let iWon = last?.winner == me.rawValue
        let title: String = {
            guard let last else { return "Round \(s.round + 1)" }
            if last.how == "door" { return iWon ? "Through the door first!" : "\(partner) got there first" }
            return iWon ? "The floor caught \(partner)!" : "The floor caught you"
        }()
        let over = s.winsOf(.a) >= TrapSwap.winsNeeded || s.winsOf(.b) >= TrapSwap.winsNeeded || s.round + 1 >= TrapSwap.rounds
        return VStack(spacing: 8) {
            Text(title).font(.px(22, 700)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center)
            Text("You \(s.winsOf(me)) – \(s.winsOf(me.other)) \(partner)").font(.px(16, 700)).foregroundStyle(Color(hex: "#b8892f"))
            Text(over ? "That’s the game." : "Round \(s.round + 2) in a moment…").font(.pxSmall).foregroundStyle(Color.muted)
        }
        .padding(16)
        .pxBox(.paper, shadow: true)
        .padding(.horizontal, 30)
        .transition(.scale(scale: 0.9).combined(with: .opacity))
        .allowsHitTesting(false)
    }

    /// before the game: the first course, all of it
    private func poster() -> some View {
        VStack(spacing: 10) {
            if let image = posterArt() {
                Image(decorative: image, scale: 1).resizable().interpolation(.none)
                    .aspectRatio(CGFloat(image.width) / CGFloat(image.height), contentMode: .fit)
                    .frame(maxHeight: 340)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(hex: "#1b1411"), lineWidth: 3))
            }
            Text("Best of three races. Set 3 traps each, then run.").font(.px(15, 700)).foregroundStyle(Color.paper)
            Text("The floor closes in from below: don’t be the one it catches.").font(.pxSmall).foregroundStyle(Color.paper.opacity(0.75))
        }
        .padding(.vertical, 6)
    }

    private func posterArt() -> CGImage? {
        let L = TrapSwap.course(0)
        var fr = PlatformArt.Frame(level: L.level, theme: PlatformArt.garden, top: 0, height: L.height * PlatformArt.T, t: 0, clock: 0.3)
        let a = TrapSwap.spawn(L, .a), b = TrapSwap.spawn(L, .b)
        fr.runners = [
            PlatformArt.Runner(look: place.seatLook(.a) ?? Wardrobe.defaultA, x: a.x, y: a.y, f: 1),
            PlatformArt.Runner(look: place.seatLook(.b) ?? Wardrobe.defaultB, x: b.x, y: b.y, f: -1),
        ]
        return Pixels.image(memory.painter.paint(fr))
    }

    /* ---------- a frame of the game ---------- */

    private func advance(_ t: Double) {
        let mem = memory
        let dt = Swift.max(0, Swift.min(0.1, (t - mem.at) / 1000))
        mem.at = t
        guard let s = session.state else { return }
        let L = s.course
        let ck = t / 1000
        let hostNow = session.hostTime(t)
        if mem.round != s.round {
            mem.round = s.round
            mem.me = Launch.trapShot ? shotStart(L) : TrapSwap.spawn(L, me)
            mem.acc = 0
            mem.simT = 0
            mem.dizzy = 0
            mem.seenBonk = s.bonked[me] ?? 0
            mem.out = false
            mem.touched = [:]
            mem.stomped = []
            mem.sentCoins = []
            mem.sentBumps = []
            mem.sentSprung = []
            mem.seenCoins = s.coins
            mem.seenBumped = s.bumped
            mem.seenSprung = s.sprung
            mem.bumpAt = [:]
            mem.stompAt = [:]
            mem.springAt = [:]
            mem.pops = []
            mem.cam = .nan
            mem.setCam = .nan
            mem.shown = nil
            mem.autoSet = false
        }
        if s.phase != mem.phase {
            if s.phase == "race" { Chiptune.shared.game(.count) }
            if s.phase == "done", let last = s.last {
                if last.winner == me.rawValue { Haptics.success(); Chiptune.shared.game(.point) } else { Haptics.soft(); Chiptune.shared.game(.miss) }
            }
            mem.phase = s.phase
        }
        // (the screenshots: your traps set by themselves, and ready)
        if Launch.trapShot, session.demo, s.phase == "set", hostNow >= s.phaseAt, !mem.autoSet {
            mem.autoSet = true
            var all = s.trapsOf(.a) + s.trapsOf(.b)
            var placed = 0
            for k in stride(from: L.height * 64 / 2, to: L.height * 64, by: 5) where placed < TrapSwap.trapsEach {
                for kind in TrapSwap.TrapKind.allCases where placed < TrapSwap.trapsEach && TrapSwap.canTrap(L, kind, k, all) {
                    session.act(.place(k, kind))
                    all.append(TrapSwap.Trap(key: k, kind: kind))
                    placed += 1
                    break
                }
            }
            session.act(.ready)
        }
        guard s.phase == "race" else {
            mem.left = false
            mem.right = false
            mem.jump = false
            return
        }
        // the count before the race: a beep a second, and go
        let left = Int(((s.raceAt - hostNow) / 1000).rounded(.up))
        if left != mem.lastCount {
            if left >= 1 && left <= 2 { Chiptune.shared.game(.count) }
            if left == 0 { Chiptune.shared.game(.go) }
            mem.lastCount = left
        }
        var clock = (hostNow - s.raceAt) / 1000
        if Launch.trapShot { clock = Swift.min(clock, raceShotClock(L)) }
        theirFinds(s, L, ck)
        let them = s.at[me.other].flatMap { $0.round == s.round ? $0 : nil }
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
        // landed on: dizzy, and knocked down a little
        let bonk = s.bonked[me] ?? 0
        if bonk > mem.seenBonk {
            mem.seenBonk = bonk
            mem.dizzy = TrapSwap.dizzy
            mem.me.vy = Swift.max(mem.me.vy, 60)
            Chiptune.shared.game(.dizzy)
            Haptics.soft()
        }
        guard clock >= 0, !mem.out, session.stage(now: t) == .play else {
            mem.acc = 0
            return
        }
        mem.acc += dt
        if abs(mem.simT + mem.acc - clock) > 0.25 { mem.simT = clock - mem.acc }
        let theirs = s.trapsOf(me.other)
        var steps = 0
        while mem.acc >= Platform.step && steps < 24 {
            mem.simT += Platform.step
            let before = mem.me
            let env = TrapSwap.env(L, mem.simT, theirs: theirs, gone: Platform.crumbled(mem.touched, mem.simT), stomped: mem.stomped)
            let dizzy = mem.dizzy > 0
            let input = TrapSwap.Input(dir: dizzy ? 0 : mem.dir, jump: dizzy ? false : mem.jump)
            let o = TrapSwap.step(L, mem.me, input, them?.other, env: env)
            if !dizzy { mem.jump = false }
            mem.me = o.c
            mem.acc -= Platform.step
            mem.dizzy = Swift.max(0, mem.dizzy - Platform.step)
            steps += 1
            mem.walk += abs(o.c.vx) * Platform.step
            sounds(o, before: before, L: L, ck: ck)
            for k in o.stand where crackable(k) {
                mem.touched[k] = mem.simT
                Chiptune.shared.game(.crackle)
            }
            found(o, s, L, ck)
            sprung(o, before: before, theirs: theirs, s: s, L: L, ck: ck)
            if o.head {
                session.act(.bonk(round: s.round))
                Chiptune.shared.game(.boop)
            }
            if o.under {
                mem.out = true
                session.act(.caught(round: s.round))
                Chiptune.shared.game(.trapped)
                Haptics.soft()
                break
            }
            if o.hurt && !dizzy {
                // spikes or a critter: knocked back and up, and dizzy for a moment
                mem.dizzy = TrapSwap.dizzy
                mem.me.vy = -150
                mem.me.vx = -mem.me.f * 60
                mem.me.g = false
                mem.pop(.puff, x: o.c.x + Platform.cw / 2, y: o.c.y + Platform.ch / 2, at: ck)
                Chiptune.shared.game(.ouch)
                Haptics.soft()
            }
            if o.door {
                mem.out = true
                session.act(.door(round: s.round))
                Chiptune.shared.game(.chime)
                Haptics.success()
                mem.pop(.sparkle, x: (L.door.x0 + L.door.x1) / 2, y: (L.door.y0 + L.door.y1) / 2, at: ck)
                break
            }
        }
        if mem.acc > Platform.step * 4 { mem.acc = 0 }
        // the floor close behind you: a low warning
        if TrapSwap.edgeAt(L, mem.simT) - (mem.me.y + Platform.ch) < 30 && t - mem.warnAt > 560 && !mem.out {
            mem.warnAt = t
            Chiptune.shared.game(.warn)
            Haptics.soft()
        }
        if t - mem.sent >= 66 {
            mem.sent = t
            session.act(.pos(TrapSwap.Pos(mem.me, round: s.round, dz: mem.dizzy)), fast: true)
        }
    }

    /// your person's traps going off under you: tell the host, so you both see it
    private func sprung(_ o: TrapSwap.StepOut, before: TrapSwap.Runner, theirs: [TrapSwap.Trap], s: TrapSwap.State, L: TrapSwap.Course, ck: Double) {
        let mem = memory
        let c = o.c
        for tr in theirs where !s.sprung.contains(tr.key) && !mem.sentSprung.contains(tr.key) {
            let x0 = Double(tr.c) * Platform.tile, y0 = Double(tr.r) * Platform.tile
            let across = c.x + Platform.cw > x0 && c.x < x0 + Platform.tile
            var hit = false
            switch tr.kind {
            case .spikes:
                hit = o.hurt && across && c.y + Platform.ch > y0 && c.y < y0 + Platform.tile
            case .drop:
                // falling through where the ledge was
                hit = across && before.y + Platform.ch <= y0 + 1 && c.y + Platform.ch > y0 + 1 && !c.g
            case .block:
                hit = o.bump == tr.key || (across && abs(c.y - (y0 + Platform.tile)) < 0.5 && c.vy == 0 && !c.g)
                    || (c.y + Platform.ch > y0 && c.y < y0 + Platform.tile && (abs(c.x + Platform.cw - x0) < 0.5 || abs(c.x - (x0 + Platform.tile)) < 0.5))
            }
            if hit {
                mem.sentSprung.insert(tr.key)
                session.act(.sprung(tr.key, round: s.round))
                mem.pop(.puff, x: x0 + 4, y: y0 + 4, at: ck)
                Chiptune.shared.game(.trapped)
                Haptics.soft()
            }
        }
    }

    /// what your runner found this step: a coin, a block bumped, a critter squashed
    private func found(_ o: TrapSwap.StepOut, _ s: TrapSwap.State, _ L: TrapSwap.Course, _ ck: Double) {
        let mem = memory
        let lv = L.level
        if o.coin >= 0 && !s.coins.contains(o.coin) && !mem.sentCoins.contains(o.coin) {
            mem.sentCoins.insert(o.coin)
            session.act(.coin(o.coin, round: s.round))
            let it = lv.coins[o.coin]
            mem.pop(.coin, x: Double(it.c) * Platform.tile + 4, y: Double(it.r) * Platform.tile + 4, at: ck)
            Chiptune.shared.game(.coin)
        }
        if o.bump >= 0 {
            let c = o.bump % 64, r = o.bump / 64
            Chiptune.shared.game(.bonk)
            if lv.at(c, r) == Platform.coinBlock && !s.bumped.contains(o.bump) && !mem.sentBumps.contains(o.bump) {
                mem.sentBumps.insert(o.bump)
                mem.bumpAt[o.bump] = ck
                session.act(.bump(o.bump, round: s.round))
                if let i = lv.coins.firstIndex(where: { $0.block == o.bump }) { mem.sentCoins.insert(i) }
                mem.pop(.coin, x: Double(c) * Platform.tile + 4, y: Double(r) * Platform.tile - 2, at: ck)
                Chiptune.shared.game(.coin)
            }
        }
        if o.stomp >= 0 && !mem.stomped.contains(o.stomp) {
            mem.stomped.insert(o.stomp)
            mem.stompAt[o.stomp] = ck
            let k = Platform.critterAt(lv.critters[o.stomp], mem.simT)
            mem.pop(.puff, x: k.x + Platform.kw / 2, y: k.y + Platform.kh / 2, at: ck)
            Chiptune.shared.game(.stomp)
            Haptics.tap()
        }
    }

    /// your person's coins, blocks and traps going off, as the host tells of them
    private func theirFinds(_ s: TrapSwap.State, _ L: TrapSwap.Course, _ ck: Double) {
        let mem = memory
        let lv = L.level
        for k in s.bumped where !mem.seenBumped.contains(k) && !mem.sentBumps.contains(k) {
            mem.bumpAt[k] = ck
            mem.pop(.coin, x: Double(k % 64) * Platform.tile + 4, y: Double(k / 64) * Platform.tile - 2, at: ck)
            Chiptune.shared.game(.theirCoin)
        }
        for i in s.coins where !mem.seenCoins.contains(i) && !mem.sentCoins.contains(i) && i < lv.coins.count && lv.coins[i].block < 0 {
            let it = lv.coins[i]
            mem.pop(.coin, x: Double(it.c) * Platform.tile + 4, y: Double(it.r) * Platform.tile + 4, at: ck)
            Chiptune.shared.game(.theirCoin)
        }
        // one of your traps caught them
        for k in s.sprung where !mem.seenSprung.contains(k) && !mem.sentSprung.contains(k) {
            mem.pop(.puff, x: Double(k % 64) * Platform.tile + 4, y: Double(k / 64) * Platform.tile + 4, at: ck)
            Chiptune.shared.game(.setTrap)
            Haptics.tap()
        }
        mem.seenBumped = s.bumped
        mem.seenCoins = s.coins
        mem.seenSprung = s.sprung
    }

    private func crackable(_ k: Int) -> Bool {
        guard let at = memory.touched[k] else { return true }
        return memory.simT - at >= Platform.crumbleAfter + Platform.crumbleBack
    }

    private func sounds(_ o: TrapSwap.StepOut, before: TrapSwap.Runner, L: TrapSwap.Course, ck: Double) {
        let mem = memory
        if o.jumped { Chiptune.shared.game(.hop) }
        if o.landed {
            Chiptune.shared.game(.land)
            if !o.head { mem.pop(.dust, x: o.c.x + Platform.cw / 2, y: o.c.y + Platform.ch, at: ck) }
        }
        if o.sprang && !o.head {
            Chiptune.shared.game(.boing)
            Haptics.tap()
            let lv = L.level
            let feet = Int(((before.y + Platform.ch + 0.5) / Platform.tile).rounded(.down))
            let c0 = Int((before.x / Platform.tile).rounded(.down)), c1 = Int(((before.x + Platform.cw - 0.01) / Platform.tile).rounded(.down))
            search: for r in (feet - 1)...(feet + 1) {
                for c in c0...Swift.max(c0, c1) where lv.at(c, r) == Platform.spring {
                    mem.springAt[Platform.tileKey(c, r)] = ck
                    break search
                }
            }
        }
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

    /// for the screenshots: standing on a ledge about two-thirds of the way up
    private func shotStart(_ L: TrapSwap.Course) -> TrapSwap.Runner {
        let want = L.height * 2 / 3
        var best: (c: Int, r: Int)?
        for r in 2..<L.height {
            for c in 0..<(L.cols - 1) where L.at(c, r) == Platform.ledge && L.at(c, r - 1) == Platform.air && L.at(c, r - 2) == Platform.air {
                if best == nil || abs(r - want) < abs(best!.r - want) { best = (c, r) }
            }
        }
        guard let b = best else { return TrapSwap.spawn(L, me) }
        return TrapSwap.Runner(x: Double(b.c) * Platform.tile + 1, y: Double(b.r) * Platform.tile - Platform.ch, f: 1)
    }

    /// for the screenshots: the race held where the edge is a little way below where you start
    private func raceShotClock(_ L: TrapSwap.Course) -> Double {
        let feet = shotStart(L).y + Platform.ch + 70
        var t = 0.0
        while TrapSwap.edgeAt(L, t) > feet && t < 120 { t += 0.05 }
        return t
    }

    /* ---------- the picture ---------- */

    private func course(_ s: TrapSwap.State, size: CGSize, padBottom: CGFloat) -> some View {
        let L = s.course
        let W = CGFloat(L.cols * PlatformArt.T)
        let scale = Swift.max(1, size.width / W)
        let viewH = Swift.max(120, Int((size.height / scale).rounded(.up)))
        let padUnits = Double(padBottom / scale) / Double(PlatformArt.S)
        let image = picture(s, viewH: viewH, padUnits: padUnits)
        let setting = s.phase == "set"
        return Group {
            if let image { Image(decorative: image, scale: 1).resizable().interpolation(.none) } else { Color(hex: "#1e2a3a") }
        }
        .frame(width: size.width, height: CGFloat(viewH) * scale)
        .frame(width: size.width, height: size.height, alignment: .top)
        .clipped()
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { v in
                    guard setting else { return }
                    let mem = memory
                    if mem.dragFrom == nil { mem.dragFrom = mem.setCam.isNaN ? 0 : mem.setCam }
                    let maxTop = Swift.max(0, Double(L.height) * Platform.tile - Double(viewH) / Double(PlatformArt.S) + padUnits)
                    mem.setCam = Swift.max(0, Swift.min(maxTop, (mem.dragFrom ?? 0) - Double(v.translation.height / scale) / Double(PlatformArt.S)))
                }
                .onEnded { _ in memory.dragFrom = nil },
            including: setting ? .all : .subviews
        )
        .simultaneousGesture(
            SpatialTapGesture().onEnded { e in
                if setting { tapped(s, at: e.location, scale: scale) }
            },
            including: setting ? .all : .subviews
        )
        .accessibilityLabel(setting ? "The course. Tap a tile to set a trap there." : "The course. You and \(place.theirName), racing to the door at the top.")
    }

    private func picture(_ s: TrapSwap.State, viewH: Int, padUnits: Double) -> CGImage? {
        let mem = memory
        let L = s.course
        let ck = clock
        let viewU = Double(viewH) / Double(PlatformArt.S)
        let maxTop = Swift.max(0, Double(L.height) * Platform.tile - viewU + padUnits)
        let setting = s.phase == "set"
        let fresh = mem.round != s.round
        let my = fresh ? TrapSwap.spawn(L, me) : mem.me
        let theirSpawn = TrapSwap.spawn(L, me.other)
        let them = s.at[me.other].flatMap { $0.round == s.round ? $0 : nil }
        let their = mem.shown ?? (x: theirSpawn.x, y: theirSpawn.y)
        let t = setting ? 0 : mem.simT
        let edge = TrapSwap.edgeAt(L, t)
        // the camera: while setting, where you've dragged it (at first, the bottom); racing, a little above you,
        // with the edge in sight when it's close
        var top: Double
        if setting {
            if mem.setCam.isNaN { mem.setCam = maxTop }
            top = mem.setCam
        } else {
            var want = my.y - (viewU - padUnits) * 0.55
            if edge - my.y < viewU * 0.6 { want = Swift.max(want, edge - (viewU - padUnits) * 0.95) }
            let target = Swift.max(0, Swift.min(maxTop, want))
            if mem.cam.isNaN { mem.cam = target } else { mem.cam += (target - mem.cam) * 0.12 }
            top = mem.cam
        }
        let theme = [PlatformArt.garden, PlatformArt.castle, PlatformArt.snowy][s.round % 3]
        var fr = PlatformArt.Frame(level: L.level, theme: theme, top: top, height: viewH, t: t, clock: ck)
        fr.touched = mem.touched
        for k in s.bumped { fr.bumped[k] = mem.bumpAt[k] ?? -1 }
        for k in mem.sentBumps { fr.bumped[k] = mem.bumpAt[k] ?? -1 }
        fr.coinsTaken = Set(s.coins).union(mem.sentCoins)
        for i in mem.stomped { fr.stomped[i] = mem.stompAt[i] ?? -10 }
        fr.springs = mem.springAt
        // traps: yours faint, any that have gone off for real, your person's not at all
        for tr in s.trapsOf(.a) + s.trapsOf(.b) where s.sprung.contains(tr.key) || mem.sentSprung.contains(tr.key) {
            fr.over[tr.key] = TrapSwap.tile(tr.kind)
        }
        for tr in s.trapsOf(me) where fr.over[tr.key] == nil { fr.ghosts[tr.key] = TrapSwap.tile(tr.kind) }
        if !setting { fr.rising = edge }
        let mineLook = place.seatLook(me) ?? (me == .a ? Wardrobe.defaultA : Wardrobe.defaultB)
        let theirLook = place.seatLook(me.other) ?? (me == .a ? Wardrobe.defaultB : Wardrobe.defaultA)
        var mine = PlatformArt.Runner(look: mineLook, x: my.x, y: my.y, vx: my.vx, vy: my.vy, g: my.g, f: my.f, walk: mem.walk)
        mine.dizzy = mem.dizzy
        var theirs = PlatformArt.Runner(look: theirLook, x: their.x, y: their.y, vx: them?.vx ?? 0, vy: them?.vy ?? 0, g: them?.g ?? true, f: them?.f ?? theirSpawn.f, walk: mem.theirWalk)
        theirs.dizzy = them?.dz ?? 0
        theirs.marker = RGB("#ff7ad0")
        fr.runners = [mine, theirs]
        mem.pops.removeAll { ck - $0.at > $0.life + 0.1 }
        fr.pops = mem.pops
        let b = mem.painter.paint(fr)
        // setting traps: mark the tiles that will take the kind you've picked
        if setting && session.hostTime(now) >= s.phaseAt && !(s.ready[me] ?? false) && s.trapsOf(me).count < TrapSwap.trapsEach {
            let all = s.trapsOf(.a) + s.trapsOf(.b)
            let camY = Int((top * Double(PlatformArt.S)).rounded())
            let pulse = 140 + 80 * (0.5 + 0.5 * cos(ck * 5))
            let r0 = Swift.max(0, camY / PlatformArt.T - 1), r1 = Swift.min(L.height - 1, (camY + viewH) / PlatformArt.T + 1)
            if r0 <= r1 {
                for r in r0...r1 {
                    for c in 0..<L.cols where TrapSwap.canTrap(L, mem.kind, Platform.tileKey(c, r), all) {
                        let x = c * PlatformArt.T, y = r * PlatformArt.T - camY
                        for (dx, dy) in [(1, 1), (2, 1), (1, 2), (14, 1), (13, 1), (14, 2), (1, 14), (1, 13), (2, 14), (14, 14), (13, 14), (14, 13)] {
                            b.set(x + dx, y + dy, RGB("#ffffff"), pulse)
                        }
                    }
                }
            }
        }
        return Pixels.image(b)
    }
}
