import SwiftUI
import SoultiedCore

/// the tabs along the bottom (the wall opens from the pictures over the couch, and its card on Home)
enum AppTab: String, CaseIterable, Identifiable {
    case home, letters, watch, play, us
    var id: String { rawValue }
    var label: String {
        switch self {
        case .home: return "Home"
        case .letters: return "Letters"
        case .watch: return "Watch"
        case .play: return "Play"
        case .us: return "Us"
        }
    }
    var glyph: Glyph {
        switch self {
        case .home: return Icons.home
        case .letters: return Icons.envelope
        case .watch: return Icons.tv
        case .play: return Icons.play
        case .us: return Icons.us
        }
    }
}

/// what the room can open as a sheet (sideways, or from a tap on the couch)
enum RoomSheet: String, Identifiable {
    case me, them, invite, letters, wall, decor, play, us, music, watch, pet, chat
    /// the decor catalogue, open at the pet (choosing a different one, or naming it)
    case petDecor
    /// the wall, open at the doodle pad, the photos, the voice notes or the memories (a tap on a home-screen widget)
    case doodle, photos, countdown, voices, memories
    var id: String { rawValue }
    /// a menu (frosted, like the floating cards) rather than a whole page (a tab's view, up while the room's sideways)
    var isMenu: Bool {
        switch self {
        case .me, .them, .invite, .decor, .music, .pet, .petDecor, .countdown: true
        case .letters, .wall, .play, .us, .watch, .chat, .doodle, .photos, .voices, .memories: false
        }
    }
}

struct MainView: View {
    let app: AppModel
    let place: PlaceModel
    @State private var tab: AppTab = MainView.takeResume() ?? AppTab(rawValue: Launch.tab ?? "") ?? .home
    /// the tab to come back to when the app's drawn again (after picking a new look in Us), and to show the
    /// picker there
    static var resume: AppTab?
    static var showLooks = false
    private static func takeResume() -> AppTab? {
        defer { resume = nil }
        return resume
    }
    @State private var sheet: RoomSheet? = Launch.sheet.flatMap { RoomSheet(rawValue: $0) }
    /// the menus open as floating cards over everything (FloatingCard.swift); the pages as sheets
    @State private var card = FloatingCard.shared
    @State private var lettersStart: LettersTab = .today
    @State private var game: GameKind? = Launch.game.flatMap { GameKind(rawValue: $0) }
    @State private var escape = Launch.escape
    /// what the last update brought, once (WhatsNew.swift)
    @State private var whatsNew = false
    @State private var tour = Tour.shared
    @State private var covers = Covers.shared
    /// your person's at a game, and you've said you'll join them (GameCalls.swift)
    @State private var calls = GameCalls.shared
    @State private var widgetLink = WidgetLink.shared
    /// a tapped notification, to open where it's about (Push.swift)
    @State private var push = Push.shared
    @State private var joinInstead = JoinInstead.shared
    /// something put on over SharePlay, from a FaceTime call: straight to Watch (SharePlay.swift)
    @State private var shareplay = SharePlay.shared
    /// what Watch together's on (YouTube's TV turns sideways into a big screen)
    @AppStorage("soultied_watch_service") private var watchService = WatchService.youtube.rawValue
    @Environment(\.verticalSizeClass) private var vertical

    private var sideways: Bool { vertical == .compact }
    /// Home, turned sideways with nothing over it: the whole room
    private var roomSideways: Bool { sideways && tab == .home && covers.up == 0 && game == nil && !escape }
    /// Watch together's YouTube, turned sideways: the TV, big (WatchView), with no tab bar
    private var tvSideways: Bool { sideways && tab == .watch && watchService == WatchService.youtube.rawValue && covers.up == 0 && game == nil && !escape }
    /// which ways the screen may turn here: Home's room and YouTube's TV turn; the rest stays upright (a game,
    /// an escape room); a show from Netflix or Prime has its own say (StreamView)
    private var turns: UIInterfaceOrientationMask {
        if covers.up > 0 || game != nil || escape { return .portrait }
        if tab == .home { return .allButUpsideDown }
        if tab == .watch && watchService == WatchService.youtube.rawValue { return .allButUpsideDown }
        return .portrait
    }

