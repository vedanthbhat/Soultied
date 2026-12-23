import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit
import SoultiedCore

/*
 * What the buttons on the widgets do, without opening Soultied:
 *   a quick reply       sent straight from the widget (QuietCloud)
 *   play a voice note   by the app, woken up in the background (VoiceAway.swift)
 *   record one back     the same, from iOS 18, with a Live Activity while the microphone's on, as iOS asks. On an older
 *                       iPhone, or before Soultied may use the microphone, the button opens Soultied, already recording.
 * These are in both the app and its widgets: iOS runs the audio ones in the app, so what they do is only built there
 * (MAIN_APP, project.yml).
 */

/// say one of the quick replies
struct QuickReplyIntent: AppIntent {
    static var title: LocalizedStringResource { "Quick reply" }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Words")
    var text: String

    init() {}
    init(_ text: String) { self.text = text }

    func perform() async throws -> some IntentResult {
        let ok = await QuietCloud.say(text)
        WidgetShare.tap { $0.replied = WidgetShare.Reply(text: text, at: Values.nowMs(), ok: ok) }
        return .result()
    }
}

/// play their voice note (or stop it)
struct PlayVoiceIntent: AudioPlaybackIntent {
    static var title: LocalizedStringResource { "Play their voice note" }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "Voice note")
    var id: String

    init() {}
    init(_ id: String) { self.id = id }

    @MainActor
    func perform() async throws -> some IntentResult {
        #if MAIN_APP
        await VoiceAway.shared.toggle(id)
        #endif
        return .result()
    }
}

/// start recording one for your person
@available(iOS 18.0, *)
struct RecordVoiceIntent: AudioRecordingIntent, LiveActivityIntent {
    static var title: LocalizedStringResource { "Record a voice note" }
    static var isDiscoverable: Bool { false }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        #if MAIN_APP
        await VoiceAway.shared.record()
        #endif
        return .result()
    }
}

/// stop, and send it
struct SendVoiceIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "Send the voice note" }
    static var isDiscoverable: Bool { false }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        #if MAIN_APP
        await VoiceAway.shared.send()
        #endif
        return .result()
    }
}

/// stop, and throw it away
struct BinVoiceIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "Bin the voice note" }
    static var isDiscoverable: Bool { false }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        #if MAIN_APP
        await VoiceAway.shared.bin()
        #endif
        return .result()
    }
}

/// open Soultied, already recording
struct OpenRecorderIntent: AppIntent {
    static var title: LocalizedStringResource { "Record a voice note in Soultied" }
    static var isDiscoverable: Bool { false }
    static var openAppWhenRun: Bool { true }

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        #if MAIN_APP
        WidgetLink.shared.record = true
        WidgetLink.shared.open = .voices
        #endif
        return .result()
    }
}

/// the Live Activity while a voice note's being recorded
struct VoiceActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var since: Date
        /// it's a whole minute, so it's stopped by itself
        var full = false
    }
    var name: String
}

/* ---------- what's going on, for the voice widget ---------- */

/// what a tap has set going: a voice note playing, or being recorded
struct VoiceGoing {
    enum Recording { case none, on(Date), full, sending, sent, failed }
    var playing: ClosedRange<Date>?
    /// it couldn't be fetched, just now
    var cantPlay = false
    var recording = Recording.none
    /// the record button can record from here (or else it opens Soultied)
    var here = false

    init() {}

    init(_ s: WidgetShare.Saved, at now: Date) {
        if let p = s.playing {
            let from = Date(timeIntervalSince1970: p.from / 1000)
            if p.secs > 0, now < from.addingTimeInterval(p.secs) { playing = from...from.addingTimeInterval(p.secs) }
            cantPlay = p.secs == 0 && now < from.addingTimeInterval(20)
        }
        if let r = s.recording {
            let at = Date(timeIntervalSince1970: r.at / 1000), ago = now.timeIntervalSince(at)
            switch r.step {
            // (a minute's the most there is: after that something went wrong, so it's let go)
            case .on: if ago < VOICE_MAX_SECS + 5 { recording = .on(at) }
            case .full: recording = .full
            case .sending: if ago < 60 { recording = .sending }
            case .sent: if ago < 40 { recording = .sent }
            case .failed: recording = .failed
            }
        }
        if #available(iOS 18.0, *) { here = s.micOK == true && s.recordsInApp != WidgetShare.version }
    }

    /// when any of that will have changed by itself
    static func changes(_ s: WidgetShare.Saved, after now: Date) -> [Date] {
        var out: [Date] = []
        if let p = s.playing { out.append(Date(timeIntervalSince1970: p.from / 1000 + (p.secs > 0 ? p.secs : 20) + 0.3)) }
        if let r = s.recording {
            let wait: Double
            switch r.step {
            case .on: wait = VOICE_MAX_SECS + 6
            case .sending: wait = 61
            case .sent: wait = 41
            case .full, .failed: return out.filter { $0 > now }
            }
            out.append(Date(timeIntervalSince1970: r.at / 1000 + wait))
        }
        return out.filter { $0 > now }
    }
}

/* ---------- the buttons ---------- */

enum VoiceGlyphs {
    static let mic = Glyph([".www.", "wwwww", "wwwww", "wwwww", "wwwww", ".www.", "w...w", ".www.", "..w..", ".www."], ["w": "#fffaf0"])
}

/// a small pixel button that does something from where it is
struct PixelTap<I: AppIntent>: View {
    let label: String
    let intent: I
    var quiet = false
    var wide = false
    var glyph: Glyph?

    init(_ label: String, _ intent: I, quiet: Bool = false, wide: Bool = false, glyph: Glyph? = nil) {
        self.label = label
        self.intent = intent
        self.quiet = quiet
        self.wide = wide
        self.glyph = glyph
    }

    @Environment(\.widgetRenderingMode) private var mode

    var body: some View {
        Button(intent: intent) {
            HStack(spacing: 6) {
                if let g = glyph {
                    PixelPic(image: UsArt.glyph(g)).frame(width: CGFloat(g.pixelWidth) * 1.5, height: CGFloat(g.pixelHeight) * 1.5)
                }
                if !label.isEmpty { Text(label).font(WidgetFont.px(12.5, bold: true)).lineLimit(1).minimumScaleFactor(0.6) }
            }
            .foregroundStyle(quiet ? Self.ink : Self.paper)
            .padding(.horizontal, 9)
            .frame(maxWidth: wide ? .infinity : nil)
            .frame(height: 28)
            .background { if mode != .accented { box } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private static var ink: Color { Color(red: 0.23, green: 0.16, blue: 0.15) }
    private static var paper: Color { Color(red: 1, green: 0.98, blue: 0.94) }

    /// notched at the corners, with a darker edge along the bottom
    private var box: some View {
        let fill = quiet ? Self.paper : Color(red: 0.72, green: 0.40, blue: 0.31)
        return ZStack {
            Self.ink.padding(.horizontal, 2)
            Self.ink.padding(.vertical, 2)
            fill.padding(2)
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Self.ink.opacity(0.22).frame(height: 3)
            }
            .padding(2)
        }
    }
}
