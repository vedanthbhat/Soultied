import SwiftUI
import UIKit
import AppIntents
import SoultiedCore

/*
 * The faces of two home-screen widgets, drawn by the widget and, for the screenshots, by the app (WidgetGallery):
 *   Their voice   your person's newest voice note (tap: it plays, right there), and a button to
 *                 record one back
 *   Memories      one memory from your wall each day, the ones from this day in other years first
 */

private func hexK(_ s: String) -> Color {
    let c = RGB(s)
    return Color(.sRGB, red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255, opacity: 1)
}

private let inkK = hexK("#3a2a26")
private let mutedK = hexK("#7d6a5c")
private let terraK = hexK("#b8674f")
private let creamK = hexK("#fff4e2")
private let nightK = hexK("#1a1214")

enum KeepsakeGlyphs {
    /// a little star, for memories
    static let star = Icons.star
}

/* ---------- their voice ---------- */

/// your person's newest voice note, as the widget shows it
struct VoiceNow: Codable, Equatable {
    var id: String
    var secs: Double
    /// when they left it (ms)
    var at: Double
    /// loudness, 0–9 a bar
    var peaks: [Int]
    /// you've played it already
    var heard: Bool

    static let demo = VoiceNow(id: "voice-demo", secs: 42, at: Date().timeIntervalSince1970 * 1000 - 3 * 3600e3,
                               peaks: [2, 4, 6, 3, 7, 9, 5, 4, 6, 8, 3, 2, 5, 7, 6, 4, 3, 5, 8, 6, 4, 2, 3, 2], heard: false)
}

enum KeepsakeArt {
    /// which memory to show today: one from this day in an earlier year (the newest), or else a different one
    /// each day, taking turns (`days` are YYYY-MM-DD, in a fixed order)
    static func pick(_ days: [String], today: String) -> (index: Int, onThisDay: Bool)? {
        guard !days.isEmpty, today.count == 10 else { return nil }
        let monthDay = String(today.suffix(5))
        let same = days.indices.filter { days[$0].suffix(5) == monthDay && days[$0] < today }
        if let i = same.max(by: { days[$0] < days[$1] }) { return (i, true) }
        let number = dayNumber(today) ?? 0
        return (((number % days.count) + days.count) % days.count, false)
    }

    /// days since 1 January 1970 (the turns move on at midnight)
    private static func dayNumber(_ day: String) -> Int? {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        var c = DateComponents()
        c.year = p[0]
        c.month = p[1]
        c.day = p[2]
        c.timeZone = TimeZone(identifier: "UTC")
        guard let d = Calendar(identifier: .gregorian).date(from: c) else { return nil }
        return Int((d.timeIntervalSince1970 / 86400).rounded(.down))
    }

    /// "11 Feb 2023", or "2 years ago today"
    static func when(_ day: String, onThisDay: Bool, today: String) -> String {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return day }
        if onThisDay, let y = Int(today.prefix(4)) {
            let n = y - p[0]
            return n == 1 ? "A year ago today" : "\(n) years ago today"
        }
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return "\(p[2]) \(months[max(0, min(11, p[1] - 1))]) \(p[0])"
    }

    /// today, YYYY-MM-DD, on this phone
    static func today(_ date: Date = Date()) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }
}

private func glyphK(_ g: Glyph, _ scale: CGFloat) -> some View {
    PixelPic(image: UsArt.glyph(g)).frame(width: CGFloat(g.pixelWidth) * scale, height: CGFloat(g.pixelHeight) * scale)
}

/// your person's newest voice note, on tape: tap it and it plays, right there; or record one back
struct VoiceFace: View {
    let voice: VoiceNow?
    let name: String
    let setUp: Bool
    var medium = false
    var now = Date()
    var going = VoiceGoing()

    private var who: String { name.isEmpty ? "Your person" : name }
    private var fresh: Bool { voice?.heard == false }

    /// recording (or just finished): the widget's about yours
    private var mine: Bool { if case .none = going.recording { false } else { true } }

    var body: some View {
        ZStack {
            stripes
            if medium {
                HStack(spacing: 14) {
                    tape.frame(height: 118)
                    VStack(alignment: .leading, spacing: 5) {
                        if fresh && !mine { new }
                        words
                        Spacer(minLength: 0).frame(maxHeight: 6)
                        buttons
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 14)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        Text(!setUp ? "Voice notes" : mine ? "For \(who)" : "From \(who)").font(WidgetFont.px(12, bold: true)).foregroundStyle(inkK).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                        if fresh && !mine { new }
                    }
                    Spacer(minLength: 3)
                    tape.frame(maxWidth: .infinity)
                    Spacer(minLength: 3)
                    HStack(spacing: 6) {
                        words
                        Spacer(minLength: 0)
                        buttons
                    }
                    .frame(height: 30)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
            }
        }
    }

