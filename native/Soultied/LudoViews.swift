import SwiftUI
import SoultiedCore

/*
 * Ludo on the iPhone (the website's src/components/games/LudoGame.tsx; the rules are in SoultiedCore's
 * Ludo.swift): the board with your yard in the bottom-left, a die to roll, and your tokens to tap. A move
 * walks round the board a square at a time, on whichever of your phones is looking.
 *
 * Since 2.3 the board's a little town and the tokens are the two of you (LudoTown.swift, LudoTownArt.swift). When
 * there's only one of you that can go, they go by themselves.
 */

extension GameArt {
    static let pawnRows = ["..ddd..", ".dLBBd.", ".dBBBd.", "..dBd..", ".dBBBd.", "dBBBBBd", "ddddddd"]
    static func pawn(_ s: Side) -> Glyph {
        s == .a ? Glyph(pawnRows, ["B": "#e07a5f", "L": "#f6c3a8", "d": "#7a3022"]) : Glyph(pawnRows, ["B": "#4fb896", "L": "#c9f2e4", "d": "#1f5a4a"])
    }
    static let die = Glyph(["kkkkkkk", "kwwwwwk", "kwkwkwk", "kwwwwwk", "kwkwkwk", "kwwwwwk", "kkkkkkk"], ["k": "#3a2a26", "w": "#fbf3e2"])
}

enum LudoLook {
    static func yard(_ s: Side) -> Color { Color(hex: s == .a ? "#e9a58d" : "#8fd3bd") }
    static func path(_ s: Side) -> Color { Color(hex: s == .a ? "#f2c4b2" : "#bfe8da") }
    static func body(_ s: Side) -> Color { Color(hex: s == .a ? "#e07a5f" : "#4fb896") }
    static func dark(_ s: Side) -> Color { Color(hex: s == .a ? "#7a3022" : "#1f5a4a") }
    static let star = Glyph(["...y...", "..yyy..", "yyyyyyy", ".yyyyy.", ".yy.yy."], ["y": "#d9a441"])
    static let heart = Glyph([".hh.hh.", "hHHhHHh", "hHHHHHh", ".hHHHh.", "..hHh..", "...h..."], ["h": "#8f3b2a", "H": "#e07a5f"])
    static let tree = Glyph(["..ggg..", ".gGGGg.", "gGGgGGg", ".gGGGg.", "..gtg..", "...t..."], ["g": "#4e6a3c", "G": "#9ab46e", "t": "#6b4a2f"])
}

/// paint a glyph straight onto a canvas, `px` points a pixel, its top-left at (x, y)
private func paint(_ ctx: GraphicsContext, _ g: Glyph, _ x: CGFloat, _ y: CGFloat, _ px: CGFloat, opacity: Double = 1) {
    for (j, row) in g.rows.enumerated() {
        for (i, ch) in row.enumerated() {
            guard let c = g.pal[ch] else { continue }
            ctx.fill(Path(CGRect(x: x + CGFloat(i) * px, y: y + CGFloat(j) * px, width: px + 0.3, height: px + 0.3)),
                     with: .color(Color(.sRGB, red: Double(c.r) / 255, green: Double(c.g) / 255, blue: Double(c.b) / 255, opacity: opacity)))
        }
    }
}

/// a die showing `n`, in pixels
struct LudoDie: View {
    let n: Int?
    var size: CGFloat = 64
    var glow = false
    private static let pips: [Int: [Int]] = [1: [4], 2: [0, 8], 3: [0, 4, 8], 4: [0, 2, 6, 8], 5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8]]
    var body: some View {
        let on = n.flatMap { Self.pips[$0] } ?? []
        let pad = size * 0.16, dot = (size - pad * 2) / 3
        ZStack(alignment: .topLeading) {
            Rectangle().fill(Color(hex: "#fbf3e2"))
            Rectangle().fill(Color(hex: "#d9c6a1")).frame(height: size / 12).frame(maxHeight: .infinity, alignment: .bottom)
            ForEach(on, id: \.self) { i in
                Rectangle().fill(Color.ink).frame(width: dot * 0.62, height: dot * 0.62)
                    .offset(x: pad + CGFloat(i % 3) * dot + dot * 0.19, y: pad + CGFloat(i / 3) * dot + dot * 0.19)
            }
        }
        .frame(width: size, height: size)
        .overlay(Rectangle().strokeBorder(Color.ink, lineWidth: 3))
        .shadow(color: glow ? Color.butter.opacity(0.85) : .clear, radius: glow ? 12 : 0)
        .accessibilityHidden(true)
    }
}

