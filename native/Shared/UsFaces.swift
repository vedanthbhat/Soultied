import SwiftUI
import UIKit
import WidgetKit
import AppIntents
import SoultiedCore

/*
 * The faces of the fire, countdown, mood, time and chat widgets (home screen and lock screen), drawn by the widget and,
 * for the screenshots, by the app (WidgetGallery). Each is a little scene (SoultiedCore's WidgetArt) with words over
 * it. What they show is worked out from WidgetShare.Us for the day they're showing (so the countdown and the fire move on at midnight by themselves).
 */

private func hexC(_ s: String) -> Color {
    let c = RGB(s)
    return Color(.sRGB, red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255, opacity: 1)
}

private let inkU = hexC("#3a2a26")
private let emberU = hexC("#ffd76a")
private let nightU = hexC("#1a1214")

/// what the widgets show, for one day
struct UsNow {
    var setUp = true
    var themName = "Your person"
    /// the fire: 0 embers … 3 roaring, and the days in a row
    var level = 2
    var streak = 0
    var themToday = false
    var togetherToday = false
    var logLeft = false
    var logRight = false
    var wall = "sage"
    /// days since you got together (nil if you haven't said)
    var daysTogether: Int?
    /// the next time you're together
    var visitDays: Int?
    var visitWhat = ""
    var planDate: Date?
    /// your person's mood (nil once it's a day old), and how long ago they said it
    var mood: MoodEntry?
    var moodAgo = ""
    /// your person's time zone, yours, and how far apart you are (once you've both shared roughly where)
    var themTz = ""
    var myTz = TimeZone.current.identifier
    var apartKm: Double?
    /// the last thing they said to you, and how long ago
    var said = ""
    var saidAgo = ""
    /// the two of you, and your room, for the pictures
    var myLook: AvatarConfig?
    var theirLook: AvatarConfig?
    var decor = Decor()
    var meLeft = true
    var closeness = 0.0
    var christmas = false

    init() {}

    init(_ s: WidgetShare.Saved, at date: Date) {
        guard let c = s.config, let u = s.us else {
            setUp = s.config != nil
            themName = s.config?.themName ?? ""
            return
        }
        let today = Day.today(date)
        themName = c.themName.isEmpty ? "Your person" : c.themName
        let f = CouchState(together: u.together).fire(today: today)
        level = f.level
        streak = f.streak
        togetherToday = u.together.contains(today)
        themToday = u.themSeen == today
        let meToday = u.meSeen == today
        logLeft = u.meLeft ? meToday : themToday
        logRight = u.meLeft ? themToday : meToday
        wall = u.wall
        myLook = u.lookMe
        theirLook = u.lookThem
        meLeft = u.meLeft
        closeness = u.closeness ?? 0
        christmas = Season.christmas(today)
        decor = Decor(wall: u.wall, couch: u.couch ?? decor.couch, rug: u.rug ?? decor.rug, pet: u.pet ?? decor.pet)
        if VisitDoc.isKey(u.since) {
            let n = Day.number(today) - Day.number(u.since)
            daysTogether = n >= 0 ? n : nil
        }
        let v = VisitDoc(date: u.visitDate, what: u.visitWhat)
        visitDays = v.daysLeft(today: today)
        visitWhat = u.visitWhat
        if let days = visitDays { planDate = Calendar.current.date(byAdding: .day, value: days, to: date) }
        themTz = u.themTz ?? ""
        apartKm = u.apartKm
        said = (u.said ?? "").replacingOccurrences(of: "\n", with: " ")
        saidAgo = said.isEmpty ? "" : WidgetShare.ago(u.saidAt ?? 0, now: date)
        let ms = date.timeIntervalSince1970 * 1000
        if u.mood != nil || !u.moodText.isEmpty, ms - u.moodAt < MOOD_TTL {
            mood = MoodEntry(mood: u.mood.flatMap { MoodId(rawValue: $0) }, text: u.moodText, at: u.moodAt)
            moodAgo = WidgetShare.ago(u.moodAt, now: date)
        }
    }

