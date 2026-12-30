import SwiftUI
import SoultiedCore

/*
 * The new escape rooms on screen (SoultiedCore's Quest.swift has how they work, QuestArt how they look). The room fills
 * the phone and you walk about in it: tap something and you go over and look. Below are your pockets; what you're
 * holding you can use on something, put together with something else, or send across. What you've looked at closely
 * goes in your notebook, and one tap shows it to your person, so nobody has to describe anything (unless you want to:
 * it's more fun on a call).
 */

/// one of them, being played on this phone
@Observable
final class QuestRun: LockSounds {
    let place: PlaceModel
    let quest: Quest
    /// whose half this is (your own; both, in the demo room, or if you're playing on one phone)
    var side: Side
    private(set) var st: QuestState

    /// where you are in the scene, where you're going, and what you'll do when you're there
    var x: Double
    var to: Double
    var left = false
    @ObservationIgnored private var then: QuestThing?
    @ObservationIgnored private var tick: Double = 0
    /// what you've picked out of your pockets
    var holding: String?
    /// what's being said, and what's being looked at
    var said: String?
    var clue: QuestClue?
    var lock: QuestLock?
    /// what's just come your way (from the room, or from them)
    var got: [QuestItem] = []
    var notebook = false
    /// a hint, and how many you've had
    var hint: String?

    /// your person, when they're in here now: where they are, and when we last heard
    var theirX: Double = 88
    var theirTo: Double = 88
    @ObservationIgnored var heardAt: Double = -1
    @ObservationIgnored private var chan: LiveChannel?
    @ObservationIgnored private var saidAt: Double = 0
    /// something they've done, to say so for a moment
    var news: String?
    @ObservationIgnored private var newsAt: Double = 0

    init(place: PlaceModel, quest: Quest) {
        self.place = place
        self.quest = quest
        side = place.mySeat
        st = place.quests[quest.id] ?? QuestState(run: "none", startedAt: 0)
        let from: Double = quest.id == .train ? 52 : 90
        x = from
        to = from
        let opens = quest.opens[place.mySeat] ?? ""
        said = opens.replacingOccurrences(of: "{them}", with: place.theirName)
        #if DEBUG
        if let f = Launch.questFlags { for k in f.split(separator: ",") { st.flags[String(k)] = 1 } }
        #endif
    }

    func sound(_ s: EscapeSound) { Chiptune.shared.play(s) }
    var them: String { place.theirName }
    var theyreHere: Bool { place.isDemo || Values.nowMs() - heardAt < 14_000 }
    var pockets: [QuestItem] { st.carried(by: side, in: quest) }
    var notes: [QuestClue] { st.notebook(side, in: quest) }
    /// (in the demo room there's nobody else: you go back and forth)
    var alone: Bool { place.isDemo || !place.partnerHere }

    func words(_ s: String) -> String { s.replacingOccurrences(of: "{them}", with: alone ? "The other one" : them) }

    /* ---------- the two of you ---------- */

    func start() {
        guard !place.isDemo else { return }
        chan = place.liveChannel("quest")
        chan?.subscribe { [weak self] d in
            guard let self, d.str("by") != self.place.me, d.str("quest") == self.quest.id.rawValue else { return }
            if d.str("t") == "bye" { self.heardAt = -1; return }
            if self.heardAt < 0 { self.tell("\(self.them)’s here"); self.here() }
            self.heardAt = Values.nowMs()
            if let x = d.num("x") { self.theirTo = x }
        }
        here()
    }

    func stop() {
        chan?.send(["t": "bye", "by": place.me, "quest": quest.id.rawValue, "at": Values.nowMs()])
        chan?.close()
        chan = nil
    }

    private func here() {
        saidAt = Values.nowMs()
        chan?.send(["t": "at", "by": place.me, "quest": quest.id.rawValue, "x": to, "at": saidAt])
    }

