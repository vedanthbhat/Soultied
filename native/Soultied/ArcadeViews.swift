import SwiftUI
import SoultiedCore

/*
 * Tug of War, Paper Scissors Stone and Quick Draw on the iPhone (and Copy Me, in CopyMeViews.swift), each in a scene that
 * fills the screen (SoultiedCore's GameStages; the rules are LiveGames.swift). Remade on 28 Dec: they were a green box, a
 * grey panel and a black rectangle, from when the games first came over from the website.
 */

/* ---------- the pieces they share ---------- */

/// the last picture a stage painted (they're redrawn at most forty times a second, however often the screen is)
final class StageBrush<S: GameStageBase> {
    let stage: S
    private var at = 0.0
    private var size = 0
    private var last: CGImage?
    init(_ s: S) { stage = s }

    func image(_ now: Double, _ rows: Int, _ paint: (S) -> PixelBuffer) -> CGImage? {
        if let last, rows == size, now >= at, now - at < 24 { return last }
        last = Pixels.image(paint(stage))
        at = now
        size = rows
        return last
    }
}

/// a stage filling the screen, with what's over it: `top` for the score, `bottom` for the buttons
struct StageScreen<Top: View, Bottom: View>: View {
    /// the picture: how many rows it needs, and the row the bar along the top ends at
    let picture: (_ rows: Int, _ top: Int) -> CGImage?
    /// a finger landing anywhere on the scene
    var onPress: (() -> Void)? = nil
    var pressLabel = ""
    @ViewBuilder var top: () -> Top
    @ViewBuilder var bottom: () -> Bottom
    @Environment(\.callSlot) private var call

    var body: some View {
        GeometryReader { g in
            let bar = max(CallSize.screenTop, 44) + 50
            let k = Double(GameStageBase.width) / max(1, g.size.width)
            ZStack(alignment: .top) {
                Group {
                    if let img = picture(GameStageBase.rows(g.size.width, g.size.height), Int(bar * k)) {
                        Image(decorative: img, scale: 1).resizable().interpolation(.none)
                    } else { Color(hex: "#2a1a24") }
                }
                .frame(width: g.size.width, height: g.size.height)
                if let onPress {
                    Color.clear
                        .contentShape(Rectangle())
                        .overlay { TouchZone(onDown: { _ in onPress() }) }
                        .accessibilityElement()
                        .accessibilityLabel(pressLabel)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { onPress() }
                }
                top()
                    .padding(.horizontal, 14)
                    .padding(.top, bar + 8)
                    .padding(.trailing, call.map { $0.width + 4 } ?? 0)
                bottom()
                    .padding(.horizontal, 14)
                    .padding(.bottom, max(CallSize.screenBottom, 12) + 10)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// words over a scene, on a dark ground so they read whatever's behind them
struct StageWords: View {
    let words: Text
    var size: CGFloat = 14
    var body: some View {
        words
            .font(.px(size, 700))
            .foregroundStyle(Color.paperHi)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.6))
    }
}

/// one big word in the middle of things (HEAVE!, NOW!), with an edge so it reads over anything
struct StageShout: View {
    let word: String
    var color = Color.paperHi
    var size: CGFloat = 46
    var body: some View {
        ZStack {
            ForEach(0..<4, id: \.self) { k in
                Text(word).foregroundStyle(Color(hex: "#1b1411")).offset(x: k % 2 == 0 ? -3 : 3, y: k < 2 ? -3 : 3)
            }
            Text(word).foregroundStyle(color)
        }
        .font(.px(size, 700))
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .allowsHitTesting(false)
    }
}

/// the rounds each of you has won, either side of the screen
private struct RoundScore: View {
    let mine: Int
    let theirs: Int
    let of: Int
    var body: some View {
        HStack {
            Pips(won: mine, of: of).padding(7).background(Color.black.opacity(0.55))
            Spacer()
            Pips(won: theirs, of: of).padding(7).background(Color.black.opacity(0.55))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("You have won \(mine), they have won \(theirs)")
    }
}

/// a bar running out
struct TimeBar: View {
    /// 0 to 1
    let left: Double
    let short: Bool
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Color.black.opacity(0.55)
                (short ? Color(hex: "#ff6a4a") : Color(hex: "#ffd76a")).frame(width: (g.size.width - 6) * min(1, max(0, left))).padding(3)
            }
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }
}

extension PlaceModel {
    /// the two of you, on a scene (you're always on the left)
    var stageLooks: (me: AvatarConfig, them: AvatarConfig) {
        (seatLook(mySeat) ?? (mySeat == .a ? Wardrobe.defaultA : Wardrobe.defaultB),
         seatLook(mySeat.other) ?? (mySeat == .a ? Wardrobe.defaultB : Wardrobe.defaultA))
    }
}

/* ---------- Tug of War ---------- */

struct TugGameView: View {
    let place: PlaceModel
    var body: some View {
        LiveHost(place: place, kind: .tug, rules: Tug()) { session, now in TugBoard(place: place, session: session, now: now) }
    }
}

private struct TugBoard: View {
    let place: PlaceModel
    let session: LiveSession<Tug>
    let now: Double