    /// the demo room's: a steady fire four days on, Goa in twelve days, and Rohan missing you
    static var demo: UsNow {
        var u = UsNow()
        u.themName = "Rohan"
        u.level = 2
        u.streak = 4
        u.themToday = true
        u.togetherToday = true
        u.logLeft = true
        u.logRight = true
        u.daysTogether = 518
        u.visitDays = 12
        u.visitWhat = "Goa"
        u.planDate = Calendar.current.date(byAdding: .day, value: 12, to: Date())
        u.mood = MoodEntry(mood: .missing, text: "counting the days", at: Date().timeIntervalSince1970 * 1000 - 2 * 3600e3)
        u.moodAgo = "2 hours ago"
        u.said = "landed! call you from the cab?"
        u.myLook = Wardrobe.defaultA
        u.theirLook = Wardrobe.defaultB
        u.closeness = 0.7
        u.saidAgo = "12 min ago"
        // Aanya in Bengaluru, Rohan in London
        u.themTz = "Europe/London"
        u.myTz = "Asia/Kolkata"
        u.apartKm = WhereDoc(demoWhere(now: 0)).apartKm(me: Demo.me, them: Demo.them)
        return u
    }

    /// how far apart, in km or miles as people count where you are
    var apartLine: String? { apartKm.map { apartLabel($0, miles: countsInMiles(region: Locale.current.region?.identifier)) } }

    /// how far along the way to seeing each other, 0 to 1 (over the last month of it)
    var along: Double { visitDays.map { max(0.06, min(1, 1 - Double($0) / 30)) } ?? 0 }

    var fireName: String { CouchState.fireNames[max(0, min(3, level))] }
    /// "4 days in a row", or what lights it again
    var fireLine: String { level == 0 ? "Both show up today to light it" : "\(streak) \(streak == 1 ? "day" : "days") in a row" }
    /// "Rohan’s been in today" / "Waiting on Rohan"
    var hereLine: String { togetherToday ? "You’re both here today" : themToday ? "\(themName)’s log is on" : "Waiting on \(themName) today" }

    /// the big number and what it's counting: "12" "days until Goa", or "518" "days together"
    var count: (n: String, label: String)? {
        if let d = visitDays {
            if d == 0 { return ("Today", visitWhat.isEmpty ? "you’re together" : visitWhat) }
            if d == 1 { return ("1", visitWhat.isEmpty ? "day to go" : "day until \(visitWhat)") }
            return ("\(d)", visitWhat.isEmpty ? "days to go" : "days until \(visitWhat)")
        }
        if let t = daysTogether { return ("\(t)", t == 1 ? "day together" : "days together") }
        return nil
    }

    var countLine: String {
        guard let c = count else { return "Set the day in Soultied" }
        return c.n == "Today" ? "Today: \(c.label)" : "\(c.n) \(c.label)"
    }
}

/// your person's time ("4:11 pm"), its hour, and how it sits against yours ("5½ hours behind you")
struct TheirClock {
    let text: String
    let hour: Int
    let ahead: String?
    /// the hour with its minutes: 16.5 at half past four
    let time: Double

    init?(zone: String, mine: String, at: Date) {
        guard !zone.isEmpty, let tz = TimeZone(identifier: zone) else { return nil }
        var f = Date.FormatStyle(date: .omitted, time: .shortened)
        f.timeZone = tz
        text = at.formatted(f).replacingOccurrences(of: "\u{202f}", with: " ").replacingOccurrences(of: "AM", with: "am").replacingOccurrences(of: "PM", with: "pm")
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        hour = cal.component(.hour, from: at)
        time = Double(hour) + Double(cal.component(.minute, from: at)) / 60
        ahead = zoneDiffMinutes(theirs: zone, mine: mine, at: at).map(aheadLine)
    }

    var asleep: Bool { asleepHour(hour) }
    /// "morning", "afternoon", "evening" or "night"
    var part: String { hour < 5 || hour >= 22 ? "night" : hour < 12 ? "morning" : hour < 17 ? "afternoon" : "evening" }
}

/* ---------- pictures ---------- */

enum UsArt {
    private static let space = CGColorSpaceCreateDeviceRGB()

