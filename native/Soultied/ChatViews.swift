import SwiftUI
import UIKit
import SoultiedCore

/*
 * Texting each other (SoultiedCore's Chat.swift): a small speech-bubble button between your two names on Home, with
 * what they last said over it until you've read it, and the conversation itself as a page that slides up. Their
 * phone gets a notification with the words (functions/push.js); their widgets show the last thing you said.
 */

enum ChatArt {
    /// a speech bubble with three dots, tail to the bottom left
    static let bubble = Glyph([
        "..kkkkkkkk..",
        ".kpppppppPk.",
        "kpppppppppPk",
        "kpprpprppPPk",
        "kpprpprpprPk",
        "kpppppppppPk",
        ".kppppppPPk.",
        "..kppkkkkk..",
        "..kpk.......",
        "..kk........",
    ], ["k": "#3a2a26", "p": "#fffaf0", "P": "#e3d3b3", "r": "#b8674f"])
}

/* ---------- on Home ---------- */

/// between your two names: tap to talk (a red count while there's something you haven't read)
struct ChatButton: View {
    let place: PlaceModel
    var open: () -> Void

    var body: some View {
        let n = place.chatUnread.count
        Button {
            Haptics.tap()
            open()
        } label: {
            GlyphView(glyph: ChatArt.bubble, scale: 2.5)
                .nudge(n > 0, every: 4, angle: 6)
                .frame(width: 50)
                .frame(maxHeight: .infinity)
                .pxBox()
                .overlay(alignment: .topTrailing) {
                    if n > 0 {
                        Text(n > 9 ? "9+" : "\(n)")
                            .font(.px(12, 700)).foregroundStyle(Color.cream)
                            .padding(.horizontal, 5).padding(.vertical, 1)
                            .background(Color.thread)
                            .offset(x: 4, y: -6)
                    }
                }
        }
        .buttonStyle(.press)
        .accessibilityLabel(n > 0 ? "Chat. \(n) new from \(place.theirName)" : "Chat with \(place.theirName)")
    }
}

/// what they just said, as a bubble rising over their side of the couch until you've read it
struct SaidBubble: View {
    let place: PlaceModel
    let left: Bool
    var open: () -> Void

    var body: some View {
        if let m = place.chatUnread.last {
            Button {
                Haptics.tap()
                open()
            } label: {
                Text(m.text)
                    .font(.px(14, 600))
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .pxBox()
                    .overlay(alignment: left ? .bottomLeading : .bottomTrailing) {
                        // the tail, down towards their name
                        BubbleTail().frame(width: 12, height: 9).offset(x: left ? 18 : -18, y: 7)
                    }
            }
            .buttonStyle(.press)
            .frame(maxWidth: 230, alignment: left ? .leading : .trailing)
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, alignment: left ? .leading : .trailing)
            .transition(.scale(scale: 0.7, anchor: left ? .bottomLeading : .bottomTrailing).combined(with: .opacity))
            .id(m.id)
            .accessibilityLabel("\(place.theirName) says: \(m.text). Open the chat.")
        }
    }
}

private struct BubbleTail: View {
    var body: some View {
        Canvas { ctx, size in
            let p = size.width / 4
            for (y, w) in [(0, 4), (1, 3), (2, 2)] {
                ctx.fill(Path(CGRect(x: 0, y: CGFloat(y) * p, width: CGFloat(w) * p, height: p)), with: .color(Color.ink))
                if w > 2 { ctx.fill(Path(CGRect(x: p, y: CGFloat(y) * p, width: CGFloat(w - 2) * p, height: p)), with: .color(Color.paper)) }
            }
        }
        .allowsHitTesting(false)
    }
}

/* ---------- the conversation ---------- */

struct ChatView: View {
    let place: PlaceModel
    @State private var text = ""
    @State private var loading = false
    @FocusState private var typing: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase

    var body: some View {
        VStack(spacing: 0) {
            header
            if place.partnerHere || !place.chat.isEmpty { messages } else { alone }
            if place.partnerHere { composer }
        }
        .background(Color.paper)
        .onAppear { place.markChatSeen() }
        .onChange(of: place.chat.last?.id) { _, _ in if phase == .active { place.markChatSeen() } }
        .onChange(of: phase) { _, p in if p == .active { place.markChatSeen() } }
    }

    /// your person, whether they're here, and what time it is for them
    private var header: some View {
        HStack(spacing: 10) {
            if let l = place.theirLook { HeadView(look: l, size: 38) }
            VStack(alignment: .leading, spacing: 1) {
                Text(place.theirName).font(.px(18, 700)).foregroundStyle(Color.inkSoft).lineLimit(1)
                Text(status).font(.pxTiny).foregroundStyle(Color.muted).lineLimit(1)
            }
            Spacer(minLength: 0)
            Button("Done") { dismiss() }.buttonStyle(.px(.paper, small: true))
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 10)
        .overlay(alignment: .bottom) { Rectangle().fill(Color.paper2).frame(height: PX) }
    }