struct LudoGameView: View {
    let place: PlaceModel
    /// where each of you is drawn: the match's, except while one walks round the town
    @State private var shown: [Side: [Int]] = [:]
    @State private var face: Int?
    /// your roll, on its way
    @State private var rolling = false
    /// their roll, landing
    @State private var shaking = false
    @State private var heard = ""
    @State private var walker: Task<Void, Never>?
    /// who's walking, and what's just happened to them (a card over the town, for a moment)
    @State private var walking: String?
    @State private var news: LudoNews?
    @State private var painter = PlatformArt.Painter()

    var body: some View {
        let m = place.games[.ludo]
        let me = place.mySeat
        let st = m.map { Ludo.State($0.state) } ?? Ludo.State(count: 2, town: true)
        let myTurn = m?.status == .playing && m?.turn == me
        let choices = myTurn && st.phase == "move" && Ludo.obvious(st, me) == nil && walking == nil ? Ludo.movable(st, me, st.dice ?? 1) : []
        GameFrame(place: place, kind: .ludo, match: m, marker: { GameArt.pawn($0) }, status: status(m, st)) {
            VStack(spacing: 14) {
                GeometryReader { g in board(st, choices: choices, side: g.size.width) }
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 460)
                    .frame(maxWidth: .infinity)
                    .overlay { if let news { LudoNewsCard(news: news, partner: place.theirName) { withAnimation(.easeOut(duration: 0.15)) { self.news = nil } }.transition(.scale(scale: 0.85).combined(with: .opacity)) } }
                    .overlay { if myTurn, st.phase == "meet", walking == nil { meet(m, st).transition(.scale(scale: 0.85).combined(with: .opacity)) } }
                HStack(spacing: 16) {
                    dieButton(m, canRoll: myTurn && st.phase == "roll" && walking == nil)
                    if m != nil { homes(st) }
                }
            }
        } actions: {
            if m == nil || m?.status == .over {
                VStack(spacing: 10) {
                    Button(m == nil ? "Quick game · two each" : "Quick game again") { start(m, 2) }.buttonStyle(.px(.sage, wide: true))
                    Button(m == nil ? "Full game · four each" : "Full game again") { start(m, 4) }.buttonStyle(.px(.paper, wide: true))
                }
            }
        }
        .onAppear { sync(m, force: true) }
        .onChange(of: m.map { "\($0.id):\($0.seq)" }) { _, _ in sync(place.games[.ludo]) }
        .onDisappear { walker?.cancel() }
    }

    private func start(_ m: Match?, _ count: Int) {
        Haptics.tap()
        place.saveGame(Play.newLudo(m.map { $0.status == .over ? $0.startedBy.other : place.mySeat } ?? place.mySeat, wins: m?.wins, count: count, town: true))
    }

    private func status(_ m: Match?, _ st: Ludo.State) -> Text {
        let me = place.mySeat, partner = place.theirName
        guard let m else { return say(("Get everyone from your home to the one in the middle. ", false), ("Land on \(partner) and you choose: kiss, or kick.", true)) }
        if m.status == .over {
            if m.winner == me.rawValue { return say(("Everyone’s home. You win! ", true), ("\(partner) will see it next time they look.", false)) }
            return say(("\(partner) got everyone home", true), (" and wins this one.", false))
        }
        if m.turn == me {
            if st.phase == "meet" { return say(("You’ve bumped into \(partner). ", true), ("Kiss, or kick?", false)) }
            if st.phase == "move" {
                if Ludo.obvious(st, me) != nil { return say(("You rolled a \(st.dice ?? 0). ", true), ("Off you go…", false)) }
                return say(("You rolled a \(st.dice ?? 0). ", false), ("Tap who should go.", true), (st.dice == 6 ? " A six means you roll again after." : "", false))
            }
            let before = m.updatedBy == me.other && m.seq > 0 ? "\(partner) \(m.last). " : m.updatedBy == me && m.seq > 0 && st.moved != nil ? "Roll again! " : ""
            return say((before, false), ("Your turn.", true), (" Roll the die.", false))
        }
        if m.updatedBy == me && m.seq > 0 { return say(("You \(yours(m.last)). Now it’s ", false), ("\(partner)’s turn", true), (".", false)) }
        if m.seq > 0 && st.phase == "move" { return say((partner, true), (" rolled a \(st.dice ?? 0).", false)) }
        if m.seq > 0 && st.phase == "meet" { return say((partner, true), (" has bumped into you. Will it be a kiss, or a kick?", false)) }
        return say((partner, true), (" is taking their turn.", false))
    }

    /// what they'd read as "gave you a kiss", as you'd say it
    private func yours(_ s: String) -> String { s.replacingOccurrences(of: "gave you", with: "gave \(place.theirName)").replacingOccurrences(of: "kicked you", with: "kicked \(place.theirName)").replacingOccurrences(of: "one of yours", with: "one of theirs") }

    /// how many are home, on each side
    private func homes(_ st: Ludo.State) -> some View {
        let me = place.mySeat
        return VStack(alignment: .leading, spacing: 6) {
            ForEach([me, me.other], id: \.self) { s in
                HStack(spacing: 6) {
                    Text(s == me ? "You" : place.theirName).font(.px(14, 700)).foregroundStyle(Color.paper).lineLimit(1).frame(width: 64, alignment: .leading)
                    ForEach(0..<st.count, id: \.self) { i in
                        GlyphView(glyph: Self.door, scale: 2.2).opacity(i < Ludo.homeCount(st, s) ? 1 : 0.28)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(s == me ? "You" : place.theirName): \(Ludo.homeCount(st, s)) of \(st.count) home")
            }
        }
    }

    private static let door = Glyph(["...kk...", "..krrk..", ".krrrrk.", "krrrrrrk", "kwwwwwwk", "kwwyywwk", "kwwyywwk", "kkkkkkkk"], ["k": "#2c1c20", "r": "#e0565c", "w": "#fff4e0", "y": "#ffcf5a"])

    /// face to face: a kiss, or a kick
    private func meet(_ m: Match?, _ st: Ludo.State) -> some View {
        let partner = place.theirName
        return VStack(spacing: 12) {
            Text("You’ve bumped into \(partner)!").font(.px(22, 700)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center)
            HStack(spacing: 2) {
                if let a = place.seatLook(place.mySeat) { HeadView(look: a, size: 58) }
                GlyphView(glyph: LudoLook.heart, scale: 3)
                if let b = place.seatLook(place.mySeat.other) { HeadView(look: b, size: 58) }
            }
            HStack(spacing: 10) {
                Button { decide(m, kiss: true) } label: { choice("Kiss", "You go \(Ludo.kissYou) on,\nthey go \(Ludo.kissThem) on") }.buttonStyle(.px(.terracotta, wide: true))
                Button { decide(m, kiss: false) } label: { choice("Kick", "They go home,\nyou roll again") }.buttonStyle(.px(.paper, wide: true))
            }
            .evenRow()
        }
        .padding(16)
        .pxBox(.paper, shadow: true)
        .padding(.horizontal, 12)
    }

    private func choice(_ a: String, _ b: String) -> some View {
        VStack(spacing: 2) {
            Text(a).font(.px(19, 700))
            Text(b).font(.px(12, 600)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func decide(_ m: Match?, kiss: Bool) {
        guard let m, let next = Play.ludoDecide(m, place.mySeat, kiss: kiss) else { return }
        Haptics.success()
        place.saveGame(next)
    }

    /* ---------- following the match ---------- */

    private func sync(_ m: Match?, force: Bool = false) {
        guard let m else {
            shown = Ludo.State(count: 2, town: true).tokens
            face = nil
            return
        }
        let key = "\(m.id):\(m.seq)"
        guard force || key != heard else { return }
        let first = force || heard.split(separator: ":").first.map(String.init) != m.id
        heard = key
        walker?.cancel()
        shaking = false
        walking = nil
        let st = Ludo.State(m.state), me = place.mySeat
        // what only one of you can do does itself (once the die's been seen)
        func byItself() {
            guard m.status == .playing, m.turn == me, let t = Ludo.obvious(st, me) else { return }
            walker = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 700_000_000)
                guard !Task.isCancelled, let now = place.games[.ludo], "\(now.id):\(now.seq)" == key, let next = Play.ludoMove(now, me, token: t) else { return }
                place.saveGame(next)
            }
        }
        if first || (st.moved == nil && st.event == nil) {
            shown = st.tokens
            if !first, let d = st.dice, m.updatedBy != me { shake(to: d) } else { face = st.dice; byItself() }
            return
        }
        face = st.dice
        let by = m.updatedBy, mine = by == me
        // a kick: back home with them
        guard let mv = st.moved else {
            walker = Task { @MainActor in
                tell(st, by: by)
                for (i, f) in [392.0, 330, 262].enumerated() { Chiptune.shared.tone(f, 0.12, Double(i) * 0.08, .square, 0.04) }
                if !mine { Haptics.soft() }
                withAnimation(.easeIn(duration: 0.35)) { shown = st.tokens }
            }
            return
        }
        // a move: they walk there a step at a time, then whatever was there happens to them
        var start = shown.isEmpty ? st.tokens : shown
        start[mv.seat]?[mv.token] = mv.from
        shown = start
        let steps = Ludo.walk(mv.from, st.via ?? mv.to)
        walking = "\(mv.seat.rawValue)\(mv.token)"
        walker = Task { @MainActor in
            for (i, p) in steps.enumerated() {
                try? await Task.sleep(nanoseconds: 150_000_000)
                if Task.isCancelled { return }
                withAnimation(.easeOut(duration: 0.13)) { shown[mv.seat]?[mv.token] = p }
                Chiptune.shared.tone((mine ? 620 : 520) + Double(i) * 18, 0.05, 0, .triangle, 0.04)
            }
            try? await Task.sleep(nanoseconds: 200_000_000)
            if Task.isCancelled { return }
            if st.event != nil {
                tell(st, by: by)
                try? await Task.sleep(nanoseconds: 650_000_000)
                if Task.isCancelled { return }
            }
            withAnimation(.easeInOut(duration: st.event == "train" ? 0.9 : 0.45)) { shown = st.tokens }
            if mv.to == Ludo.home { for (i, f) in [659.0, 784, 988].enumerated() { Chiptune.shared.tone(f, 0.14, Double(i) * 0.09, .triangle, 0.05) } }
            try? await Task.sleep(nanoseconds: 350_000_000)
            if Task.isCancelled { return }
            withAnimation(.easeOut(duration: 0.2)) { walking = nil }
        }
    }

    /// what's just happened, on a card (and how it sounds)
    private func tell(_ st: Ludo.State, by: Side) {
        guard let e = st.event else { return }
        let n = LudoNews(id: heard, event: e, mine: by == place.mySeat)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.65)) { news = n }
        switch e {
        case "train": Chiptune.shared.game(.rise); Chiptune.shared.game(.bell)
        case "puddle": Chiptune.shared.game(.splash)
        case "kiss": Chiptune.shared.game(.star); Haptics.success()
        case "kick": Chiptune.shared.game(.stomp)
        default: Chiptune.shared.game(.chime)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (e.hasPrefix("post") ? 4.5 : 2.4)) { if news?.id == n.id { withAnimation(.easeOut(duration: 0.2)) { news = nil } } }
    }

    /// their roll: a little shake of the die first
    private func shake(to n: Int) {
        shaking = true
        walker = Task { @MainActor in
            for i in 0..<6 {
                face = 1 + (i * 7 + n) % 6
                try? await Task.sleep(nanoseconds: 70_000_000)
                if Task.isCancelled { return }
            }
            shaking = false
            face = n
            Chiptune.shared.tone(880, 0.05, 0, .square, 0.03)
        }
    }

    private func roll(_ m: Match) {
        guard !rolling else { return }
        let n = Ludo.rollD6 { Double.random(in: 0..<1) }
        rolling = true
        news = nil
        Haptics.tap()
        Task { @MainActor in
            for i in 0..<7 {
                face = 1 + (i * 5 + n) % 6
                try? await Task.sleep(nanoseconds: 75_000_000)
            }
            rolling = false
            face = n
            Chiptune.shared.tone(880, 0.05, 0, .square, 0.03)
            Haptics.select()
            guard let now = place.games[.ludo], let next = Play.ludoRoll(now, place.mySeat, dice: n) else { return }
            place.saveGame(next)
        }
    }

    private func dieButton(_ m: Match?, canRoll: Bool) -> some View {
        Button {
            if let m, canRoll { roll(m) }
        } label: {
            VStack(spacing: 6) {
                LudoDie(n: face, size: 68, glow: canRoll && !rolling)
                    .rotationEffect(.degrees(rolling || shaking ? Double((face ?? 1) * 9 - 30) : 0))
                    .offset(y: rolling || shaking ? CGFloat((face ?? 1) % 3) * -7 : 0)
                Text(canRoll ? (rolling ? "Rolling…" : "Roll") : " ").font(.px(15, 700)).foregroundStyle(Color.paper)
            }
        }
        .buttonStyle(.plain)
        .disabled(!canRoll || rolling)
        .accessibilityLabel(canRoll ? "Roll the die" : face.map { "The die shows \($0)" } ?? "The die")
    }

    /* ---------- the town ---------- */

    private func board(_ st: Ludo.State, choices: [Int], side: CGFloat) -> some View {
        let me = place.mySeat, cell = side / 15
        return ZStack(alignment: .topLeading) {
            TimelineView(.animation(minimumInterval: 1.0 / 8)) { ctx in
                let clock = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 600)
                if let i = Pixels.image(LudoTownArt.paint(me: me, clock: clock)) { Image(decorative: i, scale: 1).resizable().interpolation(.none).frame(width: side, height: side) }
            }
            .accessibilityHidden(true)
            ForEach(placed(st), id: \.id) { t in
                let pick = t.seat == me && choices.contains(t.token), going = walking == t.id
                let size = cell * (t.pos == Ludo.home ? 1.5 : 2.0 * t.k)
                Button {
                    guard pick, let m = place.games[.ludo], let next = Play.ludoMove(m, me, token: t.token) else { return }
                    Haptics.tap()
                    place.saveGame(next)
                } label: {
                    person(t.seat, walking: going)
                        .frame(width: size, height: size * 34 / 30)
                        .overlay(alignment: .top) { if pick { GlyphView(glyph: Self.arrow, scale: cell / 9).offset(y: -cell * 0.55).beat(every: 0.7, amount: 0.25) } }
                        .shadow(color: pick ? Color(hex: "#fff4b0") : .clear, radius: pick ? 6 : 0)
                        .frame(width: max(size, cell * 1.6), height: max(size * 34 / 30, cell * 1.6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!pick)
                // (their feet are on the square)
                .position(x: t.c * cell, y: t.r * cell - size * 0.3)
                .zIndex(Double(t.r) + (pick ? 30 : going ? 20 : 2))
                .accessibilityLabel("\(t.seat == me ? "Yours" : "\(place.theirName)’s"), number \(t.token + 1)\(t.pos == -1 ? ", at home" : t.pos == Ludo.home ? ", there" : "")\(pick ? ": this one goes" : "")")
            }
        }
        .frame(width: side, height: side)
        .overlay(Rectangle().strokeBorder(Color(hex: "#2c1c20"), lineWidth: 4).padding(-4))
    }

    private static let arrow = Glyph(["kkkkkkk", "kyyyyyk", ".kyyyk.", "..kyk..", "...k..."], ["k": "#2c1c20", "y": "#ffe060"])

    @ViewBuilder
    private func person(_ s: Side, walking: Bool) -> some View {
        let look = place.seatLook(s) ?? (s == .a ? Wardrobe.defaultA : Wardrobe.defaultB)
        TimelineView(.animation(minimumInterval: 1.0 / 10, paused: !walking)) { ctx in
            let clock = walking ? ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 600) : 1
            if let i = Pixels.image(LudoTownArt.person(look, s, painter: painter, walking: walking, clock: clock)) { Image(decorative: i, scale: 1).resizable().interpolation(.none) }
        }
    }

    private struct Placed {
        var id: String
        var seat: Side
        var token: Int
        var pos: Int
        var r: CGFloat
        var c: CGFloat
        var k: CGFloat
    }

    /// everyone where they're drawn, their feet at (r, c); the ones sharing a square stand side by side, a little smaller
    private func placed(_ st: Ludo.State) -> [Placed] {
        let tokens = shown.isEmpty ? st.tokens : shown, me = place.mySeat
        var all: [Placed] = []
        for s in [Side.a, .b] {
            let group = tokens[s] ?? []
            for (i, pos) in group.enumerated() {
                var r: Double, c: Double
                if pos == -1 {
                    // (waiting on the grass outside their house)
                    r = (s == me ? 9 : 0) + 4.9 + (i % 2 == 0 ? 0 : 0.25)
                    c = (s == me ? 0 : 9) + (group.count == 2 ? 1.7 + 2.6 * Double(i) : 1.05 + 1.3 * Double(i))
                } else if pos == Ludo.home {
                    // (on the step of the house in the middle)
                    r = 9.0 + (s == me ? 0.15 : -0.1)
                    c = 7.5 + (s == me ? -0.4 : 0.4) + (Double(i) - 1.5) * 0.5
                } else {
                    let sp = Ludo.spot(s, i, pos)
                    (r, c) = me == .a ? (sp.r, sp.c) : (15 - sp.r, 15 - sp.c)
                    r += 0.2
                }
                all.append(Placed(id: "\(s.rawValue)\(i)", seat: s, token: i, pos: pos, r: r, c: c, k: 1))
            }
        }
        var groups: [String: [Int]] = [:]
        for (i, t) in all.enumerated() where t.pos != -1 && t.pos != Ludo.home { groups["\(Int(t.r * 4)):\(Int(t.c * 4))", default: []].append(i) }
        for (_, g) in groups where g.count > 1 {
            for (n, i) in g.enumerated() {
                all[i].k = 0.8
                all[i].c += (Double(n) - Double(g.count - 1) / 2) * 0.62
            }
        }
        return all
    }
}

