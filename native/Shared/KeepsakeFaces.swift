import SwiftUI
import UIKit
import AppIntents
import SoultiedCore

/*
 * The face of a home-screen widget, drawn by the widget and, for the screenshots, by the app (WidgetGallery):
 *   Their voice   your person's newest voice note (tap: it plays, right there), and a button to
 *                 record one back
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