    /// sixty times a second or so: walk, and say you're still here now and then
    func pulse() {
        let now = Values.nowMs(), dt = min(0.1, (now - tick) / 1000)
        tick = now
        if x != to { x = x < to ? min(to, x + 62 * dt) : max(to, x - 62 * dt); if x == to { arrive() } }
        if theirX != theirTo { theirX = theirX < theirTo ? min(theirTo, theirX + 62 * dt) : max(theirTo, theirX - 62 * dt) }
        if now - saidAt > 5000 { here() }
        if news != nil, now - newsAt > 3400 { news = nil }
    }

    /// what's changed with the place: something they did
    func heard(_ next: QuestState?) {
        guard let next, next != st else { return }
        let was = st
        st = st.run == "none" || next.run != st.run ? next : st.merged(with: next)
        guard was.run == st.run, st.lastBy == side.other.rawValue else { return }
        let sent = pockets.filter { i in was.items[i.id] != side.rawValue }
        let shown = quest.clues.filter { st.has("shown:\($0.id)") && !was.has("shown:\($0.id)") && !was.has("seen:\(side.rawValue):\($0.id)") }
        if let i = sent.first { got = sent; tell("\(them) sent you: \(i.name.lowercased())"); sound(.open); Haptics.success() }
        else if let c = shown.first { tell("\(them) showed you: \(c.clue.title.lowercased())"); sound(.tick); Haptics.soft() }
        else if let l = st.last, l != was.last { tell("\(them): \(words(l))"); Haptics.soft() }
    }

    private func tell(_ s: String) {
        news = s
        newsAt = Values.nowMs()
    }

    private func keep(_ next: QuestState) {
        let done = next.done && !st.done
        st = next
        place.saveQuest(quest.id, next)
        if done { sound(.win); Haptics.success() }
    }

    /* ---------- what you do ---------- */

    /// a tap on the scene (scene pixels, the height above the floor)
    func tapped(_ px: Double, up: Double) {
        guard !st.done else { return }
        hint = nil
        // (the smallest thing under your finger, with a bit of room round it)
        let hit = quest.things.filter { $0.side == side && abs(px - $0.x) <= $0.w / 2 + 4 && up >= $0.low - 5 && up <= $0.high + 5 }
            .min { ($0.w * ($0.high - $0.low), abs(px - $0.x)) < ($1.w * ($1.high - $1.low), abs(px - $1.x)) }
        go(hit.map(\.x) ?? px, hit)
    }

    private func go(_ px: Double, _ t: QuestThing?) {
        said = nil
        then = t
        to = max(10, min(118, px))
        left = to < x
        Haptics.tap()
        here()
        if abs(to - x) < 1 { x = to; arrive() }
    }

    private func arrive() {
        guard let t = then else { return }
        then = nil
        let o = QuestRules.tap(quest, st, side, t, holding: holding, now: Values.nowMs())
        take(o)
        if o.changed, holding.map({ st.items[$0] == "used" }) ?? false { holding = nil }
        if holding != nil, !o.changed, o.lock == nil, o.clue == nil { sound(.wrong) }
        clue = o.clue
        lock = o.lock
    }

    private func take(_ o: QuestOutcome) {
        said = words(o.say)
        got = o.got
        if !o.got.isEmpty { sound(.open); Haptics.success() }
        if o.changed { keep(o.state) }
    }

    func guess(_ l: QuestLock, _ g: String) -> Bool {
        guard l.puzzle.isRight(g) else { return false }
        sound(.open)
        Haptics.success()
        withAnimation(.easeOut(duration: 0.2)) { lock = nil }
        take(QuestRules.solve(quest, st, side, l, now: Values.nowMs()))
        return true
    }

    /// something in your pockets: hold it, or put it with what you're holding
    func pick(_ i: QuestItem) {
        Haptics.select()
        got = []
        if holding == i.id { holding = nil; said = nil; return }
        if let h = holding {
            if let o = QuestRules.pair(quest, st, side, h, i.id) { holding = nil; take(o); return }
        }
        holding = i.id
        said = i.line
    }

    func send() {
        guard let h = holding, let n = QuestRules.send(st, side, h), let i = quest.item(h) else { return }
        holding = nil
        sound(.tick)
        Haptics.success()
        Chiptune.shared.game(.whoosh)
        said = alone ? "\(i.name): sent across." : "\(i.name): sent to \(them)."
        keep(n)
    }