/* ---------- what's just happened ---------- */

struct LudoNews: Equatable {
    let id: String
    /// "train", "puddle", "post:3", "kiss", "kick"
    let event: String
    let mine: Bool
}

private struct LudoNewsCard: View {
    let news: LudoNews
    let partner: String
    let close: () -> Void

    private static let letter = Glyph(["kkkkkkkkkkk", "kwkwwwwwkwk", "kwwkwwwkwwk", "kwwwkrkwwwk", "kwwwrrrwwwk", "kwwwwrwwwwk", "kwwwwwwwwwk", "kkkkkkkkkkk"], ["k": "#3a2a26", "w": "#fff8ea", "r": "#d83c48"])
    private static let train = Glyph([".kkkkkkkkkk.", "krrrrrrrrrrk", "kryyrkkryyrk", "krrrrrrrrrrk", "krwwwwwwwwrk", "krrrrrrrrrrk", ".kkkkkkkkkk.", "..kk....kk.."], ["k": "#2c1c20", "r": "#e85c50", "y": "#fff0a8", "w": "#ffffff"])
    private static let splash = Glyph(["..b...b..", ".b..b..b.", "b.b...b.b", "..bbbbb..", ".bbwbbbb.", "bbbbbbwbb", ".bbbbbbb."], ["b": "#5cb0e0", "w": "#e0f8ff"])
    private static let boot = Glyph(["..kkkk..", "..kbbk..", "..kbbk..", "..kbbkkk", "..kbbbbk", "..kbbbbk", "..kkkkkk"], ["k": "#2c1c20", "b": "#a8643c"])

