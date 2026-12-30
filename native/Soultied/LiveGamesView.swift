import SwiftUI
import SoultiedCore

/*
 * The live games on the iPhone: Tug of War, Paper Scissors Stone and Quick Draw. You play at the same moment,
 * over the same live line as the website, so a phone can play a laptop (either one keeping the game). Around
 * each game: inviting your person, waiting for them, a three-second countdown, and who won.
 */

/* ---------- keeping a live game going while its screen is open ---------- */

struct LiveFrame<R: LiveRules, Content: View>: View {
    let place: PlaceModel
    let session: LiveSession<R>
    let title: String
    /// the two or three things to know, on the game's poster before it starts (short: a line each)
    let points: [String]
    /// the status while playing
    let playing: Text
    let now: Double
    /// how the end reads, instead of who won (for the games you play on the same side)
    var outcome: ((LiveResult) -> Text)? = nil
    /// what each of you is up to, instead of wins (for the games you play on the same side)
    var coop: ((Side) -> String)? = nil
    /// the game is taller than the screen, so it scrolls (Kitchen Rush)
    var scrolls = false
    /// the game fills the whole screen, edge to edge, with the bar floating over its top (the climbing games, which
    /// draw their own line of what's happening)
    var fullBleed = false
    /// something to pick before you invite them (Kitchen Rush: which shift)
    var setup: AnyView? = nil
    /// how tense the game is (0 to 1), and a moment to be quiet for: the music follows (GameMusic.swift)
    var heat = 0.0
    var hush = false
    /// the scene has an ending worth watching: this long (ms) before the podium comes up over it
    var encore = 0.0
    /// how many of three stars it was worth (Kitchen Rush), and whether it's an ending nobody would show off
    var stars: Int? = nil
    var hollow = false
    @ViewBuilder var content: () -> Content
    @Environment(\.dismiss) private var dismiss
    /// on FaceTime: the bar stops short of its window, and your person's name goes under it (CallWatch.swift)
    @Environment(\.callSlot) private var call

    /// the number in the countdown
    private var count: Int { max(1, Int(((session.startAt - now) / 1000).rounded(.up))) }
    /// when you won (or, playing on the same side, finished), while you were watching: a little confetti
    @State private var cheer: Date? = nil
    /// when the game ended here (for the encore)
    @State private var endedAt = 0.0

    var body: some View {
        let stage = session.stage(now: now)
        let partner = place.theirName
        // once the game's on, it fills the screen: a thin bar along the top, and the board under it
        let immersive = session.state != nil && (stage == .count || stage == .play || stage == .over)
        Group {
            if immersive { inGame(stage, partner) } else { before(stage, partner) }
        }
        .background(GameBackdrop())
        .statusBarHidden(immersive)
        .persistentSystemOverlays(immersive ? .hidden : .automatic)
        // (iOS holds back touches near the edges until they move, in case they're a swipe of its own: in a game the
        // buttons get them first, and leaving the app takes a second swipe)
        .defersSystemGestures(on: immersive ? .all : [])
        .onChange(of: session.end?.line) { _, _ in
            guard let r = session.end else { return }
            if r.winner == place.mySeat.rawValue || coop != nil {
                Haptics.success()
                Chiptune.shared.game(.win)
                let c = Date()
                cheer = c
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { if cheer == c { cheer = nil } }
            } else {
                Haptics.soft()
                Chiptune.shared.game(r.winner == "draw" ? .draw : .lose)
            }
        }
        .onChange(of: stage == .over) { _, over in endedAt = over ? now : 0 }
        // three, two, one... go
        .onChange(of: stage == .count ? count : 0) { _, n in
            if n > 0 { Chiptune.shared.game(.count) }
        }
        .onChange(of: stage == .play) { _, playing in
            if playing { Chiptune.shared.game(.go) }
        }
        .onChange(of: stage == .play ? heat : 0) { _, h in GameMusic.shared.heat = h }
        .onChange(of: stage == .play && hush) { _, h in GameMusic.shared.hush = h }
    }

    /// the game itself: the bar along the top (leave, the two of you, the music), a line on what's happening,
    /// and the board filling the rest; at the end, who won over the board
    @ViewBuilder
    private func inGame(_ stage: LiveStage, _ partner: String) -> some View {
        if fullBleed { fullScreen(stage, partner) } else { framed(stage, partner) }
    }

