import SwiftUI
import SoultiedCore

/*
 * The games as posters (Vedanth, 4 Dec: the games page's icons were too small to say what a game is, and a game's
 * start screen was a box of text and a screenshot). Three pieces:
 *
 *   GamePosterArt   a game's scene (SoultiedCore's GamePosters and GameScenes), with the two of you in it, gently
 *                   alive. (Only the flagship games had one until 28 Dec; now they all do, and the escape rooms.)
 *   GamePosterCard  a game's start screen: its picture, its name, and the two or three things to know, numbered
 *   GameShowcase    the games page's top: the flagship games' posters, one after another on their own
 *
 * and a few words on what each game is (GameBlurbs), for the tiles.
 */

/// a few words under each game's name on its tile: what you do in it
enum GameBlurbs {
    static func of(_ k: GameKind) -> String {
        switch k {
        case .fireflies: return "Four in a row"
        case .boats: return "Find their boats"
        case .noughts: return "Three in a row"
        case .fence: return "Fence off the beds"
        case .lanterns: return "Turn their lanterns"
        case .tug: return "Tap to pull"
        case .quickdraw: return "Fastest tap wins"
        case .rps: return "Pick, then reveal"
        case .doodle: return "Draw and guess"
        case .coasters: return "Coffee-table hockey"
        case .kitchen: return "Chop, cook, serve"
        case .ludo: return "Race home. Kiss or kick."
        case .chess: return "A move whenever"
        case .carrom: return "Flick and sink"
        case .tied: return "Climb together, tied"
        case .trapswap: return "Trap them, then race"
        case .trustfall: return "Only one sees the traps"
        case .movein: return "Fit the furniture in"
        case .snack: return "Lanterns in the dark"
        case .halfway: return "Hop to meet"
        case .guesswho: return "Find their photo"
        case .copyme: return "Copy the chain"
        }
    }

    /// the two or three things to know about a game you take turns at, on its poster before your first one
    static func points(_ k: GameKind, partner: String) -> [String] {
        let whenever = "\(partner) can answer whenever they’re next here."
        switch k {
        case .fireflies: return ["Drop fireflies into the jar, one each.", "First to get four in a row wins: across, down or on the slant.", whenever]
        case .noughts: return ["Get three in a row. Best of five rounds.", "You’ve three marks each: put a fourth down and your oldest fades away.", whenever]
        case .fence: return ["Take turns adding one bit of fence.", "Close a bed’s fourth side and it’s yours, and you go again.", "Most beds in bloom wins."]
        case .lanterns: return ["Catch a line of their lanterns between two of yours, and it all turns your colour.", "Corners can’t be turned back. Get one if you can.", "Most lanterns at the end wins."]
        case .boats: return ["Hide four paper boats on your pond. \(partner) hides theirs.", "Guess where theirs are. Find one and you go again.", "First to sink them all wins."]
        case .ludo: return ["Walk everyone from your house to the one in the middle.", "Trains, puddles and letters on the way. Some letters have dares in them.", "Land on \(partner) and you choose: a kiss, or a kick all the way home."]
        case .chess: return ["Proper chess, a move whenever you’re here.", "Start a game and you play white.", whenever]
        case .carrom: return ["Flick the striker and sink your nine.", "The red queen has to be sunk, and covered, before your last one.", "Start, and you play white and break."]
        default: return [k.info.tagline]
        }
    }

    /// the line on a flagship game's poster in the showcase
    static func poster(_ k: GameKind) -> String {
        switch k {
        case .tied: return "Tied by a red thread, up past trains, ducks and a giant cat."
        case .trustfall: return "Mean traps only one of you can see. Talk each other up."
        case .trapswap: return "Hide traps on each other’s course, then race to the top."
        case .kitchen: return "One chops, one cooks, and the queue keeps growing. Ten shifts, thirty stars."
        default: return k.info.tagline
        }
    }
}

/// a game's scene with the two of you in it, moving a little (still on the tiles, and with Reduce Motion)
struct GamePosterArt: View {
    /// which game (nil: the escape rooms)
    let kind: GameKind?
    let place: PlaceModel
    var animated = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func draw(_ me: AvatarConfig, _ them: AvatarConfig, _ clock: Double) -> CGImage? {
        guard let kind else { return Pixels.image(GamePosters.escape(me: me, them: them, clock: clock)) }
        return GamePosters.art(kind, me: me, them: them, clock: clock).flatMap { Pixels.image($0) }
    }

    /// the still ones, drawn once for each pair of looks
    private static var stills: [String: CGImage] = [:]

