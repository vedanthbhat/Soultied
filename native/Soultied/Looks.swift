import SwiftUI
import SoultiedCore

/*
 * The app's three looks. Cozy: paper cards and terracotta around the room's warm dark, like the website.
 * Starlight: the dusk-by-the-sea sky from Soultied's videos and store art, deep purple with pixel stars and a
 * moon, lavender moon-paper cards and violet buttons. Christmas: a snowy pine night, snow-white cards, cranberry
 * and pine buttons with snow on top, and holly by every title. The room itself is the same in all three (the
 * Christmas look decorates it). Each phone keeps its own look; Us > The app's look switches it.
 *
 * From 1 December to 6 January the Christmas look is on by itself, unless someone picks a look that season;
 * after the 6th, a phone that never picked goes back to its own look. In the season the other looks get a switch
 * for the room's tree, lights and snow.
 */

enum AppLook: String, CaseIterable, Identifiable {
    case cozy, starlight, christmas
    var id: String { rawValue }

    /// the look a phone starts with until it picks one (change this line to change the default)
    static let standard: AppLook = .cozy

    var name: String {
        switch self {
        case .cozy: return "Cozy"
        case .starlight: return "Starlight"
        case .christmas: return "Christmas"
        }
    }
    var line: String {
        switch self {
        case .cozy: return "Paper and terracotta, by the fire"
        case .starlight: return "Dusk purple, under the stars"
        case .christmas: return "Pine, cranberry and snow"
        }
    }
    var palette: Palette {
        switch self {
        case .cozy: return .cozy
        case .starlight: return .starlight
        case .christmas: return .christmas
        }
    }

    fileprivate static let key = "soultied_look"
    /// the day (YYYY-MM-DD) the look was picked
    fileprivate static let dayKey = "soultied_look_day"
    /// this phone's look (-theme starlight picks one for the screenshots): at Christmas, the Christmas look unless
    /// one was picked since the season began
    static func saved() -> AppLook {
        if let t = Launch.theme.flatMap(AppLook.init) { return t }
        let d = UserDefaults.standard
        let picked = d.string(forKey: key).flatMap(AppLook.init)
        let today = Day.today()
        if Looks.christmasSeason() {
            let start = Launch.christmas ? "" : (Season.christmasStart(today) ?? "")
            if let p = picked, let day = d.string(forKey: dayKey), day >= start { return p }
            return .christmas
        }
        return picked ?? standard
    }
}

/// the colours a look is made of (Color.ink, Color.paper... read the one that's on)
struct Palette {
    let ink: Color
    let inkSoft: Color
    /// the shadowed edge of a dark button
    let inkDeep: Color
    let muted: Color
    let paper: Color
    let paper2: Color
    let paperShade: Color
    let paperHi: Color
    let paperInput: Color
    let terracotta: Color
    let terracottaD: Color
    let sage: Color
    let sageD: Color
    let thread: Color
    let butter: Color
    let cream: Color
    let room: Color
    let roomBrown: Color
    let night: Color
    /// a button you can't press yet, and its edge
    let disabled: Color
    let disabledD: Color
    /// your own lines in a chat
    let bubbleMine: Color
    /// the strip along the top of the Netflix and Prime screens
    let bar: Color

    /// the look that's on
    static var now: Palette = AppLook.saved().palette

    static let cozy = Palette(
        ink: Color(hex: "#2b1e1c"), inkSoft: Color(hex: "#3a2a26"), inkDeep: Color(hex: "#241816"), muted: Color(hex: "#7a5a48"),
        paper: Color(hex: "#f4e8d0"), paper2: Color(hex: "#eadbbd"), paperShade: Color(hex: "#d6c29c"),
        paperHi: Color(hex: "#fff8ea"), paperInput: Color(hex: "#fbf3e2"),
        terracotta: Color(hex: "#b8674f"), terracottaD: Color(hex: "#8f4b3a"), sage: Color(hex: "#8a9a72"), sageD: Color(hex: "#6a7856"),
        thread: Color(hex: "#a84f4b"), butter: Color(hex: "#e2b359"), cream: Color(hex: "#fff4e2"),
        room: Color(hex: "#1a1214"), roomBrown: Color(hex: "#1d1512"), night: Color(hex: "#2a2033"),
        disabled: Color(hex: "#b9a98f"), disabledD: Color(hex: "#9a8a70"), bubbleMine: Color(hex: "#f1e0c4"), bar: Color(hex: "#2a1f1a")
    )