    @ViewBuilder private var tape: some View {
        let picture = PixelPic(image: UsArt.image(WidgetArt.cassette(mine ? [] : voice?.peaks ?? [], fresh: fresh || mine))).aspectRatio(64 / 40, contentMode: .fit)
        if let v = voice, !mine {
            Button(intent: PlayVoiceIntent(v.id)) { picture }.buttonStyle(.plain)
                .accessibilityLabel(going.playing == nil ? "Play \(who)’s voice note" : "Stop")
        } else {
            picture.accessibilityHidden(true)
        }
    }

    private var new: some View {
        Text("NEW").font(WidgetFont.px(9.5, bold: true)).foregroundStyle(creamK).padding(.horizontal, 5).padding(.vertical, 1).background(terraK)
    }

    /// the wallpaper it's lying against
    private var stripes: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(hexK("#e9d3b4")))
            var x: CGFloat = 0
            while x < size.width {
                ctx.fill(Path(CGRect(x: x, y: 0, width: 8, height: size.height)), with: .color(hexK("#e4cba8")))
                x += 16
            }
        }
    }

    private var big: CGFloat { medium ? 15 : 12.5 }
    private var little: CGFloat { medium ? 11 : 10 }

    private func line(_ t: String) -> some View {
        Text(t).font(WidgetFont.px(big, bold: true)).foregroundStyle(inkK).lineLimit(medium ? 2 : 1).minimumScaleFactor(0.7)
    }

    private func small(_ t: String) -> some View {
        Text(t).font(WidgetFont.px(little)).foregroundStyle(mutedK).lineLimit(1).minimumScaleFactor(0.7)
    }

    @ViewBuilder private var words: some View {
        VStack(alignment: .leading, spacing: 1) {
            switch going.recording {
            case .on(let from):
                if medium { line("Recording for \(who)") }
                Text(timerInterval: from...from.addingTimeInterval(VOICE_MAX_SECS), countsDown: false)
                    .font(WidgetFont.px(medium ? 13 : 15, bold: true)).monospacedDigit().foregroundStyle(terraK)
            case .full:
                line("A whole minute")
            case .sending:
                line("Sending…")
            case .sent:
                line("Sent")
                if medium { small("\(who) can play it now") }
            case .failed:
                line("Didn’t send")
                if medium { small("It’s still here. Try again?") }
            case .none:
                heard
            }
        }
    }

    /// theirs: how long it is and when they left it, or how far through it is
    @ViewBuilder private var heard: some View {
        if let v = voice {
            if let p = going.playing {
                line("Playing")
                Text(timerInterval: p, countsDown: true).font(WidgetFont.px(little)).monospacedDigit().foregroundStyle(mutedK)
            } else if going.cantPlay {
                line("Can’t reach it")
                small("Tap to try again")
            } else {
                line(medium ? "\(who) left you a voice note" : "Tap to play")
                small(medium ? "\(voiceLength(v.secs)) · \(WidgetShare.ago(v.at, now: now))" : "\(voiceLength(v.secs))")
            }
        } else {
            line(setUp ? (medium ? "No voice notes yet" : "None yet") : "Open Soultied")
            small(setUp ? "Leave the first" : (medium ? "Then theirs show up here" : ""))
        }
    }

    @ViewBuilder private var buttons: some View {
        switch going.recording {
        case .on, .full:
            HStack(spacing: 5) {
                PixelTap(medium ? "Bin" : "✕", BinVoiceIntent(), quiet: true)
                PixelTap("Send", SendVoiceIntent())
            }
        case .failed:
            HStack(spacing: 5) {
                PixelTap(medium ? "Bin" : "✕", BinVoiceIntent(), quiet: true)
                PixelTap("Again", SendVoiceIntent())
            }
        case .sending, .sent:
            EmptyView()
        case .none:
            if setUp {
                HStack(spacing: 5) {
                    if medium, let v = voice { PixelTap(going.playing == nil ? "Play" : "Stop", PlayVoiceIntent(v.id), quiet: true) }
                    if #available(iOS 18.0, *), going.here {
                        PixelTap(medium ? "Record" : "", RecordVoiceIntent(), glyph: VoiceGlyphs.mic).accessibilityLabel("Record a voice note for \(who)")
                    } else {
                        PixelTap(medium ? "Record" : "", OpenRecorderIntent(), glyph: VoiceGlyphs.mic).accessibilityLabel("Record a voice note for \(who), in Soultied")
                    }
                }
            }
        }
    }
}

/* ---------- memories ---------- */

