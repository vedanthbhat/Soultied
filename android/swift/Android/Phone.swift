import Foundation
import UIKit
import SoultiedCore

/* What an iPhone does its own way, done Android's way (or not there at all). */

/* ---------- notifications (native/Soultied/Push.swift is the iPhone's) ---------- */

enum UNAuthorizationStatus { case notDetermined, denied, authorized, provisional }

@Observable
final class Push {
    static let shared = Push()
    private(set) var status: UNAuthorizationStatus = .notDetermined
    var open: String?
    @ObservationIgnored private weak var place: PlaceModel?
    @ObservationIgnored private var token: String?
    private static let endpoint = URL(string: "https://asia-south1-soultied-c1543.cloudfunctions.net/pushNote")!
    static let remindersOffKey = "soultied_reminders_off"

    @MainActor func start() {
        // (what a tapped notification was about, and this phone's address when it changes)
        Remote.hear("push") { [weak self] d in
            if let o = d["open"] as? String { self?.open = o }
            if let t = d["token"] as? String { self?.token = t; self?.keepToken() }
        }
        Remote.call("push.start", [:])
        refresh()
    }
    @MainActor func use(_ place: PlaceModel) {
        self.place = place
        place.nudger = { [weak self] kind, args in self?.send(kind, args) }
        keepToken()
    }
    @MainActor func refresh() { Remote.call("push.status", [:]) { [weak self] d in self?.status = switch d["status"] as? String { case "yes": .authorized; case "no": .denied; default: .notDetermined } } }
    @MainActor func ask() async { _ = await Remote.ask("permission", ["what": "push"]); refresh() }
    /// the little reminders this phone gives by itself (Reminders.swift): all taken back and worked out again each time the app closes
    @MainActor func planReminders(_ place: PlaceModel?) {
        let list = UserDefaults.standard.bool(forKey: Self.remindersOffKey) || status != .authorized ? [] : place?.reminders() ?? []
        Remote.call("push.plan", ["list": list.map { ["id": $0.id, "title": $0.title, "body": $0.body, "open": $0.open, "at": $0.at.timeIntervalSince1970 * 1000] as [String: Any] }])
    }
    @MainActor private func keepToken() {
        guard let place, let token, !Launch.demo else { return }
        place.savePushDevice(token: token, tz: TimeZone.current.identifier)
    }
    /// to Soultied's server, which tells your person's phone if it should
    private func send(_ kind: String, _ args: Doc) {
        guard let place, !place.isDemo, let user = Auth.auth().currentUser else { return }
        let body: [String: Any] = ["sid": place.sid, "kind": kind, "args": args.filter { $0.value is String || $0.value is Bool || $0.value is Double || $0.value is Int }]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return }
        Task {
            guard let idToken = try? await user.getIDToken() else { return }
            var req = URLRequest(url: Self.endpoint)
            req.httpMethod = "POST"
            req.timeoutInterval = 20
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")
            req.httpBody = data
            _ = try? await URLSession.shared.data(for: req)
        }
    }
}

/* ---------- SharePlay: FaceTime's, so never here ---------- */

struct WatchTogetherActivity { var videoId: String, title: String, place: String }
@Observable final class SharePlay { static let shared = SharePlay(); private(set) var eligible = false; private(set) var active = false; var incoming: WatchTogetherActivity?; func listen() {}; func offer(videoId: String, title: String, place: String) {}; func end() {} }

/* ---------- Apple Music: an iPhone's, so your song plays there and you see what's on here ---------- */

@MainActor @Observable final class RoomMusic { static let shared = RoomMusic(); var message: String?; var retry = 0; func update(_ song: AppleRoomSong?, updated: Double = 0) {} }
struct RoomMusicPlayback: ViewModifier { let place: PlaceModel; func body(content: Content) -> some View { content } }
struct RoomSongControls: View {
    let place: PlaceModel, state: TurntableState, song: AppleRoomSong
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Our song · Apple Music").font(.pxSmall)
            Text(song.title).font(.pxBodyBold)
            Text(song.artist).font(.pxSmall)
            Text("Apple Music songs play on \(place.theirName)’s iPhone. Put on a record or a YouTube song to hear it on both phones.").font(.pxSmall).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
        }
    }
}
struct RoomSongPicker: View {
    let place: PlaceModel
    @MenuDismiss private var dismiss
    var body: some View {
        MenuScroll {
            VStack(alignment: .leading, spacing: 12) {
                Text("Our song").font(.pxHeading)
                Text("Songs from Apple Music need an iPhone at both ends. A record, or a song from YouTube, plays on both your phones.").font(.pxBody).fixedSize(horizontal: false, vertical: true)
                Button("Done") { dismiss() }.buttonStyle(.px(.paper, small: true))
            }.padding(16)
        }
    }
}

/* ---------- home-screen widgets: not on Android yet ---------- */

struct WidgetSync: ViewModifier { let place: PlaceModel, link: WidgetLink, open: () -> Void; func body(content: Content) -> some View { content.onAppear { open() }.onChange(of: link.open) { _, _ in open() } } }
enum WidgetBridge { static func sync(_ p: PlaceModel) {}; static func signedOut() {} }
struct WidgetsCard: View { let place: PlaceModel; var body: some View { EmptyView() } }
struct WidgetHintCard: View { let place: PlaceModel; var body: some View { EmptyView() } }
@MainActor final class VoiceAway { static let shared = VoiceAway(); func start() {}; func stop() {}; func toggle(_ id: String) async {} }
enum FacebookSDK {}
