import WidgetKit
import SwiftUI
import ActivityKit
import AppIntents
import UIKit
import SoultiedCore

/*
 * Soultied's home-screen widgets:
 *   Their doodle   your person's last doodle, in a frame, or in one colour on the lock screen (tap: draw one back)
 *   Their words    the last thing they texted you, on the home screen and the lock screen (tap: reply, or send a
 *                  quick reply from its buttons)
 *   Our board      your newest wall photos as Polaroids on cork (tap: your photos)
 *   The fire       the two of you on your couch, the fire behind it burning as well as you've been showing up (and
 *                  on the lock screen: the flame, and the last seven days)
 *   Countdown      the days till you're next together (or the days you've been together)
 *   Their mood     how your person's feeling
 *   Us             your living room, with all three
 *   Their time     the sky where your person is, the time there, and how far apart you are
 *   Their voice    your person's newest voice note (it plays, and records one back, without
 *                  opening Soultied: WidgetIntents.swift, VoiceAway.swift)
 *   Memories       a memory from your wall each day, the ones from this day in other years first
 * The app leaves a way in (WidgetShare, a keychain group they share); the widgets look for new things
 * themselves (Firestore's REST API, signed in with Firebase's refresh token), every 20 minutes or so as iOS
 * allows, and straight away when the app sees something new.
 */

@main
struct SoultiedWidgets: WidgetBundle {
    var body: some Widget {
        DoodleWidget()
        SaidWidget()
        BoardWidget()
        FireWidget()
        CountdownWidget()
        MoodWidget()
        UsWidget()
        ApartWidget()
        VoiceWidget()
        // (a bundle holds ten: the rest go in another, inside it)
        MoreWidgets().body
    }
}

struct MoreWidgets: WidgetBundle {
    var body: some Widget {
        MemoryWidget()
        VoiceActivityWidget()
    }
}

extension WidgetFamily {
    var faceSize: WidgetSize {
        switch self {
        case .systemSmall: return .small
        case .systemMedium: return .medium
        default: return .large
        }
    }
}

/* ---------- their doodle ---------- */

enum FrameChoice: String, AppEnum {
    case wood, gold, rose, night

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Frame"
    static var caseDisplayRepresentations: [FrameChoice: DisplayRepresentation] = [
        .wood: "Wood",
        .gold: "Gold",
        .rose: "Rose",
        .night: "Night",
    ]
}

struct FrameIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Frame" }
    static var description: IntentDescription { "Pick the frame your person’s doodles hang in." }

    @Parameter(title: "Frame", default: .wood)
    var frame: FrameChoice

    init() {}
}

struct DoodleEntry: TimelineEntry {
    let date: Date
    let look: FrameLook
    let setUp: Bool
    let name: String
    let drawing: WidgetShare.Drawing?
}

struct DoodleProvider: AppIntentTimelineProvider {
    private func entry(_ s: WidgetShare.Saved, _ c: FrameIntent, _ at: Date) -> DoodleEntry {
        DoodleEntry(date: at, look: FrameLook(rawValue: c.frame.rawValue) ?? .wood, setUp: s.config != nil, name: s.config?.themName ?? "", drawing: s.drawing)
    }

    func placeholder(in context: Context) -> DoodleEntry {
        DoodleEntry(date: Date(), look: .wood, setUp: true, name: "Your person", drawing: WidgetShare.Drawing(id: "demo", px: Doodle.demo, at: Date().timeIntervalSince1970 * 1000 - 3 * 3600e3))
    }

    func snapshot(for configuration: FrameIntent, in context: Context) async -> DoodleEntry {
        let s = WidgetShare.load()
        if context.isPreview && s.drawing == nil {
            let p = placeholder(in: context)
            return DoodleEntry(date: p.date, look: FrameLook(rawValue: configuration.frame.rawValue) ?? .wood, setUp: true, name: p.name, drawing: p.drawing)
        }
        return entry(s, configuration, Date())
    }

    func timeline(for configuration: FrameIntent, in context: Context) async -> Timeline<DoodleEntry> {
        let s = await Fetch.freshDoodle()
        let now = Date()
        // (the same doodle, its "3 hours ago" kept true for a few hours, while iOS lets it look again)
        let entries = (0..<8).map { entry(s, configuration, now.addingTimeInterval(Double($0) * 30 * 60)) }
        return Timeline(entries: entries, policy: .after(now.addingTimeInterval(20 * 60)))
    }
}

struct DoodleWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DoodleEntry
    var body: some View {
        Group {
            switch family {
            case .accessoryRectangular: DoodleInk(px: entry.drawing?.px).frame(maxWidth: .infinity, maxHeight: .infinity)
            case .accessoryCircular: DoodleInk(px: entry.drawing?.px).padding(5)
            default: DoodleCard(px: entry.drawing?.px, name: entry.name, at: entry.drawing?.at, look: entry.look, size: family.faceSize, setUp: entry.setUp, now: entry.date)
            }
        }
            .containerBackground(for: .widget) {
                switch family {
                case .systemSmall, .systemMedium, .systemLarge: FrameWall(look: entry.look)
                case .accessoryCircular: AccessoryWidgetBackground()
                default: Color.clear
                }
            }
            .widgetURL(URL(string: "soultied://doodle"))
    }
}