    static func image(_ data: [UInt8], _ w: Int, _ h: Int) -> CGImage? {
        guard w > 0, h > 0, data.count >= w * h * 4, let provider = CGDataProvider(data: Data(data) as CFData) else { return nil }
        return CGImage(
            width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue), provider: provider, decode: nil,
            shouldInterpolate: false, intent: .defaultIntent
        )
    }

    static func glyph(_ g: Glyph) -> CGImage? { image(g.rgba(), g.pixelWidth, g.pixelHeight) }

    static func image(_ b: PixelBuffer) -> CGImage? { image(b.data, b.w, b.h) }

    /// the two of you on your couch in front of the fire, burning as it is today
    static func couch(_ u: UsNow, wide: Bool) -> CGImage? {
        func seat(_ l: AvatarConfig?) -> Seat { l.map { Seat(avatar: $0, name: "", status: .online) } ?? .empty }
        var st = RoomState(left: seat(u.meLeft ? u.myLook : u.theirLook), right: seat(u.meLeft ? u.theirLook : u.myLook))
        st.bare = u.myLook == nil && u.theirLook == nil
        st.flame = u.level
        st.logLeft = u.logLeft
        st.logRight = u.logRight
        st.closeness = u.closeness
        st.decor = u.decor
        st.christmas = u.christmas
        return image(WidgetArt.couch(st, w: wide ? 180 : 84, h: 84, bottom: wide ? 162 : 166))
    }
}

/// a pixel picture, scaled up without smoothing
struct PixelPic: View {
    let image: CGImage?
    var body: some View {
        if let image {
            let i = Image(decorative: image, scale: 1).resizable().interpolation(.none)
            // (with a tinted home screen, iOS would paint it as one flat shape: keep its own colours)
            if #available(iOS 18.0, *) { i.widgetAccentedRenderingMode(.fullColor) } else { i }
        } else { Color.clear }
    }
}

/* ---------- home screen ---------- */

/// a scene filling the whole widget, whatever its shape
struct SceneFill: View {
    let image: CGImage?
    var align: Alignment = .bottom
    var body: some View {
        Color.clear.overlay(alignment: align) { PixelPic(image: image).scaledToFill() }.clipped()
    }
}

private extension Text {
    /// words over a scene, with a hard little shadow under them so they read on anything
    func onScene(_ size: CGFloat, bold: Bool = true, color: Color = hexC("#fffaf0"), shade: String = "#1a1428") -> some View {
        font(WidgetFont.px(size, bold: bold)).foregroundStyle(color).shadow(color: hexC(shade), radius: 0, x: 0, y: 1.3).lineLimit(1).minimumScaleFactor(0.6)
    }
}

/// a paper box with a dark edge (see-through with a tinted home screen, where it would only be a white block)
struct PaperBox: ViewModifier {
    @Environment(\.widgetRenderingMode) private var mode
    func body(content: Content) -> some View {
        if mode == .accented {
            content.foregroundStyle(.white)
        } else {
            content
                .background(hexC("#fffaf0"))
                .padding(2)
                .background { ZStack { inkU.padding(.horizontal, 2); inkU.padding(.vertical, 2) } }
        }
    }
}

/// the two of you by the fire, and how it's burning
struct FireFace: View {
    let u: UsNow
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            SceneFill(image: UsArt.couch(u, wide: false))
            LinearGradient(colors: [nightU.opacity(0), nightU.opacity(0.9)], startPoint: .top, endPoint: .bottom).frame(height: 50)
            Text(!u.setUp ? "Open Soultied to light it" : u.level == 0 ? "Show up together to light it" : u.fireLine).onScene(14)
                .padding(.horizontal, 13)
                .padding(.bottom, 10)
        }
    }
}

