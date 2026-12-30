import SwiftUI
import SoultiedCore

/*
 * What's new, once, the first time the app's opened after an update (Vedanth: every update after 2.2 says what it
 * brought). A few pictures to flick through, each with a line or two. Someone who's only just joined doesn't get it:
 * it's all new to them. To write the next one, change `version` and `pages`.
 */
enum WhatsNew {
    static let version = "2.3"
    private static let key = "soultied_whats_new"

    /// whether to show it on this phone (`age`: how old the place is, in days)
    static func due(age: Double) -> Bool {
        if Launch.whatsNew { return true }
        if Launch.demo { return false }
        if UserDefaults.standard.string(forKey: key) == version { return false }
        if age < 1 { seen(); return false }
        return true
    }

    static func seen() { UserDefaults.standard.set(version, forKey: key) }

    struct Page: Identifiable { let id: Int; let title: String; let words: String }

    static func pages(_ them: String) -> [Page] {
        [
            Page(id: 0, title: "Tied, all over again", words: "Ten new floors. Trains, a giant cat, a flood of ducks, a moon. There’s something to bring home from every one."),
            Page(id: 1, title: "New escape rooms", words: "Walk about, find things, and send them across. No need to be on at the same time: play a bit whenever you like."),
            Page(id: 2, title: "Ludo’s a town now", words: "Trains, puddles, and letters with dares in them. Land on \(them) and it’s a kiss, or a kick all the way home."),
            Page(id: 3, title: "Winners get a crown", words: "And a picture for your story. \(them) will love that."),
            Page(id: 4, title: "“Come and play”", words: "When \(them) opens a game, you’ll know, wherever you are in the app. One tap and you’re in it with them. Trap Swap and Trust Fall have all new levels, too."),
        ]
    }
}

struct WhatsNewCard: View {
    let place: PlaceModel
    let close: () -> Void
    @State private var at = 0
    @State private var start = Date()
    @State private var painter = PlatformArt.Painter()