    /// the store art's night: sky #1c1f3a to #51395f, moon cream, a violet for buttons and a sea-glass green
    static let starlight = Palette(
        ink: Color(hex: "#1d1a33"), inkSoft: Color(hex: "#2c2748"), inkDeep: Color(hex: "#14122a"), muted: Color(hex: "#625a7e"),
        paper: Color(hex: "#ece5f1"), paper2: Color(hex: "#ddd3e8"), paperShade: Color(hex: "#bdb0cf"),
        paperHi: Color(hex: "#f8f4fb"), paperInput: Color(hex: "#f3eef7"),
        terracotta: Color(hex: "#6e56a8"), terracottaD: Color(hex: "#533e8c"), sage: Color(hex: "#4f8a83"), sageD: Color(hex: "#3a6863"),
        thread: Color(hex: "#c95a52"), butter: Color(hex: "#f0c66e"), cream: Color(hex: "#fff6ea"),
        room: Color(hex: "#13132a"), roomBrown: Color(hex: "#15142b"), night: Color(hex: "#1c1f3a"),
        disabled: Color(hex: "#a9a0ba"), disabledD: Color(hex: "#8a809e"), bubbleMine: Color(hex: "#e1d5ee"), bar: Color(hex: "#1e1c36")
    )

    /// a snowy pine night: pine-black ink, snow-white paper, cranberry for the main buttons, pine for the go
    /// buttons, gold for the little lights (the website's [data-festive] red and pine, on snow)
    static let christmas = Palette(
        ink: Color(hex: "#1f2a24"), inkSoft: Color(hex: "#2b3830"), inkDeep: Color(hex: "#141c17"), muted: Color(hex: "#5d7062"),
        paper: Color(hex: "#f5f0e6"), paper2: Color(hex: "#e7dfcf"), paperShade: Color(hex: "#cbbfa6"),
        paperHi: Color(hex: "#fffdf8"), paperInput: Color(hex: "#fbf8f1"),
        terracotta: Color(hex: "#b8343b"), terracottaD: Color(hex: "#8a252b"), sage: Color(hex: "#3e7a50"), sageD: Color(hex: "#2c5b3a"),
        thread: Color(hex: "#c0392f"), butter: Color(hex: "#e5b64a"), cream: Color(hex: "#fff9f0"),
        room: Color(hex: "#0e1a17"), roomBrown: Color(hex: "#101a18"), night: Color(hex: "#132622"),
        disabled: Color(hex: "#b0a999"), disabledD: Color(hex: "#928b7b"), bubbleMine: Color(hex: "#efe4d2"), bar: Color(hex: "#15211c")
    )
}

/// the look that's on, for views to follow (switching it draws the app again, in the new colours)
@Observable
final class Looks {
    static let shared = Looks()
    private(set) var look = AppLook.saved()
    /// the room's Christmas taken down on this phone (in the Cozy and Starlight looks)
    private(set) var christmasOff = UserDefaults.standard.bool(forKey: Looks.christmasKey)
    private init() {}

    fileprivate static let christmasKey = "soultied_christmas_off"

    /// 1 December to 6 January (-christmas for the screenshots)
    static func christmasSeason() -> Bool { Launch.christmas || Season.christmas(Day.today()) }

    /// Christmas in the room: always in the Christmas look, and in the season unless it's been taken down
    var christmas: Bool { look == .christmas || (Looks.christmasSeason() && !christmasOff) }
    /// what the app's drawn in: a change draws it all again (SoultiedApp)
    var drawnIn: String { look.rawValue }

    func choose(_ l: AppLook) {
        let d = UserDefaults.standard
        d.set(l.rawValue, forKey: AppLook.key)
        d.set(Day.today(), forKey: AppLook.dayKey)
        guard l != look else { return }
        Palette.now = l.palette
        look = l
    }