/// the next time you're together: the plane on its way (or, with no day set, the days you've been together)
struct CountdownFace: View {
    let u: UsNow
    var medium = false
    var body: some View {
        if let days = u.visitDays, let c = u.count {
            ZStack(alignment: .topLeading) {
                SceneFill(image: UsArt.image(WidgetArt.trip(w: medium ? 180 : 84, h: 84, along: u.along, today: days == 0)))
                VStack(alignment: .leading, spacing: medium ? 0 : -1) {
                    Text(c.n).onScene(c.n.count > 4 ? 28 : 36, shade: "#3d3870")
                    Text(c.label).onScene(medium ? 14 : 12.5, shade: "#3d3870")
                }
                .padding(.horizontal, 13)
                .padding(.top, 8)
            }
        } else {
            // no day set: the two of you at home, and how long you've been together
            ZStack(alignment: .bottomLeading) {
                SceneFill(image: UsArt.couch(u, wide: medium))
                LinearGradient(colors: [nightU.opacity(0), nightU.opacity(0.9)], startPoint: .top, endPoint: .bottom).frame(height: 50)
                Text(u.count.map { "\($0.n) \($0.label)" } ?? (u.setUp ? "Set the day you meet" : "Open Soultied")).onScene(14)
                    .padding(.horizontal, 13)
                    .padding(.bottom, 10)
            }
        }
    }
}

/// how your person's feeling: them, with it over their head
struct MoodFace: View {
    let u: UsNow
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            SceneFill(image: UsArt.image(WidgetArt.portrait(w: 55, h: 55, look: u.theirLook, mood: u.mood?.mood, x: 41, bubble: u.mood?.glyph)), align: .bottomTrailing)
            Text(u.setUp ? u.themName : "Their mood").font(WidgetFont.px(13, bold: true)).foregroundStyle(inkU).lineLimit(1)
                .padding(.leading, 13).padding(.top, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 1) {
                if let m = u.mood {
                    Text(moodDef(m.mood)?.label ?? "Says").font(WidgetFont.px(12.5, bold: true)).lineLimit(1).minimumScaleFactor(0.7)
                    if !m.text.isEmpty { Text("“\(m.text)”").font(WidgetFont.px(10.5)).lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true) }
                    Text(u.moodAgo).font(WidgetFont.px(9.5)).opacity(0.7).lineLimit(1)
                } else {
                    Text(u.setUp ? "No mood yet today" : "Open Soultied").font(WidgetFont.px(12, bold: true)).fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(inkU)
            .padding(.horizontal, 6).padding(.vertical, 4)
            .frame(width: 80, alignment: .leading)
            .modifier(PaperBox())
            .padding(8)
        }
    }
}

/// your whole living room: the two of you, the day you meet, and how they are
struct UsFace: View {
    let u: UsNow
    var body: some View {
        ZStack(alignment: .top) {
            SceneFill(image: UsArt.couch(u, wide: true))
            LinearGradient(colors: [nightU.opacity(0.85), nightU.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 66)
                // (dark behind the words at either side, and not over the fire in the middle)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.3), .init(color: .clear, location: 0.46), .init(color: .clear, location: 0.6), .init(color: .black, location: 0.74)], startPoint: .leading, endPoint: .trailing))
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(u.countLine).onScene(15)
                    Text(u.level > 0 ? u.fireLine : "The fire’s gone to embers").onScene(11.5, bold: false, color: emberU)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    if let m = u.mood {
                        Text("\(u.themName): \(moodDef(m.mood)?.label.lowercased() ?? "says")").onScene(12.5)
                        Text(m.text.isEmpty ? u.moodAgo : "“\(m.text)”").onScene(11.5, bold: false)
                    } else {
                        Text(u.hereLine).onScene(12.5)
                    }
                }
            }
            .padding(.horizontal, 15)
            .padding(.top, 10)
        }
    }
}