    /// the tabs, and everything that opens over them (apart from what they listen for, below: all in one, it was more
    /// than Xcode would work out)
    private var screens: some View {
        ZStack(alignment: .bottom) {
            // the tabs stay put while the room shows sideways, so whatever they have open stays open when the
            // phone turns (Netflix going sideways used to close it)
            VStack(spacing: 0) {
                ZStack {
                    HomeView(place: place, paused: tab != .home || sheet != nil || card.content != nil || game != nil || roomSideways, listening: tab == .home && game == nil && !escape && !roomSideways, go: go, onRoom: { open($0, sheet: false) }, invite: { sheet = .invite }, openGame: { k in
                        if place.canPlay(k) { game = k } else { PlusGate.shared.show(.game(k.info.name)) }
                    }, chat: { sheet = .chat })
                        .opacity(tab == .home ? 1 : 0)
                        .allowsHitTesting(tab == .home)
                    if tab == .letters { LettersView(place: place, start: lettersStart) }
                    if tab == .watch { WatchView(place: place) }
                    if tab == .play { PlayView(place: place) }
                    if tab == .us { UsView(app: app, place: place) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // (a page scrolling up goes under this, not through the clock)
                .overlay(alignment: .top) { if !sideways { ClockShade() } }
                // on a call: FaceTime's window gets a frame of its own on every tab (CallWatch.swift)
                .callAware(place)
                // your person's gone to play something: here, and on everything that opens over this
                .gameCalls(place)
                // Soultied Plus, when something under the tabs asks for it (Plus.swift)
                .plusSheet(place)
                if !tvSideways { TabBar(tab: $tab, place: place) }
            }
            .opacity(roomSideways ? 0 : 1)
            .allowsHitTesting(!roomSideways)
            .accessibilityHidden(roomSideways)
            if roomSideways {
                RoomScene(place: place, couchOnly: false) { open($0, sheet: true) }
                    .ignoresSafeArea()
            }
            Toasts(place: place, onHome: roomSideways || (tab == .home && sheet == nil && card.content == nil), onLetter: { go(.letters) })
                .padding(.bottom, roomSideways || tvSideways ? 12 : 84)
            // a card floating over everything, with the screen blurred behind it (the Us tiles: FloatingCard.swift)
            FloatingCardHost()
            if whatsNew { WhatsNewCard(place: place, close: closeWhatsNew) }
            // (the screenshots: the end of a game)
            if let p = Launch.podium { PodiumDemo(place: place, show: p) }
        }
        .onChange(of: tab) { _, _ in FloatingCard.shared.close() }
        .fullScreenCover(isPresented: $escape) { EscapeScreen(place: place).callAware(place, style: .game).gameCalls(place) }
        // a page (letters, the wall, games, Us, watch) opens as a sheet; a menu floats up as a card
        .sheet(item: Binding(get: { sheet.flatMap { $0.isMenu ? nil : $0 } }, set: { sheet = $0 })) { s in
            sheetView(s)
                .gameCalls(place)
                // (a menu opened from a page floats up over the page)
                .overlay { FloatingCardHost() }
                .presentationDragIndicator(.visible)
                .presentationBackground(Color.paper)
        }
        .onChange(of: sheet) { _, s in if let s, s.isMenu { showMenu(s) } }
        .onAppear {
            // (opened straight away, for the screenshots)
            if let s = sheet, s.isMenu { DispatchQueue.main.async { showMenu(s) } }
        }
        .fullScreenCover(item: $game) { k in GameScreen(place: place, kind: k).callAware(place, style: .game).gameCalls(place) }
    }

    var body: some View {
        screens
        // the record player: its sound follows the place's record, whichever tab you're on
        .onAppear {
            RecordDeck.shared.attach(place)
            PlusStore.shared.start(place)
            Push.shared.use(place)
            // you've just sat down in the seat they saved you: tell them
            if app.justJoined {
                app.justJoined = false
                place.nudger?("joined", [:])
            }
            openFromPush()
            if Launch.plus { PlusGate.shared.reason = .plain }
            // the free week just ended: say so, once (Plus.swift)
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(4))
                FreeWeekEnd.check(place)
            }
            if Launch.demo && Launch.record { place.playRecord() }
            if Launch.demo, let s = Launch.song { _ = place.playSong(s) }
        }
        .modifier(RoomMusicPlayback(place: place))
        .onChange(of: place.turntable) { _, _ in RecordDeck.shared.sync() }
        .onChange(of: push.open) { _, _ in openFromPush() }
        .onChange(of: calls.go) { _, k in goPlay(k) }
        // an invite, while you're in a place of your own (JoinInstead.swift)
        .onAppear { openInvite() }
        .onChange(of: app.pendingJoin) { _, _ in openInvite() }
        .onChange(of: joinInstead.asked) { _, _ in
            card.show(boxed: true) { JoinInsteadCard(app: app, place: place, code: "") }
        }
        .onChange(of: shareplay.incoming?.videoId) { _, id in
            guard id != nil, !place.isDemo else { return }
            game = nil
            escape = false
            sheet = nil
            watchService = WatchService.youtube.rawValue
            tab = .watch
        }
        .onDisappear { RecordDeck.shared.detach() }
        // the first-run tour: what to tap to go where (Tour.swift)
        .overlayPreferenceValue(TourSpots.self) { spots in
            Group {
                if tour.active && !sideways && sheet == nil && card.content == nil && game == nil && !escape {
                    TourOverlay(tour: tour, place: place, spots: spots)
                } else if tab == .home && !sideways && sheet == nil && card.content == nil && game == nil && !escape && !place.isDemo && RoomHints.wanted {
                    // a new place: the letter, the record player and the pet glow until they've been opened
                    RoomHints(spots: spots)
                }
            }
        }
        .onAppear { tour.offer(place: place) }
        .task { await sayWhatsNew() }
        .onChange(of: place.ready) { _, _ in tour.offer(place: place) }
        // the home-screen widgets: keep them up to date, and open what a tap on one asks for (WidgetBridge.swift)
        .modifier(WidgetSync(place: place, link: widgetLink, open: openFromWidget))
        // which ways the screen may turn (OrientationGate, StreamView.swift)
        .modifier(TurnRule(mask: turns))
        // five questions about the two of you, once, after the tour; and a rating, at a good moment (AboutViews.swift)
        .modifier(AboutRule(place: place, tourActive: tour.active))
        .onChange(of: tour.active) { _, on in
            if on { tab = .home }
        }
    }