    func show(_ c: QuestClue) {
        guard let n = QuestRules.show(st, side, c.id, now: Values.nowMs()) else { return }
        Haptics.success()
        sound(.tick)
        keep(n)
    }

    func swap() {
        side = side.other
        holding = nil; said = nil; clue = nil; lock = nil; got = []; hint = nil
        (x, theirX) = (theirX, x)
        (to, theirTo) = (x, theirX)
    }

    func nudge() {
        guard let h = QuestRules.hint(quest, st) else { return }
        let n = min(st.hints[h.until] ?? 0, h.lines.count - 1)
        hint = h.lines[n]
        var s = st
        s.hints[h.until] = min(h.lines.count, n + 1)
        said = nil
        Haptics.soft()
        keep(s)
    }

    /// they're not in here: a line in your chat to say there's something waiting (only when you tap it)
    func leaveWord() {
        let what = quest.clues.last { st.has("shown:\($0.id)") }.map { "Have a look at “\($0.clue.title)”" } ?? "Your turn"
        _ = place.say("\(what), in \(quest.title). I’ve got us a bit further.")
        said = "Left \(them) a note in your chat."
        Haptics.success()
    }
}

/* ---------- the room ---------- */

struct QuestView: View {
    let place: PlaceModel
    @State private var run: QuestRun
    let leave: () -> Void
    @State private var clock = 0.0

    init(place: PlaceModel, quest: Quest, leave: @escaping () -> Void) {
        self.place = place
        _run = State(initialValue: QuestRun(place: place, quest: quest))
        self.leave = leave
    }

    var body: some View {
        GeometryReader { g in
            let full = CGSize(width: g.size.width, height: g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom)
            let k = full.width / CGFloat(QuestArt.width), H = Int((full.height / k).rounded(.up))
            ZStack(alignment: .top) {
                scene(H).frame(width: full.width, height: CGFloat(H) * k)
                    .contentShape(Rectangle())
                    .gesture(SpatialTapGesture().onEnded { t in
                        run.tapped(Double(t.location.x / k), up: Double(QuestArt.floor(H)) - Double(t.location.y / k))
                    })
                    .offset(y: -g.safeAreaInsets.top)
                VStack(spacing: 8) {
                    bar
                    if let n = run.news { Text(n).font(.px(14, 700)).foregroundStyle(Color.cream).padding(.horizontal, 14).padding(.vertical, 7).background(Capsule().fill(Color(hex: "#a8432f"))).transition(.move(edge: .top).combined(with: .opacity)) }
                    Spacer(minLength: 0)
                    if run.st.done { ending } else { words; pockets }
                }
                .padding(.horizontal, 12)
                .padding(.top, 6)
                .padding(.bottom, 8)
                .animation(.easeOut(duration: 0.2), value: run.news)
                if !run.got.isEmpty, run.clue == nil, run.lock == nil { gotCard.transition(.scale(scale: 0.8).combined(with: .opacity)) }
                if let l = run.lock { over { lockCard(l) } }
                if let c = run.clue { over { clueCard(c) } }
                if run.notebook { over { notebook } }
            }
        }
        .background(Color(hex: "#141020").ignoresSafeArea())
        .statusBarHidden()
        .onAppear { run.start() }
        .onDisappear { run.stop() }
        .onChange(of: place.quests[run.quest.id]) { _, s in run.heard(s) }
        .task {
            while !Task.isCancelled {
                run.pulse()
                clock = Values.nowMs().truncatingRemainder(dividingBy: 600_000) / 1000
                try? await Task.sleep(nanoseconds: 33_000_000)
            }
        }
    }

    private func look(_ s: Side) -> AvatarConfig { place.seatLook(s) ?? (s == .a ? Wardrobe.defaultA : Wardrobe.defaultB) }