    var body: some View {
        let me = place.seatLook(place.mySeat) ?? (place.mySeat == .a ? Wardrobe.defaultA : Wardrobe.defaultB)
        let them = place.seatLook(place.mySeat.other) ?? (place.mySeat == .a ? Wardrobe.defaultB : Wardrobe.defaultA)
        Group {
            if animated && !reduceMotion {
                TimelineView(.animation(minimumInterval: 1.0 / 10)) { ctx in
                    let clock = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 600)
                    picture(draw(me, them, clock))
                }
            } else {
                picture(still(me, them))
            }
        }
        .aspectRatio(CGFloat(GamePosters.width) / CGFloat(GamePosters.height), contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func still(_ me: AvatarConfig, _ them: AvatarConfig) -> CGImage? {
        let key = "\(kind?.rawValue ?? "escape")|\(me.hashValue)|\(them.hashValue)"
        if let c = Self.stills[key] { return c }
        let c = draw(me, them, kind.map(GamePosters.moment) ?? 0.6)
        if Self.stills.count > 60 { Self.stills.removeAll() }
        Self.stills[key] = c
        return c
    }

    @ViewBuilder
    private func picture(_ image: CGImage?) -> some View {
        if let image { Image(decorative: image, scale: 1).resizable().interpolation(.none) } else { kind.map(GameColors.of) ?? GameColors.escape }
    }
}

/// a numbered square, in the game's colour
private struct PointBadge: View {
    let n: Int
    let color: Color
    var body: some View {
        Text("\(n)")
            .font(.px(15, 700))
            .foregroundStyle(Color.cream)
            .frame(width: 26, height: 26)
            .background(color)
            .overlay(Rectangle().strokeBorder(Color.ink, lineWidth: 2))
            .accessibilityHidden(true)
    }
}

/// a game's start screen: its scene, its name, and the two or three things to know
struct GamePosterCard: View {
    let kind: GameKind
    let place: PlaceModel
    let title: String
    let points: [String]

    var body: some View {
        let color = GameColors.of(kind)
        VStack(spacing: 0) {
            GamePosterArt(kind: kind, place: place)
                .frame(maxWidth: .infinity)
                .clipped()
            // (its name on a strip of its colour, under the picture: it used to sit over the two of you)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title)
                    .font(.px(26, 700))
                    .foregroundStyle(Color.cream)
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .shadow(color: .black.opacity(0.35), radius: 0, x: 0, y: 2)
                Spacer(minLength: 0)
                Text(kind.info.style.uppercased())
                    .font(.px(11, 700)).kerning(1.2)
                    .foregroundStyle(Color.butter)
                    .lineLimit(1)
                    .fixedSize()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(color)
            .overlay(alignment: .top) { Rectangle().fill(Color.ink).frame(height: 2) }
            .overlay(alignment: .bottom) { Rectangle().fill(Color.ink).frame(height: 2) }
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(points.prefix(3).enumerated()), id: \.offset) { i, p in
                    HStack(alignment: .center, spacing: 12) {
                        PointBadge(n: i + 1, color: color)
                        Text(p)
                            .font(.px(15, 600))
                            .foregroundStyle(Color.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.paperHi)
        }
        .overlay(Rectangle().strokeBorder(Color.ink, lineWidth: PX))
        .background(NotchedFrame(notch: PX).fill(Color.ink).padding(-PX))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). " + points.prefix(3).enumerated().map { "\($0.offset + 1): \($0.element)" }.joined(separator: " "))
    }
}

/// the flagship games, one after another along the top of the games page (it moves on by itself every few
/// seconds, and you can swipe); tap one to play
struct GameShowcase: View {
    let place: PlaceModel
    var open: (GameKind) -> Void
    @State private var page = 0
    /// the width it's given (the cards are as tall as their pictures need)
    @State private var width: CGFloat = 358
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let games = GamePosters.kinds

    var body: some View {
        VStack(spacing: 8) {
            TabView(selection: $page) {
                ForEach(Array(games.enumerated()), id: \.offset) { i, k in
                    card(k).tag(i).padding(.horizontal, PX)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: height)
            .background(GeometryReader { g in
                Color.clear
                    .onAppear { width = g.size.width }
                    .onChange(of: g.size.width) { _, w in width = w }
            })
            // the dots: which one you're on
            HStack(spacing: 6) {
                ForEach(games.indices, id: \.self) { i in
                    Rectangle()
                        .fill(i == page ? Color.butter : Color.paper.opacity(0.3))
                        .frame(width: i == page ? 18 : 8, height: 8)
                        .animation(.easeOut(duration: 0.2), value: page)
                }
            }
            .accessibilityHidden(true)
        }
        // on to the next one every few seconds (starting over whenever it changes, so a swipe isn't overtaken)
        .task(id: page) {
            guard !reduceMotion else { return }
            try? await Task.sleep(nanoseconds: 4_800_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.45)) { page = (page + 1) % games.count }
        }
    }