/// the sky where your person is, what time it is there, and how far apart you are
struct ApartFace: View {
    let u: UsNow
    let date: Date
    var body: some View {
        let c = TheirClock(zone: u.themTz, mine: u.myTz, at: date)
        ZStack(alignment: .topLeading) {
            SceneFill(image: UsArt.image(WidgetArt.theirSky(w: 84, h: 84, hour: c?.time ?? 21, asleep: c?.asleep ?? false)))
            VStack(alignment: .leading, spacing: 0) {
                if let c {
                    Text(c.text).onScene(28)
                    Text(c.asleep ? "\(u.themName)’s asleep?" : "\(u.themName)’s \(c.part)").onScene(12)
                } else {
                    Text(u.setUp ? u.themName : "Their time").onScene(18)
                    Text(u.setUp ? "Shows once they’ve been in" : "Open Soultied").onScene(11)
                }
            }
            .padding(.horizontal, 13)
            .padding(.top, 9)
            if let l = u.apartLine ?? c?.ahead {
                Text(l).onScene(12).padding(.horizontal, 13).padding(.bottom, 8).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
        }
    }
}

/// the last thing they said, them saying it, and a few quick replies you can send from right here
struct SaidFace: View {
    let u: UsNow
    var medium = false
    var replies: [String] = []
    /// what you've just said back
    var replied: WidgetShare.Reply?

    private var words: String { u.said.isEmpty ? (u.setUp ? "…" : "Open Soultied and pair up") : u.said }

    var body: some View {
        ZStack(alignment: medium ? .topTrailing : .top) {
            SceneFill(image: UsArt.image(WidgetArt.portrait(w: medium ? 118 : 55, h: 55, look: u.theirLook, mood: nil, x: medium ? 17 : 14)), align: .bottomLeading)
            Text(words)
                .font(WidgetFont.px(medium ? 17 : 15, bold: true))
                .foregroundStyle(inkU)
                .lineLimit(medium ? 3 : 2)
                .minimumScaleFactor(0.65)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.horizontal, 9)
                .modifier(PaperBox())
                .frame(height: medium ? 70 : 54)
                .overlay(alignment: .bottomLeading) { SaidTail(side: medium).offset(x: medium ? -9 : 20, y: medium ? -8 : 8) }
                .padding(.leading, medium ? 104 : 9)
                .padding(.trailing, medium ? 14 : 9)
                .padding(.top, medium ? 14 : 10)
            VStack(alignment: .leading, spacing: 5) {
                Text(medium ? "\(u.themName) · \(u.saidAgo)" : u.saidAgo).font(WidgetFont.px(10.5, bold: medium)).foregroundStyle(inkU.opacity(0.75)).lineLimit(1).minimumScaleFactor(0.7)
                    .opacity(u.saidAgo.isEmpty ? 0 : 1)
                answer
            }
            .padding(.leading, medium ? 106 : 72)
            .padding(.trailing, medium ? 14 : 9)
            .padding(.bottom, medium ? 14 : 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
    }

    @ViewBuilder private var answer: some View {
        if let r = replied {
            VStack(alignment: .leading, spacing: 0) {
                Text(r.ok ? "You: \(r.text)" : "Didn’t send").onScene(13, shade: "#4a2c1e")
                Text(r.ok ? "Sent" : "Tap to open the chat").onScene(10.5, bold: false, shade: "#4a2c1e")
            }
            .frame(height: medium ? 28 : 60, alignment: .topLeading)
        } else if u.setUp && !replies.isEmpty {
            if medium {
                HStack(spacing: 6) { ForEach(Array(replies.prefix(3).enumerated()), id: \.offset) { i, r in PixelTap(r, QuickReplyIntent(r), quiet: i > 0, wide: true) } }
            } else {
                VStack(spacing: 4) { ForEach(Array(replies.prefix(2).enumerated()), id: \.offset) { i, r in PixelTap(r, QuickReplyIntent(r), quiet: i > 0, wide: true) } }
            }
        }
    }
}

/// the bubble's tail: down to them, or out to the side
private struct SaidTail: View {
    let side: Bool
    @Environment(\.widgetRenderingMode) private var mode
    var body: some View {
        if mode != .accented {
            Canvas { ctx, _ in
                func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: Color) { ctx.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(c)) }
                let paper = hexC("#fffaf0")
                if side {
                    // (its edge is 9 in from the left: the paper runs on through it)
                    box(0, 0, 11, 3, inkU)
                    box(0, 3, 3, 3, inkU)
                    box(3, 3, 11, 3, paper)
                    box(3, 6, 3, 3, inkU)
                    box(6, 6, 8, 3, paper)
                    box(6, 9, 5, 3, inkU)
                } else {
                    // (its edge is 2 down from the top)
                    box(0, 2, 2, 9, inkU)
                    box(2, 0, 9, 5, paper)
                    box(11, 2, 2, 4, inkU)
                    box(2, 5, 5, 3, paper)
                    box(7, 5, 4, 3, inkU)
                    box(2, 8, 5, 3, inkU)
                }
            }
            .frame(width: 14, height: 12)
        }
    }
}