    private func scene(_ H: Int) -> some View {
        let me = QuestArt.Who(look: look(run.side), x: run.x, left: run.left, walking: run.x != run.to)
        let them = run.theyreHere ? QuestArt.Who(look: look(run.side.other), x: run.theirX, left: run.theirTo < run.theirX || run.theirX > 70, walking: run.theirX != run.theirTo) : nil
        return Group {
            if let i = Pixels.image(QuestArt.paint(run.quest.id, run.side, run.st, H: H, me: me, them: them, clock: clock)) { Image(decorative: i, scale: 1).resizable().interpolation(.none) } else { Color.black }
        }
        .accessibilityLabel("\(run.quest.places[run.side] ?? ""). Tap something to go and look at it.")
    }

    /// leave, where you are, your notebook, and who's here
    private var bar: some View {
        HStack(spacing: 8) {
            Button("✕") { leave() }.buttonStyle(.px(.paper, small: true)).accessibilityLabel("Leave. It’s all saved.")
            VStack(alignment: .leading, spacing: 1) {
                Text(run.quest.places[run.side] ?? "").font(.px(16, 700)).foregroundStyle(Color.cream).lineLimit(1).minimumScaleFactor(0.7)
                Text(run.alone ? "Playing both halves" : run.theyreHere ? "\(run.them)’s here too" : "\(run.them)’s not in here right now").font(.px(11, 600)).foregroundStyle(run.theyreHere && !run.alone ? Color(hex: "#a8e8a0") : Color.cream.opacity(0.7)).lineLimit(1)
            }
            .shadow(color: .black.opacity(0.8), radius: 0, x: 0, y: 1)
            Spacer(minLength: 0)
            if run.alone { Button("Swap") { Haptics.tap(); run.swap() }.buttonStyle(.px(.paper, small: true)).accessibilityLabel("Swap to the other half") }
            Button("?") { run.nudge() }.buttonStyle(.px(.paper, small: true)).accessibilityLabel("A hint")
            Button {
                Haptics.tap()
                run.notebook = true
            } label: {
                HStack(spacing: 5) {
                    GlyphView(glyph: Self.book, scale: 2)
                    if !run.notes.isEmpty { Text("\(run.notes.count)").font(.px(13, 700)) }
                }
            }
            .buttonStyle(.px(.paper, small: true))
            .accessibilityLabel("Notebook, \(run.notes.count) things in it")
        }
    }

    private static let book = Glyph(["kkkkkkkk", "krrrwwwk", "krrrwkwk", "krrrwwwk", "krrrwkwk", "krrrwwwk", "kkkkkkkk"], ["k": "#3a2a26", "r": "#c84c50", "w": "#fff8ea"])