    private final class Memory {
        let brush = StageBrush(TugStage())
        /// my taps this game
        var game = ""
        var mine = 0
        var tapAt = -1e9
        /// theirs, and when the last one showed
        var theirs = 0
        var theirAt = -1e9
        /// the last heave I got, when, and the last one called (so each one's announced once)
        var got = 0
        var gotAt = -1e9
        var called = ""
        var endAt = 0.0
        var warned = 0
    }
    @State private var memory = Memory()

    private var me: Side { place.mySeat }

    var body: some View {
        let s = session.state
        let secs = s.map { min(Int(Tug.durationMs / 1000), max(0, Int(((session.local($0.endsAt) - now) / 1000).rounded(.up)))) } ?? Int(Tug.durationMs / 1000)
        let call = s?.call(session.hostTime(now))
        LiveFrame(place: place, session: session, title: "Tug of War",
                  points: ["Tap anywhere, as fast as you can (two thumbs help).", "When it says HEAVE, be quick: that tap pulls five times as hard.", "Whoever’s pulled over goes in the mud."],
                  playing: say(("Tap, tap, tap!", true), (" \(secs)s left.", false)), now: now,
                  fullBleed: true, heat: secs <= 7 ? 1 : 0, encore: 1600) {
            StageScreen(picture: { rows, top in picture(s, call?.what ?? "", rows, top) }, onPress: tap, pressLabel: "Tap to pull") {
                VStack(spacing: 10) {
                    HStack(alignment: .top) {
                        count("You", max(memory.mine, s?.taps[me] ?? 0))
                        Spacer()
                        Text("\(secs)").font(.px(30, 700)).monospacedDigit()
                            .foregroundStyle(secs <= 5 ? Color(hex: "#ff9a7a") : Color.paperHi)
                            .padding(.horizontal, 12).padding(.vertical, 2)
                            .background(Color.black.opacity(0.6))
                            .accessibilityLabel("\(secs) seconds left")
                        Spacer()
                        count(place.theirName, s?.taps[me.other] ?? 0)
                    }
                    if s?.winner == nil {
                        if now - memory.gotAt < 900 {
                            StageShout(word: "+\(Tug.heavePull)!", color: Color(hex: "#b9f08a"))
                        } else if call?.what == "heave", memory.got != call?.n {
                            StageShout(word: "HEAVE!", color: Color(hex: "#ffe14a"), size: 58)
                        } else if call?.what == "hold" {
                            StageShout(word: "Ready…", size: 38)
                        }
                    }
                }
                .allowsHitTesting(false)
            } bottom: {
                Text(session.stage(now: now) == .play ? "TAP!" : "Get ready…")
                    .font(.px(40, 700))
                    .foregroundStyle(Color.paperHi)
                    .frame(maxWidth: .infinity, minHeight: 104)
                    // (a shape, not a colour: on an iPhone a colour touching the safe area runs on down to the edge of the screen)
                    .background(Rectangle().fill(call?.what == "heave" ? Color(hex: "#d9475b") : Color.sage))
                    .overlay(alignment: .top) { Color.white.opacity(0.25).frame(height: 5).padding(4) }
                    .overlay(alignment: .bottom) { Color.black.opacity(0.25).frame(height: 7).padding(4) }
                    .overlay(Rectangle().strokeBorder(Color(hex: "#1b1411"), lineWidth: 4))
                    .offset(y: now - memory.tapAt < 60 ? 5 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .opacity(s?.winner == nil ? 1 : 0)
            }
        }
        .onChange(of: now) { _, t in watch(t) }
    }

    private func count(_ name: String, _ n: Int) -> some View {
        VStack(spacing: 0) {
            Text("\(n)").font(.px(20, 700)).monospacedDigit()
            Text(name).font(.pxTiny).lineLimit(1).opacity(0.8)
        }
        .foregroundStyle(Color.paperHi)
        .frame(width: 76)
        .padding(.vertical, 5)
        .background(Color.black.opacity(0.55))
        .accessibilityElement(children: .combine)
    }

    private func picture(_ s: Tug.State?, _ call: String, _ rows: Int, _ top: Int) -> CGImage? {
        let mem = memory
        // + towards me: on my screen I'm always on the left
        var l = TugStage.Look(pos: s.map { me == .a ? $0.pos : -$0.pos } ?? 0)
        l.call = call
        l.tapped = (now - mem.tapAt) / 1000
        l.theirs = (now - mem.theirAt) / 1000
        if let w = s?.winner {
            l.end = w == "draw" ? 0 : w == me.rawValue ? 1 : -1
            l.endAge = mem.endAt > 0 ? (now - mem.endAt) / 1000 : 0
        }
        let looks = place.stageLooks
        return mem.brush.image(now, rows) { $0.paint(l, me: looks.me, them: looks.them, H: rows, top: top + 4, clock: now / 1000) }
    }

    /// notice what's changed since the last look: their taps, a heave being called, the end
    private func watch(_ t: Double) {
        let mem = memory
        guard let s = session.state else { return }
        let id = session.match?.id ?? "practice"
        if mem.game != id || (s.taps[me] ?? 0) == 0 && mem.mine > 40 {
            mem.game = id
            mem.mine = 0
            mem.theirs = 0
            mem.got = 0
            mem.called = ""
            mem.endAt = 0
        }
        let n = s.taps[me.other] ?? 0
        if n != mem.theirs { mem.theirs = n; mem.theirAt = t }
        if s.winner != nil {
            if mem.endAt == 0 { mem.endAt = t; Chiptune.shared.game(.splash) }
            return
        }
        mem.endAt = 0
        if let c = s.call(session.hostTime(t)) {
            let key = "\(c.what)\(c.n)"
            if key != mem.called {
                mem.called = key
                if c.what == "heave" {
                    UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                    Chiptune.shared.game(.heave)
                } else { Chiptune.shared.game(.rise) }
            }
        }
    }

    private func tap() {
        let t = Values.nowMs()
        guard let s = session.state, s.winner == nil, session.stage(now: t) == .play else { return }
        let mem = memory
        var by = 1
        if let c = s.call(session.hostTime(t)), c.what == "heave", mem.got != c.n {
            mem.got = c.n
            mem.gotAt = t
            by = Tug.heavePull
            Haptics.success()
        }
        mem.mine = max(mem.mine, s.taps[me] ?? 0) + by
        mem.tapAt = t
        session.act(Tug.Act(taps: mem.mine), fast: true)
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.6)
        Chiptune.shared.game(.tap)
    }
}

/* ---------- Paper, Scissors, Stone ---------- */

struct RpsGameView: View {
    let place: PlaceModel
    var body: some View {
        LiveHost(place: place, kind: .rps, rules: Rps()) { session, now in RpsBoard(place: place, session: session, now: now) }
    }
}

private struct RpsBoard: View {
    let place: PlaceModel
    let session: LiveSession<Rps>
    let now: Double