    /// what the last update brought (a moment to arrive first, and never over the tour or a game you've been called to)
    private func sayWhatsNew() async {
        let wait: Double = Launch.whatsNew ? 0.1 : 1.4
        try? await Task.sleep(for: .seconds(wait))
        guard Launch.whatsNew || place.ready else { return }
        guard !tour.active, game == nil, !escape, sheet == nil else { return }
        let now: Double = Values.nowMs()
        let made: Double = place.space?.createdMs ?? now
        let days: Double = (now - made) / 86_400_000
        guard WhatsNew.due(age: days) else { return }
        withAnimation(.easeOut(duration: 0.25)) { whatsNew = true }
    }

    private func closeWhatsNew() {
        WhatsNew.seen()
        withAnimation(.easeOut(duration: 0.2)) { whatsNew = false }
    }

    /// to the game your person's at, from wherever you are
    private func goPlay(_ k: GameKind?) {
        guard let k else { return }
        calls.go = nil
        guard place.canPlay(k) else {
            calls.joining = nil
            PlusGate.shared.show(.game(k.info.name))
            return
        }
        // (already on its screen: LiveHost takes it from here)
        if place.myGame == k { return }
        let busy = game != nil || escape || sheet != nil || covers.up > 0 || card.content != nil
        game = nil
        escape = false
        sheet = nil
        card.close()
        calls.clear()
        // (one full-screen thing has to be gone before the next will open)
        Task { @MainActor in
            if busy { try? await Task.sleep(for: .seconds(0.75)) }
            game = k
        }
    }

