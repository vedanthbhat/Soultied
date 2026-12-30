import SwiftUI
import SoultiedCore

/*
 * The end of a game (Vedanth, 29 Dec): whoever's won up on the podium in a crown, and a picture of it for your story.
 * The scene's SoultiedCore's VictoryArt; what it says is Brag's. Games you play live put it up when they finish
 * (LiveFrame), and games you take turns at do too (GameFrame).
 */

/// everything the podium and the picture need to know about a game that's over
struct Victory {
    let kind: GameKind
    let who: VictoryArt.Who
    let me: AvatarConfig
    let them: AvatarConfig
    let title: String
    let brag: Brag
    /// three, two, or nil for the games without stars
    var stars: Int? = nil

    /// `flop`: the two of you against the game, and the game won. `winner`: "a", "b" or "draw", as games keep it. `together`: you were on the same side
    @MainActor init(place: PlaceModel, kind: GameKind, winner: String?, together: Bool, line: String, seed: String, practising: Bool = false, stars: Int? = nil, flop: Bool = false) {
        self.kind = kind
        self.stars = stars
        me = place.seatLook(place.mySeat) ?? (place.mySeat == .a ? Wardrobe.defaultA : Wardrobe.defaultB)
        them = place.seatLook(place.mySeat.other) ?? (place.mySeat == .a ? Wardrobe.defaultB : Wardrobe.defaultA)
        let mine = winner == place.mySeat.rawValue, partner = practising ? "The computer" : place.theirName
        who = flop ? .nobody : together ? .both : winner == "draw" || winner == nil ? .nobody : mine ? .me : .them
        title = flop ? "So close!" : together ? "Nicely done!" : who == .nobody ? "A draw!" : mine ? "You win!" : "\(partner) wins!"
        brag = Brag.make(kind, won: who == .me ? true : who == .them ? false : nil, together: together, partner: practising ? "the computer" : place.theirName, line: line, seed: seed)
    }

    /// the two of you together, for something that isn't one of the games (the escape rooms)
    @MainActor init(place: PlaceModel, title: String, brag: Brag, tint: String) {
        kind = .tied
        who = .both
        me = place.seatLook(place.mySeat) ?? (place.mySeat == .a ? Wardrobe.defaultA : Wardrobe.defaultB)
        them = place.seatLook(place.mySeat.other) ?? (place.mySeat == .a ? Wardrobe.defaultB : Wardrobe.defaultA)
        self.title = title
        self.brag = brag
        colour = tint
    }

    private var colour: String?
    var tint: RGB { RGB(colour ?? GameColors.hex(kind)) }
}

/// the podium, over the whole screen: who won, and what next
struct VictoryView<Actions: View>: View {
    let v: Victory
    /// how it went, in the game's own words
    let words: Text
    /// (not a game against the computer)
    var canShare = true
    /// put the podium away and look at the board
    var look: (() -> Void)? = nil
    var lookAt = "See the board"
    let leave: () -> Void
    @ViewBuilder var actions: () -> Actions
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var story: UIImage?
    @State private var up = false

    /// the stage and everything under it, in points: where the buttons are
    private static var under: CGFloat { 258 }

    var body: some View {
        GeometryReader { g in
            let full = CGSize(width: g.size.width, height: g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom)
            ZStack(alignment: .top) {
                scene(full).frame(width: full.width, height: full.height).offset(y: -g.safeAreaInsets.top)
                VStack(spacing: 6) {
                    HStack {
                        Button("← All games") { leave() }.buttonStyle(.px(.paper, small: true))
                        Spacer()
                        if let look { Button(lookAt) { look() }.buttonStyle(.px(.paper, small: true)) }
                    }
                    .padding(.bottom, 14)
                    Text(v.title)
                        .font(.px(44, 700)).foregroundStyle(Color(hex: "#fff3d0"))
                        .shadow(color: .black.opacity(0.55), radius: 0, x: 0, y: 4)
                        .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.5)
                        .scaleEffect(up ? 1 : 0.6)
                    words
                        .font(.px(16, 600)).foregroundStyle(Color(hex: "#f4e4d0"))
                        .shadow(color: .black.opacity(0.6), radius: 0, x: 0, y: 2)
                        .multilineTextAlignment(.center)
                        .lineLimit(7).minimumScaleFactor(0.7)
                        .padding(.horizontal, 8)
                    Spacer(minLength: 0)
                    VStack(spacing: 10) {
                        if canShare { share }
                        actions()
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 14)
                .opacity(up ? 1 : 0)
            }
        }
        .onAppear { withAnimation(.spring(response: 0.4, dampingFraction: 0.55)) { up = true } }
        .task { if canShare { story = StoryPicture.make(v) } }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var share: some View {
        if let story {
            if InstagramStory.ready {
                HStack(spacing: 10) {
                    Button("Put it on my story") { Haptics.tap(); InstagramStory.open(story) }.buttonStyle(.px(.terracotta, wide: true))
                    ShareLink(item: Image(uiImage: story), preview: SharePreview(v.brag.title, image: Image(uiImage: story))) { Text("Send it") }
                        .buttonStyle(.px(.paper))
                }
            } else {
                ShareLink(item: Image(uiImage: story), preview: SharePreview(v.brag.title, image: Image(uiImage: story))) {
                    Text(v.who == .me ? "Show everyone" : "Share the picture")
                }
                .buttonStyle(.px(.terracotta, wide: true))
            }
        }
    }

    @ViewBuilder
    private func scene(_ size: CGSize) -> some View {
        let H = max(150, Int((size.height / size.width * CGFloat(VictoryArt.width)).rounded(.up)))
        let floor = H - Int(Self.under / size.width * CGFloat(VictoryArt.width))
        TimelineView(.animation(minimumInterval: reduceMotion ? 60 : 1.0 / 20)) { ctx in
            let t = reduceMotion ? 1.12 : max(0, ctx.date.timeIntervalSince(start))
            if let i = Pixels.image(VictoryArt.paint(won: v.who, me: v.me, them: v.them, tint: v.tint, stars: v.stars, H: H, floor: floor, clock: t)) {
                Image(decorative: i, scale: 1).resizable().interpolation(.none)
            }
        }
        .accessibilityHidden(true)
    }
}

/// the picture for a story: 1080 × 1920, with the words clear of where Instagram puts its own
struct StoryPicture: View {
    let v: Victory
    let scene: CGImage