    private final class Memory {
        let brush = StageBrush(HandsStage())
        var game = ""
        /// the round last revealed here, and when
        var round = 0
        var at = 0.0
        /// what they've gone for so far this game
        var theirs: [Rps.Hand] = []
        var counted = -1
    }
    @State private var memory = Memory()

    private var me: Side { place.mySeat }

    var body: some View {
        let s = session.state
        let partner = place.theirName
        let picking = session.stage(now: now) == .play && s?.phase == "pick" && s?.winner == nil
        let myPick = s?.picks[me]
        let theyPicked = s?.picks[me.other] != nil
        let shown = s?.phase == "show" ? s?.last : nil
        let left = s.map { max(0, session.local($0.pickUntil) - now) } ?? 0
        let stake = s?.stake ?? 1
        LiveFrame(place: place, session: session, title: "Paper, Scissors, Stone",
                  points: ["\(Int(Rps.pickMs / 1000)) seconds to pick, then you both see at once.", "Pick the same and the next round’s worth more.", "First to \(Rps.toWin) wins. Keep an eye on what they like."],
                  playing: words(s, shown, myPick, theyPicked, partner), now: now, fullBleed: true, heat: stake > 1 ? 1 : 0, encore: 900) {
            StageScreen(picture: { rows, _ in picture(s, shown, myPick, theyPicked, rows) }) {
                VStack(spacing: 10) {
                    RoundScore(mine: s?.score[me] ?? 0, theirs: s?.score[me.other] ?? 0, of: Rps.toWin)
                    if stake > 1, s?.winner == nil {
                        StageWords(words: Text("This round’s worth \(stake)!").foregroundStyle(Color(hex: "#ffe14a")), size: 17)
                    }
                    StageWords(words: words(s, shown, myPick, theyPicked, partner))
                }
            } bottom: {
                VStack(spacing: 10) {
                    if !memory.theirs.isEmpty {
                        HStack(spacing: 6) {
                            Text("\(partner) so far").font(.px(12, 700)).foregroundStyle(Color.paperHi).lineLimit(1)
                            ForEach(Array(memory.theirs.suffix(6).enumerated()), id: \.offset) { _, h in GlyphView(glyph: HandArt.glyph(h), scale: 2) }
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Color.black.opacity(0.55))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(partner) has gone " + memory.theirs.suffix(6).map(\.name).joined(separator: ", "))
                    }
                    TimeBar(left: s?.phase == "pick" ? left / (s?.pickMs ?? Rps.pickMs) : 0, short: left < 1500).opacity(s?.phase == "pick" ? 1 : 0)
                    HStack(spacing: 10) {
                        ForEach(Rps.hands, id: \.self) { h in pick(h, s, picking, myPick) }
                    }
                }
                .opacity(s?.winner == nil ? 1 : 0)
            }
        }
        .onChange(of: now) { _, t in watch(t) }
        .onChange(of: s?.phase == "show" ? s?.round : nil) { _, r in
            guard r != nil else { return }
            Chiptune.shared.game(.hit)
            guard let w = s?.last?.winner else { return }
            if w == me { Haptics.success() } else { Haptics.soft() }
            Chiptune.shared.game(w == me ? .point : .miss)
        }
    }