/* ---------- lock screen (iOS draws it in one colour, so the pictures are white and see-through) ---------- */

/// a white pixel picture at `scale` points a pixel
private func lockArt(_ b: PixelBuffer, _ scale: CGFloat) -> some View {
    PixelPic(image: UsArt.image(b)).frame(width: CGFloat(b.w) * scale, height: CGFloat(b.h) * scale)
}

/// round: the flame and the days in a row, in a ring of the last seven days
struct FireRound: View {
    let u: UsNow
    var body: some View {
        ZStack {
            PixelPic(image: UsArt.image(WidgetArt.lockFire(streak: u.streak, level: u.level))).aspectRatio(1, contentMode: .fit)
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Text("\(u.streak)").font(WidgetFont.px(20, bold: true)).lineLimit(1).minimumScaleFactor(0.6).padding(.bottom, 9)
            }
        }
    }
}

/// round: the days to go, with a ring that closes as the day comes (or the days together)
struct CountdownRound: View {
    let u: UsNow
    var body: some View {
        ZStack {
            PixelPic(image: UsArt.image(WidgetArt.lockCount(along: u.visitDays == nil ? 1 : u.along))).aspectRatio(1, contentMode: .fit)
            VStack(spacing: -1) {
                if u.visitDays == 0 {
                    lockArt(WidgetArt.lockGlyph(Icons.heart), 3)
                    Text("today").font(WidgetFont.px(11, bold: true)).padding(.top, 3)
                } else {
                    Text(u.count?.n ?? "?").font(WidgetFont.px((u.count?.n.count ?? 1) > 3 ? 18 : 26, bold: true)).lineLimit(1).minimumScaleFactor(0.5)
                    Text(u.visitDays == 1 ? "day" : "days").font(WidgetFont.px(11, bold: true))
                }
            }
            .padding(9)
        }
    }
}