struct DoodleWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetShare.kind, intent: FrameIntent.self, provider: DoodleProvider()) { entry in
            DoodleWidgetView(entry: entry)
        }
        .configurationDisplayName("Their doodle")
        .description("The last doodle your person drew you, in a frame. Tap it to draw one back.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}

/* ---------- our board ---------- */

struct BoardEntry: TimelineEntry {
    let date: Date
    let setUp: Bool
    let items: [BoardItem]
}

struct BoardProvider: TimelineProvider {
    func placeholder(in context: Context) -> BoardEntry {
        BoardEntry(date: Date(), setUp: true, items: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (BoardEntry) -> Void) {
        completion(BoardEntry(date: Date(), setUp: WidgetShare.load().config != nil, items: Fetch.cachedBoard(withDoodle: context.family == .systemLarge)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BoardEntry>) -> Void) {
        let large = context.family == .systemLarge
        Task {
            await Fetch.freshBoard()
            let s = WidgetShare.load()
            let now = Date()
            completion(Timeline(entries: [BoardEntry(date: now, setUp: s.config != nil, items: Fetch.cachedBoard(withDoodle: large))], policy: .after(now.addingTimeInterval(30 * 60))))
        }
    }
}

struct BoardWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: BoardEntry
    var body: some View {
        BoardCard(items: entry.items, size: family.faceSize, setUp: entry.setUp)
            .containerBackground(for: .widget) { CorkBoard() }
            .widgetURL(URL(string: "soultied://photos"))
    }
}

struct BoardWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.boardKind, provider: BoardProvider()) { entry in
            BoardWidgetView(entry: entry)
        }
        .configurationDisplayName("Our board")
        .description("Your newest wall photos, pinned up as Polaroids.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

/* ---------- their voice ---------- */

struct VoiceEntry: TimelineEntry {
    let date: Date
    let setUp: Bool
    let name: String
    let voice: VoiceNow?
    /// what a tap on the widget has set going
    var going = VoiceGoing()
}

struct VoiceProvider: TimelineProvider {
    func placeholder(in context: Context) -> VoiceEntry { VoiceEntry(date: Date(), setUp: true, name: "Rohan", voice: .demo) }

    private func entry(_ s: WidgetShare.Saved, _ v: VoiceNow?, _ at: Date) -> VoiceEntry {
        var v = v
        if let id = s.heardVoice, id == v?.id { v?.heard = true }
        return VoiceEntry(date: at, setUp: s.config != nil, name: s.config?.themName ?? "", voice: v, going: VoiceGoing(s, at: at))
    }

    func getSnapshot(in context: Context, completion: @escaping (VoiceEntry) -> Void) {
        let v = Fetch.cachedVoice()
        completion(context.isPreview && v == nil ? placeholder(in: context) : entry(WidgetShare.load(), v, Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<VoiceEntry>) -> Void) {
        Task {
            // (just been tapped: show that straight away, and look for a new one later)
            let tapped = WidgetShare.load().justTapped
            let v: VoiceNow?
            if tapped { v = Fetch.cachedVoice() } else { v = await Fetch.freshVoice() }
            let s = WidgetShare.load()
            let now = Date()
            // now, when what's playing or recording ends, and its "3 hours ago" kept true for a few hours
            let dates = [now] + VoiceGoing.changes(s, after: now) + (1..<6).map { now.addingTimeInterval(Double($0) * 30 * 60) }
            completion(Timeline(entries: dates.sorted().map { entry(s, v, $0) }, policy: .after(now.addingTimeInterval((tapped ? 5 : 20) * 60))))
        }
    }
}

struct VoiceWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: VoiceEntry
    var body: some View {
        VoiceFace(voice: entry.voice, name: entry.name, setUp: entry.setUp, medium: family == .systemMedium, now: entry.date, going: entry.going)
            .containerBackground(for: .widget) { Color(red: 0.914, green: 0.827, blue: 0.706) }
            .widgetURL(URL(string: "soultied://voices"))
    }
}

struct VoiceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.voiceKind, provider: VoiceProvider()) { VoiceWidgetView(entry: $0) }
            .configurationDisplayName("Their voice")
            .description("The newest voice note your person left you. Play it, or record one back, right here.")
            .supportedFamilies([.systemSmall, .systemMedium])
            .contentMarginsDisabled()
    }
}

/* ---------- memories ---------- */

struct MemoryEntry: TimelineEntry {
    let date: Date
    let setUp: Bool
    let memory: MemoryNow?
}