    private static var pictures: [String: CGImage] = [:]
    /// your own hand, doing it
    private func art(_ h: Rps.Hand) -> CGImage? {
        let look = place.stageLooks.me, key = "\(h.rawValue)\(look.hashValue)"
        if let c = Self.pictures[key] { return c }
        if Self.pictures.count > 12 { Self.pictures.removeAll() }
        let c = Pixels.image(HandsStage.button(h, look))
        Self.pictures[key] = c
        return c
    }

    private func pick(_ h: Rps.Hand, _ s: Rps.State?, _ picking: Bool, _ myPick: Rps.Hand?) -> some View {
        // (an older app's game can ban a hand for the round)
        let banned = s?.phase == "pick" && s?.banned == h
        return Button {
            guard picking, myPick == nil, !banned, let s else { return }
            Haptics.tap()
            Chiptune.shared.game(.pick)
            session.act(Rps.Act(round: s.round, hand: h))
        } label: {
            VStack(spacing: 6) {
                if let img = art(h) { Image(decorative: img, scale: 1).resizable().interpolation(.none).aspectRatio(contentMode: .fit) }
                Text(banned ? "Banned" : h.name).font(.px(16, 700)).foregroundStyle(Color.inkSoft)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .pxBox(myPick == h ? .butter : .paper)
            .opacity(banned ? 0.4 : !picking || (myPick != nil && myPick != h) ? 0.6 : 1)
        }
        .buttonStyle(.plain)
        .disabled(!picking || myPick != nil || banned)
        .accessibilityLabel(banned ? "\(h.name), banned this round" : h.name)
    }

    private func picture(_ s: Rps.State?, _ shown: (hands: [Side: Rps.Hand], winner: Side?)?, _ myPick: Rps.Hand?, _ theyPicked: Bool, _ rows: Int) -> CGImage? {
        var l = HandsStage.Look()
        l.mine = shown?.hands[me] ?? myPick
        l.theirs = shown?.hands[me.other]
        l.theyPicked = theyPicked
        l.shown = shown != nil
        l.age = (now - memory.at) / 1000
        l.won = shown?.winner == nil ? 0 : shown?.winner == me ? 1 : -1
        l.stake = s?.stake ?? 1
        if let w = s?.winner { l.shown = true; l.age = 2; l.won = w == me ? 1 : -1; l.mine = s?.last?.hands[me]; l.theirs = s?.last?.hands[me.other] }
        let looks = place.stageLooks
        return memory.brush.image(now, rows) { $0.paint(l, me: looks.me, them: looks.them, H: rows, clock: now / 1000) }
    }

    private func watch(_ t: Double) {
        let mem = memory
        guard let s = session.state else { return }
        let id = session.match?.id ?? "practice"
        if mem.game != id || s.round < mem.round { mem.game = id; mem.round = 0; mem.theirs = [] }
        if s.phase == "show", mem.round != s.round {
            mem.round = s.round
            mem.at = t
            if let h = s.last?.hands[me.other] { mem.theirs.append(h) }
        }
    }

    private func words(_ s: Rps.State?, _ shown: (hands: [Side: Rps.Hand], winner: Side?)?, _ myPick: Rps.Hand?, _ theyPicked: Bool, _ partner: String) -> Text {
        if let shown {
            let mine = shown.hands[me], theirs = shown.hands[me.other]
            switch (mine, theirs) {
            case (nil, nil): return say(("Neither of you picked in time. Again!", false))
            case (nil, _): return say(("You didn’t pick in time, so \(partner) takes it.", false))
            case (_, nil): return say(("\(partner) didn’t pick in time, so you take it.", false))
            case let (m?, t?):
                if m == t { return say(("Both \(m.name.lowercased())! \((s?.stake ?? 0) == 0 ? "Nobody scores." : (s?.stake ?? 1) < Rps.maxStake ? "The next one’s worth more." : "Again!")", true)) }
                if shown.winner == me { return say(("Your \(m.name.lowercased()) beats their \(t.name.lowercased())!", true)) }
                return say(("Their \(t.name.lowercased()) beats your \(m.name.lowercased()).", false))
            }
        }
        let round = s?.round ?? 1
        if myPick != nil { return say(("Round \(round). ", false), (theyPicked ? "Both picked!" : "Waiting for \(partner) to pick…", false)) }
        return say(("Round \(round). ", false), ("Pick one!", true), (theyPicked ? " \(partner) has picked." : "", false))
    }
}

/* ---------- Quick Draw ---------- */

struct QuickDrawGameView: View {
    let place: PlaceModel
    var body: some View {
        LiveHost(place: place, kind: .quickdraw, rules: QuickDraw()) { session, now in QuickDrawBoard(place: place, session: session, now: now) }
    }
}

private struct QuickDrawBoard: View {
    let place: PlaceModel
    let session: LiveSession<QuickDraw>
    let now: Double
    /// when the lantern lit on this screen, this round (the reaction is timed from then)
    @State private var litLocal: (round: Int, t: CFTimeInterval)?
    @State private var tapped = 0
    /// the fastest you've ever been, on this phone
    @AppStorage("quickdraw.best") private var best = 0