    private func openFromWidget() {
        guard let t = widgetLink.open else { return }
        widgetLink.open = nil
        game = nil
        escape = false
        switch t {
        case .photos: sheet = .photos
        case .doodle: sheet = .doodle
        case .countdown: sheet = .countdown
        case .voices: sheet = .voices
        case .memories: sheet = .memories
        case .chat: sheet = .chat
        }
    }

    /// an invite link opened the app: offer to move in (unless there are already two of you here)
    private func openInvite() {
        guard let code = app.pendingJoin else { return }
        app.pendingJoin = nil
        guard !place.isDemo, !place.partnerHere, Places.cleanCode(code) != place.space?.inviteCode else { return }
        game = nil
        escape = false
        sheet = nil
        // (after whatever was open has gone, and the card's host is up)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.6))
            card.show(boxed: true) { JoinInsteadCard(app: app, place: place, code: code) }
        }
    }

    /// a tap on a notification: where it's about
    private func openFromPush() {
        guard let to = push.open else { return }
        push.open = nil
        game = nil
        escape = false
        sheet = nil
        switch to {
        case "letters": tab = .letters
        case "play": tab = .play
        case "watch": tab = .watch
        case "wall": sheet = .wall
        case "pet": sheet = .pet
        case "chat":
            tab = .home
            sheet = .chat
        // your person's seat is still empty (functions/seat.js): the invite
        case "invite":
            tab = .home
            sheet = .invite
        default: tab = .home
        }
    }

    func go(_ t: AppTab) {
        Haptics.tap()
        withAnimation(.easeOut(duration: 0.15)) { tab = t }
    }

    /// a tap in the room
    func open(_ id: HotspotId, sheet asSheet: Bool) {
        func show(_ s: RoomSheet, _ t: AppTab) {
            if asSheet { sheet = s } else { go(t) }
        }
        Chiptune.shared.room(id)
        Haptics.tap()
        RoomHints.visited(id)
        switch id {
        case .left, .right:
            let who: String? = id == .left ? place.hostId : place.guestId
            guard let uid = who else {
                sheet = .invite
                return
            }
            Haptics.tap()
            sheet = uid == place.me ? .me : .them
        case .letter: show(.letters, .letters)
        // the pictures over the couch: your wall
        case .board:
            Haptics.tap()
            sheet = .wall
        case .decor: sheet = .decor
        // the pet on its cushion: look after it
        case .pet:
            Haptics.soft()
            sheet = .pet
        case .photo: show(.us, .us)
        case .games: show(.play, .play)
        // the TV remote on the coffee table: watch together
        case .remote: show(.watch, .watch)
        // the dark door: the escape rooms
        case .door:
            Haptics.tap()
            escape = true
        case .music:
            Haptics.tap()
            sheet = .music
        case .fire: break
        }
    }

    /// a menu, as a card floating up over everything (the invite is already a card of its own; decorating fills it)
    private func showMenu(_ s: RoomSheet) {
        sheet = nil
        card.show(boxed: s != .invite, fill: s == .decor || s == .petDecor) { sheetView(s) }
    }

    @ViewBuilder
    func sheetView(_ s: RoomSheet) -> some View {
        switch s {
        case .me: MeSheet(place: place, onLook: { card.close(); go(.us) })
        case .them: ThemSheet(place: place)
        case .letters: LettersView(place: place, start: .today)
        case .chat: ChatView(place: place)
        case .wall: WallView(place: place)
        case .doodle: WallView(place: place, start: .doodle)
        case .countdown: VisitSheet(place: place)
        case .photos: WallView(place: place, start: .photos)
        case .voices: WallView(place: place, start: .voices)
        case .memories: WallView(place: place, start: .memories)
        case .decor: DecorView(place: place)
        case .play: PlayView(place: place)
        case .us: UsView(app: app, place: place)
        case .invite: InviteCard(place: place)
        case .music: RecordSheet(place: place, hostsSong: roomSideways)
        case .watch: WatchView(place: place)
        case .pet: PetSheet(place: place, choose: { sheet = .petDecor })
        case .petDecor: DecorView(place: place, start: .pet)
        }
    }
}