    /// what's being said (a tap puts it away)
    @ViewBuilder
    private var words: some View {
        if let t = run.hint ?? run.said, !t.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                if run.hint != nil { Text("A HINT").font(.px(11, 700)).kerning(1).foregroundStyle(Color.terracotta) }
                Text(t).font(.px(16, 600)).foregroundStyle(Color.inkSoft).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .pxBox(.paper, shadow: true)
            .onTapGesture { run.said = nil; run.hint = nil }
            .accessibilityAddTraits(.isButton)
        }
    }

    /// your pockets, and what you can do with what you're holding
    private var pockets: some View {
        VStack(spacing: 8) {
            if run.holding != nil {
                Button(run.quest.send) { run.send() }.buttonStyle(.px(.terracotta, small: true, wide: true))
            }
            HStack(spacing: 6) {
                ForEach(0..<5, id: \.self) { n in
                    let i: QuestItem? = n < run.pockets.count ? run.pockets[n] : nil
                    let on = i != nil && run.holding == i?.id
                    Button { if let i { run.pick(i) } } label: {
                        ZStack {
                            Rectangle().fill(on ? Color(hex: "#fff1c8") : Color(hex: "#2c2438").opacity(i == nil ? 0.55 : 0.9))
                            if let i { GlyphView(glyph: Glyph(i.rows, i.pal), scale: 3.4) }
                        }
                        .frame(height: 56)
                        .overlay(Rectangle().strokeBorder(on ? Color(hex: "#ffd050") : Color(hex: "#8c80a8").opacity(i == nil ? 0.35 : 0.9), lineWidth: on ? 3 : 2))
                    }
                    .buttonStyle(.press)
                    .disabled(i == nil)
                    .accessibilityLabel(i.map { "\($0.name)\(on ? ", in your hand" : "")" } ?? "An empty pocket")
                }
            }
        }
    }

    /// you've got something
    private var gotCard: some View {
        VStack(spacing: 10) {
            ForEach(run.got) { i in
                GlyphView(glyph: Glyph(i.rows, i.pal), scale: 7)
                Text(i.name).font(.px(22, 700)).foregroundStyle(Color.inkSoft)
                Text(i.line).font(.px(15, 600)).foregroundStyle(Color.muted).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(maxWidth: 270)
        .pxBox(.paper, shadow: true)
        .padding(.top, 150)
        .onTapGesture { run.got = [] }
        .task(id: run.got.first?.id) { try? await Task.sleep(nanoseconds: 2_600_000_000); if !Task.isCancelled { withAnimation(.easeOut(duration: 0.2)) { run.got = [] } } }
        .accessibilityAddTraits(.isButton)
    }

    /// a card over the room, with the room dark behind it
    private func over<V: View>(@ViewBuilder _ card: () -> V) -> some View {
        ZStack {
            Color.black.opacity(0.62).ignoresSafeArea().onTapGesture { close() }
            ScrollView {
                VStack(spacing: 0) { card().padding(18).frame(maxWidth: 360).pxBox(.paper, shadow: true) }
                    .padding(.horizontal, 16).padding(.vertical, 70).frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .transition(.opacity)
    }

    private func close() {
        run.lock = nil
        run.clue = nil
        run.notebook = false
    }

    private func clueCard(_ c: QuestClue) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ClueCard(clue: c.clue)
            if run.st.has("shown:\(c.id)") {
                Text(run.alone ? "It’s in both your notebooks." : "\(run.them) can see this in their notebook.").font(.pxSmall).foregroundStyle(Color.muted)
                if !run.alone, !run.theyreHere { Button("Leave \(run.them) a note about it") { run.leaveWord(); close() }.buttonStyle(.px(.paper, wide: true)) }
            } else if run.st.has("seen:\(run.side.rawValue):\(c.id)") {
                Button(run.alone ? "Show the other half" : "Show \(run.them)") { run.show(c) }.buttonStyle(.px(.terracotta, wide: true))
                Text(run.alone ? "Then it’s in the other notebook too." : "Or tell them, if you’re on a call. It’s funnier.").font(.pxSmall).foregroundStyle(Color.muted)
            }
            Button("Close") { close() }.buttonStyle(.px(.paper, wide: true))
        }
    }

    private func lockCard(_ l: QuestLock) -> some View {
        let p = l.puzzle
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(p.title).font(.px(21, 700)).foregroundStyle(Color.inkSoft)
                Text(p.prompt).font(.pxBody).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            }
            lock(p) { run.guess(l, $0) }
            // (what you've been shown, right here, so you're not going back and forth)
            if !run.notes.isEmpty {
                Text("YOUR NOTEBOOK").font(.px(11, 700)).kerning(1).foregroundStyle(Color.terracotta).padding(.top, 4)
                ForEach(run.notes.reversed()) { c in DisclosureNote(clue: c) }
            }
            Button("Not now") { close() }.buttonStyle(.px(.paper, wide: true))
        }
    }

    @ViewBuilder
    private func lock(_ p: Puzzle, _ check: @escaping (String) -> Bool) -> some View {
        switch p.lock {
        case .digits(let n): WheelsLock(length: n, alphabet: Array("0123456789"), session: run, check: check)
        case .letters(let n): WheelsLock(length: n, alphabet: Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ"), session: run, check: check)
        case .glyphs(let slots, let set): GlyphLock(slots: slots, set: set, session: run, check: check)
        case .sequence(let n, let colors, let noun): SequenceLock(length: n, colors: colors, noun: noun, session: run, check: check)
        case .switches(let n): SwitchesLock(count: n, session: run, check: check)
        case .clock(let step): ClockLock(step: step, session: run, check: check)
        case .grid(let n): GridLock(size: n, session: run, check: check)
        case .choice(let options): ChoiceLock(options: options, session: run, check: check)
        case .map(let cols, let cells, let start): MapLock(cols: cols, cells: cells, start: start, session: run, check: check)
        case .together: EmptyView()
        }
    }

    private var notebook: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Notebook").font(.px(24, 700)).foregroundStyle(Color.inkSoft)
            if run.notes.isEmpty { Text("Nothing in it yet. What you look at closely goes in here, and so does what \(run.alone ? "the other half shows you" : "\(run.them) shows you").").font(.pxBody).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true) }
            ForEach(run.notes) { c in
                Button { run.notebook = false; run.clue = c } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.clue.title).font(.px(16, 700)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.leading)
                            Text(run.st.has("seen:\(run.side.rawValue):\(c.id)") ? (run.st.has("shown:\(c.id)") ? "You’ve shown them" : "Only you’ve seen this") : "They showed you").font(.pxTiny).foregroundStyle(Color.muted)
                        }
                        Spacer(minLength: 0)
                        Text("›").font(.px(20, 700)).foregroundStyle(Color.muted)
                    }
                    .padding(12)
                    .background(Color.paper2)
                }
                .buttonStyle(.press)
            }
            Button("Close") { close() }.buttonStyle(.px(.paper, wide: true))
        }
    }

    /// you're out
    private var ending: some View {
        let mins = Swift.max(1, Int(((run.st.finishedAt ?? 0) - run.st.startedAt) / 60_000)), hints = run.st.hints.values.reduce(0, +)
        return VStack(spacing: 12) {
            Text("You’re out!").font(.px(34, 700)).foregroundStyle(Color.inkSoft)
            Text(run.quest.ending).font(.px(17, 600)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Text("\(time(mins)) · \(hints == 0 ? "no hints" : hints == 1 ? "1 hint" : "\(hints) hints")").font(.px(14, 700)).foregroundStyle(Color.muted)
            QuestShare(run: run, mins: mins)
            Button("Back to the doors") { leave() }.buttonStyle(.px(.paper, wide: true))
        }
        .padding(18)
        .pxBox(.paper, shadow: true)
        .overlay { Confetti().allowsHitTesting(false) }
    }

    private func time(_ m: Int) -> String { m < 100 ? "\(m) \(m == 1 ? "minute" : "minutes")" : m < 2880 ? "\(m / 60) hours, on and off" : "\(m / 1440) days, on and off" }
}

