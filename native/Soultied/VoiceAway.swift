import ActivityKit
import AVFoundation
import UIKit
import WidgetKit
import SoultiedCore

/*
 * Voice notes while Soultied's closed: a tap on the voice widget wakes the app in the background and this plays
 * theirs, or records yours and sends it (Shared/WidgetIntents.swift). What's going on is kept in WidgetShare, which
 * the widget draws. Recording needs iOS 18 and a Live Activity for as long as the microphone's on; if iOS won't have it
 * for any reason, the widget's button opens Soultied, already recording, from then on.
 */
@MainActor
final class VoiceAway: NSObject {
    static let shared = VoiceAway()

    private var player: AVAudioPlayer?
    private var playingId: String?
    private var recorder: AVAudioRecorder?
    private var meter: Timer?
    private var levels: [Double] = []
    private let recorded = FileManager.default.temporaryDirectory.appendingPathComponent("soultied-away.m4a")

    /// (the app's delegate, as it starts) Soultied may carry on with sound in the background now, for these. Nothing else
    /// of it should: its music and the games' go quiet as it closes, the way they always have.
    func start() {
        let c = NotificationCenter.default
        c.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.player == nil, self.recorder == nil, !VoicePlayer.busy, !VoiceRecorder.busy else { return }
                let s = AVAudioSession.sharedInstance()
                if s.category == .playback {
                    self.was = s.category
                    try? s.setCategory(.ambient, options: [.mixWithOthers])
                }
            }
        }
        c.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let was = self.was else { return }
                self.was = nil
                try? AVAudioSession.sharedInstance().setCategory(was)
            }
        }
    }
    private var was: AVAudioSession.Category?

    /* ---------- playing theirs ---------- */

    /// play it, or stop it if it's the one playing
    func toggle(_ id: String) async {
        if player != nil {
            let same = playingId == id
            stopPlaying()
            if same { return }
        }
        guard recorder == nil else { return }
        let kept = QuietCloud.cacheDir.appendingPathComponent("playing-\(id).m4a")
        var data = try? Data(contentsOf: kept)
        if data == nil {
            data = await QuietCloud.voice(id)
            // (kept to play again; the one before it isn't needed)
            for f in (try? FileManager.default.contentsOfDirectory(at: QuietCloud.cacheDir, includingPropertiesForKeys: nil)) ?? [] where f.lastPathComponent.hasPrefix("playing-") {
                try? FileManager.default.removeItem(at: f)
            }
            try? data?.write(to: kept)
        }
        let session = AVAudioSession.sharedInstance()
        do {
            guard let data else { throw CocoaError(.fileReadUnknown) }
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
            let p = try AVAudioPlayer(data: data, fileTypeHint: AVFileType.m4a.rawValue)
            p.delegate = self
            guard p.play() else { throw CocoaError(.fileReadUnknown) }
            player = p
            playingId = id
            show {
                $0.playing = WidgetShare.Playing(id: id, from: Values.nowMs(), secs: max(0.1, p.duration))
                $0.heardVoice = id
            }
            await QuietCloud.heard(id)
        } catch {
            show { $0.playing = WidgetShare.Playing(id: id, from: Values.nowMs(), secs: 0) }
        }
    }

    private func stopPlaying() {
        player?.stop()
        player = nil
        playingId = nil
        quiet()
        show { $0.playing = nil }
    }

    /* ---------- recording yours ---------- */

    func record() async {
        guard recorder == nil else { return }
        if player != nil { stopPlaying() }
        guard let c = WidgetShare.load().config else { return }
        guard AVAudioApplication.shared.recordPermission == .granted, ActivityAuthorizationInfo().areActivitiesEnabled else { return inAppInstead() }
        let from = Date()
        do {
            await endActivities()
            _ = try Activity.request(
                attributes: VoiceActivity(name: c.themName.isEmpty ? "your person" : c.themName),
                content: ActivityContent(state: VoiceActivity.ContentState(since: from), staleDate: from.addingTimeInterval(VOICE_MAX_SECS + 30)))
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetoothHFP])
            try session.setActive(true)
            let r = try AVAudioRecorder(url: recorded, settings: VoiceRecorder.settings)
            r.delegate = self
            r.isMeteringEnabled = true
            guard r.record(forDuration: VOICE_MAX_SECS) else { throw CocoaError(.fileWriteUnknown) }
            recorder = r
            levels = []
            let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.listen() }
            }
            RunLoop.main.add(t, forMode: .common)
            meter = t
            show { $0.recording = WidgetShare.Recording(step: .on, at: from.timeIntervalSince1970 * 1000) }
        } catch {
            quiet()
            await endActivities()
            inAppInstead()
        }
    }

    /// iOS wouldn't: from now on (till there's a new version) the button opens Soultied to record
    private func inAppInstead() {
        show {
            $0.recording = nil
            $0.recordsInApp = WidgetShare.version
        }
    }

    private func listen() {
        guard let r = recorder, r.isRecording else { return }
        r.updateMeters()
        levels.append(Double(pow(10, r.averagePower(forChannel: 0) / 20)))
    }

    /// the recorder's put away; how long it got, and its loudness
    private func stopRecording() -> (secs: Double, peaks: String) {
        let secs = min(VOICE_MAX_SECS, max(recorder?.currentTime ?? 0, Double(levels.count) / 10))
        let peaks = peaksFrom(levels)
        meter?.invalidate()
        meter = nil
        let r = recorder
        recorder = nil
        r?.delegate = nil
        r?.stop()
        quiet()
        return (secs, peaks)
    }

    /// stop, and send it (or have another go at one that didn't send)
    func send() async {
        let had = WidgetShare.load().recording
        var secs = had?.secs ?? 0, peaks = had?.peaks ?? ""
        if recorder != nil { (secs, peaks) = stopRecording() }
        await endActivities()
        // (a slip of the thumb, or nothing there to send)
        guard secs >= 0.6, let audio = try? Data(contentsOf: recorded) else {
            show { $0.recording = nil }
            return
        }
        show { $0.recording = WidgetShare.Recording(step: .sending, at: Values.nowMs(), secs: secs, peaks: peaks) }
        let time = UIApplication.shared.beginBackgroundTask()
        let ok = await QuietCloud.sendVoice(audio, secs: secs, peaks: peaks)
        if ok { try? FileManager.default.removeItem(at: recorded) }
        show { $0.recording = WidgetShare.Recording(step: ok ? .sent : .failed, at: Values.nowMs(), secs: secs, peaks: peaks) }
        UIApplication.shared.endBackgroundTask(time)
    }

    /// stop, and throw it away
    func bin() async {
        if recorder != nil { _ = stopRecording() }
        try? FileManager.default.removeItem(at: recorded)
        show { $0.recording = nil }
        await endActivities()
    }

    /// a whole minute: it's stopped by itself, and waits for you to send it
    private func full() async {
        guard recorder != nil else { return }
        let (secs, peaks) = stopRecording()
        show { $0.recording = WidgetShare.Recording(step: .full, at: Values.nowMs(), secs: secs, peaks: peaks) }
        for a in Activity<VoiceActivity>.activities {
            await a.update(ActivityContent(state: VoiceActivity.ContentState(since: a.content.state.since, full: true), staleDate: nil))
        }
    }

    /* ---------- */

    private func endActivities() async {
        for a in Activity<VoiceActivity>.activities { await a.end(nil, dismissalPolicy: .immediate) }
    }

    /// done with the sound: whatever was playing before (their music, a podcast) carries on
    private func quiet() {
        let s = AVAudioSession.sharedInstance()
        try? s.setActive(false, options: .notifyOthersOnDeactivation)
        try? s.setCategory(.ambient, options: [.mixWithOthers])
    }

    private func show(_ change: (inout WidgetShare.Saved) -> Void) {
        WidgetShare.tap(change)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetShare.voiceKind)
    }
}

extension VoiceAway: AVAudioPlayerDelegate, AVAudioRecorderDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.stopPlaying() }
    }
    nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
        Task { @MainActor in await self.full() }
    }
}
