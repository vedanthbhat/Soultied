import Foundation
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
@MainActor final class GameMusic {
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
    private var timer: Timer?
    /// what's playing now, and its files (the intense one, if it has one)
    private var playing: (track: GameTrack, files: Int)?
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
        Remote.call("loop", ["do": "stop"])
    }

    /* ---------- playing ---------- */

    /// (Kotlin's Loops.kt plays them: both files decoded, from half way into the extra bit at the start, round and round in step)
    private func play(_ track: GameTrack) {
        silence()
        level = 0
        warmth = 0
        playing = (track, track.files.count)
        Remote.call("loop", ["do": "play", "files": track.files.map { GameTrackShelf.place($0).path }, "from": GameTrack.pad / 2, "secs": track.secs])
        let t = Timer(timeInterval: 1.0 / 20, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.mix() } }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// twenty times a second: ease the volume, the intensity and the speed to where they should be
    private func mix() {
        guard let p = playing else { return }
        let record = RecordDeck.shared.hearing || RecordDeck.shared.songHearing
        let want = record || Chiptune.shared.muted ? 0 : hush ? 0.12 : CallWatch.shared.onCall ? 0.22 : 0.55
        level += (want - level) * (want < level ? 0.22 : 0.06)
        warmth += (min(1, max(0, heat)) - warmth) * 0.1
        // (equal power, so it doesn't dip in the middle; a loop with no intense version speeds up a touch instead)
        let two = p.files > 1, a = two ? cos(warmth * .pi / 2) : 1, b = two ? sin(warmth * .pi / 2) : 0, r = two ? 1 : 1 + warmth * 0.1
        let now = [a * level, b * level, r].map { ($0 * 1000).rounded() / 1000 }
        if now != told { told = now; SwiftUI.Host.shared.ask("mix", "\(now[0]),\(now[1]),\(now[2])") }
    }
    private var told: [Double] = []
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
            guard SwiftUI.Host.fact("wifi", "") == "1" else { await MainActor.run { fetching = false }; return }
            let s = URLSession(configuration: c)
            for t in GameKind.allCases.map({ GameTrack.of($0) }) {
                for f in t.files { guard await fetch(f, over: s) else { await MainActor.run { fetching = false }; return } }
            }
            await MainActor.run { fetching = false }
        }
    }
}
