import SwiftUI
import SoultiedCore

/*
 * Guess Which on the iPhone (the rules are SoultiedCore's GuessWhich.swift): twelve cards, your photos from the
 * wall (or little pixel people, until you have twelve), the same on both screens. Pick yours in secret, then take
 * turns: ask a yes-or-no question (out loud on FaceTime, or typed), tap the cards it rules out to flip them down, and
 * guess when you know.
 */

struct GuessWhichGameView: View {
    let place: PlaceModel
    var body: some View {
        let photos = place.photos.filter { !$0.gone }.map(\.id)
        LiveHost(place: place, kind: .guesswho, rules: GuessWhich(photos: photos)) { session, now in
            GuessWhichBoard(place: place, session: session, now: now)
        }
    }
}

private struct GuessWhichBoard: View {
    let place: PlaceModel
    let session: LiveSession<GuessWhich>
    let now: Double
    @State private var question = ""
    @State private var guessing = false
    /// the ready-made questions you've used this round
    @State private var used: [String] = []
    @FocusState private var typing: Bool

    private var me: Side { place.mySeat }

    var body: some View {
        let s = session.state
        let partner = place.theirName
        LiveFrame(place: place, session: session, title: "Guess Which",
                  points: ["Pick one card in secret. Your person picks one too.", "Take turns asking yes-or-no questions, and flip down the cards it rules out.", "Guess theirs first. First to two rounds; best on FaceTime."],
                  playing: status(s, partner), now: now, scrolls: true) {
            if let s {
                VStack(spacing: 12) {
                    score(s, partner)
                    panel(s, partner)
                    grid(s)
                    if s.picked(me) { mine(s) }
                }
            }
        }
        .onChange(of: s?.round ?? 0) { _, _ in used = [] }
    }

    /* ---------- the parts ---------- */

    private func score(_ s: GuessWhich.State, _ partner: String) -> some View {
        HStack {
            Text("Round \(s.round)").font(.px(13, 700)).foregroundStyle(Color.butter)
            Spacer()
            Text("You \(s.score[me] ?? 0) – \(s.score[me.other] ?? 0) \(partner)").font(.px(14, 700)).foregroundStyle(Color.paper)
        }
    }

