import AVFoundation
import UIKit
import SoultiedCore

/*
 * The games' music: a real recorded loop for each (SoultiedCore's GameTracks), playing softly while its screen's open.
 *
 * It plays along with the game. `heat` goes from 0 to 1 when things get tense (the last seconds, the water behind you, a
 * kitchen fire): a loop that has an intense version fades over to it, still in step; one that hasn't speeds up a touch.
 * `hush` turns it right down for a moment that should be quiet (waiting for Quick Draw's light).
 *
 * Each loop is fetched from soultied.app once and kept. It stays quiet while the record player's on (that's your music),
 * with Sounds off in Us, or with the note in a game's corner off, and goes low while you're on a call together.
 */
final class GameMusic {
    static let shared = GameMusic()

    private static let offKey = "soultied_game_music_off"
    /// the music's switched off in the games (the sounds stay)
    var off: Bool {
        get { UserDefaults.standard.bool(forKey: Self.offKey) }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.offKey)
            if newValue { silence() } else if let k = kind { start(k) }
        }
    }

    /// how tense it is right now, 0 to 1
    var heat = 0.0
    /// a moment to be quiet for
    var hush = false

    private var kind: GameKind?
    private let engine = AVAudioEngine()
    private let calm = AVAudioPlayerNode()
    private let intense = AVAudioPlayerNode()
    private let both = AVAudioMixerNode()
    private let speed = AVAudioUnitTimePitch()
    private var wired = false
    private var timer: Timer?
    /// what's playing now, and its files (the intense one, if it has one)
    private var playing: (track: GameTrack, files: [AVAudioFile])?
    /// goes up each time the music changes, so what an older one had queued is forgotten
    private var turn = 0
    /// where the fades have got to
    private var level = 0.0
    private var warmth = 0.0
    private var observer: NSObjectProtocol?

    /* ---------- on and off ---------- */

    func start(_ k: GameKind) {
        kind = k
        heat = 0
        hush = false
        guard !off, !Chiptune.shared.muted else { return }
        let track = GameTrack.of(k)
        Task { @MainActor in
            for f in track.files { guard await GameTrackShelf.fetch(f) else { return } }
            // (still the game that's open, and nothing's turned the music off meanwhile)
            guard self.kind == k, !self.off, !Chiptune.shared.muted, self.playing?.track != track else { return }
            self.play(track)
        }
    }

    func stop() {
        kind = nil
        heat = 0
        hush = false
        silence()
    }

    private func silence() {
        turn += 1
        timer?.invalidate()
        timer = nil
        playing = nil
        if wired {
            calm.stop()
            intense.stop()
            engine.stop()
        }
    }

    /* ---------- playing ---------- */

    private func wire(_ format: AVAudioFormat) {
        guard !wired else { return }
        wired = true
        for n in [calm, intense, both, speed] as [AVAudioNode] { engine.attach(n) }
        engine.connect(calm, to: both, format: format)
        engine.connect(intense, to: both, format: format)
        engine.connect(both, to: speed, format: format)
        engine.connect(speed, to: engine.mainMixerNode, format: format)
        // (headphones in or out: iOS stops the engine, so start the loop again)
        observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            guard let self, let t = self.playing?.track else { return }
            self.play(t)
        }
    }

    private func play(_ track: GameTrack) {
        silence()
        let files = track.files.compactMap { try? AVAudioFile(forReading: GameTrackShelf.place($0)) }
        guard files.count == track.files.count, let first = files.first else {
            // (a broken copy: forget it, and it's fetched again next time)
            track.files.forEach { try? FileManager.default.removeItem(at: GameTrackShelf.place($0)) }
            return
        }
        let session = AVAudioSession.sharedInstance()
        // (while the record player or a call is on, it has the session set its own way; leave it be)
        if session.category != .playback && session.category != .playAndRecord { try? session.setCategory(.ambient, options: [.mixWithOthers]) }
        try? session.setActive(true)
        wire(first.processingFormat)
        level = 0
        warmth = 0
        both.outputVolume = 0
        calm.volume = 1
        intense.volume = 0
        speed.rate = 1
        // (only a loop with no intense version changes speed)
        speed.bypass = files.count > 1
        engine.prepare()
        guard (try? engine.start()) != nil else { return }
        playing = (track, files)
        let mine = turn
        let nodes = files.count > 1 ? [calm, intense] : [calm]
        // twice round to begin with, and once more each time one finishes
        for (n, f) in zip(nodes, files) { for _ in 0..<2 { queue(n, f, track, mine) } }
        // both from the same instant, so they stay in step
        let at = AVAudioTime(hostTime: mach_absolute_time() + AVAudioTime.hostTime(forSeconds: 0.12))
        nodes.forEach { $0.play(at: at) }
        let t = Timer(timeInterval: 1.0 / 20, repeats: true) { [weak self] _ in self?.mix() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// once round the loop (from half way into the extra bit at the start of the file)
    private func queue(_ node: AVAudioPlayerNode, _ file: AVAudioFile, _ track: GameTrack, _ mine: Int) {
        let rate = file.processingFormat.sampleRate
        let from = AVAudioFramePosition(GameTrack.pad / 2 * rate), frames = AVAudioFrameCount((track.secs * rate).rounded())
        guard from + AVAudioFramePosition(frames) <= file.length else { return }
        node.scheduleSegment(file, startingFrame: from, frameCount: frames, at: nil, completionCallbackType: .dataConsumed) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self, self.turn == mine else { return }
                self.queue(node, file, track, mine)
            }
        }
    }

    /// twenty times a second: ease the volume, the intensity and the speed to where they should be
    private func mix() {
        guard let p = playing else { return }
        if !engine.isRunning {
            // (the phone's been away, or a call took the sound: from the top)
            if UIApplication.shared.applicationState == .active { play(p.track) }
            return
        }
        let record = RecordDeck.shared.hearing || RecordDeck.shared.songHearing
        let want = record || Chiptune.shared.muted ? 0 : hush ? 0.12 : CallWatch.shared.onCall ? 0.22 : 0.55
        level += (want - level) * (want < level ? 0.22 : 0.06)
        warmth += (min(1, max(0, heat)) - warmth) * 0.1
        both.outputVolume = Float(level)
        if p.files.count > 1 {
            // (equal power, so it doesn't dip in the middle)
            calm.volume = Float(cos(warmth * .pi / 2))
            intense.volume = Float(sin(warmth * .pi / 2))
        } else {
            speed.rate = Float(1 + warmth * 0.1)
        }
    }
}

