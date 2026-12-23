import SwiftUI
import SoultiedCore

/*
 * Play: the flagship games' posters along the top, one after another on their own (GameShowcase), the game that
 * needs you under them (your move, or your person waiting to play live, or a pick for tonight), and every game as a
 * tile: a big picture and a few words on what it is (the flagship games show their posters). The ones you take
 * turns at (and the escape rooms), then the live ones. Decorating the room lives with the room now (the stitches
 * on Home, and Us).
 */

struct PlayView: View {
    let place: PlaceModel
    @State private var open: GameKind?
    @State private var escaping = false
    @State private var ranking = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                DarkHeading(title: "Play", sub: "Games for two, and the rooms behind the dark door")
                    // (the games' music, ready before you pick one: GameMusic.swift)
                    .task { GameTrackShelf.fill() }
                // (your person asking to go on the couples board comes first; otherwise the board waits at the end)
                let asked = place.rankStage == .askedMe
                if asked { RanksCard(place: place) { ranking = true }.popIn() }
                GameShowcase(place: place) { play($0) }.popIn(0.03)
                UpNextCard(place: place) { play($0) }.popIn(0.05)
                GameGrid(place: place, open: { play($0) }, escape: {
                    Haptics.tap()
                    escaping = true
                })
                .popIn(0.12)
                if !asked && (place.partnerHere || place.isDemo) {
                    RanksCard(place: place) { ranking = true }.padding(.top, 4)
                }
            }
            .padding(16)
            .padding(.bottom, 100)
        }
        .scrollIndicators(.hidden)
        .background(RoomBackground())
        .fullScreenCover(isPresented: $escaping) { EscapeScreen(place: place).coversTabs() }
        .fullScreenCover(item: $open) { k in GameScreen(place: place, kind: k).coversTabs() }
        .floatingMenu(isPresented: $ranking) { RanksSheet(place: place) }
        // (the screenshots: the couples board, open; and on it together)
        .onAppear { if Launch.args.contains("-ranks") { ranking = true } }
        .task {
            guard Launch.args.contains("-ranksOn") else { return }
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if place.rankStage == .askedMe { place.answerRanks(true) }
        }
    }

    /// a game, or (for one that's in Plus, without it) the Plus sheet
    private func play(_ k: GameKind) {
        if place.canPlay(k) { open = k } else { PlusGate.shared.show(.game(k.info.name)) }
    }
}

/// each game's colour on its tile
enum GameColors {
    static func of(_ k: GameKind) -> Color {
        switch k {
        case .fireflies: return Color(hex: "#3b4a6b")
        case .boats: return Color(hex: "#3e6f8a")
        case .noughts: return Color(hex: "#8f4b3a")
        case .fence: return Color(hex: "#5d7a48")
        case .lanterns: return Color(hex: "#2f5b55")
        case .tug: return Color(hex: "#a8574b")
        case .quickdraw: return Color(hex: "#4a3b5c")
        case .rps: return Color(hex: "#7a6430")
        case .doodle: return Color(hex: "#6b4f7a")
        case .coasters: return Color(hex: "#5a4636")
        case .kitchen: return Color(hex: "#9a5a3a")
        case .ludo: return Color(hex: "#6e3d52")
        case .chess: return Color(hex: "#4a3a2c")
        case .carrom: return Color(hex: "#8a5a2c")
        case .tied: return Color(hex: "#7a2f36")
        case .trapswap: return Color(hex: "#b8467a")
        case .trustfall: return Color(hex: "#3e4a2c")
        case .movein: return Color(hex: "#a0584a")
        case .snack: return Color(hex: "#2a2442")
        case .halfway: return Color(hex: "#4a7a3a")
        case .guesswho: return Color(hex: "#7a4a6a")
        case .copyme: return Color(hex: "#b04a5a")
        }
    }
    static let escape = Color(hex: "#2a1d18")
    /// the glow behind a game's picture
    static func glow(_ k: GameKind) -> Color {
        switch k {
        case .fireflies, .lanterns, .quickdraw, .rps, .snack: return Color.butter
        case .noughts, .tug, .kitchen, .tied: return Color(hex: "#f39a5a")
        case .trapswap: return Color(hex: "#ffd0e6")
        case .trustfall: return Color(hex: "#ffb24a")
        default: return Color(hex: "#c4dcef")
        }
    }
}