struct MemoryProvider: TimelineProvider {
    func placeholder(in context: Context) -> MemoryEntry { MemoryEntry(date: Date(), setUp: true, memory: .demo) }

    func getSnapshot(in context: Context, completion: @escaping (MemoryEntry) -> Void) {
        let m = Fetch.cachedMemory(on: Date())
        if context.isPreview && m == nil {
            completion(placeholder(in: context))
            return
        }
        completion(MemoryEntry(date: Date(), setUp: WidgetShare.load().config != nil, memory: m))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MemoryEntry>) -> Void) {
        let now = Date()
        // (now, and each of the next two midnights: a different memory each day)
        var dates = [now]
        var day = Calendar.current.startOfDay(for: now)
        for _ in 0..<2 {
            day = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86400)
            dates.append(day.addingTimeInterval(5))
        }
        Task {
            await Fetch.freshMemories(for: dates)
            let setUp = WidgetShare.load().config != nil
            completion(Timeline(entries: dates.map { MemoryEntry(date: $0, setUp: setUp, memory: Fetch.cachedMemory(on: $0)) }, policy: .after(now.addingTimeInterval(60 * 60))))
        }
    }
}

struct MemoryWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MemoryEntry
    var body: some View {
        MemoryFace(memory: entry.memory, setUp: entry.setUp, size: family.faceSize, now: entry.date)
            .containerBackground(for: .widget) { Color(red: 0.984, green: 0.953, blue: 0.886) }
            .widgetURL(URL(string: "soultied://memories"))
    }
}

struct MemoryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.memoryKind, provider: MemoryProvider()) { MemoryWidgetView(entry: $0) }
            .configurationDisplayName("Memories")
            .description("A memory from your wall each day. On the day something happened, it comes back.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
            .contentMarginsDisabled()
    }
}

/* ---------- the fire, the countdown, their mood ---------- */

struct UsEntry: TimelineEntry {
    let date: Date
    let u: UsNow
}

struct UsProvider: TimelineProvider {
    func placeholder(in context: Context) -> UsEntry { UsEntry(date: Date(), u: .demo) }

    func getSnapshot(in context: Context, completion: @escaping (UsEntry) -> Void) {
        let s = WidgetShare.load()
        completion(UsEntry(date: Date(), u: context.isPreview && s.us == nil ? .demo : UsNow(s, at: Date())))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsEntry>) -> Void) {
        Task {
            let s = await Fetch.freshUs()
            let now = Date()
            // (now, and each of the next two midnights, so the countdown and the fire move on by themselves)
            var dates = [now]
            var day = Calendar.current.startOfDay(for: now)
            for _ in 0..<2 {
                day = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86400)
                dates.append(day.addingTimeInterval(5))
            }
            completion(Timeline(entries: dates.map { UsEntry(date: $0, u: UsNow(s, at: $0)) }, policy: .after(now.addingTimeInterval(30 * 60))))
        }
    }
}

private let homeURL = URL(string: "soultied://home")

/// behind a widget: its colour on the home screen, the usual soft disc on a round lock-screen one, nothing on the rest
struct Backdrop: View {
    let family: WidgetFamily
    let color: Color
    var body: some View {
        switch family {
        case .systemSmall, .systemMedium, .systemLarge: color
        case .accessoryCircular: AccessoryWidgetBackground()
        default: Color.clear
        }
    }
}

struct FireWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: UsEntry
    var body: some View {
        let u = entry.u
        Group {
            switch family {
            case .accessoryCircular: FireRound(u: u).widgetAccentable()
            case .accessoryRectangular: FireRow(u: u)
            case .accessoryInline: Text(u.level > 0 ? "\(u.streak) \(u.streak == 1 ? "day" : "days") by the fire" : "Embers: show up together today")
            default: FireFace(u: u)
            }
        }
        .containerBackground(for: .widget) { Backdrop(family: family, color: Color(red: 0.1, green: 0.07, blue: 0.08)) }
        .widgetURL(homeURL)
    }
}

struct FireWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.fireKind, provider: UsProvider()) { FireWidgetView(entry: $0) }
            .configurationDisplayName("The fire")
            .description("The two of you by the fire. It burns brighter every day you both show up.")
            .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
            .contentMarginsDisabled()
    }
}

struct CountdownWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: UsEntry
    var body: some View {
        let u = entry.u
        Group {
            switch family {
            case .accessoryCircular: CountdownRound(u: u)
            case .accessoryRectangular: TripRow(u: u)
            case .accessoryInline: Text(u.countLine)
            default: CountdownFace(u: u, medium: family == .systemMedium)
            }
        }
        .containerBackground(for: .widget) { Backdrop(family: family, color: Color(red: 0.98, green: 0.95, blue: 0.89)) }
        .widgetURL(URL(string: "soultied://countdown"))
    }
}

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.countdownKind, provider: UsProvider()) { CountdownWidgetView(entry: $0) }
            .configurationDisplayName("Countdown")
            .description("The days till you’re next together (or how long you’ve been together).")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
            .contentMarginsDisabled()
    }
}