    var body: some View {
        let pages = WhatsNew.pages(place.theirName), p = pages[at]
        ZStack {
            Color.black.opacity(0.66).ignoresSafeArea()
            VStack(spacing: 0) {
                TimelineView(.animation(minimumInterval: 1.0 / 12)) { ctx in
                    let t = max(0, ctx.date.timeIntervalSince(start))
                    if let i = Pixels.image(picture(at, t)) { Image(decorative: i, scale: 1).resizable().interpolation(.none).aspectRatio(192 / 150, contentMode: .fit) }
                }
                .overlay(alignment: .topLeading) { PixelTag(text: "New in \(WhatsNew.version)").padding(10) }
                VStack(spacing: 12) {
                    Text(p.title).font(.px(27, 700)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center)
                    Text(p.words).font(.px(16, 600)).foregroundStyle(Color.inkSoft).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: 84, alignment: .top)
                    HStack(spacing: 7) { ForEach(pages) { q in Rectangle().fill(q.id == at ? Color.terracotta : Color.ink.opacity(0.2)).frame(width: q.id == at ? 18 : 8, height: 8) } }
                        .accessibilityHidden(true)
                    HStack(spacing: 10) {
                        if at > 0 { Button("Back") { turn(-1) }.buttonStyle(.px(.paper, wide: true)) }
                        Button(at == pages.count - 1 ? "Let’s go" : "Next") { if at == pages.count - 1 { Haptics.tap(); close() } else { turn(1) } }.buttonStyle(.px(.sage, wide: true))
                    }
                    .evenRow()
                }
                .padding(18)
            }
            .frame(maxWidth: 350)
            .pxBox(.paper, shadow: true)
            .gesture(DragGesture(minimumDistance: 24).onEnded { d in if abs(d.translation.width) > 40 { turn(d.translation.width < 0 ? 1 : -1) } })
            .overlay(alignment: .topTrailing) { Button("✕") { close() }.buttonStyle(.px(.paper, small: true)).padding(8).accessibilityLabel("Close") }
            .padding(.horizontal, 20)
        }
        .transition(.opacity)
        .accessibilityAddTraits(.isModal)
    }

    private func turn(_ d: Int) {
        let n = at + d
        guard n >= 0, n < WhatsNew.pages("").count else { return }
        Haptics.select()
        withAnimation(.easeOut(duration: 0.18)) { at = n }
    }

    private func look(_ s: Side) -> AvatarConfig { place.seatLook(s) ?? (s == .a ? Wardrobe.defaultA : Wardrobe.defaultB) }

    /// each page's picture, 192 × 150, and alive
    private func picture(_ n: Int, _ t: Double) -> PixelBuffer {
        let me = look(place.mySeat), them = look(place.mySeat.other), b = PixelBuffer(192, 150)
        func lay(_ p: PixelBuffer, from: (Int, Int), size: (Int, Int), at o: (Int, Int)) {
            for y in 0..<size.1 { for x in 0..<size.0 { let i = ((from.1 + y) * p.w + from.0 + x) * 4; if from.1 + y >= 0, from.1 + y < p.h, from.0 + x < p.w { b.set(o.0 + x, o.1 + y, RGB(p.data[i], p.data[i + 1], p.data[i + 2])) } } }
        }
        switch n {
        case 0:
            // four of the floors, side by side
            for (k, (floor, row, col)) in [(2, 13, 60), (6, 9, 70), (7, 30, 20), (5, 28, 56)].enumerated() {
                let f = Tied.floor(floor)
                var fr = PlatformArt.Frame(level: f.level, theme: PlatformArt.theme(f), top: Double(row) * 8, height: 150, t: t + 3 + (floor == 7 ? 12 : 0), clock: t)
                if floor == 7 { fr.water = Tied.tideAt(f, t + 15); fr.top = fr.water! - 62 }
                lay(painter.paint(fr), from: (col, 0), size: (47, 150), at: (k * 48 + (k > 0 ? 1 : 0), 0))
                if k > 0 { b.rect(k * 48 - 1, 0, 2, 150, RGB("#2a1a16")) }
            }
        case 1:
            var st = QuestState(run: "p", startedAt: 0)
            for f in ["planted", "books", "wound"] { st.flags[f] = 1 }
            for (k, s) in [Side.a, .b].enumerated() {
                lay(QuestArt.paint(.hotel, s, st, H: 230, me: QuestArt.Who(look: s == place.mySeat ? me : them, x: s == .a ? 64 : 58), them: nil, clock: t), from: (30, 20), size: (95, 150), at: (k * 97, 0))
            }
            b.rect(95, 0, 2, 150, RGB("#1c1420"))
        case 2:
            let p = LudoTownArt.paint(me: place.mySeat, clock: t)
            lay(p, from: (0, 60), size: (192, 150), at: (0, 0))
            for (s, x, y) in [(place.mySeat, 70 + Int(t * 14) % 110, 78), (place.mySeat.other, 40, 46)] { b.blit(LudoTownArt.person(s == place.mySeat ? me : them, s, painter: painter, walking: s == place.mySeat, clock: t), x - 15, y - 26) }
        case 3:
            // whoever's looking wins, naturally
            let p = VictoryArt.paint(won: .me, me: me, them: them, tint: RGB("#6c4488"), H: 192, floor: 150, clock: t)
            for y in 0..<150 { for x in 0..<192 { b.set(x, y, RGB("#3c2850")) } }
            lay(p, from: (0, 34), size: (108, 150), at: (42, 0))
            for y in 0..<150 { for x in 0..<42 { let i = ((34 + y) * 108) * 4, j = i + 107 * 4; b.set(x, y, RGB(p.data[i], p.data[i + 1], p.data[i + 2])); b.set(150 + x, y, RGB(p.data[j], p.data[j + 1], p.data[j + 2])) } }
        default:
            let L = TrapSwap.course(2)
            let fr = PlatformArt.Frame(level: L.level, theme: PlatformArt.trapTheme(0), top: 84, height: 150, t: t, clock: t)
            lay(painter.paint(fr), from: (0, 0), size: (192, 150), at: (0, 0))
        }
        return b
    }
}