/// the one game that's up next: your move, your person waiting to play, or a pick for tonight
struct UpNextCard: View {
    let place: PlaceModel
    var open: (GameKind) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var ready: Bool { place.partnerHere || place.isDemo }

    /// what to show: the game, the line over its name, what it says, and the button
    private var pick: (kind: GameKind, kicker: String, text: String, button: String) {
        let them = place.theirName
        if let k = place.gamesWaiting.first, let m = place.games[k] {
            let live = Play.isLiveInvite(k)
            return (k, live ? "\(them.uppercased()) WANTS TO PLAY" : "YOUR MOVE", Play.note(m, who: them, me: place.mySeat), live ? "Join →" : "Play →")
        }
        // nothing waiting: something for tonight (a live one when they're around), a different one each day
        let day = Int(Day.today().replacingOccurrences(of: "-", with: "")) ?? 0
        let around = place.them.map { place.status($0) == .online } ?? false
        let pool = around ? LIVE_GAMES : TURN_GAMES
        let k = pool[day % pool.count]
        return (k, around ? "\(them.uppercased()) IS HERE · PLAY NOW" : "A PICK FOR TONIGHT", k.info.tagline, Play.isLiveInvite(k) ? "Invite \(them) →" : "Start →")
    }

    var body: some View {
        if !ready {
            VStack(alignment: .leading, spacing: 8) {
                Text("WHILE YOU WAIT").font(.px(11, 700)).kerning(1.4).foregroundStyle(Color.butter)
                Text("Get good before \(place.theirName) gets here").font(.px(22, 700)).foregroundStyle(Color.paper).fixedSize(horizontal: false, vertical: true)
                Text("Every live game has a practice round against the computer. Nobody has to know.")
                    .font(.pxSmall).foregroundStyle(Color.paper.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
                Button("Try Tied →") { open(.tied) }.buttonStyle(.px(.terracotta, small: true)).padding(.top, 2)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(card(Color(hex: "#3a2a26")))
        } else {
            let p = pick
            Button {
                open(p.kind)
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(p.kicker).font(.px(11, 700)).kerning(1.4).foregroundStyle(Color.butter).lineLimit(1).minimumScaleFactor(0.7)
                        Text(p.kind.info.name).font(.px(24, 700)).foregroundStyle(Color.paper).lineLimit(1).minimumScaleFactor(0.7)
                        Text(p.text).font(.px(13, 500)).foregroundStyle(Color.paper.opacity(0.8)).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                        Text(p.button)
                            .font(.px(15, 700))
                            .foregroundStyle(Color.cream)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.terracotta)
                            .overlay(Rectangle().stroke(Color.ink, lineWidth: PX))
                            .padding(.top, 4)
                    }
                    Spacer(minLength: 0)
                    TimelineView(.animation(minimumInterval: 1.0 / 12, paused: reduceMotion)) { ctx in
                        let g = reduceMotion ? 0.6 : 0.5 + 0.5 * sin(ctx.date.timeIntervalSinceReferenceDate * 2)
                        GlyphView(glyph: GameArt.icon(p.kind), scale: 9)
                            .background {
                                Circle().fill(GameColors.glow(p.kind).opacity(0.25 + 0.25 * g)).frame(width: 110, height: 110).blur(radius: 24)
                            }
                    }
                    .frame(width: 104, height: 104)
                    .accessibilityHidden(true)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(card(GameColors.of(p.kind)))
            }
            .buttonStyle(.press)
            .accessibilityLabel("\(p.kicker.capitalized): \(p.kind.info.name). \(p.text)")
        }
    }

    private func card(_ c: Color) -> some View {
        ZStack {
            NotchedFrame(notch: PX).fill(Color.ink).padding(-PX)
            LinearGradient(colors: [c.opacity(0.95), c.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Color.black.opacity(0.12)
            VStack(spacing: 0) {
                Rectangle().fill(Color.white.opacity(0.14)).frame(height: PX)
                Spacer(minLength: 0)
                Rectangle().fill(Color.black.opacity(0.3)).frame(height: PX * 2)
            }
        }
        .padding(PX)
    }
}

/// every game as a tile: while your person's here right now, the live ones first; otherwise the ones you play
/// whenever you like (and the escape rooms) first
struct GameGrid: View {
    let place: PlaceModel
    var open: (GameKind) -> Void
    var escape: () -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 2)
    private var ready: Bool { place.partnerHere || place.isDemo }
    private var here: Bool { place.them.map { place.status($0) == .online } ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // (on your own, the live ones too: they have practice rounds)
            if here || !ready {
                live(first: true)
                anytime(first: false)
            } else {
                anytime(first: true)
                live(first: false)
            }
        }
    }

