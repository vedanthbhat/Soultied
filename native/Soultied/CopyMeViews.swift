import SwiftUI
import SoultiedCore

/*
 * Copy Me on the iPhone (the rules are SoultiedCore's CopyMe.swift): one chain of hugs, kisses and boops between
 * you. On your turn, copy it from the start, then add one; you see each other's taps as they happen, big in the
 * middle, with a buzz for each. Best on FaceTime, saying them out loud.
 */

struct CopyMeGameView: View {
    let place: PlaceModel
    var body: some View {
        LiveHost(place: place, kind: .copyme, rules: CopyMe()) { session, now in CopyMeBoard(place: place, session: session, now: now) }
    }
}

private struct CopyMeBoard: View {
    let place: PlaceModel
    let session: LiveSession<CopyMe>
    let now: Double
    /// the last tap played here (so each one buzzes once), and when it arrived
    @State private var seen = 0
    @State private var popAt: Double = 0

    private var me: Side { place.mySeat }

    var body: some View {
        let s = session.state
        let partner = place.theirName
        let live = session.stage(now: now) == .play && s?.phase == "play"
        let mine = live && s?.turn == me
        LiveFrame(place: place, session: session, title: "Copy Me",
                  points: ["Copy the whole chain from the start, then add one beat.", "Watch your person’s taps: that’s how you learn it.", "Slip, or take too long, and it’s over. How long can you go?"],
                  playing: status(s, partner), now: now,
                  outcome: { r in outcome(r, s, partner) },
                  coop: { side in note(side, s) }) {
            HStack(spacing: 14) {
                ForEach(Array(TOUCHES.prefix(4)), id: \.id) { t in GlyphView(glyph: t.glyph, scale: 6) }
            }
            .padding(.vertical, 24)
        } content: {
            VStack(spacing: 14) {
                stageView(s, partner)
                timer(s)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                    ForEach(Array(CopyMe.beats.enumerated()), id: \.offset) { i, k in
                        let t = touchDef(k)
                        Button {
                            guard mine, let s else { return }
                            Haptics.touch(k)
                            session.act(.init(beat: i, pos: s.pos, len: s.chain.count))
                        } label: {
                            VStack(spacing: 6) {
                                GlyphView(glyph: t.glyph, scale: 5).frame(height: 34)
                                Text(t.label).font(.px(13, 600)).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.px(.paper))
                        .disabled(!mine)
                        .opacity(mine ? 1 : 0.5)
                        .accessibilityLabel(t.label)
                    }
                }
            }
            .padding(.top, 4)
        }
        .onChange(of: s?.last?.n ?? 0) { _, n in
            guard n > seen, let tap = s?.last else { return }
            seen = n
            popAt = now
            // your person's taps buzz here too (yours already did)
            if tap.by != me { Haptics.touch(CopyMe.beats[tap.beat]) }
            if !tap.ok { Haptics.soft() }
        }
    }

    /// the middle: the last beat, big, and how long the chain is
    private func stageView(_ s: CopyMe.State?, _ partner: String) -> some View {
        let tap = s?.last
        let age = (now - popAt) / 1000
        let pop = 1 + 0.25 * max(0, 1 - age / 0.25)
        return VStack(spacing: 8) {
            HStack {
                Text("CHAIN").font(.px(11, 700)).kerning(1.4).foregroundStyle(Color.butter)
                Text("\(s?.chain.count ?? 0)").font(.px(20, 700)).foregroundStyle(Color.paper).contentTransition(.numericText())
                Spacer()
                if let s, s.phase == "play" {
                    Text(s.adding ? "adding one" : "beat \(s.pos + 1) of \(s.chain.count)")
                        .font(.px(12, 600)).foregroundStyle(Color.paper.opacity(0.75))
                }
            }
            ZStack {
                if let tap, age < 1.6 || !(s?.phase == "play") {
                    VStack(spacing: 6) {
                        GlyphView(glyph: touchDef(CopyMe.beats[tap.beat]).glyph, scale: 12)
                            .scaleEffect(pop)
                        Text(tap.by == me ? "You" : partner).font(.px(14, 700))
                            .foregroundStyle(tap.ok ? Color.paper : Color(hex: "#f08a7a"))
                    }
                    .transition(.opacity)
                } else {
                    Text(s?.turn == me ? "Your turn" : "\(partner)’s turn")
                        .font(.px(22, 700)).foregroundStyle(Color.paper.opacity(0.55))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 170)
            .background(Color(hex: "#3a2b25"))
            .overlay(Rectangle().strokeBorder(Color(hex: "#1b1411"), lineWidth: 4))
        }
    }

    /// how long you've got for the next tap
    private func timer(_ s: CopyMe.State?) -> some View {
        let left = s.map { max(0, session.local($0.dueAt) - now) } ?? 0
        return GeometryReader { g in
            ZStack(alignment: .leading) {
                Color.paper.opacity(0.15)
                (left < 3000 ? Color(hex: "#e07a5f") : Color(hex: "#ffd76a"))
                    .frame(width: g.size.width * min(1, left / CopyMe.tapMs))
            }
        }
        .frame(height: 10)
        .opacity(s?.phase == "play" ? 1 : 0)
    }

    private func status(_ s: CopyMe.State?, _ partner: String) -> Text {
        guard let s else { return say(("Copy Me. ", true), ("Take turns copying the chain, then adding a beat.", false)) }
        if s.turn == me {
            if s.chain.isEmpty { return say(("You start. ", true), ("Tap any beat to begin the chain.", false)) }
            return s.adding ? say(("Copied it! ", true), ("Now add a beat of your own.", false)) : say(("Your turn: ", true), ("copy the chain, beat \(s.pos + 1) of \(s.chain.count).", false))
        }
        return s.adding ? say((partner, true), (" is adding a beat. Watch.", false)) : say((partner, true), (" is copying: beat \(s.pos + 1) of \(s.chain.count).", false))
    }

    private func outcome(_ r: LiveResult, _ s: CopyMe.State?, _ partner: String) -> Text {
        guard let s else { return say(("Well played.", true)) }
        let who = s.turn == me ? "You" : partner
        let slipped: String
        switch s.how {
        case "slip": slipped = s.want >= 0 ? " \(who) slipped on beat \(s.pos + 1): it was \(touchDef(CopyMe.beats[s.want]).one)." : ""
        case "time": slipped = " \(who) ran out of time."
        default: slipped = ""
        }
        return say(("A chain of \(s.length)!", true), (slipped, false))
    }

    private func note(_ side: Side, _ s: CopyMe.State?) -> String {
        guard let s, s.phase == "play" else { return "" }
        if s.turn != side { return "watching" }
        return s.adding ? "adding one" : "copying"
    }
}