/// how many full-screen things the tabs have up (a show, a game, the escape rooms): while one is, turning the
/// phone sideways leaves it be, rather than swapping the tabs for the whole room
@Observable
final class Covers {
    static let shared = Covers()
    private(set) var up = 0
    func add() { up += 1 }
    func remove() { up = max(0, up - 1) }
}

extension View {
    /// on what a tab puts up full-screen
    func coversTabs() -> some View {
        onAppear { Covers.shared.add() }
            .onDisappear { Covers.shared.remove() }
    }
}

/* ---------- the tab bar ---------- */

struct TabBar: View {
    @Binding var tab: AppTab
    let place: PlaceModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func dot(_ t: AppTab) -> Bool {
        switch t {
        case .letters: return place.partnerHere && (place.letterWaiting || !place.asksView.forMe.isEmpty)
        default: return false
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { t in
                Button {
                    if tab != t {
                        Haptics.select()
                        Chiptune.shared.tab(AppTab.allCases.firstIndex(of: t) ?? 0)
                    }
                    tab = t
                } label: {
                    VStack(spacing: 4) {
                        GlyphView(glyph: t.glyph, scale: 3)
                            // (the tab you pick hops; one with something waiting wiggles now and then)
                            .hop(tab == t)
                            .nudge(dot(t) && tab != t, every: 5, angle: 6)
                            .frame(height: 33)
                            // watching together is the heart of it: the TV glows a little
                            .background { if t == .watch { TabGlow(still: reduceMotion) } }
                            .overlay(alignment: .topTrailing) {
                                if dot(t) { Rectangle().fill(Color.thread).frame(width: 9, height: 9).beat(every: 1.4, amount: 0.35).offset(x: 6, y: -2) }
                            }
                        Text(t.label).font(.px(12, tab == t ? 700 : 500)).foregroundStyle(tab == t ? Color.inkSoft : Color.muted)
                    }
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background(tab == t ? Color.paperHi : Color.clear)
                    .overlay(alignment: .top) { Rectangle().fill(tab == t ? Color.terracotta : Color.clear).frame(height: 3) }
                }
                .accessibilityLabel(t == .watch ? "Watch together" : t.label)
                .accessibilityAddTraits(tab == t ? .isSelected : [])
                .anchorPreference(key: TourSpots.self, value: .bounds) { ["tab.\(t.rawValue)": $0] }
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 2)
        .background(Color.paper.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Color.ink).frame(height: PX) }
    }
}

