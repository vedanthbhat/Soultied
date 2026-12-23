import SwiftUI
import UIKit
import SoultiedCore

/*
 * The home-screen widgets, drawn by the app at their real sizes on a pretend home screen, so each build's
 * screenshots show them (a simulator can't put a widget on its home screen from a script).
 *   -widgets doodle | board | empty | us (the fire, the countdown, their mood) | fires (the fire at each strength)
 *   | lock (the round and long ones on the lock screen) | apart (their time, and how far apart) | keepsakes (their voice, and memories) | voice (playing, and recording one back) | chat (their words, and the
 *   lock screen's)
 */
struct WidgetGallery: View {
    let which: String

    // (an iPhone 15 Pro's widget sizes)
    private let small = CGSize(width: 158, height: 158)
    private let medium = CGSize(width: 338, height: 158)
    private let large = CGSize(width: 338, height: 354)

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "#3b4f86"), Color(hex: "#8f6aa0"), Color(hex: "#d9967f")], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 20) {
                switch which {
                case "us":
                    HStack(spacing: 22) {
                        tile(small) { FireFace(u: .demo) }
                        tile(small) { CountdownFace(u: .demo) }
                    }
                    tile(medium) { CountdownFace(u: .demo, medium: true) }
                    tile(medium) { UsFace(u: .demo) }
                    HStack(spacing: 22) {
                        tile(small) { MoodFace(u: .demo) }
                        tile(small) { MoodFace(u: Self.feeling(.sleepy, "")) }
                    }
                case "lock":
                    lockScreen
                case "fires":
                    HStack(spacing: 22) {
                        tile(small) { FireFace(u: Self.fire(0, 0)) }
                        tile(small) { FireFace(u: Self.fire(1, 2)) }
                    }
                    HStack(spacing: 22) {
                        tile(small) { FireFace(u: Self.fire(2, 5)) }
                        tile(small) { FireFace(u: Self.fire(3, 23)) }
                    }
                    HStack(spacing: 22) {
                        tile(small) { CountdownFace(u: Self.counting(nil)) }
                        tile(small) { CountdownFace(u: Self.counting(0)) }
                    }
                case "apart":
                    HStack(spacing: 22) {
                        tile(small) { ApartFace(u: .demo, date: Self.evening) }
                        tile(small) { ApartFace(u: Self.timeOnly, date: Self.evening.addingTimeInterval(-6 * 3600)) }
                    }
                    HStack(spacing: 22) {
                        tile(small) { ApartFace(u: .demo, date: Self.evening.addingTimeInterval(-9.5 * 3600)) }
                        tile(small) { ApartFace(u: .demo, date: Self.evening.addingTimeInterval(2.4 * 3600)) }
                    }
                    VStack(spacing: 10) {
                        row { ApartRow(u: .demo, date: Self.evening) }
                        Text("Rohan: \(TheirClock(zone: "Europe/London", mine: "Asia/Kolkata", at: Self.evening)?.text ?? "") · \(UsNow.demo.apartLine ?? "")").font(WidgetFont.px(13))
                    }
                    .foregroundStyle(.white)
                case "chat":
                    HStack(spacing: 22) {
                        tile(small) { SaidFace(u: .demo, replies: Self.replies) }
                        tile(small) { SaidFace(u: UsNow()) }
                    }
                    tile(medium) { SaidFace(u: .demo, medium: true, replies: Self.replies) }
                    tile(medium) { SaidFace(u: .demo, medium: true, replied: WidgetShare.Reply(text: "miss you", at: Date().timeIntervalSince1970 * 1000, ok: true)) }
                    VStack(spacing: 14) {
                        row { SaidRow(u: .demo) }
                        HStack(spacing: 14) {
                            row { DoodleInk(px: Doodle.demo) }
                            disc { DoodleInk(px: Doodle.demo).padding(6) }
                        }
                        Text("Rohan: \(UsNow.demo.said)").font(WidgetFont.px(13))
                    }
                    .foregroundStyle(.white)
                case "board":
                    HStack(spacing: 22) {
                        tile(small) { board(.small, Self.photos) }
                        tile(small) { board(.small, []) }
                    }
                    tile(medium) { board(.medium, Self.photos) }
                    tile(large) { board(.large, Array(Self.photos.prefix(3)) + [BoardItem(id: "d", caption: "from Rohan", doodle: Doodle.demo)]) }
                case "keepsakes":
                    HStack(spacing: 22) {
                        tile(small) { VoiceFace(voice: .demo, name: "Rohan", setUp: true) }
                        tile(small) { MemoryFace(memory: Self.memoryWithPhoto, setUp: true) }
                    }
                    tile(medium) { VoiceFace(voice: .demo, name: "Rohan", setUp: true, medium: true) }
                    tile(medium) { MemoryFace(memory: Self.memoryWithPhoto, setUp: true, size: .medium) }
                    HStack(spacing: 22) {
                        tile(small) { MemoryFace(memory: .demo, setUp: true) }
                        tile(small) { VoiceFace(voice: nil, name: "Rohan", setUp: true) }
                    }
                case "voice":
                    HStack(spacing: 22) {
                        tile(small) { VoiceFace(voice: .demo, name: "Rohan", setUp: true, going: Self.going { $0.playing = Date()...Date().addingTimeInterval(31) }) }
                        tile(small) { VoiceFace(voice: .demo, name: "Rohan", setUp: true, going: Self.going { $0.recording = .on(Date().addingTimeInterval(-12)) }) }
                    }
                    tile(medium) { VoiceFace(voice: .demo, name: "Rohan", setUp: true, medium: true, going: Self.going { $0.recording = .on(Date().addingTimeInterval(-12)) }) }
                    tile(medium) { VoiceFace(voice: .demo, name: "Rohan", setUp: true, medium: true, going: Self.going { $0.recording = .sent }) }
                case "empty":
                    HStack(spacing: 22) {
                        tile(small) { doodle(.small, .wood, nil, setUp: false) }
                        tile(small) { board(.small, [], setUp: false) }
                    }
                    tile(medium) { doodle(.medium, .rose, nil, setUp: true) }
                    tile(large) { board(.large, [], setUp: true) }
                default:
                    HStack(spacing: 22) {
                        tile(small) { doodle(.small, .wood, Doodle.demo) }
                        tile(small) { doodle(.small, .night, Doodle.demo) }
                    }
                    tile(medium) { doodle(.medium, .gold, Doodle.demo) }
                    tile(large) { doodle(.large, .rose, Doodle.demo) }
                }
            }
        }
    }

    /// the lock screen's widgets, as iOS tints them (white on the wallpaper)
    private var lockScreen: some View {
        VStack(spacing: 26) {
            HStack(spacing: 12) {
                disc { FireRound(u: .demo) }
                disc { CountdownRound(u: .demo) }
                disc { ApartRound(u: .demo, date: Self.evening) }
                disc { MoodRound(u: .demo) }
            }
            HStack(spacing: 14) {
                row { TripRow(u: .demo) }
                row { FireRow(u: .demo) }
            }
            HStack(spacing: 14) {
                row { SaidRow(u: .demo) }
                row { ApartRow(u: .demo, date: Self.evening.addingTimeInterval(7 * 3600)) }
            }
            HStack(spacing: 14) {
                row { MoodRow(u: .demo) }
                row { FireRow(u: Self.fire(0, 0)) }
            }
            HStack(spacing: 12) {
                disc { FireRound(u: Self.fire(3, 123)) }
                disc { CountdownRound(u: Self.counting(0)) }
                disc { CountdownRound(u: Self.counting(nil)) }
                disc { DoodleInk(px: Doodle.demo).padding(8) }
            }
            Text(UsNow.demo.countLine).font(WidgetFont.px(13))
        }
        .foregroundStyle(.white)
    }

    /// (the lock screen's sizes on an iPhone 15 Pro)
    private func disc<V: View>(@ViewBuilder _ face: () -> V) -> some View {
        face().frame(width: 74, height: 74).background(Circle().fill(.white.opacity(0.18))).clipShape(Circle())
    }

    private func row<V: View>(@ViewBuilder _ face: () -> V) -> some View {
        face().frame(width: 164, height: 74)
    }

    private static let replies = ["haha", "miss you", "call me?"]

    private static func going(_ change: (inout VoiceGoing) -> Void) -> VoiceGoing {
        var g = VoiceGoing()
        change(&g)
        return g
    }

    private static func feeling(_ m: MoodId, _ text: String) -> UsNow {
        var u = UsNow.demo
        u.mood = MoodEntry(mood: m, text: text, at: Date().timeIntervalSince1970 * 1000)
        return u
    }

    private static func fire(_ level: Int, _ streak: Int) -> UsNow {
        var u = UsNow.demo
        u.level = level
        u.streak = streak
        u.logLeft = level > 0
        u.logRight = level > 1
        return u
    }

    /// 9:40 pm in Bengaluru (so 4:10 pm in London), for the pictures of their time
    private static var evening: Date {
        var c = DateComponents()
        (c.year, c.month, c.day, c.hour, c.minute) = (2026, 11, 14, 16, 10)
        c.timeZone = TimeZone(identifier: "Europe/London")
        return Calendar(identifier: .gregorian).date(from: c) ?? Date()
    }

    /// their time, before you've both shared where you are
    private static var timeOnly: UsNow {
        var u = UsNow.demo
        u.apartKm = nil
        return u
    }

    private static func counting(_ days: Int?) -> UsNow {
        var u = UsNow.demo
        u.visitDays = days
        u.planDate = days.flatMap { Calendar.current.date(byAdding: .day, value: $0, to: Date()) }
        u.visitWhat = days == nil ? "" : "the airport"
        return u
    }

    private func tile<V: View>(_ size: CGSize, @ViewBuilder _ face: () -> V) -> some View {
        face()
            .frame(width: size.width, height: size.height)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
    }

    private func doodle(_ size: WidgetSize, _ look: FrameLook, _ px: String?, setUp: Bool = true) -> some View {
        DoodleCard(px: px, name: "Rohan", at: Date().timeIntervalSince1970 * 1000 - 3 * 3600e3, look: look, size: size, setUp: setUp)
            .background(FrameWall(look: look))
    }

    private func board(_ size: WidgetSize, _ items: [BoardItem], setUp: Bool = true) -> some View {
        BoardCard(items: items, size: size, setUp: setUp)
            .background(CorkBoard())
    }

    /// a memory with one of the pretend photos, from this day a couple of years back
    private static var memoryWithPhoto: MemoryNow {
        var m = MemoryNow.demo
        m.title = "The rainy city trip"
        m.day = "2024-" + String(KeepsakeArt.today().suffix(5))
        m.text = "Two umbrellas, one of them broken. Best weekend."
        m.photo = photos.last?.image
        m.onThisDay = true
        return m
    }

    /// pretend photos for the demo room's board: a sunset over the sea, chai, the hills, a rainy window
    static let photos: [BoardItem] = [
        BoardItem(id: "p0", image: scene { ctx, s in
            band(ctx, s, ["#f2b16b", "#e8875f", "#b85a6a", "#5f4a86"])
            ctx.setFillColor(UIColor(hex: "#ffe3a3").cgColor)
            ctx.fillEllipse(in: CGRect(x: s * 0.36, y: s * 0.42, width: s * 0.28, height: s * 0.28))
            ctx.setFillColor(UIColor(hex: "#2f4f7a").cgColor)
            ctx.fill(CGRect(x: 0, y: s * 0.62, width: s, height: s * 0.38))
            ctx.setFillColor(UIColor(hex: "#f7c98a").withAlphaComponent(0.7).cgColor)
            for i in 0..<5 { ctx.fill(CGRect(x: s * (0.38 + Double(i % 2) * 0.04), y: s * (0.66 + Double(i) * 0.05), width: s * 0.2, height: s * 0.015)) }
        }, caption: "Goa, finally"),
        BoardItem(id: "p1", image: scene { ctx, s in
            band(ctx, s, ["#7a5a48", "#8a6450"])
            ctx.setFillColor(UIColor(hex: "#f4e8d0").cgColor)
            ctx.fill(CGRect(x: s * 0.28, y: s * 0.4, width: s * 0.44, height: s * 0.42))
            ctx.fill(CGRect(x: s * 0.72, y: s * 0.48, width: s * 0.1, height: s * 0.2))
            ctx.setFillColor(UIColor(hex: "#c98a52").cgColor)
            ctx.fill(CGRect(x: s * 0.31, y: s * 0.43, width: s * 0.38, height: s * 0.1))
            ctx.setFillColor(UIColor(hex: "#fff8ea").withAlphaComponent(0.6).cgColor)
            for i in 0..<3 { ctx.fill(CGRect(x: s * (0.38 + Double(i) * 0.1), y: s * (0.16 + Double(i % 2) * 0.06), width: s * 0.03, height: s * 0.16)) }
        }, caption: "our first chai"),
        BoardItem(id: "p2", image: scene { ctx, s in
            band(ctx, s, ["#a9d0e8", "#cfe3ef"])
            ctx.setFillColor(UIColor(hex: "#6a7856").cgColor)
            ctx.move(to: CGPoint(x: 0, y: s * 0.8)); ctx.addLine(to: CGPoint(x: s * 0.35, y: s * 0.38)); ctx.addLine(to: CGPoint(x: s * 0.7, y: s * 0.8)); ctx.fillPath()
            ctx.setFillColor(UIColor(hex: "#4f7a45").cgColor)
            ctx.move(to: CGPoint(x: s * 0.3, y: s * 0.85)); ctx.addLine(to: CGPoint(x: s * 0.68, y: s * 0.46)); ctx.addLine(to: CGPoint(x: s, y: s * 0.8)); ctx.fillPath()
            ctx.setFillColor(UIColor(hex: "#7a9a5a").cgColor)
            ctx.fill(CGRect(x: 0, y: s * 0.8, width: s, height: s * 0.2))
        }, caption: "the hills trip"),
        BoardItem(id: "p3", image: scene { ctx, s in
            band(ctx, s, ["#5d6b85", "#7d8aa3"])
            ctx.setFillColor(UIColor(hex: "#cfd8e6").withAlphaComponent(0.5).cgColor)
            for i in 0..<14 { ctx.fill(CGRect(x: s * Double((i * 37) % 100) / 100, y: s * Double((i * 53) % 100) / 100, width: s * 0.012, height: s * 0.07)) }
            ctx.setFillColor(UIColor(hex: "#3a2a26").cgColor)
            ctx.fill(CGRect(x: s * 0.48, y: 0, width: s * 0.04, height: s))
            ctx.fill(CGRect(x: 0, y: s * 0.48, width: s, height: s * 0.04))
        }, caption: "rainy Sunday"),
    ]

    private static func scene(_ draw: (CGContext, Double) -> Void) -> UIImage {
        let s = 240.0
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: f).image { draw($0.cgContext, s) }
    }

    private static func band(_ ctx: CGContext, _ s: Double, _ colors: [String]) {
        for (i, c) in colors.enumerated() {
            ctx.setFillColor(UIColor(hex: c).cgColor)
            ctx.fill(CGRect(x: 0, y: s * Double(i) / Double(colors.count), width: s, height: s / Double(colors.count) + 1))
        }
    }
}

private extension UIColor {
    convenience init(hex: String) {
        let c = RGB(hex)
        self.init(red: CGFloat(c.r) / 255, green: CGFloat(c.g) / 255, blue: CGFloat(c.b) / 255, alpha: 1)
    }
}