    private final class Memory {
        let brush = StageBrush(DrawStage())
        var round = 0
        var at = 0.0
        var flicked = 0
        /// tapped at the flicker this round
        var fooled = 0
        /// this round was the fastest ever
        var record = 0
    }
    @State private var memory = Memory()

    private var me: Side { place.mySeat }

    var body: some View {
        let s = session.state
        let partner = place.theirName
        let playingRound = s?.phase == "play" && s?.winner == nil
        let lit = playingRound && litLocal?.round == s?.round
        let myTap = s?.phase == "play" ? s?.taps[me] : nil
        let flick = playingRound && !lit && flickering(s, now)
        LiveFrame(place: place, session: session, title: "Quick Draw",
                  points: ["Wait for the lantern to light up yellow.", "Then tap anywhere, fast. Too soon and you lose the round.", "From round two it might flicker pink, just to catch you out."],
                  playing: say(("Wait for the light.", false)), now: now, fullBleed: true, hush: playingRound && !lit, encore: 900) {
            StageScreen(picture: { rows, _ in picture(s, lit, flick, myTap, rows) }, onPress: tap, pressLabel: "Tap when the lantern lights") {
                VStack(spacing: 10) {
                    RoundScore(mine: s?.score[me] ?? 0, theirs: s?.score[me.other] ?? 0, of: s?.toWin ?? QuickDraw.toWin)
                    let b = big(s, myTap, lit, partner)
                    StageShout(word: b.0, color: b.1, size: lit && myTap == nil ? 60 : 36)
                }
                .allowsHitTesting(false)
            } bottom: {
                VStack(spacing: 8) {
                    if let s, s.phase == "show", let l = s.last {
                        HStack(spacing: 10) {
                            time("You", l.taps[me], l.winner == me)
                            time(partner, l.taps[me.other], l.winner == me.other)
                        }
                    }
                    if best > 0 { StageWords(words: Text(memory.record == s?.round && s?.phase == "show" ? "Your fastest ever!" : "Your fastest: \(best) ms"), size: 13) }
                }
                .allowsHitTesting(false)
            }
        }
        .onChange(of: now) { _, t in light(t) }
        .onChange(of: s?.phase == "show" ? s?.round : nil) { _, r in
            guard r != nil, let w = s?.last?.winner else { return }
            if w == me { Haptics.success() } else { Haptics.soft() }
            Chiptune.shared.game(w == me ? .point : .miss)
        }
    }