    @ViewBuilder
    private func anytime(first: Bool) -> some View {
        label("Anytime", ready ? "take turns whenever you’re here" : "take turns, once \(place.theirName) moves in")
            .padding(.top, first ? 0 : 4)
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(TURN_GAMES) { k in tile(k) }
            GameTile(title: "Escape rooms", glyph: Icons.door, color: GameColors.escape, blurb: "Four rooms to get out of", tag: nil, action: escape)
        }
    }

    @ViewBuilder
    private func live(first: Bool) -> some View {
        label("Live", !ready ? "practice rounds, until \(place.theirName) moves in" : first ? "\(place.theirName) is here: play together now" : "when you’re both here at once")
            .padding(.top, first ? 0 : 4)
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(LIVE_GAMES) { k in tile(k) }
        }
    }

    private func label(_ title: String, _ sub: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(.px(16, 700)).foregroundStyle(Color.paper)
            Text(sub).font(.px(12, 500)).foregroundStyle(Color.paper.opacity(0.55)).lineLimit(1).minimumScaleFactor(0.8)
        }
    }

    private func tile(_ k: GameKind) -> some View {
        let line = Play.shelfLine(place.games[k], kind: k, me: place.mySeat, name: place.seatName, now: place.now.timeIntervalSince1970 * 1000)
        let tag: String? = !ready || !line.hot ? nil : Play.isLiveInvite(k) || k == .doodle ? "JOIN" : "YOUR MOVE"
        // (a game that's in Plus says so, when the place doesn't have it)
        let at = Double(GameKind.allCases.firstIndex(of: k) ?? 0)
        // (Doodle Guess needs someone to guess)
        let open = ready || (LIVE_GAMES.contains(k) && k != .doodle)
        return GameTile(title: k.info.name, glyph: GameArt.icon(k), color: GameColors.of(k), blurb: GameBlurbs.of(k), poster: GamePosterArt.has(k) ? (kind: k, place: place) : nil, tag: tag, plus: !place.hasPlus && !PlusRules.freeGames.contains(k) && !PlusRules.partlyFree.contains(k), phase: at * 0.13) { self.open(k) }
            // (a game that's waiting on you wiggles now and then)
            .nudge(tag != nil, every: 4.5, phase: at * 0.21, angle: 3)
            .disabled(!open)
            .opacity(open ? 1 : 0.55)
            .accessibilityHint(ready ? line.text : open ? "A practice round" : "Once \(place.theirName) has joined")
    }
}

/// a game's tile: a big picture (a flagship game's poster, or its own little picture on its colour), its name and a
/// few words on what it is, and a tag when it's waiting on you
struct GameTile: View {
    let title: String
    let glyph: Glyph
    let color: Color
    var blurb: String? = nil
    /// a flagship game: its poster, with the two of you in it
    var poster: (kind: GameKind, place: PlaceModel)? = nil
    var tag: String?
    /// in Soultied Plus (a small tag in the corner)
    var plus = false
    /// when its picture bobs (so the tiles don't all bob as one)
    var phase: Double = 0
    var action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    Rectangle().fill(color)
                    if let p = poster {
                        GamePosterArt(kind: p.kind, place: p.place, animated: false)
                    } else {
                        Circle().fill(Color.white.opacity(0.1)).frame(width: 74, height: 74).blur(radius: 14)
                        GlyphView(glyph: glyph, scale: 6).frame(height: 56)
                            .sway(lift: 2, tilt: 0, period: 3, phase: phase)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 92)
                .clipped()
                .overlay(alignment: .bottom) { Rectangle().fill(Color.ink).frame(height: 2) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.px(15, 700))
                        .foregroundStyle(Color.cream)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    if let blurb {
                        Text(blurb)
                            .font(.px(11, 500))
                            .foregroundStyle(Color.cream.opacity(0.75))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.black.opacity(0.22))
            }
            .background(
                ZStack {
                    NotchedFrame(notch: PX).fill(tag != nil ? Color.butter : Color.ink).padding(-PX)
                    Rectangle().fill(color)
                }
            )
            .padding(PX)
            .overlay(alignment: .topTrailing) {
                if let tag {
                    Text(tag)
                        .font(.px(9, 700))
                        .kerning(0.6)
                        .foregroundStyle(Color.cream)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.thread)
                        .overlay(Rectangle().stroke(Color.ink, lineWidth: 2))
                        .offset(x: -6, y: 6)
                } else if plus {
                    Text("PLUS")
                        .font(.px(8, 700))
                        .kerning(0.6)
                        .foregroundStyle(Color.butter)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Color.ink.opacity(0.75))
                        .offset(x: -5, y: 5)
                }
            }
            .shadow(color: tag != nil && !reduceMotion ? Color.butter.opacity(0.35) : .clear, radius: 8)
        }
        .buttonStyle(.press)
        .accessibilityLabel((tag.map { "\(title), \($0.lowercased())" } ?? (plus ? "\(title), in Soultied Plus" : title)) + (blurb.map { ". \($0)" } ?? ""))
    }
}