struct MoodWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: UsEntry
    var body: some View {
        let u = entry.u
        Group {
            switch family {
            case .accessoryCircular: MoodRound(u: u)
            case .accessoryRectangular: MoodRow(u: u)
            case .accessoryInline: Text(u.mood.map { "\(u.themName): \($0.line)" } ?? "\(u.themName): no mood yet")
            default: MoodFace(u: u)
            }
        }
        .containerBackground(for: .widget) { Backdrop(family: family, color: Color(red: 0.98, green: 0.95, blue: 0.89)) }
        .widgetURL(homeURL)
    }
}

struct MoodWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.moodKind, provider: UsProvider()) { MoodWidgetView(entry: $0) }
            .configurationDisplayName("Their mood")
            .description("Your person, and how they’re feeling today.")
            .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
            .contentMarginsDisabled()
    }
}

/// the little replies on Their words: yours to change (press and hold the widget, then Edit Widget)
struct RepliesIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Quick replies" }
    static var description: IntentDescription { "What the buttons say, and send, when you tap them." }

    @Parameter(title: "First reply", default: "haha")
    var first: String
    @Parameter(title: "Second reply", default: "miss you")
    var second: String
    @Parameter(title: "Third reply (on the wide one)", default: "call me?")
    var third: String

    init() {}

    var all: [String] { [first, second, third].map { Chat.clean($0) }.filter { !$0.isEmpty } }
}

struct SaidEntry: TimelineEntry {
    let date: Date
    let u: UsNow
    let replies: [String]
    let replied: WidgetShare.Reply?
}

struct SaidProvider: AppIntentTimelineProvider {
    private func entry(_ s: WidgetShare.Saved, _ c: RepliesIntent, _ at: Date) -> SaidEntry {
        SaidEntry(date: at, u: UsNow(s, at: at), replies: c.all, replied: s.replied.flatMap { $0.shows(at) ? $0 : nil })
    }

    func placeholder(in context: Context) -> SaidEntry { SaidEntry(date: Date(), u: .demo, replies: RepliesIntent().all, replied: nil) }

    func snapshot(for configuration: RepliesIntent, in context: Context) async -> SaidEntry {
        let s = WidgetShare.load()
        return context.isPreview && s.us == nil ? placeholder(in: context) : entry(s, configuration, Date())
    }

    func timeline(for configuration: RepliesIntent, in context: Context) async -> Timeline<SaidEntry> {
        let tapped = WidgetShare.load().justTapped
        let s: WidgetShare.Saved
        if tapped { s = WidgetShare.load() } else { s = await Fetch.freshUs() }
        let now = Date()
        var dates = [now] + (1..<4).map { now.addingTimeInterval(Double($0) * 10 * 60) }
        // (the buttons come back a little after a reply's gone)
        if let r = s.replied, r.shows(now) { dates.append(r.until.addingTimeInterval(0.5)) }
        return Timeline(entries: dates.sorted().map { entry(s, configuration, $0) }, policy: .after(now.addingTimeInterval((tapped ? 5 : 30) * 60)))
    }
}

struct SaidWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SaidEntry
    var body: some View {
        let u = entry.u
        Group {
            switch family {
            case .accessoryRectangular: SaidRow(u: u)
            case .accessoryInline: Text(u.said.isEmpty ? "\(u.themName): nothing yet" : "\(u.themName): \(u.said)")
            default: SaidFace(u: u, medium: family == .systemMedium, replies: entry.replies, replied: entry.replied)
            }
        }
        // (hidden while the phone's locked, for anyone who has lock screen widgets hide what's private)
        .privacySensitive()
        .containerBackground(for: .widget) { Backdrop(family: family, color: Color(red: 0.914, green: 0.827, blue: 0.706)) }
        .widgetURL(URL(string: "soultied://chat"))
    }
}

struct SaidWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WidgetShare.chatKind, intent: RepliesIntent.self, provider: SaidProvider()) { SaidWidgetView(entry: $0) }
            .configurationDisplayName("Their words")
            .description("The last thing your person texted you, with quick replies you can send from here.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
            .contentMarginsDisabled()
    }
}

/* ---------- recording a voice note without opening Soultied ---------- */

