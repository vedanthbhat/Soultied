import SwiftUI
import FirebaseCore
import GoogleSignIn
import SoultiedCore

@main
struct SoultiedApp: App {
    // (only says which ways the screen may turn: OrientationGate, StreamView.swift)
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var app: AppModel

    init() {
        FirebaseApp.configure()
        _app = State(initialValue: AppModel(auth: FirebaseAuthService(), cloud: { FirestoreBackend() }))
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let w = Launch.widgets {
                    WidgetGallery(which: w)
                } else {
                    RootView(app: app)
                }
            }
            // FaceTime's SharePlay can hand the app a video to watch together, from launch (SharePlay.swift)
            .task { SharePlay.shared.listen() }
            .onOpenURL { url in
                // (soultied://doodle and soultied://photos: a tap on a home-screen widget)
                if WidgetLink.shared.handle(url) { return }
                if !GIDSignIn.sharedInstance.handle(url) { app.handle(url: url) }
            }
        }
    }
}

/// Launch options for looking around without signing in (the screenshots GitHub takes of each build):
///   -demo            open the demo room
///   -tab letters     start on a tab (home, letters, watch, play, us)
///   -open me         open a sheet from the room (me, them, letters, wall, decor, play, us, music)
///   -game fireflies  open a game
///   -escape          open the dark door (the escape rooms)
enum Launch {
    static let args = ProcessInfo.processInfo.arguments
    static var demo: Bool { args.contains("-demo") }
    static var tab: String? {
        guard let i = args.firstIndex(of: "-tab"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    static var sheet: String? {
        guard let i = args.firstIndex(of: "-open"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    /// -game fireflies   open one of the games
    /// a number after a flag (-snackHouse 3)
    static func number(_ flag: String) -> Int? {
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return Int(args[i + 1])
    }

    static var game: String? {
        guard let i = args.firstIndex(of: "-game"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    /// -invite   in the demo room, invite the pretend partner to the live game that's open (for screenshots)
    static var invite: Bool { args.contains("-invite") }
    /// the card that says your person's gone to play something (GameCalls.swift)
    static var gameCall: Bool { args.contains("-gameCall") }
    /// -quest train|hotel, and -questFlags coat,locker: one of the new escape rooms, part way through
    static var quest: QuestId? { value("-quest").flatMap(QuestId.init) }
    static var questFlags: String? { value("-questFlags") }
    /// -whatsNew: the card after an update
    static var whatsNew: Bool { args.contains("-whatsNew") }
    /// -podium win|lose|draw|team   the end of a game (VictoryViews.swift), over the demo room
    static var podium: String? { value("-podium") }
    private static func value(_ flag: String) -> String? {
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    /// -watch <link>   in the demo room, put a YouTube video on the TV in Watch together (the screenshots)
    static var watch: String? { value("-watch") }
    /// -service netflix   Watch together starts on Netflix (or prime, youtube); -stream netflix also opens its browser
    static var service: String? { value("-service") }
    static var stream: String? { value("-stream") }
    /// -theme starlight   the app's look (cozy, starlight or christmas), for the screenshots
    static var theme: String? { value("-theme") }
    /// -tiedFloor 3   Tied starts on that floor (the screenshots)
    static var tiedFloor: Int? { value("-tiedFloor").flatMap { Int($0) } }
    /// -tiedShot   Tied for the screenshots: you start partway up the floor, and the water stays low, in view below
    static var tiedShot: Bool { args.contains("-tiedShot") }
    /// -trapShot   Trap Swap for the screenshots: your traps set by themselves, and in the race you start partway up
    /// with the closing edge held a little way below you
    static var trapShot: Bool { args.contains("-trapShot") }
    /// -reel   the demo room plays itself for a few seconds, for the clips GitHub records for the reels: Tied's first
    /// floor climbs itself, today's letter answers itself card by card, and Decorate tries pieces on
    static var reel: Bool { args.contains("-reel") }
    /// -trustLevel 2   Trust Fall starts on that level (the screenshots)
    static var trustLevel: Int? { value("-trustLevel").flatMap { Int($0) } }
    /// -christmas   Christmas in the room out of season (the screenshots)
    static var christmas: Bool { args.contains("-christmas") }
    /// -onCall   as if on FaceTime: the top corner kept clear, with the frame showing where the video fits
    static var onCall: Bool { args.contains("-onCall") }
    /// -tour 0   show the first-run tour, at that step (the screenshots; the demo room never shows it otherwise)
    static var tour: Int? { value("-tour").flatMap { Int($0) } }
    /// -record   in the demo room, put the jazz record on; -song <link>, a song from YouTube instead
    static var record: Bool { args.contains("-record") }
    static var song: String? { value("-song") }
    /// -escape   open the dark door; -escape attic, plus -escapeStep 2 and -escapeOpen clock, a room part way in
    static var escape: Bool { args.contains("-escape") }
    /// open the Soultied Plus sheet (screenshots)
    static var plus: Bool { args.contains("-plus") }
    /// -scrollHome snap   Home, scrolled down to today's photo (or the countdown) (the screenshots)
    static var scrollHome: String? { args.contains("-scrollHome") ? (value("-scrollHome").flatMap { $0.hasPrefix("-") ? nil : $0 } ?? "countdown") : nil }
    /// -scrollUs apart   Us, scrolled down to a card (the screenshots)
    static var scrollUs: String? { value("-scrollUs").flatMap { $0.hasPrefix("-") ? nil : $0 } }
    /// -widgets doodle (or board, empty, us, fires)   the home-screen widgets, drawn by the app (screenshots)
    static var widgets: String? { args.contains("-widgets") ? (value("-widgets") ?? "doodle") : nil }
    static func escapeScene(_ s: EscapeSession) {
        guard let id = value("-escape").flatMap(RoomId.init), let room = s.rooms.first(where: { $0.id == id }) else { return }
        s.playHere(id, fromScratch: true)
        for _ in 0..<(value("-escapeStep").flatMap { Int($0) } ?? 0) {
            if let p = s.puzzle { s.solve(p.id) }
        }
        if let o = room.object(value("-escapeOpen")) {
            s.viewSide = o.side
            s.tap(o.side, o.id)
        }
    }
}

struct RootView: View {
    let app: AppModel
    @Environment(\.scenePhase) private var phase
    /// the opening: two hearts tied with a thread, and the name (Intro.swift), once each time the app starts
    @State private var intro = !Launch.args.contains("-noIntro")
    @State private var looks = Looks.shared

    var body: some View {
        ZStack {
            // (a new look draws it all again, in the new colours)
            ZStack {
                RoomBackground()
                switch app.phase {
                case .starting, .finding:
                    Splash()
                case .signedOut:
                    WelcomeView(app: app)
                case .needsPlace:
                    SetupView(app: app)
                case .ready:
                    if let p = app.place {
                        MainView(app: app, place: p)
                            .id(p.sid + p.me)
                    } else {
                        Splash()
                    }
                }
            }
            .id(looks.drawnIn)
            if intro {
                Intro { intro = false }
                    .zIndex(10)
            }
        }
        .animation(.easeOut(duration: 0.25), value: app.phase)
        .task {
            if Launch.demo { app.openDemo() } else { app.start() }
        }
        .onChange(of: phase) { _, now in
            if now == .active {
                app.place?.heartbeat()
                // on FaceTime? show where its little window fits (CallWatch.swift)
                CallWatch.shared.refresh(flash: true)
                // notifications may have been turned on or off in Settings meanwhile (Push.swift)
                Push.shared.refresh()
            }
            // put away: the reminders for the days ahead, as things stand now (Reminders.swift)
            if now == .background, !Launch.demo { Push.shared.planReminders(app.phase == .ready ? app.place : nil) }
        }
        // signed out, or out of the place: the home-screen widgets go back to asking you to open the app
        .onChange(of: app.phase) { _, now in
            if now == .signedOut || now == .needsPlace {
                WidgetBridge.signedOut()
                Push.shared.planReminders(nil)
            }
            // (the welcome and setting up your place stay upright; your place says for itself)
            if now != .ready { OrientationGate.shared.setBase(.portrait) }
        }
    }
}

struct Splash: View {
    var body: some View {
        VStack(spacing: 18) {
            GlyphView(glyph: Icons.heart, scale: 8)
            Text("Soultied").font(.px(30, 700)).foregroundStyle(Color.paper)
        }
    }
}