/* ---------- decorating ---------- */

struct DecorView: View {
    let place: PlaceModel
    @State private var slot: SlotId
    @State private var trying: DecorItem?
    @State private var short = false
    /// a new pet, waiting for its name (or one being renamed)
    @State private var naming: DecorItem?
    @State private var petName = ""
    @Environment(\.displayScale) private var displayScale

    /// `start`: the spot it opens on (tapping the pet opens on the pets)
    init(place: PlaceModel, start: SlotId = .couch) {
        self.place = place
        _slot = State(initialValue: start)
    }

    private var shown: Decor {
        var d = place.decor
        if let t = trying { d[t.slot] = t.id }
        return d
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                RoomScene(place: place, couchOnly: false, decor: shown)
                    .allowsHitTesting(false)
                    .frame(width: geo.size.width, height: geo.size.height)
            }
            .frame(height: 230)
            .background(Color.roomBrown)
            .overlay(alignment: .bottom) { Rectangle().fill(Color.ink).frame(height: PX) }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Decorate").font(.pxTitle).foregroundStyle(Color.inkSoft)
                        Spacer()
                        HStack(spacing: 6) {
                            GlyphView(glyph: Icons.stitch, scale: 3)
                            Text("\(place.stitches)").font(.px(18, 700)).foregroundStyle(Color.inkSoft)
                        }
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Catalogue.slots, id: \.id) { s in
                                Button(s.name) {
                                    slot = s.id
                                    trying = nil
                                }
                                .buttonStyle(.px(slot == s.id ? .terracotta : .paper, small: true))
                            }
                        }
                        .padding(4)
                    }
                    if slot == .pet {
                        if let n = naming { nameCard(n) } else { petCard }
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(Catalogue.items(in: slot)) { item in itemCard(item) }
                    }
                    if short {
                        Text("Not enough stitches yet. You earn them by showing up: \(Catalogue.visit) each day each of you visits, \(Catalogue.together) more when you’re both here, and \(Catalogue.letter) when the day’s letter opens.")
                            .font(.pxSmall).foregroundStyle(Color(hex: "#7f3835")).padding(10).pxInset()
                    }
                    if let t = trying {
                        let owned = place.owns(t)
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.name).font(.pxBodyBold).foregroundStyle(Color.inkSoft)
                                Text(t.blurb).font(.pxSmall).foregroundStyle(Color.muted)
                            }
                            Spacer()
                            Button(owned ? "Put it out" : "Buy for \(t.price)") {
                                if place.buy(t) {
                                    Haptics.success()
                                    trying = nil
                                    short = false
                                    // a new pet gets a name
                                    if t.slot == .pet && t.id != "none" && place.petName(t.id) == nil { ask(t) }
                                } else {
                                    short = true
                                }
                            }
                            .buttonStyle(.px(.terracotta, small: true))
                        }
                        .padding(12)
                        .pxInset()
                    }
                }
                .padding(18)
            }
        }
        .background(Color.paper)
        .task { await tryThingsOn() }
    }

    /// -reel in the demo room: a few pieces tried on in the room, one after another (the clips GitHub records)
    private func tryThingsOn() async {
        guard Launch.reel, place.isDemo else { return }
        try? await Task.sleep(nanoseconds: 4_000_000_000)
        let picks: [(SlotId, Int)] = [(.couch, 1), (.couch, 3), (.wall, 3), (.wall, 1), (.rug, 2), (.plant, 2)]
        for (s, i) in picks {
            let items = Catalogue.items(in: s)
            guard i < items.count else { continue }
            Haptics.tap()
            withAnimation(.easeOut(duration: 0.2)) {
                slot = s
                trying = items[i]
            }
            try? await Task.sleep(nanoseconds: 1_300_000_000)
        }
    }

    private func ask(_ item: DecorItem) {
        petName = place.petName(item.id) ?? ""
        withAnimation(.easeOut(duration: 0.2)) { naming = item }
    }

    /// the pet that's out: its name, or a way to give it one
    @ViewBuilder
    private var petCard: some View {
        if let pet = Catalogue.item(.pet, place.decor.pet), pet.id != "none" {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.petName.map { "\($0), the \(pet.name.lowercased())" } ?? "Your \(pet.name.lowercased())").font(.pxBodyBold).foregroundStyle(Color.inkSoft)
                    Text(place.petName == nil ? "Asleep by the couch, and still waiting for a name." : "Asleep by the couch.").font(.pxSmall).foregroundStyle(Color.muted)
                }
                Spacer(minLength: 0)
                Button(place.petName == nil ? "Name it" : "Rename") {
                    Haptics.tap()
                    ask(pet)
                }
                .buttonStyle(.px(.paper, small: true))
            }
            .padding(12)
            .pxInset()
        }
    }

    /// what's it called?
    private func nameCard(_ item: DecorItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(place.petName(item.id) == nil ? "Welcome home! What’s the \(item.name.lowercased()) called?" : "A new name for \(place.petName(item.id)!)?")
                .font(.pxBodyBold).foregroundStyle(Color.inkSoft).fixedSize(horizontal: false, vertical: true)
            PixelField(placeholder: "Biscuit", text: $petName, limit: DecorDoc.petNameMax)
                .submitLabel(.done)
                .onSubmit { save(item) }
            HStack(spacing: 8) {
                Button("Later") {
                    withAnimation(.easeOut(duration: 0.2)) { naming = nil }
                }
                .buttonStyle(.px(.paper, small: true, wide: true))
                Button("Name it") { save(item) }
                    .buttonStyle(.px(.terracotta, small: true, wide: true))
                    .disabled(DecorDoc.cleanPetName(petName).isEmpty)
            }.evenRow()
        }
        .padding(12)
        .pxInset()
        .transition(.opacity)
    }

    private func save(_ item: DecorItem) {
        guard !DecorDoc.cleanPetName(petName).isEmpty else { return }
        place.namePet(item, petName)
        Haptics.success()
        withAnimation(.easeOut(duration: 0.2)) { naming = nil }
    }

    /// what a pet's called (nothing for the other pieces)
    private func nameOf(_ item: DecorItem) -> String? { item.slot == .pet ? place.petName(item.id) : nil }

    private func itemCard(_ item: DecorItem) -> some View {
        let placed = place.decor[item.slot] == item.id
        let owned = place.owns(item)
        var d = place.decor
        d[item.slot] = item.id
        let seats = place.seats
        let thumb = Pixels.image(renderDecorThumb(d, item.slot.rawValue, seats.left, seats.right))
        return Button {
            Haptics.tap()
            short = false
            trying = placed ? nil : item
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                if let thumb {
                    Image(decorative: thumb, scale: 1).resizable().interpolation(.none).aspectRatio(contentMode: .fit).frame(maxWidth: .infinity)
                }
                Text(item.name).font(.px(14, 700)).foregroundStyle(Color.inkSoft).lineLimit(1)
                HStack(spacing: 4) {
                    if placed {
                        Text(nameOf(item).map { "\($0) · in the room" } ?? "In the room").font(.pxTiny).foregroundStyle(Color.sageD).lineLimit(1)
                    } else if owned {
                        Text(nameOf(item) ?? (item.price == 0 ? "Free" : "Yours")).font(.pxTiny).foregroundStyle(Color.sageD).lineLimit(1)
                    } else {
                        GlyphView(glyph: Icons.stitch, scale: 2)
                        Text("\(item.price)").font(.px(13, 700)).foregroundStyle(Color.terracottaD)
                    }
                }
            }
            .padding(8)
            .background(trying?.id == item.id && trying?.slot == item.slot ? Color(hex: "#fff1dc") : Color.paperHi)
            .overlay { Rectangle().strokeBorder(placed ? Color.sage : trying == item ? Color.terracotta : Color.paperShade, lineWidth: 3) }
        }
        .buttonStyle(.press)
    }
}