/// while a voice note's being recorded from the widget: on the lock screen and in the Dynamic Island (iOS asks for this,
/// so you always know the microphone's on)
struct VoiceActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: VoiceActivity.self) { c in
            HStack(spacing: 12) {
                VoiceActivityMic(scale: 3)
                VStack(alignment: .leading, spacing: 1) {
                    Text(c.state.full ? "That’s a whole minute" : "Recording for \(c.attributes.name)").font(WidgetFont.px(14, bold: true)).lineLimit(1).minimumScaleFactor(0.7)
                    VoiceActivityTime(state: c.state).font(WidgetFont.px(13))
                }
                Spacer(minLength: 0)
                PixelTap("Bin", BinVoiceIntent(), quiet: true)
                PixelTap("Send", SendVoiceIntent())
            }
            .foregroundStyle(Color(red: 1, green: 0.98, blue: 0.94))
            .padding(14)
            .activityBackgroundTint(Color(red: 0.23, green: 0.16, blue: 0.15))
            .activitySystemActionForegroundColor(Color(red: 1, green: 0.98, blue: 0.94))
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { VoiceActivityMic(scale: 3).padding(.leading, 6) }
                DynamicIslandExpandedRegion(.center) { Text("For \(c.attributes.name)").font(WidgetFont.px(15, bold: true)).lineLimit(1) }
                DynamicIslandExpandedRegion(.trailing) { VoiceActivityTime(state: c.state).font(WidgetFont.px(15, bold: true)).frame(width: 50) }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 10) {
                        PixelTap("Bin", BinVoiceIntent(), quiet: true)
                        PixelTap("Send", SendVoiceIntent())
                    }
                }
            } compactLeading: {
                VoiceActivityMic(scale: 1.5)
            } compactTrailing: {
                VoiceActivityTime(state: c.state).font(WidgetFont.px(13, bold: true)).frame(width: 40)
            } minimal: {
                VoiceActivityMic(scale: 1.5)
            }
        }
    }
}

private struct VoiceActivityMic: View {
    let scale: CGFloat
    var body: some View {
        let g = VoiceGlyphs.mic
        PixelPic(image: UsArt.glyph(g)).frame(width: CGFloat(g.pixelWidth) * scale, height: CGFloat(g.pixelHeight) * scale)
    }
}

private struct VoiceActivityTime: View {
    let state: VoiceActivity.ContentState
    var body: some View {
        if state.full { Text("1:00") } else { Text(timerInterval: state.since...state.since.addingTimeInterval(VOICE_MAX_SECS), countsDown: false).monospacedDigit() }
    }
}

struct UsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.usKind, provider: UsProvider()) { entry in
            UsFace(u: entry.u)
                .containerBackground(for: .widget) { Color(red: 0.98, green: 0.95, blue: 0.89) }
                .widgetURL(homeURL)
        }
        .configurationDisplayName("Us")
        .description("Your whole living room: the two of you, the countdown and how your person’s feeling.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

/* ---------- your person's time, and how far apart ---------- */

/// a new picture each minute for the next hour, so their clock keeps time
struct ApartProvider: TimelineProvider {
    func placeholder(in context: Context) -> UsEntry { UsEntry(date: Date(), u: .demo) }

    func getSnapshot(in context: Context, completion: @escaping (UsEntry) -> Void) {
        let s = WidgetShare.load()
        completion(UsEntry(date: Date(), u: context.isPreview && s.us == nil ? .demo : UsNow(s, at: Date())))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsEntry>) -> Void) {
        Task {
            let s = await Fetch.freshUs()
            let now = Date()
            let minute = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 60).rounded(.down) * 60)
            let dates = [now] + (1..<60).map { minute.addingTimeInterval(Double($0) * 60) }
            completion(Timeline(entries: dates.map { UsEntry(date: $0, u: UsNow(s, at: $0)) }, policy: .atEnd))
        }
    }
}

struct ApartWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: UsEntry
    var body: some View {
        let u = entry.u
        let c = TheirClock(zone: u.themTz, mine: u.myTz, at: entry.date)
        Group {
            switch family {
            case .accessoryCircular: ApartRound(u: u, date: entry.date)
            case .accessoryRectangular: ApartRow(u: u, date: entry.date)
            case .accessoryInline: Text(c.map { "\(u.themName): \($0.text)\(u.apartLine.map { " · \($0)" } ?? "")" } ?? "\(u.themName)’s time")
            default: ApartFace(u: u, date: entry.date)
            }
        }
        .containerBackground(for: .widget) { Backdrop(family: family, color: Color(red: 0.98, green: 0.95, blue: 0.89)) }
        .widgetURL(homeURL)
    }
}

struct ApartWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetShare.apartKind, provider: ApartProvider()) { ApartWidgetView(entry: $0) }
            .configurationDisplayName("Their time")
            .description("The sky and the time where your person is, and how far apart you are.")
            .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
            .contentMarginsDisabled()
    }
}

/* ---------- looking for new things (Firestore's REST API) ---------- */

enum Fetch {
    typealias Bad = QuietCloud.Bad

    // (what the widgets and the app both use: Shared/QuietCloud.swift)
    private static var cacheDir: URL { QuietCloud.cacheDir }
    private static func root(_ c: WidgetShare.Config) -> String { QuietCloud.root(c) }
    private static func name(_ c: WidgetShare.Config, _ id: String) -> String { QuietCloud.name(c, id) }
    private static func token(_ c: WidgetShare.Config) async throws -> String { try await QuietCloud.token(c) }
    private static func get(_ url: String, _ token: String) async throws -> [String: Any]? { try await QuietCloud.get(url, token) }
    private static func query(_ c: WidgetShare.Config, _ token: String, _ q: [String: Any]) async throws -> [(String, [String: Any])] { try await QuietCloud.query(c, token, q) }
    private static func mask(_ paths: [String]) -> String { QuietCloud.mask(paths) }