    /// the picture's height for the width, plus the words under it
    private var height: CGFloat {
        (width - 2 * PX) * CGFloat(GamePosters.height) / CGFloat(GamePosters.width) + 64 + 2 * PX
    }

    private func card(_ k: GameKind) -> some View {
        let plus = !place.hasPlus && !PlusRules.freeGames.contains(k) && !PlusRules.partlyFree.contains(k)
        return Button {
            Haptics.tap()
            open(k)
        } label: {
            VStack(spacing: 0) {
                ZStack(alignment: .topLeading) {
                    GamePosterArt(kind: k, place: place)
                    Text(plus ? "PLUS" : "NEW")
                        .font(.px(10, 700)).kerning(0.8)
                        .foregroundStyle(plus ? Color.butter : Color.cream)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(plus ? Color.ink.opacity(0.8) : Color.thread)
                        .overlay(Rectangle().stroke(Color.ink, lineWidth: 2))
                        .padding(8)
                }
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(k.info.name).font(.px(20, 700)).foregroundStyle(Color.cream).lineLimit(1)
                        Text(GameBlurbs.poster(k)).font(.px(12, 500)).foregroundStyle(Color.cream.opacity(0.8)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Text("Play →")
                        .font(.px(14, 700))
                        .foregroundStyle(Color.cream)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Color.terracotta)
                        .overlay(Rectangle().stroke(Color.ink, lineWidth: 2))
                }
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                .background(GameColors.of(k))
            }
            .overlay(Rectangle().strokeBorder(Color.ink, lineWidth: PX))
        }
        .buttonStyle(.press)
        .accessibilityLabel("\(k.info.name). \(GameBlurbs.poster(k))")
        .accessibilityHint("Opens the game")
    }
}

/// each flagship game's own HUD and pads, to go with its look: Tied's dark glass, Trap Swap's candy factory (icing
/// white, piped in raspberry), Trust Fall's temple (dark stone, edged in gold); neon and paper wait for another game
enum GameChrome {
    case classic, neon, paper, temple, candy

    var fill: Color {
        switch self {
        case .classic: return Color.black.opacity(0.42)
        case .neon: return Color(hex: "#0a0620").opacity(0.78)
        case .paper: return Color(hex: "#fbf5ea").opacity(0.94)
        case .temple: return Color(hex: "#16140c").opacity(0.8)
        case .candy: return Color(hex: "#fff6fa").opacity(0.94)
        }
    }
    var stroke: Color {
        switch self {
        case .classic: return Color.white.opacity(0.25)
        case .neon: return Color(hex: "#38f0ff").opacity(0.85)
        case .paper: return Color(hex: "#5a3a2e").opacity(0.75)
        case .temple: return Color(hex: "#d9b45a").opacity(0.85)
        case .candy: return Color(hex: "#c2457a").opacity(0.8)
        }
    }
    var text: Color {
        switch self {
        case .classic, .neon: return .white
        case .paper: return Color(hex: "#5a3a2e")
        case .temple: return Color(hex: "#f6e9c4")
        case .candy: return Color(hex: "#6a2340")
        }
    }
    /// a pad's face (pressed or not) and its ring
    func pad(_ down: Bool) -> Color {
        switch self {
        case .classic: return down ? Color(hex: "#f6be2e").opacity(0.92) : Color.black.opacity(0.5)
        case .neon: return Color(hex: "#0a0620").opacity(down ? 0.85 : 0.6)
        case .paper: return Color(hex: down ? "#efe2cc" : "#fbf5ea").opacity(0.92)
        case .temple: return Color(hex: "#1e1a10").opacity(down ? 0.88 : 0.62)
        case .candy: return Color(hex: down ? "#ffd6e8" : "#fff6fa").opacity(0.92)
        }
    }
    func ring(_ down: Bool) -> Color {
        switch self {
        case .classic: return Color.white.opacity(down ? 1 : 0.8)
        case .neon: return Color(hex: down ? "#ff6ad5" : "#38f0ff")
        case .paper: return Color(hex: "#5a3a2e").opacity(down ? 1 : 0.75)
        case .temple: return Color(hex: down ? "#ffd27a" : "#d9b45a")
        case .candy: return Color(hex: "#c2457a").opacity(down ? 1 : 0.75)
        }
    }
    /// the arrows on the pads, in the pads' ink
    func glyph(_ g: Glyph) -> Glyph {
        // (the light pads, paper's and candy's, take the arrows in ink)
        guard self == .paper || self == .candy else { return g }
        if g == GamePad.left { return GamePad.leftInk }
        if g == GamePad.right { return GamePad.rightInk }
        if g == GamePad.up { return GamePad.upInk }
        if g == GamePad.down { return GamePad.downInk }
        return g
    }
}