    private func time(_ name: String, _ t: QuickDraw.Tap?, _ won: Bool) -> some View {
        VStack(spacing: 2) {
            Text(t?.words ?? "no tap").font(.px(22, 700)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(name).font(.px(12, 600)).lineLimit(1).opacity(0.8)
        }
        .foregroundStyle(won ? Color(hex: "#2a1a24") : Color.paperHi)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(won ? Color(hex: "#ffd76a") : Color.black.opacity(0.6))
        .overlay(Rectangle().strokeBorder(Color(hex: "#1b1411"), lineWidth: 3))
        .accessibilityElement(children: .combine)
    }

    /// the lantern flickering for a moment before it really lights
    private func flickering(_ s: QuickDraw.State?, _ t: Double, late: Double = 0) -> Bool {
        guard let f = s?.fakeAt, f > 0 else { return false }
        let at = session.local(f)
        return t >= at && t < at + QuickDraw.fakeMs + late
    }

    private func picture(_ s: QuickDraw.State?, _ lit: Bool, _ flick: Bool, _ myTap: QuickDraw.Tap?, _ rows: Int) -> CGImage? {
        var l = DrawStage.Look()
        let over = s?.phase == "show" || s?.winner != nil
        l.lamp = lit || (over && litLocal?.round == s?.round) ? .lit : flick ? .flicker : .dark
        if let t = litLocal?.t { l.litAge = CACurrentMediaTime() - t }
        l.mine = myTap != nil
        l.theirs = s?.phase == "play" && s?.taps[me.other] != nil
        if over {
            l.won = s?.last?.winner.map { $0 == me ? 1 : -1 } ?? 0
            l.age = (now - memory.at) / 1000
        }
        let looks = place.stageLooks
        return memory.brush.image(now, rows) { $0.paint(l, me: looks.me, them: looks.them, H: rows, clock: now / 1000) }
    }

    /// light the lantern on this screen at its moment, and remember exactly when
    private func light(_ t: Double) {
        guard let s = session.state else { return }
        let mem = memory
        if s.round < mem.round { mem.round = 0; mem.flicked = 0; mem.fooled = 0; mem.record = 0; litLocal = nil; tapped = 0 }
        if s.phase == "show", mem.round != s.round { mem.round = s.round; mem.at = t }
        guard s.phase == "play", s.winner == nil, litLocal?.round != s.round else { return }
        if t >= session.local(s.litAt) {
            litLocal = (s.round, CACurrentMediaTime())
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
            Chiptune.shared.game(.bell)
        } else if mem.flicked != s.round, flickering(s, t) {
            mem.flicked = s.round
            Chiptune.shared.game(.crackle)
        }
    }

    private func tap() {
        let t = Values.nowMs()
        guard let s = session.state, s.phase == "play", s.winner == nil, session.stage(now: t) == .play, tapped != s.round else { return }
        tapped = s.round
        if let l = litLocal, l.round == s.round {
            let ms = Int(((CACurrentMediaTime() - l.t) * 1000).rounded())
            if ms >= 80, best == 0 || ms < best { best = ms; memory.record = s.round }
            session.act(QuickDraw.Act(.ms(ms), round: s.round))
        } else {
            if flickering(s, t, late: 450) { memory.fooled = s.round }
            session.act(QuickDraw.Act(.early, round: s.round))
        }
    }

    private func big(_ s: QuickDraw.State?, _ myTap: QuickDraw.Tap?, _ lit: Bool, _ partner: String) -> (String, Color) {
        guard let s else { return ("Wait for it…", .paperHi) }
        if s.phase == "play" {
            if let myTap { return (myTap == .early ? "Too soon!" : myTap.words, .paperHi) }
            return lit ? ("NOW!", Color(hex: "#ffe14a")) : ("Wait for it…", .paperHi)
        }
        guard let l = s.last else { return ("Wait for it…", .paperHi) }
        if l.taps[me] == .early { return (memory.fooled == s.round ? "The flicker got you!" : "Too soon!", Color(hex: "#ffb0c8")) }
        if l.winner == me { return (l.taps[me.other] == .early ? "\(partner) jumped!" : "You got it!", Color(hex: "#b9f08a")) }
        return l.winner != nil ? ("\(partner) got it", .paperHi) : ("Nobody this time", .paperHi)
    }
}