    /* (a query's parts, written out with their types: Swift won't guess at mixed dictionaries) */
    private typealias JSON = [String: Any]

    private static func picking(_ names: [String]) -> JSON { ["fields": names.map { ["fieldPath": $0] }] }

    private static func newestFirst(_ field: String) -> [JSON] {
        let o: JSON = ["field": ["fieldPath": field], "direction": "DESCENDING"]
        return [o]
    }

    /// documents whose id starts with `prefix` (ids start with the time, so they come newest first, backwards)
    private static func idsStarting(_ c: WidgetShare.Config, _ prefix: String) -> JSON {
        func bound(_ op: String, _ id: String) -> JSON {
            let ref: JSON = ["referenceValue": name(c, id)]
            let f: JSON = ["field": ["fieldPath": "__name__"], "op": op, "value": ref]
            return ["fieldFilter": f]
        }
        let both: JSON = ["op": "AND", "filters": [bound("GREATER_THAN_OR_EQUAL", prefix), bound("LESS_THAN", String(prefix.dropLast()) + ".")]]
        return ["compositeFilter": both]
    }

    /* their doodle */

    /// what's saved, after looking for a newer doodle (what was saved, if it couldn't look)
    static func freshDoodle() async -> WidgetShare.Saved {
        var s = WidgetShare.load()
        guard let c = s.config else { return s }
        do {
            let t = try await token(c)
            let board = try await get(root(c) + "/meta/board", t) ?? [:]
            var id = ((board["drew"] as? [String: Any])?[c.them] as? [String: Any])?["id"] as? String
            var idAt = ((board["drew"] as? [String: Any])?[c.them] as? [String: Any])?["at"] as? Double ?? 0
            let last = (board["last"] as? [String: Any])?[c.them] as? [String: Any]
            // (pinned up from an app from before, which doesn't say which doodle: look through the newest notes)
            if let last, last["kind"] as? String == "doodle", (last["at"] as? Double ?? 0) > idAt + 1000 {
                let q: JSON = [
                    "from": [["collectionId": "meta"]],
                    "select": picking(["by", "kind", "gone", "at"]),
                    "orderBy": newestFirst("at"),
                    "limit": 12,
                ]
                let rows = try await query(c, t, q)
                if let row = rows.first(where: { $0.0.hasPrefix("note-") && $0.1["by"] as? String == c.them && $0.1["kind"] as? String == "doodle" && $0.1["gone"] as? Bool != true }) {
                    id = row.0
                    idAt = row.1["at"] as? Double ?? idAt
                }
            }
            // (the app may have seen a newer one than the board says)
            if let had = s.drawing, had.at > idAt { id = had.id }
            guard let id else { return s }
            if s.drawing?.id == id {
                // the same one: just check it's still up
                let n = try await get(root(c) + "/meta/\(id)?" + mask(["gone"]), t)
                if n == nil || n?["gone"] as? Bool == true { s.drawing = nil }
            } else if let n = try await get(root(c) + "/meta/\(id)?" + mask(["hd", "doodle", "gone", "at", "by"]), t), n["gone"] as? Bool != true, n["by"] as? String == c.them {
                let px = (n["hd"] as? String).flatMap { Doodle.isFull($0) ? $0 : nil } ?? (n["doodle"] as? String).flatMap { Doodle.isDoodle($0) ? Doodle.full($0) : nil }
                if let px { s.drawing = WidgetShare.Drawing(id: id, px: px, at: n["at"] as? Double ?? 0) }
            }
            // (only the doodle: a tap on another widget may have changed the rest meanwhile)
            var now = WidgetShare.load()
            now.drawing = s.drawing
            now.checked = Date().timeIntervalSince1970 * 1000
            WidgetShare.store(now)
        } catch {
            // offline, or signed out somewhere else: keep what's there
        }
        return WidgetShare.load()
    }

    /* the fire, the countdown, their mood */

