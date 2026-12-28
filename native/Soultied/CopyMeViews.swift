import SwiftUI
import SoultiedCore

/*
 * Copy Me on the iPhone (the rules are SoultiedCore's CopyMe.swift, the theatre GameStages' CopyStage): one chain of hugs,
 * kisses and boops between you. On your turn, copy it from the start, then add one; the two of you act each beat out on
 * the stage as it's tapped, with a buzz and a note of its own. Best on FaceTime, saying them out loud.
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

    private final class Memory {
        let brush = StageBrush(CopyStage())
        /// the last tap played here (so each one buzzes and sounds once), and when it arrived
        var seen = 0
        var popAt = -1e9
        var slip = 0.0
    }
    @State private var memory = Memory()

    private var me: Side { place.mySeat }
    static let heart = Glyph([".kk.kk.", "khhkhhk", "khwhhhk", "khhhhhk", ".khhhk.", "..khk..", "...k..."], ["k": "#3a0f1a", "h": "#ff5f7a", "w": "#ffd0da"])
    static let gone = Glyph([".kk.kk.", "k..k..k", "k.....k", "k.....k", ".k...k.", "..k.k..", "...k..."], ["k": "#a8748c"])

    var body: some View {
        let s = session.state
        let partner = place.theirName
        let live = session.stage(now: now) == .play && s?.phase == "play"
        let mine = live && s?.turn == me
        let left = s.map { max(0, session.local($0.dueAt) - now) } ?? 0
        LiveFrame(place: place, session: session, title: "Copy Me",
                  points: ["Copy the whole chain from the start, then add one beat.", "Watch and listen to your person’s taps: that’s how you learn it.", "Two spare hearts between you. How long can you go?"],
                  playing: status(s, partner), now: now,
                  outcome: { r in outcome(r, s, partner) },
                  coop: { side in note(side, s) },
                  fullBleed: true, heat: min(1, Double(s?.chain.count ?? 0) / 14), encore: 900) {
            StageScreen(picture: { rows, top in picture(s, rows, top) }) {
                VStack(spacing: 8) {
                    // (under the lights, which are the chain)
                    HStack(spacing: 10) {
                        Text("\(s?.chain.count ?? 0)").font(.px(26, 700)).monospacedDigit().foregroundStyle(Color.paperHi)
                        Text((s?.chain.count ?? 0) == 1 ? "beat" : "beats").font(.px(13, 600)).foregroundStyle(Color.paperHi.opacity(0.8))
                        HStack(spacing: 4) {
                            ForEach(0..<CopyMe.spares, id: \.self) { i in GlyphView(glyph: (s?.lives ?? 0) > i ? Self.heart : Self.gone, scale: 2) }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(s?.lives ?? 0) spare hearts")
                    }
                    .padding(.horizontal, 12).padding(.vertical, 3)
                    .background(Color.black.opacity(0.5))
                }
                .padding(.top, 52)
            } bottom: {
                VStack(spacing: 10) {
                    StageWords(words: status(s, partner))
                    TimeBar(left: left / CopyMe.tapMs(s?.chain.count ?? 0), short: left < 2500).opacity(s?.phase == "play" ? 1 : 0)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(Array(CopyMe.beats.enumerated()), id: \.offset) { i, k in button(i, k, s, mine) }
                    }
                }
                .opacity(s?.phase == "over" ? 0 : 1)
            }
        }
        .onChange(of: s?.last?.n ?? 0) { _, n in
            if n < memory.seen { memory.seen = 0 }
            guard n > memory.seen, let tap = s?.last else { return }
            memory.seen = n
            memory.popAt = now
            // your person's taps buzz here too (yours already did)
            if tap.by != me { Haptics.touch(CopyMe.beats[tap.beat]) }
            Chiptune.shared.game(tap.ok ? .note(tap.beat) : .nope)
            if !tap.ok { Haptics.soft() }
        }
    }

    private func button(_ i: Int, _ k: TouchKind, _ s: CopyMe.State?, _ mine: Bool) -> some View {
        let t = touchDef(k), c = CopyStage.colors[i], age = now - memory.popAt
        // it lights up as it's done, whoever's doing it
        let on = s?.last?.beat == i && age < 350
        return Button {
            guard mine, let s else { return }
            Haptics.touch(k)
            session.act(.init(beat: i, pos: s.pos, len: s.chain.count))
        } label: {
            VStack(spacing: 5) {
                GlyphView(glyph: t.glyph, scale: 3).frame(width: 42, height: 32).background(Color.paperHi)
                Text(t.label).font(.px(13, 700)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(Color(hex: "#2a1a24"))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            // (shapes, not colours: on an iPhone a colour touching the safe area runs on down to the edge of the screen)
            .background(Rectangle().fill(Color(red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255)))
            .overlay(Rectangle().fill(Color.white.opacity(on ? 0.6 : 0)))
            .overlay(alignment: .top) { Color.white.opacity(0.35).frame(height: 4).padding(3) }
            .overlay(alignment: .bottom) { Color.black.opacity(0.22).frame(height: 5).padding(3) }
            .overlay(Rectangle().strokeBorder(Color(hex: "#1b1411"), lineWidth: 3))
            .scaleEffect(on ? 1.06 : 1)
        }
        .buttonStyle(.plain)
        .disabled(!mine)
        .opacity(mine || on ? 1 : 0.55)
        .accessibilityLabel(t.label)
    }

    private func picture(_ s: CopyMe.State?, _ rows: Int, _ top: Int) -> CGImage? {
        var l = CopyStage.Look()
        if let s {
            l.length = s.chain.count
            l.done = s.pos
            l.turn = s.turn == me ? 1 : -1
            if let tap = s.last {
                l.beat = tap.beat
                l.by = tap.by == me ? 1 : -1
                l.ok = tap.ok
                l.age = (now - memory.popAt) / 1000
                // (just copied: the light stays on the one who did it a moment)
                if l.age < 0.6 { l.turn = l.by; if tap.added { l.done = s.chain.count } }
            }
        }
        let looks = place.stageLooks
        return memory.brush.image(now, rows) { $0.paint(l, me: looks.me, them: looks.them, H: rows, top: top, clock: now / 1000) }
    }

    private func status(_ s: CopyMe.State?, _ partner: String) -> Text {
        guard let s else { return say(("Copy Me. ", true), ("Take turns copying the chain, then adding a beat.", false)) }
        let mine = s.turn == me
        if s.slipAt > 0, session.hostTime(now) - s.slipAt < 1800 {
            return say((mine ? "Oops! A spare heart saved you. " : "\(partner) slipped! A spare heart saved you both. ", true), (mine ? "Try that beat again." : "", false))
        }
        if mine {
            if s.chain.isEmpty { return say(("You start. ", true), ("Tap any beat to begin the chain.", false)) }
            return s.adding ? say(("Copied it! ", true), ("Now add a beat of your own.", false)) : say(("Your turn: ", true), ("beat \(s.pos + 1) of \(s.chain.count).", false))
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