    /// what to do now: ask, answer, guess, or the round's result
    @ViewBuilder
    private func panel(_ s: GuessWhich.State, _ partner: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            switch s.phase {
            case "pick":
                Text(s.picked(me) ? "Waiting for \(partner) to pick theirs…" : "Pick your secret card: tap one. \(partner) won’t see which.")
                    .font(.pxBody)
            case "answer":
                if s.turn == me {
                    Text(s.q.isEmpty ? "Waiting for \(partner)’s answer…" : "You asked: “\(s.q)” Waiting for \(partner)…").font(.pxBody)
                } else {
                    Text(s.q.isEmpty ? "\(partner) asked you out loud." : "\(partner) asks: “\(s.q)”").font(.px(17, 700))
                    Text("About your card (below). Answer honestly!").font(.pxSmall).foregroundStyle(Color.muted)
                    HStack(spacing: 10) {
                        Button("Yes") { answer(true) }.buttonStyle(.px(.sage, small: true, wide: true))
                        Button("No") { answer(false) }.buttonStyle(.px(.terracotta, small: true, wide: true))
                    }
                    .evenRow()
                }
            case "ask":
                if s.turn == me { asking(s, partner) } else {
                    if s.asked {
                        Text("You said \(s.ans == "yes" ? "yes" : "no"). \(partner) is flipping cards down…").font(.pxBody)
                    } else {
                        Text("\(partner)’s turn to ask.").font(.pxBody)
                    }
                    if let g = s.guess, g.by != me, !g.right { Text("\(partner) guessed wrong. Phew!").font(.pxSmall).foregroundStyle(Color.muted) }
                }
            case "round", "over":
                Text(s.guess?.by == me ? "You found it!" : "\(partner) found yours!").font(.px(20, 700))
                HStack(spacing: 12) {
                    reveal(s, side: me, label: "Yours")
                    reveal(s, side: me.other, label: "\(partner)’s")
                }
                if s.phase == "round" {
                    Button("Next round") {
                        Haptics.tap()
                        session.act(.next)
                    }
                    .buttonStyle(.px(.sage, small: true, wide: true))
                }
            default:
                EmptyView()
            }
        }
        .foregroundStyle(Color.inkSoft)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .pxBox(.paper)
    }

    @ViewBuilder
    private func asking(_ s: GuessWhich.State, _ partner: String) -> some View {
        if guessing {
            Text("Tap the card you think is \(partner)’s.").font(.px(17, 700))
            Button("Not yet") {
                Haptics.tap()
                guessing = false
            }
            .buttonStyle(.px(.paper, small: true))
        } else if !s.asked {
            Text("Your turn: ask a yes-or-no question.").font(.px(17, 700))
            HStack(spacing: 8) {
                TextField("Is it at the beach?", text: $question)
                    .font(.pxBody)
                    .focused($typing)
                    .submitLabel(.send)
                    .onSubmit { ask() }
                    .padding(8)
                    .pxInset()
                Button("Ask") { ask() }.buttonStyle(.px(.terracotta, small: true))
            }
            // something to ask, when you can't think of anything
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(ideas(s), id: \.self) { q in
                        Button(q) {
                            used.append(q)
                            question = q
                            ask()
                        }
                        .buttonStyle(.px(.paper, small: true))
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
            HStack(spacing: 10) {
                Button("Asked out loud") {
                    question = ""
                    ask()
                }
                .buttonStyle(.px(.paper, small: true, wide: true))
                Button("Guess") {
                    Haptics.tap()
                    guessing = true
                }
                .buttonStyle(.px(.sage, small: true, wide: true))
            }
            .evenRow()
        } else {
            Text("\(partner) said \(s.ans == "yes" ? "YES" : "NO").").font(.px(20, 700))
            Text("Tap the cards that rules out to flip them down. Then pass, or guess.").font(.pxSmall).foregroundStyle(Color.muted)
            HStack(spacing: 10) {
                Button("Done, over to \(partner)") {
                    Haptics.tap()
                    session.act(.done)
                }
                .buttonStyle(.px(.paper, small: true, wide: true))
                Button("Guess") {
                    Haptics.tap()
                    guessing = true
                }
                .buttonStyle(.px(.sage, small: true, wide: true))
            }
            .evenRow()
        }
        if let g = s.guess, g.by == me, !g.right, !s.asked { Text("Not that one: it’s flipped down for you.").font(.pxSmall).foregroundStyle(Color.muted) }
    }

    private func ideas(_ s: GuessWhich.State) -> [String] {
        let all = s.faces
            ? ["Do they wear glasses?", "Is their hair covered?", "Do they have long hair?", "Is their hair dark?", "Do they have a beard?", "Is their hair up?", "Are they wearing something green?", "Are they wearing something purple?", "Do they look like a morning person?", "Would they steal your fries?"]
            : ["Are we both in it?", "Is it outdoors?", "Is it dark out?", "Is there food in it?", "Is there water in it?", "Is one of us pulling a face?", "Was it this year?", "Is it a selfie?", "Is there an animal in it?", "Is it just me in it?", "Are we dressed up?"]
        // (in a different order each round)
        let k = (s.round * 3) % all.count
        return (Array(all[k...]) + Array(all[..<k])).filter { !used.contains($0) }
    }

    private func grid(_ s: GuessWhich.State) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(0..<GuessWhich.cardCount, id: \.self) { i in
                let down = s.isDown(me, i)
                Button {
                    tap(s, i)
                } label: {
                    card(s, i, down: down, chosen: s.secret[me] == i)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(label(s, i) + (down ? ", flipped down" : ""))
            }
        }
    }

    private func card(_ s: GuessWhich.State, _ i: Int, down: Bool, chosen: Bool) -> some View {
        ZStack(alignment: .bottom) {
            if down {
                ZStack {
                    Color(hex: "#5a3f2c")
                    GlyphView(glyph: GameArt.heart, scale: 3).opacity(0.5)
                }
            } else if s.faces {
                let f = GuessWhich.face(s, i)
                VStack(spacing: 2) {
                    BustView(look: f.look, size: 66).padding(.top, 6)
                    Text(f.name).font(.px(13, 700)).foregroundStyle(Color.inkSoft).lineLimit(1)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.paper)
            } else {
                photo(s.cards[safe: i])
            }
        }
        .aspectRatio(s.faces ? 0.72 : 0.68, contentMode: .fit)
        .clipped()
        .overlay(Rectangle().strokeBorder(chosen && s.phase == "pick" ? Color.butter : guessing && !down ? Color(hex: "#e07a5f") : Color.ink, lineWidth: chosen || guessing ? 3 : 2))
        .opacity(down ? 0.8 : 1)
        .animation(.easeOut(duration: 0.15), value: down)
    }

    @ViewBuilder
    private func photo(_ id: String?) -> some View {
        if let id, let p = place.photos.first(where: { $0.id == id }) {
            Color.paper2.overlay { DataImage(url: p.thumb) }.clipped()
        } else {
            Color.paper2
        }
    }

    private func mine(_ s: GuessWhich.State) -> some View {
        HStack(spacing: 10) {
            card(s, s.secret[me] ?? 0, down: false, chosen: false).frame(width: 68)
            VStack(alignment: .leading, spacing: 2) {
                Text("YOUR CARD").font(.px(11, 700)).kerning(1.2).foregroundStyle(Color.butter)
                Text("Only you can see this. \(place.theirName) is trying to find it.").font(.pxSmall).foregroundStyle(Color.paper.opacity(0.8))
            }
            Spacer(minLength: 0)
        }
    }

    private func reveal(_ s: GuessWhich.State, side: Side, label: String) -> some View {
        VStack(spacing: 4) {
            card(s, s.secret[side] ?? 0, down: false, chosen: false).frame(width: 70)
            Text(label).font(.pxSmall)
        }
    }

    /* ---------- doing things ---------- */

    private func tap(_ s: GuessWhich.State, _ i: Int) {
        switch s.phase {
        case "pick":
            guard !s.picked(me) else { return }
            Haptics.success()
            session.act(.pick(i))
        case "ask", "answer":
            if guessing, s.phase == "ask", s.turn == me {
                guessing = false
                Haptics.tap()
                session.act(.guess(i))
            } else {
                Haptics.soft()
                session.act(.flip(i))
            }
        default:
            break
        }
    }

    private func ask() {
        typing = false
        Haptics.tap()
        session.act(.ask(question))
        question = ""
    }

    private func answer(_ yes: Bool) {
        Haptics.tap()
        session.act(.answer(yes))
    }

    private func label(_ s: GuessWhich.State, _ i: Int) -> String {
        if s.faces { return GuessWhich.face(s, i).name }
        let cap = s.cards[safe: i].flatMap { id in place.photos.first { $0.id == id }?.caption } ?? ""
        return cap.isEmpty ? "Photo \(i + 1)" : cap
    }

    private func status(_ s: GuessWhich.State?, _ partner: String) -> Text {
        guard let s else { return say(("Guess Which. ", true), ("Find their secret card first.", false)) }
        switch s.phase {
        case "pick": return say(("Round \(s.round). ", true), (s.picked(me) ? "Waiting for \(partner) to pick." : "Pick your secret card.", false))
        case "ask": return s.turn == me ? say(("Your turn. ", true), ("\(s.left(me)) cards still up.", false)) : say((partner, true), ("’s turn.", false))
        case "answer": return s.turn == me ? say(("Waiting for ", false), (partner, true), (" to answer.", false)) : say(("Answer ", false), (partner, true), ("’s question.", false))
        default: return say(("Round \(s.round) done.", true))
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