/// the loops, fetched once from soultied.app and kept
enum GameTrackShelf {
    private static let folder: URL = {
        let d = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("game-music", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    static func place(_ file: String) -> URL { folder.appendingPathComponent(file) }

    /// whether it's here (after fetching it, if it wasn't)
    static func fetch(_ file: String, over session: URLSession = .shared) async -> Bool {
        let to = place(file)
        if FileManager.default.fileExists(atPath: to.path) { return true }
        // (the site answers an address it doesn't know with a page, so that's not it either)
        guard let (tmp, resp) = try? await session.download(from: GameTrack.url(file)), let http = resp as? HTTPURLResponse, http.statusCode == 200,
              !(http.value(forHTTPHeaderField: "Content-Type") ?? "").contains("html") else { return false }
        try? FileManager.default.moveItem(at: tmp, to: to)
        if (try? AVAudioFile(forReading: to)) != nil { return true }
        try? FileManager.default.removeItem(at: to)
        return false
    }

    /// on Wi-Fi, quietly fetch the rest, so a game's music starts with it (called when the games page opens)
    @MainActor private static var fetching = false
    @MainActor
    static func fill() {
        guard !fetching, !Launch.demo, !GameMusic.shared.off else { return }
        fetching = true
        Task.detached(priority: .background) {
            let c = URLSessionConfiguration.default
            c.allowsExpensiveNetworkAccess = false
            c.allowsConstrainedNetworkAccess = false
            let s = URLSession(configuration: c)
            for t in GameKind.allCases.map({ GameTrack.of($0) }) {
                for f in t.files { guard await fetch(f, over: s) else { await MainActor.run { fetching = false }; return } }
            }
            await MainActor.run { fetching = false }
        }
    }
}