/// round: their mood's picture, over their name
struct MoodRound: View {
    let u: UsNow
    var body: some View {
        VStack(spacing: 4) {
            lockArt(WidgetArt.lockGlyph(u.mood?.glyph ?? WORDS_GLYPH), 4)
            Text(u.themName).font(WidgetFont.px(11, bold: true)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(8)
    }
}

/// round: the sun or the moon where they are, and the time there
struct ApartRound: View {
    let u: UsNow
    let date: Date
    var body: some View {
        let c = TheirClock(zone: u.themTz, mine: u.myTz, at: date)
        VStack(spacing: 2) {
            lockArt(WidgetArt.lockSky(hour: c?.time ?? 12), 1.45)
            Text(c.map { String($0.text.split(separator: " ").first ?? "") } ?? "?").font(WidgetFont.px(14, bold: true)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(6)
    }
}

/// long: the flame, the days in a row, and a box for each of the last seven
struct FireRow: View {
    let u: UsNow
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                lockArt(WidgetArt.lockFlame(level: u.level), 2.6)
                VStack(alignment: .leading, spacing: 0) {
                    Text(u.level > 0 ? u.fireLine : "Just embers").font(WidgetFont.px(15, bold: true)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(u.hereLine).font(WidgetFont.px(11.5)).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            lockArt(WidgetArt.lockWeek(streak: u.streak), 2.4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// long: the days to go, and the plane between your two houses
struct TripRow: View {
    let u: UsNow
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(u.countLine).font(WidgetFont.px(16, bold: true)).lineLimit(1).minimumScaleFactor(0.6)
            lockArt(WidgetArt.lockTrip(along: u.along, today: u.visitDays == 0 || (u.visitDays == nil && u.daysTogether != nil)), 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// long: the sky over them, the time there, and how far apart
struct ApartRow: View {
    let u: UsNow
    let date: Date
    var body: some View {
        let c = TheirClock(zone: u.themTz, mine: u.myTz, at: date)
        HStack(spacing: 8) {
            lockArt(WidgetArt.lockSky(hour: c?.time ?? 12), 1.45)
            VStack(alignment: .leading, spacing: 0) {
                Text(c?.text ?? "Their time").font(WidgetFont.px(18, bold: true)).lineLimit(1).minimumScaleFactor(0.6)
                Text(c == nil ? "Shows once they’ve been in" : "for \(u.themName)").font(WidgetFont.px(12, bold: true)).lineLimit(1).minimumScaleFactor(0.7)
                if let l = u.apartLine ?? c?.ahead { Text(l).font(WidgetFont.px(11)).lineLimit(1).minimumScaleFactor(0.7) }
            }
            Spacer(minLength: 0)
        }
    }
}

/// long: how they are, in their words
struct MoodRow: View {
    let u: UsNow
    var body: some View {
        HStack(spacing: 9) {
            lockArt(WidgetArt.lockGlyph(u.mood?.glyph ?? WORDS_GLYPH), 5)
            VStack(alignment: .leading, spacing: 0) {
                Text(u.themName).font(WidgetFont.px(12, bold: true)).lineLimit(1)
                Text(u.mood.flatMap { moodDef($0.mood)?.label } ?? (u.mood == nil ? "No mood yet" : "Says")).font(WidgetFont.px(16, bold: true)).lineLimit(1).minimumScaleFactor(0.6)
                if let t = u.mood?.text, !t.isEmpty { Text("“\(t)”").font(WidgetFont.px(11.5)).lineLimit(1).minimumScaleFactor(0.8) }
            }
            Spacer(minLength: 0)
        }
    }
}

/// long: their last words
struct SaidRow: View {
    let u: UsNow
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
                lockArt(WidgetArt.lockGlyph(UsGlyphs.bubble), 1.5)
                Text(u.themName).font(WidgetFont.px(12, bold: true)).lineLimit(1)
                Text(u.saidAgo).font(WidgetFont.px(11)).opacity(0.75).lineLimit(1)
            }
            Text(u.said.isEmpty ? "Nothing yet. Say something first?" : u.said).font(WidgetFont.px(15, bold: true)).lineLimit(2).minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// their doodle in one colour: what's drawn is solid, the paper see-through
struct DoodleInk: View {
    let px: String?
    var body: some View {
        if let px, let img = FrameArt.ink(px) {
            PixelPic(image: img).aspectRatio(CGFloat(DOODLE_W) / CGFloat(DOODLE_H), contentMode: .fit)
        } else {
            lockArt(WidgetArt.lockGlyph(Icons.pencil), 2.5)
        }
    }
}

enum UsGlyphs {
    /// a little calendar page, with a heart on one of its days
    static let calendar = Glyph(
        [".k.....k.", "#rkrrrkr#", "#rrrrrrr#", "#ppppppp#", "#pdpdpdp#", "#ppppppp#", "#pdphpdp#", "#ppppppp#", "#########"],
        ["#": "#8a5a3c", "k": "#3a2a26", "r": "#c4453f", "p": "#fffaf0", "d": "#b9a98f", "h": "#d9534f"]
    )
    /// a little map pin
    static let pin = Glyph(
        ["..#####..", ".#rrrrr#.", "#rrrwrrr#", "#rrwwwrr#", "#rrrwrrr#", ".#rrrrr#.", "..#rrr#..", "...#r#...", "....#...."],
        ["#": "#7a2e2a", "r": "#d9534f", "w": "#fffaf0"]
    )
    /// a speech bubble (its dots see-through, so it reads in one colour)
    static let bubble = Glyph(
        ["..ppppppp..", ".ppppppppp.", "ppppppppppp", "pp.pp.pp.pp", "ppppppppppp", ".ppppppppp.", "..ppp......", "..pp......."],
        ["p": "#fffaf0"]
    )
    static let flame = Icons.flame
    static let flameOut = Icons.flameOut
}