    /// what's saved, after looking at the couch, the countdown, their mood and the place itself
    static func freshUs() async -> WidgetShare.Saved {
        let s = WidgetShare.load()
        guard let c = s.config else { return s }
        do {
            let t = try await token(c)
            var u = s.us ?? WidgetShare.Us()
            let couch = try await get(root(c) + "/meta/couch?" + mask(["together", "seen"]), t) ?? [:]
            u.together = Array(((couch["together"] as? [Any]) ?? []).compactMap { $0 as? String }.suffix(400))
            let seen = couch["seen"] as? [String: Any] ?? [:]
            u.meSeen = seen[c.me] as? String ?? ""
            u.themSeen = seen[c.them] as? String ?? ""
            let moods = try await get(root(c) + "/meta/moods?" + mask(["by"]), t) ?? [:]
            let m = (moods["by"] as? [String: Any])?[c.them] as? [String: Any]
            u.mood = m?["mood"] as? String
            u.moodText = m?["text"] as? String ?? ""
            u.moodAt = m?["at"] as? Double ?? 0
            let wh = WhereDoc(try await get(root(c) + "/meta/where", t))
            u.themTz = wh.by[c.them]?.tz
            u.apartKm = wh.apartKm(me: c.me, them: c.them)
            let visitRaw = try await get(root(c) + "/meta/visit", t)
            let visit = VisitDoc(visitRaw)
            u.visitDate = visit.date
            u.visitWhat = visit.what
            if let space = try await get(root(c) + "?" + mask(["togetherSince", "creatorId"]), t) {
                u.since = space["togetherSince"] as? String ?? ""
                if let host = space["creatorId"] as? String { u.meLeft = host == c.me }
            }
            let said = ChatDoc(try await get(root(c) + "/meta/chat?" + mask(["last"]), t)).last[c.them]
            u.said = said?.text
            u.saidAt = said?.at
            // (only this: a tap on another widget may have changed the rest meanwhile)
            var now = WidgetShare.load()
            now.us = u
            WidgetShare.store(now)
        } catch {
            // offline: keep what's there
        }
        return WidgetShare.load()
    }

    /* their voice */

    private static var voiceFile: URL { cacheDir.appendingPathComponent("voice.json") }

    /// your person's newest voice note that's still up, from what was last fetched
    static func cachedVoice() -> VoiceNow? {
        guard WidgetShare.load().config != nil, let d = try? Data(contentsOf: voiceFile) else { return nil }
        return try? JSONDecoder().decode(VoiceNow.self, from: d)
    }

    /// looks for your person's newest voice note (just how long it is, its loudness and when; the sound stays put)
    static func freshVoice() async -> VoiceNow? {
        let s = WidgetShare.load()
        guard let c = s.config else {
            try? FileManager.default.removeItem(at: voiceFile)
            return nil
        }
        do {
            let t = try await token(c)
            let q: JSON = [
                "from": [["collectionId": "meta"]],
                "select": picking(["by", "at", "secs", "peaks", "heard", "gone"]),
                "where": idsStarting(c, "voice-"),
                "orderBy": newestFirst("__name__"),
                "limit": 12,
            ]
            let rows = try await query(c, t, q)
            if let row = rows.first(where: { $0.1["by"] as? String == c.them && $0.1["gone"] as? Bool != true }) {
                let f = row.1
                let peaks = (f["peaks"] as? String ?? "").compactMap(\.wholeNumberValue)
                let v = VoiceNow(id: row.0, secs: f["secs"] as? Double ?? 0, at: f["at"] as? Double ?? 0, peaks: peaks,
                                 heard: (f["heard"] as? [String: Any])?[c.me] != nil)
                if let d = try? JSONEncoder().encode(v) { try? d.write(to: voiceFile) }
            } else {
                try? FileManager.default.removeItem(at: voiceFile)
            }
        } catch {
            // offline: keep what's there
        }
        return cachedVoice()
    }

    /* memories */

    private struct Kept: Codable { var id: String; var title: String; var day: String; var text: String; var photo: String }

    private static var memoriesFile: URL { cacheDir.appendingPathComponent("memories.json") }
    /// (".jpeg", so the board's tidying up of its ".jpg" photos leaves these alone)
    private static func memoryPhotoFile(_ id: String) -> URL { cacheDir.appendingPathComponent("memory-\(id).jpeg") }

    private static func keptMemories() -> [Kept] {
        guard let d = try? Data(contentsOf: memoriesFile), let k = try? JSONDecoder().decode([Kept].self, from: d) else { return [] }
        return k
    }

    /// the memory to show on `date`, from what was last fetched
    static func cachedMemory(on date: Date) -> MemoryNow? {
        guard WidgetShare.load().config != nil else { return nil }
        let kept = keptMemories()
        guard let pick = KeepsakeArt.pick(kept.map { $0.day }, today: KeepsakeArt.today(date)) else { return nil }
        let m = kept[pick.index]
        let photo = m.photo.isEmpty ? nil : (try? Data(contentsOf: memoryPhotoFile(m.photo))).flatMap { UIImage(data: $0) }
        return MemoryNow(title: m.title, day: m.day, text: m.text, photo: photo, onThisDay: pick.onThisDay)
    }