    /// the bar along the top: leave, the two of you, the music
    private func bar(_ partner: String) -> some View {
        HStack(spacing: 10) {
            Button("✕") { dismiss() }
                .buttonStyle(.px(.paper, small: true))
                .accessibilityLabel("Leave the game, back to all games")
            MiniChip(place: place, side: place.mySeat, note: coop?(place.mySeat)).background(Color.black.opacity(fullBleed ? 0.45 : 0).padding(-4))
            if call == nil {
                Text(coop != nil ? "&" : "vs").font(.px(13, 700)).foregroundStyle(Color.paper.opacity(0.6))
                MiniChip(place: place, side: place.mySeat.other, note: coop?(place.mySeat.other)).background(Color.black.opacity(fullBleed ? 0.45 : 0).padding(-4))
            }
            Spacer(minLength: 0)
            if session.practising { PixelTag(text: "Practice") }
            MusicToggle()
        }
        .padding(.trailing, call.map { $0.width + 6 } ?? 0)
    }

    /// on FaceTime, under its window: your person, as their player card
    private var theirCard: some View {
        MiniChip(place: place, side: place.mySeat.other, note: coop?(place.mySeat.other))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.black.opacity(0.55)))
    }

    /// the game under everything, edge to edge; the bar over its top on a soft dark band
    private func fullScreen(_ stage: LiveStage, _ partner: String) -> some View {
        ZStack(alignment: .top) {
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea()
            bar(partner)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(LinearGradient(colors: [Color.black.opacity(0.6), Color.black.opacity(0.35), Color.black.opacity(0)], startPoint: .top, endPoint: .bottom).ignoresSafeArea(edges: .top))
            if stage == .count { countdown.frame(maxHeight: .infinity) }
            if stage == .over, encore == 0 || (endedAt > 0 && now - endedAt > encore) { result(stage, partner) }
            if let c = cheer { Confetti().id(c).allowsHitTesting(false) }
        }
        .underCall { theirCard }
        .overlay(alignment: .topTrailing) { ProbeLine(now: now).padding(.top, 118) }
        .animation(.easeOut(duration: 0.2), value: stage == .count)
        .animation(.easeOut(duration: 0.2), value: stage == .over)
    }

    private func framed(_ stage: LiveStage, _ partner: String) -> some View {
        VStack(spacing: 8) {
            // (on FaceTime the bar and the line under it sit beside its window, and the board starts under it)
            VStack(spacing: 8) {
                bar(partner)
                if stage != .over {
                    (stage == .count ? Text("Get ready…") : status(stage, partner))
                        .font(.pxSmall)
                        .foregroundStyle(Color.paper.opacity(0.9))
                        .lineLimit(call == nil ? 2 : 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.trailing, call.map { $0.width + 6 } ?? 0)
                }
            }
            .frame(minHeight: call.map { $0.height + 40 } ?? 0, alignment: .top)
            ZStack {
                Group {
                    if scrolls { ScrollView { content().padding(.bottom, 12) }.scrollBounceBehavior(.basedOnSize) } else { content() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                if stage == .count { countdown }
                if stage == .over { result(stage, partner) }
                if let c = cheer { Confetti().id(c).allowsHitTesting(false) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.easeOut(duration: 0.2), value: stage == .count)
            .animation(.easeOut(duration: 0.2), value: stage == .over)
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .underCall { theirCard }
    }

    /// the number in the middle, before the game starts
    private var countdown: some View {
        VStack(spacing: 2) {
            Text("STARTING IN").font(.px(13, 700)).tracking(2).foregroundStyle(Color.muted)
            Text("\(count)").font(.px(64, 700)).foregroundStyle(Color.inkSoft)
                .contentTransition(.numericText(countsDown: true))
                .animation(.snappy(duration: 0.25), value: count)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 12)
        .pxBox(.paper, shadow: true)
        .allowsHitTesting(false)
        .transition(.scale(scale: 0.8).combined(with: .opacity))
    }

    /// who won (or how the shift went) on the podium, and what next
    private func result(_ stage: LiveStage, _ partner: String) -> some View {
        Group {
            if let r = session.result {
                VictoryView(v: Victory(place: place, kind: session.kind, winner: r.winner, together: coop != nil, line: r.line,
                                       seed: session.raw?.id ?? r.line, practising: session.practising, stars: stars, flop: hollow),
                            words: detail(r), canShare: !session.practising && !hollow, leave: { dismiss() }) { actions(stage, partner) }
                    .ignoresSafeArea(.keyboard)
            } else {
                ZStack {
                    Color.black.opacity(0.45).ignoresSafeArea()
                    VStack(spacing: 14) {
                        status(stage, partner)
                            .font(.px(19))
                            .foregroundStyle(Color.inkSoft)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        actions(stage, partner)
                        Button("All games") { dismiss() }.buttonStyle(.px(.paper, wide: true))
                    }
                    .padding(18)
                    .pxBox(.paper, shadow: true)
                    .padding(.horizontal, 24)
                }
            }
        }
        .transition(.opacity)
    }

    /// how it went, under "You win!"
    private func detail(_ r: LiveResult) -> Text {
        if let outcome { return outcome(r) }
        if r.winner == "draw" { return Text("You \(r.line).") }
        if r.winner == place.mySeat.rawValue { return Text("You \(r.line).") }
        return Text(session.practising ? "It \(r.line)." : "They \(r.line).")
    }

    /// before the game: its poster (the picture, the name, the two or three things to know), the two of you, where
    /// the invitation's got to, and the button
    /// (on a tall screen the card sits in the middle and the button at the bottom, where your thumb is)
    private func before(_ stage: LiveStage, _ partner: String) -> some View {
        VStack(spacing: 0) { GeometryReader { geo in ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    Button("← All games") { dismiss() }.buttonStyle(.px(.paper, small: true))
                    Spacer()
                    MusicToggle()
                }
                Spacer(minLength: 0)
                GamePosterCard(kind: session.kind, place: place, title: title, points: points)
                    // (only as tall as it needs: its shading would stretch to fill a tall screen)
                    .fixedSize(horizontal: false, vertical: true)
                if let setup, stage == .idle || stage == .over || !session.ready { setup }
                HStack(spacing: 12) {
                    if let coop {
                        CoopChip(place: place, side: place.mySeat, note: coop(place.mySeat))
                        CoopChip(place: place, side: place.mySeat.other, note: coop(place.mySeat.other))
                    } else {
                        PlayerChip(place: place, side: place.mySeat, match: session.raw)
                        PlayerChip(place: place, side: place.mySeat.other, match: session.raw)
                    }
                }
                .padding(.horizontal, 4)
                // (only when there's something to say: the poster says how to play)
                if stage != .idle || !session.ready || place.theirGame == session.kind {
                    status(stage, partner)
                        .foregroundStyle(Color.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .pxBox()
                }
                if !session.demo, session.match?.status == .playing, !session.mode.words.isEmpty {
                    Text(session.mode.words).font(.pxTiny).foregroundStyle(Color.paper.opacity(0.7)).frame(maxWidth: .infinity).padding(.top, -8)
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(minHeight: geo.size.height)
        }
        .scrollBounceBehavior(.basedOnSize) }
            // (always in reach: with floors and thumbs to pick, the rest can be taller than the screen)
            VStack(spacing: 10) { actions(stage, partner) }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.black.opacity(0.28).ignoresSafeArea(edges: .bottom))
        }
    }

    /// a game against the computer: nothing of it's saved or sent (LiveSession.practise)
    private func practiceButton(_ tone: PixelTone, _ words: String = "Play a practice round") -> some View {
        Button(words) {
            Haptics.tap()
            session.practise()
        }
        .buttonStyle(.px(tone, wide: true))
    }

    private func status(_ stage: LiveStage, _ partner: String) -> Text {
        if !session.ready { return say(("Best with two, and \(partner) hasn’t moved in yet. ", false), ("Try it against the computer meanwhile", true), (": it’s quick, and it doesn’t count.", false)) }
        switch stage {
        case .idle: return place.theirGame == session.kind ? say(("\(partner)’s here too. ", true), ("Start whenever you like.", false)) : say(("Ready when you are.", false))
        case .inviting: return say(("Waiting for ", false), (partner, true), (" to join. They’ll see your invitation in the room (or here, if they’re already looking).", false))
        case .invited: return say(("\(partner) wants to play \(title) with you, right now.", true))
        case .waiting: return session.partnerHere ? say(("Getting the game ready…", false)) : say(("Waiting for ", false), (partner, true), (" to open \(title)…", false))
        case .count: return say(("Get ready…", false))
        case .play: return session.partnerHere ? playing : say(("\(partner)’s screen has gone quiet. Waiting for them to come back…", false))
        case .over:
            guard let r = session.result else { return say(("That game was stopped.", false)) }
            if let outcome { return outcome(r) }
            if r.winner == "draw" { return say(("A draw!", true)) }
            if r.winner == place.mySeat.rawValue { return say(("You win!", true), (" You \(r.line).", false)) }
            if session.practising { return say(("The computer wins.", true), (" It \(r.line).", false)) }
            return say(("\(partner) wins.", true), (" They \(r.line).", false))
        }
    }

    @ViewBuilder
    private func actions(_ stage: LiveStage, _ partner: String) -> some View {
        if !session.ready {
            practiceButton(.sage)
        } else if session.practising {
            // (a practice game: another one, or the real thing)
            if stage == .over {
                VStack(spacing: 10) {
                    if place.partnerHere {
                        Button("Invite \(partner) to play") {
                            Haptics.tap()
                            session.invite()
                        }
                        .buttonStyle(.px(.sage, wide: true))
                    } else {
                        Text("Now imagine it with \(partner).").font(.pxSmall).foregroundStyle(Color.muted)
                    }
                    practiceButton(place.partnerHere ? .paper : .sage, "Practice again")
                }
            }
        } else {
            switch stage {
            case .idle, .over:
                Button(stage == .over && session.result != nil ? "Play again" : place.theirGame == session.kind ? "Start with \(partner)" : "Invite \(partner) to play") {
                    Haptics.tap()
                    session.invite()
                }
                .buttonStyle(.px(.sage, wide: true))
                if stage == .idle, !session.demo { practiceButton(.paper, "Practice on my own") }
            case .inviting:
                // (a warm-up while you wait: it stops by itself when they join)
                if !session.demo { practiceButton(.sage, "Warm up while you wait") }
                Button("Cancel") { session.cancel() }.buttonStyle(.px(.paper))
            case .invited:
                Button("Join \(partner)") {
                    Haptics.tap()
                    session.join()
                }
                .buttonStyle(.px(.sage, wide: true))
            case .waiting:
                Button("Stop") { session.cancel() }.buttonStyle(.px(.paper))
            case .count, .play:
                EmptyView()
            }
        }
    }
}

/// a small face and name, for the bar along the top of a game
struct MiniChip: View {
    let place: PlaceModel
    let side: Side
    var note: String? = nil
    var body: some View {
        HStack(spacing: 6) {
            if let l = place.seatLook(side) { HeadView(look: l, size: 26) } else { Color.paper2.frame(width: 26, height: 26) }
            VStack(alignment: .leading, spacing: 0) {
                Text(side == place.mySeat ? "You" : place.seatName(side)).font(.px(13, 700)).foregroundStyle(Color.paper).lineLimit(1)
                if let note, !note.isEmpty { Text(note).font(.pxTiny).foregroundStyle(Color.paper.opacity(0.75)).lineLimit(1) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// you and your person, and what each of you is up to (for the games you play on the same side)
struct CoopChip: View {
    let place: PlaceModel
    let side: Side
    let note: String
    var body: some View {
        HStack(spacing: 8) {
            if let l = place.seatLook(side) { HeadView(look: l, size: 32) } else { Color.paper2.frame(width: 32, height: 32) }
            VStack(alignment: .leading, spacing: 0) {
                Text(side == place.mySeat ? "You" : place.seatName(side)).font(.px(14, 700)).foregroundStyle(Color.inkSoft).lineLimit(1).minimumScaleFactor(0.8)
                Text(note.isEmpty ? " " : note).font(.pxTiny).foregroundStyle(Color.muted).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .pxBox()
    }
}

/// holds a game's session for as long as its screen is open, and keeps it moving
struct LiveHost<R: LiveRules, Screen: View>: View {
    let place: PlaceModel
    @State private var session: LiveSession<R>
    @State private var now = Values.nowMs()
    let content: (LiveSession<R>, Double) -> Screen
    @State private var calls = GameCalls.shared

    init(place: PlaceModel, kind: GameKind, rules: R, @ViewBuilder content: @escaping (LiveSession<R>, Double) -> Screen) {
        self.place = place
        _session = State(initialValue: LiveSession(kind: kind, rules: rules, place: place))
        self.content = content
    }

    var body: some View {
        content(session, now)
            .onAppear {
                UIApplication.shared.isIdleTimerDisabled = true
                session.sync()
                if Launch.invite, session.demo, session.stage() == .idle { session.invite() }
                meet()
            }
            .onDisappear {
                UIApplication.shared.isIdleTimerDisabled = false
                session.close()
            }
            // re-draws the screen and keeps the game moving, about sixty times a second
            .task {
                while !Task.isCancelled {
                    session.pulse()
                    now = Values.nowMs()
                    try? await Task.sleep(nanoseconds: 16_000_000)
                }
            }
            .onChange(of: place.games[session.kind]?.seq) { _, _ in session.sync() }
            .onChange(of: place.games[session.kind]?.id) { _, _ in
                session.sync()
                // they've asked while you're standing right here: no need to say yes to that
                if session.stage() == .invited { session.join() }
            }
            .onChange(of: calls.joining) { _, _ in meet() }
    }

    /// you tapped Join on the card that said they were here: join them, or, if they've only just walked in, ask them
    /// (they're on this screen too, so the game starts)
    private func meet() {
        guard calls.joining == session.kind else { return }
        calls.joining = nil
        guard !place.isDemo else { return }
        session.stopPractising()
        switch session.stage() {
        case .invited: session.join()
        case .idle, .over: if place.theirGame == session.kind { session.invite() }
        default: break
        }
    }
}

/// three little squares for the rounds you've won
struct Pips: View {
    let won: Int
    let of: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<of, id: \.self) { i in
                Rectangle().fill(won > i ? Color(hex: "#ffd76a") : Color.paper.opacity(0.18)).frame(width: 14, height: 14).overlay(Rectangle().strokeBorder(Color(hex: "#1b1411"), lineWidth: 2))
            }
        }
    }
}

/// a big pad you press (it counts the moment your finger lands, not when it lifts)
struct PressPad<Label: View>: View {
    var enabled = true
    let onPress: () -> Void
    @ViewBuilder var label: () -> Label

    var body: some View {
        label()
            // (every finger counts, as it lands: two thumbs pull twice as fast)
            .overlay { TouchZone(onDown: { _ in if enabled { onPress() } }) }
            .opacity(enabled ? 1 : 0.7)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if enabled { onPress() } }
    }
}

/* ---------- small pictures of a hand and a lantern (the games themselves are in ArcadeViews.swift) ---------- */

enum HandArt {
    static func glyph(_ h: Rps.Hand) -> Glyph {
        switch h {
        case .stone:
            return Glyph(["...gggg...", "..gGGGGg..", ".gGGwGGGg.", "gGGGGGGGGg", "gGGGGGGdGg", "gGGdGGGGGg", "gGGGGGGGGg", ".gGGGGGGg.", "..gggggg..", ".........."],
                         ["g": "#5c5560", "G": "#9a929e", "w": "#d6cfd8", "d": "#6e6672"])
        case .paper:
            return Glyph([".pppppp...", ".pPPPPpp..", ".pPllPPpp.", ".pPPPPPPp.", ".pPllllPp.", ".pPPPPPPp.", ".pPllllPp.", ".pPPPPPPp.", ".pppppppp.", ".........."],
                         ["p": "#a8987a", "P": "#f4ead6", "l": "#c9b896"])
        case .scissors:
            return Glyph([".s......s.", ".ss....ss.", "..ss..ss..", "...ssss...", "....hh....", "...hhhh...", "..hH..Hh..", ".hH....Hh.", ".hH....Hh.", "..hh..hh.."],
                         ["s": "#c8d3d8", "h": "#8f3b2a", "H": "#e07a5f"])
        }
    }
}

enum LanternArt {
    static let rows = ["...hh...", "..hhhh..", ".gGGGGg.", "gGGwGGGg", "gGGGGGGg", "gGGGGGGg", "gGGGGGGg", ".gGGGGg.", "..hhhh..", "...hh..."]
    static let lit = Glyph(rows, ["h": "#8a6a36", "g": "#e2a33a", "G": "#ffd76a", "w": "#fffbe6"])
    static let dark = Glyph(rows, ["h": "#5a4632", "g": "#3a3340", "G": "#4a4252", "w": "#5c5468"])
}