/// a soft, slow glow behind the Watch tab's TV
struct TabGlow: View {
    var still = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: still)) { ctx in
            let p = still ? 0.6 : 0.5 + 0.5 * sin(ctx.date.timeIntervalSinceReferenceDate * 2.1)
            ZStack {
                Ellipse().fill(Color.butter.opacity(0.28 + 0.22 * p)).frame(width: 46, height: 36).blur(radius: 9)
                Ellipse().fill(Color(hex: "#ffe7a3").opacity(0.18 + 0.2 * p)).frame(width: 30, height: 24).blur(radius: 5)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// the sky's own colour behind the clock and the battery, so what scrolls up doesn't tangle with them
private struct ClockShade: View {
    @State private var looks = Looks.shared

    var body: some View {
        let c = looks.look == .christmas ? Color(hex: "#0c1719") : looks.look == .starlight ? Color(hex: "#1c1f3a") : Color(hex: "#24181a")
        VStack(spacing: 0) {
            c.opacity(0.94).frame(height: CallSize.screenTop - 4)
            LinearGradient(colors: [c.opacity(0.94), c.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 10)
        }
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/* ---------- notes along the bottom ---------- */

struct Toasts: View {
    let place: PlaceModel
    /// your person's mood only comes up on the couch (it's over their head there too); touches come up anywhere
    var onHome = true
    var onLetter: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            if let p = place.problem {
                Toast(glyph: Icons.cross, text: p) {
                    Button("OK") { place.problem = nil }.buttonStyle(.px(.paper, small: true))
                }
                .task { try? await Task.sleep(nanoseconds: 4_000_000_000); place.problem = nil }
            } else if let line = place.touchLine, let t = place.touchNews.first {
                Toast(glyph: touchDef(t.kind).glyph, text: line) {
                    VStack(spacing: 6) {
                        Button(TOUCH_BACK_LABEL[t.kind] ?? "Back") {
                            place.markTouchesSeen()
                            place.sendTouch(t.kind, reply: true)
                            Haptics.touch(t.kind)
                        }
                        .buttonStyle(.px(.sage, small: true))
                        Button("Later") { place.markTouchesSeen() }.font(.pxSmall).foregroundStyle(Color.muted)
                    }
                }
            } else if onHome, let m = place.moodNews {
                Toast(glyph: m.glyph, text: m.mood != nil ? "\(place.theirName) is \(m.line.replacingOccurrences(of: " · ", with: ": "))" : "\(place.theirName): “\(m.text)”") {
                    VStack(spacing: 6) {
                        Button("Send a hug") {
                            place.markMoodSeen()
                            place.sendTouch(.hug)
                            Haptics.touch(.hug)
                        }
                        .buttonStyle(.px(.sage, small: true))
                        Button("OK") { place.markMoodSeen() }.font(.pxSmall).foregroundStyle(Color.muted)
                    }
                }
                // (it's over their head and beside their name too, so this goes by itself)
                .task(id: m.at) {
                    try? await Task.sleep(nanoseconds: 9_000_000_000)
                    if !Task.isCancelled { place.markMoodSeen() }
                }
            } else if let s = place.stitchNote {
                Toast(glyph: Icons.stitch, text: s) {
                    Button("Nice") { place.stitchNote = nil }.buttonStyle(.px(.paper, small: true))
                }
                .task { try? await Task.sleep(nanoseconds: 6_000_000_000); place.stitchNote = nil }
            }
        }
        .animation(.spring(duration: 0.3), value: place.touchNews.first?.id)
        .animation(.spring(duration: 0.3), value: place.moodNews?.at)
    }
}

/* ---------- tapping the two of you ---------- */

struct MeSheet: View {
    let place: PlaceModel
    var onLook: () -> Void
    @State private var words = ""
    @MenuDismiss private var dismiss

    var body: some View {
        MenuScroll {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    BustView(look: place.myLook, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(place.myName).font(.pxHeading).foregroundStyle(Color.inkSoft)
                        Text(place.myMood.map { "You’re \($0.line)" } ?? "How are you feeling?").font(.pxSmall).foregroundStyle(Color.muted)
                    }
                }
                Text("It shows over your head on the couch for a day, for \(place.theirName) to see.").font(.pxSmall).foregroundStyle(Color.muted)
                EvenGrid(minimum: 98, spacing: 8, rowSpacing: 8) {
                    ForEach(MOODS) { m in
                        Button {
                            Haptics.tap()
                            place.setMood(place.myMood?.mood == m.id ? nil : m.id, place.myMood?.text ?? "")
                        } label: {
                            VStack(spacing: 4) {
                                GlyphView(glyph: m.glyph, scale: 3)
                                Text(m.label).lineLimit(1).minimumScaleFactor(0.8)
                            }
                        }
                        .buttonStyle(ChipStyle(on: place.myMood?.mood == m.id))
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    PixelLabel(text: "A few words, if you like")
                    HStack(spacing: 8) {
                        PixelField(placeholder: "counting the days", text: $words, limit: MOOD_TEXT_MAX)
                        Button("Share") {
                            place.setMood(place.myMood?.mood, words)
                            Haptics.success()
                        }
                        .buttonStyle(.px(.terracotta, small: true))
                        .disabled(words.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                HStack {
                    if place.myMood != nil {
                        Button("Take it down") {
                            place.setMood(nil, "")
                            words = ""
                        }
                        .buttonStyle(.px(.paper, small: true, wide: true))
                    }
                    Spacer()
                    Button("Change my look") { onLook() }.buttonStyle(.px(.paper, small: true, wide: true))
                }.evenRow()
            }
            .padding(20)
        }
        .onAppear { words = place.myMood?.text ?? "" }
    }
}

struct ThemSheet: View {
    let place: PlaceModel
    @State private var sent: TouchKind?
    @MenuDismiss private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                if let l = place.theirLook { BustView(look: l, size: 48) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.theirName).font(.pxHeading).foregroundStyle(Color.inkSoft)
                    Text(statusLine).font(.pxSmall).foregroundStyle(Color.muted)
                }
            }
            if let m = place.theirMood {
                HStack(spacing: 10) {
                    GlyphView(glyph: m.glyph, scale: 3)
                    Text(m.line).font(.pxBodyBold).foregroundStyle(Color.inkSoft)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .pxInset()
            }
            TouchButtons(place: place, compact: false) { k in
                sent = k
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { dismiss() }
            }
        }
        .padding(20)
    }

    var statusLine: String {
        guard let t = place.them else { return "" }
        if place.status(t) == .online { return "Here now" }
        if let a = place.member(t)?.lastActive, let d = Values.date(a) {
            return "Last here " + Activity(id: "", type: "", title: "", description: "", at: Values.iso(d)).ago().lowercased()
        }
        return "Away"
    }
}

/// hug, kiss, forehead kiss, high five, hold hands, boop
struct TouchButtons: View {
    let place: PlaceModel
    var compact = true
    var onSent: (TouchKind) -> Void = { _ in }
    @State private var busy: TouchKind?

    var body: some View {
        EvenGrid(columns: compact ? 6 : 3, spacing: compact ? 6 : 10, rowSpacing: 10) {
            ForEach(Array(TOUCHES.enumerated()), id: \.element.id) { i, t in
                Button {
                    guard busy == nil else { return }
                    busy = t.id
                    Haptics.touch(t.id)
                    place.sendTouch(t.id)
                    onSent(t.id)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { busy = nil }
                } label: {
                    VStack(spacing: 5) {
                        // (the touches bob in a little wave, asking to be sent)
                        GlyphView(glyph: t.glyph, scale: compact ? 3 : 4).frame(height: compact ? 24 : 30)
                            .sway(lift: 2, tilt: 4, period: 2.4, phase: Double(i) * 0.16, active: place.partnerHere && busy == nil)
                        if !compact { Text(t.label).lineLimit(1).minimumScaleFactor(0.8) }
                    }
                    .opacity(busy == t.id ? 0.5 : 1)
                }
                .buttonStyle(ChipStyle(on: busy == t.id))
                .accessibilityLabel("Send \(t.one)")
            }
        }
        .disabled(!place.partnerHere)
    }
}

/// tells OrientationGate which ways the screen under everything may turn, as it changes (RootView puts it
/// back upright when you're not in your place)
struct TurnRule: ViewModifier {
    let mask: UIInterfaceOrientationMask

    func body(content: Content) -> some View {
        content
            .onAppear { OrientationGate.shared.setBase(mask) }
            .onChange(of: mask.rawValue) { _, _ in OrientationGate.shared.setBase(mask) }
    }
}
