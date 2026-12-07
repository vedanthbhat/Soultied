import SwiftUI
import Combine
import GroupActivities
import SoultiedCore

/*
 * SharePlay: while you're on a FaceTime call, putting something on the TV in Watch offers it to the call. Your
 * person's phone shows FaceTime's own "Open Soultied" banner; a tap opens the app straight onto Watch, with the same
 * video. The two TVs then keep in step the way they always do (WatchSession, over your place's own line), so SharePlay
 * is only the knock on the door: it works the same whether they were in the app or not.
 *
 * The app listens for sessions from launch (SoultiedApp), and anything that should open Watch goes through
 * `incoming` (Main.swift switches tab, WatchView puts the video on). Other things to do together (the games) can
 * become activities of their own later, the same way.
 */

/// watching a YouTube video together, as FaceTime sees it
struct WatchTogetherActivity: GroupActivity {
    static let activityIdentifier = "app.soultied.ios.watch-together"

    var videoId: String
    var title: String
    /// the place it was put on in: your person's phone puts it on your shared TV; anyone else's just shows it
    var place: String

    var metadata: GroupActivityMetadata {
        var m = GroupActivityMetadata()
        m.title = title.isEmpty ? "Watch together" : title
        m.subtitle = "On the couch in Soultied"
        m.type = .watchTogether
        m.fallbackURL = URL(string: "https://www.youtube.com/watch?v=\(videoId)")
        return m
    }
}

@MainActor
@Observable
final class SharePlay {
    static let shared = SharePlay()

    /// on a FaceTime call (or in a group that can SharePlay): the TV offers what's on to the call
    private(set) var eligible = false
    /// a SharePlay session is going (you started one, or joined one)
    private(set) var active = false
    /// something to put on that came over SharePlay: Watch takes it (and clears it)
    var incoming: WatchTogetherActivity?

    @ObservationIgnored private var session: GroupSession<WatchTogetherActivity>?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var bag = Set<AnyCancellable>()
    @ObservationIgnored private let observer = GroupStateObserver()
    @ObservationIgnored private var listening = false

    /// from launch: take any SharePlay session for Watch that FaceTime hands the app
    func listen() {
        guard !listening else { return }
        listening = true
        eligible = observer.isEligibleForGroupSession
        observer.$isEligibleForGroupSession
            .receive(on: DispatchQueue.main)
            .sink { [weak self] on in self?.eligible = on }
            .store(in: &bag)
        tasks.append(Task { [weak self] in
            for await s in WatchTogetherActivity.sessions() {
                self?.join(s)
            }
        })
    }

    private func join(_ s: GroupSession<WatchTogetherActivity>) {
        session?.leave()
        session = s
        active = true
        s.join()
        incoming = s.activity
        // someone on the call changed what's on: follow it
        s.$activity
            .receive(on: DispatchQueue.main)
            .sink { [weak self] a in
                guard let self, self.session === s else { return }
                self.incoming = a
            }
            .store(in: &bag)
        s.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] st in
                guard let self, self.session === s else { return }
                if case .invalidated = st {
                    self.session = nil
                    self.active = false
                }
            }
            .store(in: &bag)
    }

    /// something's gone on the TV: offer it to the call (FaceTime asks whether to SharePlay it), or, with SharePlay
    /// already going, change what everyone's watching
    func offer(videoId: String, title: String, place: String) {
        let a = WatchTogetherActivity(videoId: videoId, title: title, place: place)
        if let s = session {
            if s.activity.videoId != videoId { s.activity = a }
            return
        }
        guard eligible else { return }
        Task {
            _ = try? await a.activate()
        }
    }

    /// stop SharePlaying (for everyone, if you started it)
    func end() {
        session?.end()
        session = nil
        active = false
    }
}