    var body: some View {
        ZStack(alignment: .top) {
            Image(decorative: scene, scale: 1).resizable().interpolation(.none).frame(width: 360, height: 640)
            VStack(spacing: 4) {
                Text(v.brag.title.uppercased())
                    .font(.px(40, 700)).foregroundStyle(Color(hex: "#fff3d0"))
                    .shadow(color: .black.opacity(0.6), radius: 0, x: 0, y: 4)
                    .lineLimit(2).minimumScaleFactor(0.5)
                Text(v.brag.game)
                    .font(.px(24, 700)).foregroundStyle(Color(hex: "#ffce3a"))
                    .shadow(color: .black.opacity(0.6), radius: 0, x: 0, y: 3)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(v.brag.quip)
                    .font(.px(16, 600)).foregroundStyle(Color(hex: "#f4e4d0"))
                    .shadow(color: .black.opacity(0.6), radius: 0, x: 0, y: 2)
                    .lineLimit(v.stars == nil ? 2 : 1).minimumScaleFactor(0.7).padding(.top, 4)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 26)
            .padding(.top, 78)
            VStack(spacing: 2) {
                Text(v.brag.dare).font(.px(17, 700)).foregroundStyle(Color(hex: "#fff3d0"))
                Text("soultied.app").font(.px(26, 700)).foregroundStyle(Color(hex: "#ffce3a"))
            }
            .shadow(color: .black.opacity(0.6), radius: 0, x: 0, y: 2)
            .padding(.top, 520)
        }
        .frame(width: 360, height: 640)
        .clipped()
    }

    static func scene(_ v: Victory) -> CGImage? { Pixels.image(VictoryArt.paint(won: v.who, me: v.me, them: v.them, tint: v.tint, stars: v.stars, clock: 1.12)) }

    @MainActor static func make(_ v: Victory) -> UIImage? {
        guard let i = scene(v) else { return nil }
        let r = ImageRenderer(content: StoryPicture(v: v, scene: i))
        r.scale = 3
        return r.uiImage
    }
}

/// straight into Instagram's story maker, when it's on the phone
enum InstagramStory {
    static let link = "https://soultied.app/ios/?ct=story"
    #if canImport(FacebookCore)
    private static let address = URL(string: "instagram-stories://share?source_application=\(Bundle.main.object(forInfoDictionaryKey: "FacebookAppID") as? String ?? "")")!
    @MainActor static var ready: Bool { UIApplication.shared.canOpenURL(address) }
    /// the picture's handed over on the clipboard, which is how Instagram takes it, with the app's link beside it for
    /// a link sticker
    @MainActor static func open(_ picture: UIImage) {
        guard let png = picture.pngData() else { return }
        UIPasteboard.general.setItems([["com.instagram.sharedSticker.backgroundImage": png, "com.instagram.sharedSticker.contentURL": link, "public.utf8-plain-text": link]],
                                      options: [.expirationDate: Date().addingTimeInterval(300)])
        UIApplication.shared.open(address)
    }
    #else
    @MainActor static var ready: Bool { false }
    @MainActor static func open(_ picture: UIImage) {}
    #endif
}

/// the podium on its own (the screenshots): -podium win, lose, draw, team, or story for the picture
struct PodiumDemo: View {
    let place: PlaceModel
    let show: String

    var body: some View {
        let me = place.mySeat, team = show == "team" || show == "teamstory"
        let kind: GameKind = team ? .kitchen : show == "lose" ? .chess : show == "draw" ? .tug : .quickdraw
        let v = Victory(place: place, kind: kind, winner: show == "draw" ? "draw" : show == "lose" ? me.other.rawValue : me.rawValue,
                        together: team, line: "won Quick Draw 5–2", seed: show, stars: team ? 2 : nil)
        if show.hasSuffix("story"), let i = StoryPicture.scene(v) {
            StoryPicture(v: v, scene: i).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.black)
        } else {
            VictoryView(v: v, words: Text(show == "lose" ? "Rohan won by checkmate, in 31 moves.\nThat’s 3 to you, 4 to Rohan." : team ? "Two stars! You served 9 orders together and made 214 coins. 26 more for the next one." : show == "draw" ? "You tied at 88 taps each." : "You won Quick Draw 5–2."),
                        look: show == "lose" ? {} : nil, leave: {}) {
                Button("Play again") {}.buttonStyle(.px(.sage, wide: true))
            }
        }
    }
}