/// one memory from your wall, as the widget shows it
struct MemoryNow: Equatable {
    var title: String
    /// when it happened, YYYY-MM-DD
    var day: String
    var text: String
    var photo: UIImage?
    var onThisDay: Bool

    static let demo = MemoryNow(title: "First date: the bookshop café", day: "2023-02-11",
                                text: "You spilled the hot chocolate and laughed so hard the owner gave us cookies.", photo: nil, onThisDay: false)
}

/// a memory: its title, when it was, a little of what you wrote, and its photo if it has one
struct MemoryFace: View {
    let memory: MemoryNow?
    let setUp: Bool
    var size: WidgetSize = .small
    var now = Date()

    var body: some View {
        if let m = memory, let photo = m.photo, size == .small {
            // a small one with a photo: the photo, with the memory over it
            ZStack(alignment: .bottomLeading) {
                Image(uiImage: photo).resizable().scaledToFill()
                LinearGradient(colors: [nightK.opacity(0), nightK.opacity(0.9)], startPoint: .top, endPoint: .bottom).frame(height: 90)
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.title).font(WidgetFont.px(13, bold: true)).foregroundStyle(creamK).lineLimit(2)
                    Text(KeepsakeArt.when(m.day, onThisDay: m.onThisDay, today: KeepsakeArt.today(now))).font(WidgetFont.px(10)).foregroundStyle(hexK("#ffd76a")).lineLimit(1)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            }
        } else {
            // pinned to the cork: its photo if it has one, and a page from your notebook
            ZStack {
                CorkBoard()
                HStack(alignment: .center, spacing: 12) {
                    if let m = memory, let photo = m.photo {
                        Image(uiImage: photo).resizable().scaledToFill()
                            .frame(width: size == .large ? 130 : 100, height: size == .large ? 130 : 100).clipped()
                            .padding(5).padding(.bottom, 10).background(Color.white)
                            .shadow(color: .black.opacity(0.3), radius: 0, x: 2, y: 2)
                            .rotationEffect(.degrees(-3))
                    }
                    words
                        .padding(.leading, 17).padding(.trailing, 7).padding(.top, 13).padding(.bottom, 5)
                        .background(NotebookPage())
                        .rotationEffect(.degrees(memory?.photo == nil ? -1.5 : 1.5))
                }
                .padding(size == .small ? 11 : 14)
            }
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                glyphK(KeepsakeGlyphs.star, 1.5)
                Text(memory?.onThisDay == true ? "On this day" : "A memory").font(WidgetFont.px(11, bold: true)).foregroundStyle(mutedK).lineLimit(1)
            }
            if let m = memory {
                Text(m.title).font(WidgetFont.px(size == .small ? 14 : 16, bold: true)).foregroundStyle(inkK)
                    .lineLimit(size == .small ? 3 : 2).minimumScaleFactor(0.85)
                Text(KeepsakeArt.when(m.day, onThisDay: m.onThisDay, today: KeepsakeArt.today(now))).font(WidgetFont.px(10)).foregroundStyle(mutedK).lineLimit(1)
                if size != .small && !m.text.isEmpty {
                    Text(m.text).font(WidgetFont.px(12)).foregroundStyle(inkK).lineLimit(size == .large ? 8 : 3)
                }
            } else {
                Spacer(minLength: 0)
                Text(setUp ? "No memories yet" : "Open Soultied").font(WidgetFont.px(14, bold: true)).foregroundStyle(inkK)
                Text(setUp ? "Keep one on your wall, and one comes back here each day." : "Then the memories you keep show up here.")
                    .font(WidgetFont.px(10)).foregroundStyle(mutedK).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// a ruled page, its holes down the side, held up with a strip of tape
private struct NotebookPage: View {
    var body: some View {
        // (drawn a little bigger than the page, for the tape and the shadow over its edges)
        Canvas { ctx, all in
            let size = CGSize(width: all.width - 12, height: all.height - 12)
            func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: Color) { ctx.fill(Path(CGRect(x: x + 6, y: y + 6, width: w, height: h)), with: .color(c)) }
            box(2, 2, size.width, size.height, nightK.opacity(0.28))
            box(0, 0, size.width, size.height, hexK("#fffaf0"))
            var y: CGFloat = 26
            while y < size.height - 3 { box(0, y, size.width, 1, hexK("#d5e0e6")); y += 13 }
            box(12, 0, 1, size.height, hexK("#e9b3a8"))
            y = 12
            while y < size.height - 6 { box(4, y, 4, 4, hexK("#b3844f")); y += 26 }
            box(size.width / 2 - 21, -5, 42, 13, hexK("#f0cf7f").opacity(0.9))
        }
        .padding(-6)
    }
}