/// a clue folded up small, beside a lock
private struct DisclosureNote: View {
    let clue: QuestClue
    @State private var open = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { Haptics.tap(); withAnimation(.easeOut(duration: 0.15)) { open.toggle() } } label: {
                HStack { Text(clue.clue.title).font(.px(15, 700)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.leading); Spacer(minLength: 0); Text(open ? "–" : "+").font(.px(18, 700)).foregroundStyle(Color.muted) }
            }
            .buttonStyle(.plain)
            if open { ClueCard(clue: clue.clue) }
        }
        .padding(10)
        .background(Color.paper2)
    }
}

/// the two of you out of there, for a story
private struct QuestShare: View {
    let run: QuestRun
    let mins: Int
    @State private var story: UIImage?
    var body: some View {
        Group {
            if let story {
                if InstagramStory.ready { Button("Put it on my story") { Haptics.tap(); InstagramStory.open(story) }.buttonStyle(.px(.terracotta, wide: true)) }
                else { ShareLink(item: Image(uiImage: story), preview: SharePreview("We got out", image: Image(uiImage: story))) { Text("Share the picture") }.buttonStyle(.px(.terracotta, wide: true)) }
            }
        }
        .task {
            let v = Victory(place: run.place, title: "We got out", brag: Brag(title: "We got out", game: "of \(run.quest.title)", quip: mins < 60 ? "\(mins) minutes, two cities, one brain between us." : "One room, two cities, and a lot of notes.", dare: "Could you two?"), tint: run.quest.id == .train ? "#4c4488" : "#a83c50")
            story = StoryPicture.make(v)
        }
    }
}