    var body: some View {
        let l: Ludo.Letter? = news.event.hasPrefix("post:") ? Int(news.event.dropFirst(5)).flatMap { Ludo.letters.indices.contains($0) ? Ludo.letters[$0] : nil } : nil
        VStack(spacing: 8) {
            GlyphView(glyph: l != nil ? Self.letter : news.event == "train" ? Self.train : news.event == "puddle" ? Self.splash : news.event == "kiss" ? LudoLook.heart : Self.boot, scale: 4.5)
            Text(l?.title ?? title).font(.px(23, 700)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center)
            Text(l.map { (news.mine ? $0.words : $0.theirs).replacingOccurrences(of: "{p}", with: partner) } ?? words).font(.px(15, 600)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if let l { Text(what(l)).font(.px(14, 700)).foregroundStyle(l.you < 0 ? Color(hex: "#a8432f") : Color(hex: "#5c7a34")) }
            if l != nil && !news.mine { Text("\(partner)’s letter").font(.pxTiny).foregroundStyle(Color.muted) }
        }
        .padding(18)
        .frame(maxWidth: 290)
        .pxBox(.paper, shadow: true)
        .onTapGesture { close() }
        .accessibilityAddTraits(.isButton)
    }

    private var title: String {
        switch news.event {
        case "train": return "All aboard!"
        case "puddle": return "Splash!"
        case "kiss": return "Mwah."
        default: return "Off home with you!"
        }
    }

    private var words: String {
        switch news.event {
        case "train": return news.mine ? "Next stop, thirteen steps on." : "\(partner)’s caught the train."
        case "puddle": return news.mine ? "Two steps back. Wet socks." : "\(partner)’s got wet socks. Two steps back."
        case "kiss": return news.mine ? "You go ten on, \(partner) goes five." : "\(partner) kissed you: you go five on, they go ten."
        default: return news.mine ? "\(partner)’s back home, and it’s your roll." : "\(partner) kicked you all the way home. Remember this."
        }
    }

    private func what(_ l: Ludo.Letter) -> String {
        if l.again { return "Roll again" }
        let a = "\(abs(l.you)) \(abs(l.you) == 1 ? "step" : "steps") \(l.you < 0 ? "back" : "on")"
        return l.them > 0 ? "Both of you: \(a)" : a
    }
}