    /// looks at your memories again, and fetches the photos of the ones coming up on `dates`
    static func freshMemories(for dates: [Date]) async {
        let s = WidgetShare.load()
        guard let c = s.config else {
            try? FileManager.default.removeItem(at: memoriesFile)
            return
        }
        do {
            let t = try await token(c)
            let items = memories(try await get(root(c) + "/meta/memories", t))
            let kept = items.values
                .sorted { $0.day == $1.day ? $0.id < $1.id : $0.day < $1.day }
                .map { Kept(id: $0.id, title: $0.title, day: $0.day, text: $0.text, photo: $0.photo) }
            if let d = try? JSONEncoder().encode(kept) { try? d.write(to: memoriesFile) }
            var want = Set<String>()
            for date in dates {
                if let pick = KeepsakeArt.pick(kept.map { $0.day }, today: KeepsakeArt.today(date)), !kept[pick.index].photo.isEmpty {
                    want.insert(kept[pick.index].photo)
                }
            }
            for id in want where !FileManager.default.fileExists(atPath: memoryPhotoFile(id).path) {
                guard let p = try await get(root(c) + "/meta/\(id)?" + mask(["thumb"]), t), let thumb = p["thumb"] as? String,
                      let jpeg = small(thumb) else { continue }
                try? jpeg.write(to: memoryPhotoFile(id))
            }
            // (photos of memories that aren't coming up)
            let keep = Set(want.map { memoryPhotoFile($0).lastPathComponent })
            for f in (try? FileManager.default.contentsOfDirectory(atPath: cacheDir.path)) ?? [] where f.hasPrefix("memory-") && !keep.contains(f) {
                try? FileManager.default.removeItem(at: cacheDir.appendingPathComponent(f))
            }
        } catch {
            // offline: keep what's there
        }
    }

    /* our board */

    private struct Pinned: Codable { var id: String; var caption: String; var at: Double }

    private static var boardFile: URL { cacheDir.appendingPathComponent("board.json") }
    private static func photoFile(_ id: String) -> URL { cacheDir.appendingPathComponent("\(id).jpg") }

    /// looks for newer photos, and fetches the small copies of any it hasn't got
    static func freshBoard() async {
        let s = WidgetShare.load()
        guard let c = s.config else {
            try? FileManager.default.removeItem(at: boardFile)
            return
        }
        do {
            let t = try await token(c)
            let q: JSON = [
                "from": [["collectionId": "meta"]],
                "select": picking(["caption", "gone", "at"]),
                "where": idsStarting(c, "photo-"),
                "orderBy": newestFirst("__name__"),
                "limit": 6,
            ]
            let rows = try await query(c, t, q)
            var pinned: [Pinned] = []
            for (id, f) in rows where f["gone"] as? Bool != true && pinned.count < 4 {
                if !FileManager.default.fileExists(atPath: photoFile(id).path) {
                    guard let p = try await get(root(c) + "/meta/\(id)?" + mask(["thumb"]), t), let thumb = p["thumb"] as? String,
                          let jpeg = small(thumb) else { continue }
                    try? jpeg.write(to: photoFile(id))
                }
                pinned.append(Pinned(id: id, caption: String((f["caption"] as? String ?? "").prefix(40)), at: f["at"] as? Double ?? 0))
            }
            if let d = try? JSONEncoder().encode(pinned) { try? d.write(to: boardFile) }
            // (photos that came down)
            let keep = Set(pinned.map { "\($0.id).jpg" })
            for f in (try? FileManager.default.contentsOfDirectory(atPath: cacheDir.path)) ?? [] where f.hasSuffix(".jpg") && !keep.contains(f) {
                try? FileManager.default.removeItem(at: cacheDir.appendingPathComponent(f))
            }
        } catch {
            // offline: keep what's there
        }
    }

    /// a data: URL's JPEG, made small enough for a widget (300 points across at most)
    private static func small(_ dataURL: String) -> Data? {
        guard let comma = dataURL.firstIndex(of: ","), let data = Data(base64Encoded: String(dataURL[dataURL.index(after: comma)...])),
              let img = UIImage(data: data) else { return nil }
        let k = min(1, 300 / max(img.size.width, img.size.height))
        let size = CGSize(width: max(1, (img.size.width * k).rounded()), height: max(1, (img.size.height * k).rounded()))
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return UIGraphicsImageRenderer(size: size, format: f).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }.jpegData(compressionQuality: 0.8)
    }

    /// what's pinned up, from what was last fetched (with your person's doodle on a sticky note, on the big one)
    static func cachedBoard(withDoodle: Bool) -> [BoardItem] {
        guard WidgetShare.load().config != nil, let d = try? Data(contentsOf: boardFile), let pinned = try? JSONDecoder().decode([Pinned].self, from: d) else { return [] }
        var items = pinned.compactMap { p -> BoardItem? in
            guard let img = UIImage(contentsOfFile: photoFile(p.id).path) else { return nil }
            return BoardItem(id: p.id, image: img, caption: p.caption)
        }
        if withDoodle, let dr = WidgetShare.load().drawing {
            let name = WidgetShare.load().config?.themName ?? ""
            items = Array(items.prefix(3)) + [BoardItem(id: "doodle-" + dr.id, caption: name.isEmpty ? "a doodle" : "from \(name)", doodle: dr.px)]
        }
        return items
    }
}