    private var status: String {
        guard place.partnerHere else { return "Hasn’t moved in yet" }
        let seat = place.hostId == place.me ? place.seats.right : place.seats.left
        let clock = TheirClock(zone: place.whereTheirs?.tz ?? "", mine: TimeZone.current.identifier, at: place.now)
        let time = clock.map { "\($0.text) there" }
        if seat.status == .online { return ["Here now", time].compactMap { $0 }.joined(separator: " · ") }
        return time.map { clock?.asleep == true ? "\($0), so they may be asleep" : $0 } ?? "They’ll see it when they’re back"
    }

    private var alone: some View {
        VStack(spacing: 12) {
            GlyphView(glyph: ChatArt.bubble, scale: 6)
            Text("Once \(place.theirName) moves in, you can text each other here.").font(.pxBody).foregroundStyle(Color.muted).multilineTextAlignment(.center)
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var messages: some View {
        ScrollViewReader { scroller in
            ScrollView {
                LazyVStack(spacing: 0) {
                    if place.chat.isEmpty {
                        VStack(spacing: 10) {
                            GlyphView(glyph: ChatArt.bubble, scale: 6)
                            Text("Say anything. It goes to \(place.theirName)’s phone, and to their home screen and lock screen if they’ve added the widget.")
                                .font(.pxSmall).foregroundStyle(Color.muted).multilineTextAlignment(.center)
                        }
                        .padding(.vertical, 40).padding(.horizontal, 24)
                    } else if place.chatMore {
                        Button(loading ? "Looking…" : "Earlier messages") {
                            guard !loading else { return }
                            loading = true
                            let top = place.chat.first?.id
                            Task { @MainActor in
                                await place.earlierChat()
                                loading = false
                                if let top { scroller.scrollTo(top, anchor: .top) }
                            }
                        }
                        .font(.px(13, 600)).foregroundStyle(Color.muted).padding(.vertical, 10)
                    }
                    ForEach(Array(place.chat.enumerated()), id: \.element.id) { i, m in
                        row(m, i > 0 ? place.chat[i - 1] : nil, i + 1 < place.chat.count ? place.chat[i + 1] : nil)
                            .id(m.id)
                    }
                    Color.clear.frame(height: 6).id("end")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: place.chat.last?.id) { _, _ in withAnimation(.easeOut(duration: 0.2)) { scroller.scrollTo("end", anchor: .bottom) } }
            .onChange(of: typing) { _, on in
                if on { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { withAnimation(.easeOut(duration: 0.2)) { scroller.scrollTo("end", anchor: .bottom) } } }
            }
        }
    }

    /// one message; the day over the first of each day, and the time under the last of a run
    private func row(_ m: ChatMessage, _ before: ChatMessage?, _ after: ChatMessage?) -> some View {
        let mine = m.by == place.me
        let at = Date(timeIntervalSince1970: m.at / 1000)
        let newDay = before.map { !Calendar.current.isDate(Date(timeIntervalSince1970: $0.at / 1000), inSameDayAs: at) } ?? true
        let ends = after.map { $0.by != m.by || $0.at - m.at > 10 * 60_000 } ?? true
        return VStack(spacing: 3) {
            if newDay {
                Text(day(at)).font(.px(12, 700)).foregroundStyle(Color.muted).padding(.top, 14).padding(.bottom, 6)
            }
            HStack(alignment: .bottom, spacing: 0) {
                if mine { Spacer(minLength: 54) }
                Text(m.text)
                    .font(.px(16))
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background {
                        ZStack {
                            NotchedFrame(notch: PX).fill(mine ? Color.terracotta.opacity(0.55) : Color.paperShade).padding(-PX)
                            Rectangle().fill(mine ? Color(hex: "#fbe3d3") : Color.paperHi)
                        }
                    }
                    .padding(PX)
                    .contextMenu {
                        Button { UIPasteboard.general.string = m.text } label: { Label("Copy", systemImage: "doc.on.doc") }
                        if mine { Button(role: .destructive) { place.unsay(m) } label: { Label("Take it back", systemImage: "arrow.uturn.backward") } }
                    }
                if !mine { Spacer(minLength: 54) }
            }
            if ends {
                Text(at.formatted(date: .omitted, time: .shortened) + (m.id == place.chatSeenId && after?.by != place.me ? " · Seen" : ""))
                    .font(.pxTiny).foregroundStyle(Color.muted)
                    .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
                    .padding(.horizontal, 6)
                    .padding(.bottom, 6)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(mine ? "You" : place.theirName): \(m.text)")
    }

    private func day(_ d: Date) -> String {
        if Calendar.current.isDateInToday(d) { return "Today" }
        if Calendar.current.isDateInYesterday(d) { return "Yesterday" }
        return d.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            PixelField(placeholder: "Message \(place.theirName)", text: $text, limit: Chat.max, lines: 2)
                .focused($typing)
            Button("Send") {
                if place.say(text) {
                    text = ""
                    Haptics.tap()
                    Chiptune.shared.game(.plop)
                }
            }
            .buttonStyle(.px(.terracotta, small: true))
            .disabled(Chat.clean(text).isEmpty)
            .padding(.bottom, 3)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.paper2)
    }
}