    func setChristmas(_ on: Bool) {
        guard on == christmasOff else { return }
        UserDefaults.standard.set(!on, forKey: Looks.christmasKey)
        christmasOff = !on
    }
}

/* ---------- Starlight's sky ---------- */

/// deep purple going to dusk at the bottom in dithered pixel bands, and pixel stars (the same ones on every
/// screen). Drawn once for the screen's size; nothing in it moves. (The moon's up beside each screen's title.)
struct StarSky: View {
    private static let bands: [(at: CGFloat, color: Color)] = [
        (0, Color(hex: "#1c1f3a")), (0.5, Color(hex: "#232447")), (0.7, Color(hex: "#2b294f")),
        (0.84, Color(hex: "#352d55")), (0.94, Color(hex: "#433259")),
    ]
    fileprivate static let moonCream = Color(hex: "#f4e7c9")

    var body: some View {
        Canvas(opaque: true) { ctx, size in
            let px: CGFloat = 3
            let w = size.width, h = size.height
            func snap(_ v: CGFloat) -> CGFloat { (v / px).rounded() * px }

            // the bands, each with a dithered edge reaching up into the one above
            for (i, b) in Self.bands.enumerated() {
                let y0 = snap(b.at * h)
                let y1 = i + 1 < Self.bands.count ? snap(Self.bands[i + 1].at * h) : h
                ctx.fill(Path(CGRect(x: 0, y: y0, width: w, height: y1 - y0)), with: .color(b.color))
                guard i > 0 else { continue }
                var edge = Path()
                var x: CGFloat = 0
                while x < w {
                    edge.addRect(CGRect(x: x, y: y0 - px, width: px, height: px))
                    if Int(x / px) % 4 == 1 { edge.addRect(CGRect(x: x, y: y0 - px * 2, width: px, height: px)) }
                    x += px * 2
                }
                ctx.fill(edge, with: .color(b.color))
            }

            // the stars: a fixed scatter, thinning out towards the dusk
            var seed: UInt32 = 0x50_7C_1E
            func next() -> CGFloat {
                seed = seed &* 1_664_525 &+ 1_013_904_223
                return CGFloat(seed >> 8) / CGFloat(1 << 24)
            }
            let count = Int(w * h / 2300)
            for i in 0..<count {
                let x = snap(next() * w)
                let y = snap(pow(next(), 1.6) * h * 0.8)
                let bright = 0.3 + 0.6 * next()
                let c = Self.moonCream.opacity(Double(bright))
                ctx.fill(Path(CGRect(x: x, y: y, width: px, height: px)), with: .color(c))
                // one in eleven twinkles with a little cross
                if i % 11 == 0 {
                    var cross = Path()
                    for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                        cross.addRect(CGRect(x: x + CGFloat(dx) * px, y: y + CGFloat(dy) * px, width: px, height: px))
                    }
                    ctx.fill(cross, with: .color(Self.moonCream.opacity(Double(bright) * 0.45)))
                }
            }

        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Starlight's moon, in pixels, in a soft glow (beside a screen's title)
struct PixelMoon: View {
    var r: CGFloat = 15

    private static let shadeColor = Color(hex: "#e2cfa8")
    /// the craters, as (row × 100 + column) from the middle
    private static let craters: Set<Int> = [-102, -103, -202, -2, -101, 203, 202, 103]

