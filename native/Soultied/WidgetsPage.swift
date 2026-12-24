import SwiftUI
import WidgetKit
import SoultiedCore

/*
 * Showing people the widgets there are, and how to put one up: iOS won't let an app do it for you, or say in its own
 * widget list which ones go on the lock screen. A card floating up from Us, and once on Home while this phone has none.
 */

struct WidgetsCard: View {
    let place: PlaceModel
    /// which kind of screen the steps are for
    @State private var lock = true

    /// what the widgets would show in your place right now
    private var u: UsNow {
        if place.isDemo { return .demo }
        let s = WidgetShare.load()
        let n = UsNow(s, at: Date())
        return s.us == nil ? .demo : n
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Keep \(place.theirName) in view").font(.pxHeading).foregroundStyle(Color.inkSoft)
            HStack(spacing: 8) {
                Button("Lock screen") { Haptics.select(); lock = true }.buttonStyle(ChipStyle(on: lock))
                Button("Home screen") { Haptics.select(); lock = false }.buttonStyle(ChipStyle(on: !lock))
            }
            if lock { lockScreen } else { homeScreen }
            VStack(alignment: .leading, spacing: 9) {
                ForEach(Array((lock ? Self.lockSteps : Self.homeSteps).enumerated()), id: \.offset) { i, s in
                    HStack(alignment: .top, spacing: 9) {
                        Text("\(i + 1)").font(.px(13, 700)).foregroundStyle(Color.cream).frame(width: 22, height: 22).background(Color.terracotta)
                        Text(s).font(.pxSmall).foregroundStyle(Color.inkSoft).fixedSize(horizontal: false, vertical: true).padding(.top, 2)
                    }
                }
            }
        }
        .pxCard()
    }

    static let lockSteps = [
        "Lock your phone, then press and hold on the lock screen.",
        "Tap Customize, then Lock Screen, then the space under the clock.",
        "Pick Soultied, and tap the ones you want.",
    ]
    static let homeSteps = [
        "Press and hold an empty spot on your home screen.",
        "Tap Edit, then Add Widget, and find Soultied.",
        "Swipe through them, and tap Add Widget on the one you like. To change the quick replies, press and hold it, then Edit Widget.",
    ]

    private var theirDoodle: String { place.notes.first { $0.kind == .doodle && $0.by == place.them && !$0.gone }?.doodle ?? Doodle.demo }

    /// a pretend lock screen, with the real widgets on it
    private var lockScreen: some View {
        VStack(spacing: 6) {
            Text(place.now.formatted(.dateTime.weekday(.wide).day().month(.wide))).font(.system(size: 13, weight: .semibold))
            Text(clock(place.now)).font(.system(size: 50, weight: .semibold, design: .rounded))
            HStack(alignment: .center, spacing: 10) {
                disc { FireRound(u: u) }
                disc { CountdownRound(u: u) }
                disc { ApartRound(u: u, date: place.now) }
                disc { DoodleInk(px: theirDoodle).padding(8) }
            }
            HStack(alignment: .center, spacing: 14) {
                SaidRow(u: u).frame(width: 148, height: 72)
                TripRow(u: u).frame(width: 148, height: 72)
            }
            .padding(.top, 6)
        }
        .foregroundStyle(.white)
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity)
        .background(LinearGradient(colors: [Color(hex: "#3b4f86"), Color(hex: "#8f6aa0"), Color(hex: "#d9967f")], startPoint: .top, endPoint: .bottom))
        .overlay(Rectangle().strokeBorder(Color.ink, lineWidth: PX))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A lock screen with Soultied’s widgets under the clock: the streak, the countdown, their time, their doodle and their last message")
    }

    private var homeScreen: some View {
        HStack(spacing: 12) {
            tile { SaidFace(u: u, replies: ["haha", "miss you"]) }
            tile { FireFace(u: u) }
        }
        // (only a picture of them: the buttons work once it's on your home screen)
        .allowsHitTesting(false)
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(LinearGradient(colors: [Color(hex: "#3b4f86"), Color(hex: "#d9967f")], startPoint: .top, endPoint: .bottom))
        .overlay(Rectangle().strokeBorder(Color.ink, lineWidth: PX))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A home screen with two of Soultied’s widgets: their last message and the fire")
    }

    /// "9:41", the way the lock screen writes it
    private func clock(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current)?.contains("a") == true ? "h:mm" : "H:mm"
        return f.string(from: d)
    }

    private func disc<V: View>(@ViewBuilder _ face: () -> V) -> some View {
        face().frame(width: 66, height: 66).background(Circle().fill(.white.opacity(0.18)))
    }

    private func tile<V: View>(@ViewBuilder _ face: () -> V) -> some View {
        face().frame(width: 140, height: 140).clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// on Home, while this phone has none of the widgets: what they're for, and how to add one (gone for good once it's
/// been looked at or waved away)
struct WidgetHintCard: View {
    let place: PlaceModel
    @AppStorage("soultied_widget_hint_done") private var done = false
    @State private var none = false

    var body: some View {
        Group {
            if place.partnerHere, !done, none || place.isDemo && Launch.args.contains("-widgetHint") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 12) {
                        GlyphView(glyph: ChatArt.bubble, scale: 3)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Put \(place.theirName) on your lock screen").font(.pxBodyBold).foregroundStyle(Color.inkSoft)
                            Text("What they last said, their doodles, or the days until you meet, right under the clock.")
                                .font(.pxSmall).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    HStack(spacing: 8) {
                        Button("Show me how") {
                            done = true
                            FloatingCard.shared.show { WidgetsCard(place: place) }
                        }
                        .buttonStyle(.px(.terracotta, small: true))
                        Button("No thanks") { done = true }.buttonStyle(.px(.paper, small: true))
                    }
                }
                .pxCard()
            }
        }
        .onAppear {
            guard !done, !place.isDemo else { return }
            WidgetCenter.shared.getCurrentConfigurations { r in
                let empty = ((try? r.get()) ?? []).isEmpty
                DispatchQueue.main.async { none = empty }
            }
        }
    }
}