    var body: some View {
        Canvas { ctx, size in
            let px: CGFloat = 3
            let cream = StarSky.moonCream
            let cx = (size.width / 2 / px).rounded() * px, cy = (size.height / 2 / px).rounded() * px
            ctx.fill(
                Path(ellipseIn: CGRect(x: cx - r * 2.4, y: cy - r * 2.4, width: r * 4.8, height: r * 4.8)),
                with: .radialGradient(
                    Gradient(colors: [cream.opacity(0.2), cream.opacity(0)]),
                    center: CGPoint(x: cx, y: cy), startRadius: r * 0.8, endRadius: r * 2.4
                )
            )
            var disc = Path()
            var shade = Path()
            let n = Int(r / px)
            for gy in -n...n {
                for gx in -n...n {
                    let dx = (CGFloat(gx) + 0.5) * px, dy = (CGFloat(gy) + 0.5) * px
                    guard dx * dx + dy * dy <= r * r else { continue }
                    let cell = CGRect(x: cx + CGFloat(gx) * px, y: cy + CGFloat(gy) * px, width: px, height: px)
                    // two craters, and a shaded lower-right edge
                    let crater = Self.craters.contains(gy * 100 + gx)
                    let rim = (dx + px) * (dx + px) + (dy + px) * (dy + px) > r * r && dx + dy > 0
                    if crater || rim { shade.addRect(cell) } else { disc.addRect(cell) }
                }
            }
            ctx.fill(disc, with: .color(cream))
            ctx.fill(shade, with: .color(Self.shadeColor))
        }
        .frame(width: r * 5, height: r * 5)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/* ---------- Christmas's night ---------- */

/// a snowy pine night: dark bands getting greener towards the bottom, a line of pine trees on a snowy hill, and
/// snowflakes (the same ones on every screen). Drawn once for the screen's size; nothing in it moves.
struct SnowSky: View {
    private static let bands: [(at: CGFloat, color: Color)] = [
        (0, Color(hex: "#0c1719")), (0.45, Color(hex: "#0f1e1d")), (0.65, Color(hex: "#132621")),
        (0.8, Color(hex: "#172e26")), (0.9, Color(hex: "#1b352b")),
    ]
    fileprivate static let snow = Color(hex: "#f2f5f4")
    private static let pine = Color(hex: "#0a1411")
    private static let drift = Color(hex: "#dfe6e6")
    private static let driftShade = Color(hex: "#b9c6c8")

    var body: some View {
        Canvas(opaque: true) { ctx, size in
            let px: CGFloat = 3
            let w = size.width, h = size.height
            func snap(_ v: CGFloat) -> CGFloat { (v / px).rounded() * px }

            for (i, b) in Self.bands.enumerated() {
                let y0 = snap(b.at * h)
                let y1 = i + 1 < Self.bands.count ? snap(Self.bands[i + 1].at * h) : h
                ctx.fill(Path(CGRect(x: 0, y: y0, width: w, height: y1 - y0)), with: .color(b.color))
                guard i > 0 else { continue }
                var edge = Path()
                var x: CGFloat = 0
                while x < w {
                    edge.addRect(CGRect(x: x, y: y0 - px, width: px, height: px))
                    if Int(x / px) % 4 == 1 { edge.addRect(CGRect(x: x, y: y0 - px * 2, width: px, height: px)) }
                    x += px * 2
                }
                ctx.fill(edge, with: .color(b.color))
            }

            var seed: UInt32 = 0x5E_A5_0E
            func next() -> CGFloat {
                seed = seed &* 1_664_525 &+ 1_013_904_223
                return CGFloat(seed >> 8) / CGFloat(1 << 24)
            }

            // the hill: snow along the bottom, with drifts
            let hill = snap(h * 0.94)
            var trees = Path()
            var x: CGFloat = -px * 4
            while x < w + px * 8 {
                // a pine: rows of pixels getting wider towards the ground
                let rows = Int(10 + next() * 12)
                let top = hill - CGFloat(rows) * px
                for r in 0..<rows {
                    let half = CGFloat(1 + r / 2 - (r % 4 == 3 ? 1 : 0))
                    trees.addRect(CGRect(x: snap(x) - half * px, y: top + CGFloat(r) * px, width: (half * 2 + 1) * px, height: px))
                }
                x += px * CGFloat(7 + Int(next() * 9))
            }
            ctx.fill(trees, with: .color(Self.pine))
            var ground = Path(CGRect(x: 0, y: hill, width: w, height: h - hill))
            var dx: CGFloat = 0
            while dx < w {
                let lump = CGFloat(Int(next() * 3))
                ground.addRect(CGRect(x: dx, y: hill - lump * px, width: px * 4, height: lump * px))
                dx += px * 4
            }
            ctx.fill(ground, with: .color(Self.drift))
            ctx.fill(Path(CGRect(x: 0, y: hill + px * 3, width: w, height: px)), with: .color(Self.driftShade))

            // the snowflakes
            let count = Int(w * h / 1900)
            for i in 0..<count {
                let fx = snap(next() * w)
                let fy = snap(next() * hill)
                let bright = 0.3 + 0.6 * next()
                ctx.fill(Path(CGRect(x: fx, y: fy, width: px, height: px)), with: .color(Self.snow.opacity(Double(bright))))
                // one in nine is a bigger flake: a little cross
                if i % 9 == 0 {
                    var cross = Path()
                    for (cx, cy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                        cross.addRect(CGRect(x: fx + CGFloat(cx) * px, y: fy + CGFloat(cy) * px, width: px, height: px))
                    }
                    ctx.fill(cross, with: .color(Self.snow.opacity(Double(bright) * 0.5)))
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// a sprig of holly in pixels: two spiky leaves and three berries (beside a screen's title, in the Christmas look)
struct PixelHolly: View {
    var px: CGFloat = 3

    private static let art = [
        "G..............G",
        "GG............GG",
        ".GGG........GGG.",
        "GGgGG......GGgGG",
        ".GGgGGG..GGGgGG.",
        "GGGGgGGRRGGgGGGG",
        "..GGGGRrRRGGGG..",
        "....GRRRRRRG....",
        "......RRrR......",
        ".......RR.......",
    ]
    private static let colors: [Character: Color] = [
        "G": Color(hex: "#4a8a5a"), "g": Color(hex: "#2c5b3a"), "R": Color(hex: "#c8373a"), "r": Color(hex: "#f29a8a"),
    ]

    var body: some View {
        Canvas { ctx, _ in
            for (y, row) in Self.art.enumerated() {
                for (x, ch) in row.enumerated() {
                    guard let c = Self.colors[ch] else { continue }
                    ctx.fill(Path(CGRect(x: CGFloat(x) * px, y: CGFloat(y) * px, width: px, height: px)), with: .color(c))
                }
            }
        }
        .frame(width: 16 * px, height: 10 * px)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// snow lying along the top of a button, with a lump or two and a drip down the front (the Christmas look)
struct SnowCap: View {
    var body: some View {
        Canvas { ctx, size in
            // (the canvas starts two pixels above the button, for the lumps)
            let px = PX, w = size.width, top = PX * 2
            func snap(_ v: CGFloat) -> CGFloat { (v / px).rounded() * px }
            guard w > px * 8 else { return }
            var snow = Path()
            // along the top edge
            snow.addRect(CGRect(x: px, y: top, width: w - px * 2, height: px))
            // lumps
            for (a, b) in [(0.08, 0.34), (0.58, 0.8)] {
                snow.addRect(CGRect(x: snap(w * a), y: top - px, width: snap(w * (b - a)), height: px))
            }
            snow.addRect(CGRect(x: snap(w * 0.16), y: top - px * 2, width: px * 3, height: px))
            // drips
            for (a, n) in [(0.2, 2), (0.47, 1), (0.86, 2)] {
                snow.addRect(CGRect(x: snap(w * a), y: top + px, width: px, height: px * CGFloat(n)))
            }
            ctx.fill(snow, with: .color(SnowSky.snow))
        }
        .frame(height: PX * 6)
        .padding(.top, -PX * 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/* ---------- picking one (Us) ---------- */

/// the home-screen icon: the season's (the heart in a Santa hat, `AppIcon`) or the plain heart (`AppIconClassic`,
/// an alternate icon: ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES in project.yml, drawn by scripts/ios-assets.mjs)
private struct IconChoice: View {
    @State private var classic = UIApplication.shared.alternateIconName == "AppIconClassic"

    var body: some View {
        if UIApplication.shared.supportsAlternateIcons {
            VStack(alignment: .leading, spacing: 8) {
                Text("Home-screen icon").font(.pxBodyBold).foregroundStyle(Color.inkSoft)
                HStack(spacing: 10) {
                    choice("Santa hat", isClassic: false)
                    choice("Classic", isClassic: true)
                }
            }
            .padding(.top, 4)
        }
    }

    private func choice(_ title: String, isClassic: Bool) -> some View {
        Button {
            guard classic != isClassic else { return }
            Haptics.select()
            UIApplication.shared.setAlternateIconName(isClassic ? "AppIconClassic" : nil) { error in
                if error == nil { DispatchQueue.main.async { classic = isClassic } }
            }
        } label: {
            Text(title)
        }
        .buttonStyle(.px(classic == isClassic ? .sage : .paper, small: true, wide: true))
        .accessibilityAddTraits(classic == isClassic ? .isSelected : [])
    }
}

struct LookPicker: View {
    @State private var looks = Looks.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("The app’s look").font(.pxHeading).foregroundStyle(Color.inkSoft)
            Text("Just for this phone. The room looks the same in both.").font(.pxSmall).foregroundStyle(Color.muted)
            HStack(spacing: 10) {
                ForEach(AppLook.allCases) { swatch($0) }
            }
            // in the season, for the other looks: Christmas in the room (the Christmas look always has it)
            if Looks.christmasSeason() && looks.look != .christmas {
                Toggle(isOn: Binding(get: { looks.christmas }, set: { on in
                    Haptics.select()
                    MainView.resume = .us
                    MainView.showLooks = true
                    withAnimation(.easeInOut(duration: 0.35)) { looks.setChristmas(on) }
                })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Christmas in the room").font(.pxBodyBold).foregroundStyle(Color.inkSoft)
                        Text("A tree, fairy lights and stockings in the room, snow outside. Just for this phone.").font(.pxTiny).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(Color.sage)
                .padding(.top, 4)
            }
            IconChoice()
        }
        .pxCard()
    }

    private func swatch(_ l: AppLook) -> some View {
        let on = looks.look == l
        let p = l.palette
        return Button {
            guard !on else { return }
            Haptics.select()
            // (the app's drawn again in the new colours: come back to Us, with the picker in view)
            MainView.resume = .us
            MainView.showLooks = true
            withAnimation(.easeInOut(duration: 0.35)) { looks.choose(l) }
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                // a little picture of it: its backdrop, a card and a button
                ZStack(alignment: .bottomLeading) {
                    if l == .starlight {
                        StarSky()
                    } else if l == .christmas {
                        SnowSky()
                    } else {
                        LinearGradient(colors: [Color(hex: "#3a2620"), p.room], startPoint: .top, endPoint: .bottom)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Rectangle().fill(p.paper).frame(height: 16).overlay(Rectangle().strokeBorder(p.ink, lineWidth: 2))
                        Rectangle().fill(p.terracotta).frame(width: 42, height: 12).overlay(Rectangle().strokeBorder(p.ink, lineWidth: 2))
                            .overlay(alignment: .top) { if l == .christmas { Rectangle().fill(SnowSky.snow).frame(height: 3).padding(.horizontal, 2) } }
                    }
                    .padding(8)
                }
                .frame(height: 74)
                .frame(maxWidth: .infinity)
                .clipped()
                .overlay(alignment: .topTrailing) {
                    if l == .starlight {
                        Rectangle().fill(Color(hex: "#f4e7c9")).frame(width: 9, height: 9).padding(10)
                    } else if l == .christmas {
                        PixelHolly(px: 2).padding(6)
                    } else {
                        Rectangle().fill(p.butter).frame(width: 7, height: 7).padding(11)
                    }
                }
                .overlay(Rectangle().strokeBorder(Color.ink, lineWidth: 2))
                // the "On" tag sits on the picture, so a long name ("Christmas") keeps the whole row on one line
                .overlay(alignment: .bottomTrailing) { if on { PixelTag(text: "On").padding(5) } }
                Text(l.name).font(.pxBodyBold).foregroundStyle(Color.inkSoft).lineLimit(1).minimumScaleFactor(0.7)
                Text(l.line).font(.pxTiny).foregroundStyle(Color.muted).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(on ? Color.paperHi : Color.paper2)
            .overlay(Rectangle().strokeBorder(on ? Color.terracotta : Color.paperShade, lineWidth: 3))
        }
        .buttonStyle(.press)
        .accessibilityLabel("\(l.name): \(l.line)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
