import Foundation
import SoultiedCore

/*
 * The glitch finder. Every level and every moving scene, watched the way a player sees it, frame by frame:
 *   edge     something that's on the screen when the whole level's painted, and isn't when only a screenful is
 *            (thrown away because its top, or its middle, is past the edge), or the other way round
 *   flicker  pixels that swap back and forth more than fourteen times a second
 *   pop      a frame that changes far more than the ones round it: something came or went at once
 *
 *   swift run -c release --package-path native/Glitches Glitch [edge] [flicker] [pop] [name…]
 *
 * native-ios.yml runs it before every build, and nothing goes to TestFlight if it finds anything (Vedanth, 30 Dec: the
 * beanstalk on Tied's first floor flickered and vanished, and had got through looking at stills).
 */
func part(_ x: Double) -> Double { x - x.rounded(.down) }
let args = Array(CommandLine.arguments.dropFirst())
let kinds = Set(args.filter { ["edge", "flicker", "pop"].contains($0) }), names = args.filter { !["edge", "flicker", "pop"].contains($0) }
func on(_ k: String) -> Bool { kinds.isEmpty || kinds.contains(k) }
func wanted(_ n: String) -> Bool { names.isEmpty || names.contains { n.contains($0) } }
let me = Wardrobe.defaultA, them = Wardrobe.defaultB
var found = 0
func say(_ s: String) { found += 1; print(s); fflush(stdout) }
@inline(__always) func px(_ b: PixelBuffer, _ i: Int) -> UInt32 { UInt32(b.data[i * 4]) << 16 | UInt32(b.data[i * 4 + 1]) << 8 | UInt32(b.data[i * 4 + 2]) }

struct Lv { let name: String; let full: Platform.Level; let bare: Platform.Level; let theme: PlatformArt.Theme; var trust: TrustFall.Level? = nil; var water: ((Double) -> Double)? = nil }
var levels: [Lv] = []
func bare(_ r: [String]) -> [String] { r.map { String($0.map { "*cg".contains($0) ? "." : $0 }) } }
for (i, d) in Tied.placeDefs.enumerated() {
    let f = Tied.floor(i)
    levels.append(Lv(name: "tied\(i + 1) \(d.name)", full: f.level, bare: Platform.Level(name: d.name, line: "", rows: bare(d.rows), movers: [], gravity: d.gravity), theme: PlatformArt.theme(f), water: f.tide.speed > 0 ? { Tied.tideAt(f, $0) } : nil))
}
for (i, d) in TrapSwap.machineDefs.enumerated() { levels.append(Lv(name: "trap\(i + 1) \(d.name)", full: TrapSwap.allCourses[i].level, bare: Platform.Level(name: d.name, line: "", rows: bare(d.rows), movers: [], gravity: d.gravity), theme: PlatformArt.trapTheme(i))) }
for (i, d) in TrustFall.roomDefs.enumerated() { levels.append(Lv(name: "trust\(i + 1) \(d.name)", full: TrustFall.level(i).level, bare: Platform.Level(name: d.name, line: "", rows: bare(d.rows), movers: [], gravity: d.gravity), theme: PlatformArt.trustTheme(i), trust: TrustFall.level(i))) }
levels = levels.filter { wanted($0.name) }

let T = PlatformArt.T
func frame(_ v: Lv, _ L: Platform.Level, top: Double, h: Int, t: Double) -> PlatformArt.Frame {
    var fr = PlatformArt.Frame(level: L, theme: v.theme, top: top, height: h, t: t, clock: t)
    fr.trust = v.trust; fr.seer = v.trust != nil
    fr.water = v.water?(t)
    return fr
}
let P = PlatformArt.Painter()

/* ---------- things that go at the edge ---------- */
if on("edge") {
    for v in levels {
        let all = v.full.height * T
        var worst: [Int: (n: Int, at: String)] = [:]
        for t in stride(from: 0.3, to: 14, by: 0.77) {
            // everything that isn't the place itself: what's different with it all taken out
            // (and the seventy-odd rows under it that the thumbs cover: the camera goes down that far)
            let A = P.paint(frame(v, v.full, top: 0, h: all + 80, t: t)), a = P.paint(frame(v, v.bare, top: 0, h: all + 80, t: t))
            for (H, step) in [(416, 38), (330, 46)] { for top in stride(from: 0, through: Swift.max(0, all + 76 - H), by: step) {
                let B = P.paint(frame(v, v.full, top: Double(top) / Double(PlatformArt.S), h: H, t: t)), b = P.paint(frame(v, v.bare, top: Double(top) / Double(PlatformArt.S), h: H, t: t))
                var n = 0, x0 = 999, x1 = -1, y0 = 9999, y1 = -1
                for y in 0..<H { for x in 0..<B.w { let i = y * B.w + x, j = (y + top) * B.w + x; // (where the backdrop behind happens to be the same, what's in front of it has to be too)
                    if px(a, j) == px(b, i), px(A, j) != px(B, i) { n += 1; x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } } }
                if n > 60 { let k = (y0 + top) / 60; if (worst[k]?.n ?? 0) < n { worst[k] = (n, String(format: "t=%.2f top=%d", t, top) + " x\(x0)-\(x1) y\(y0)-\(y1) of the screen \(H) high") } }
            } }
        }
        if let w = worst.values.max(by: { $0.n < $1.n }) { say("EDGE    \(v.name): \(w.n) px, \(w.at) (\(worst.count) places)") }
    }
}

/* ---------- flicker and pops ---------- */
/// watches a scene for `secs`, `fps` frames a second
func watch(_ name: String, secs: Double = 9, from: Double = -0.5, fps: Double = 60, flick: Bool = on("flicker"), pop: Bool = on("pop"), _ paint: (Double) -> PixelBuffer) {
    guard flick || pop else { return }
    var last: PixelBuffer?, w = 0, h = 0
    var before: [UInt32] = [], swaps: [UInt16] = [], changes: [(Double, Int, String)] = []
    var hot: [Int: Int] = [:], window = 0
    var hits: [(Double, Int, String)] = []
    let N = Int(secs * fps)
    for f in 0..<N {
        let t = from + Double(f) / fps, b = paint(t)
        guard let p = last else { last = b; w = b.w; h = b.h; before = [UInt32](repeating: .max, count: w * h); swaps = [UInt16](repeating: 0, count: w * h); continue }
        if b.w != w || b.h != h { say("SIZE    \(name) changes size"); return }
        var n = 0, x0 = 999, x1 = -1, y0 = 9999, y1 = -1
        for i in 0..<(w * h) {
            let c = px(b, i), q = px(p, i)
            if c != q {
                n += 1
                if c == before[i] { swaps[i] += 1 }
                before[i] = q
                let x = i % w, y = i / w; x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
            }
        }
        changes.append((t, n, "x\(x0)-\(x1) y\(y0)-\(y1)"))
        window += 1
        if window == Int(fps) {
            var m = 0, a0 = 999, a1 = -1, b0 = 9999, b1 = -1
            for i in 0..<(w * h) { if swaps[i] > 14 { m += 1; let x = i % w, y = i / w; a0 = min(a0, x); a1 = max(a1, x); b0 = min(b0, y); b1 = max(b1, y) }; swaps[i] = 0 }
            if m > 24 { hits.append((t, m, "x\(a0)-\(a1) y\(b0)-\(b1)")) }
            window = 0
        }
        last = b
    }
    if flick, let k = hits.max(by: { $0.1 < $1.1 }) { say("FLICKER \(name): \(k.1) px at \(String(format: "%.1f", k.0))s, \(k.2) (\(hits.count) of \(Int(secs)) seconds)") }
    if pop {
        // against the half second round it
        var bad: [(Double, Int, String, Int)] = []
        for i in changes.indices { let r = changes[max(0, i - 15)...min(changes.count - 1, i + 15)].map(\.1).sorted(), mid = r[r.count * 3 / 4]; if changes[i].1 > mid * 3 + 500 { bad.append((changes[i].0, changes[i].1, changes[i].2, mid)) } }
        if let k = bad.max(by: { $0.1 < $1.1 }) { say("POP     \(name): \(k.1) px in one frame (usually \(k.3)) at \(String(format: "%.2f", k.0))s, \(k.2) (\(bad.count) times: \(bad.prefix(6).map { String(format: "%.2f", $0.0) }.joined(separator: " ")))") }
    }
}
if on("flicker") || on("pop") {
    for v in levels {
        let all = Double(v.full.height * 8)
        // the whole level at once, from the countdown on
        watch(v.name, secs: 14, from: -2) { P.paint(frame(v, v.full, top: 0, h: v.full.height * T, t: $0)) }
        _ = all
    }
    if names.isEmpty || names.contains("scenes") {
        // (a poster changes pose in one frame, and it's meant to: here only flicker is wrong)
        for k in GameKind.allCases { watch("poster \(k)", secs: 8, fps: 30, pop: false) { GamePosters.art(k, me: me, them: them, clock: $0)! } }
        watch("poster escape", fps: 30, pop: false) { GamePosters.escape(me: me, them: them, clock: $0) }
        for (n, w) in [("me", VictoryArt.Who.me), ("them", .them), ("both", .both), ("nobody", .nobody)] { watch("podium \(n)", secs: 8, pop: false) { VictoryArt.paint(won: w, me: me, them: them, tint: RGB("#6c4488"), stars: n == "both" ? 3 : nil, clock: $0) } }
        for s in [Side.a, .b] { watch("ludo town \(s)", fps: 30, pop: false) { LudoTownArt.paint(me: s, clock: $0) } }
        for q in QuestId.allCases { for s in [Side.a, .b] { for fl in [[], ["planted", "books", "wound", "lit", "power", "stop"]] { var st = QuestState(run: "p", startedAt: 0); for f in fl { st.flags[f] = 1 }; watch("quest \(q) \(s)\(fl.isEmpty ? "" : " later")", fps: 30, pop: false) { QuestArt.paint(q, s, st, H: 230, me: QuestArt.Who(look: me, x: 60), them: nil, clock: $0) } } } }
    }
}
/* ---------- the other games, being played ---------- */
if on("flicker"), names.isEmpty || names.contains("games") {
    let pt = PlatformArt.Painter(), H = 425
    for i in 0..<Halfway.levelCount { let L = Halfway.level(i); watch("halfway \(i + 1)", secs: 6, pop: false) { HalfwayArt.paint(L, t: $0, me: .init(look: me, pos: Halfway.start(.a)), them: .init(look: them, pos: Halfway.start(.b)), flip: false, clock: $0, painter: pt) } }
    // Kitchen Rush, both of you played by the computer
    for side in [Side.a, .b] {
        let k = Kitchen(from: { 6 }), stage = KitchenStage(), l = KitchenArt.Layout(height: H, top: 45, bottom: 8)
        var rng = Shuffle.Rng(11), st = k.initial({ rng.next() }, now: 0), at = [Side.a: 0.0, .b: 0.0]
        watch("kitchen \(side)", secs: 45, from: 0, pop: false) { t in
            let now = t * 1000
            if let n = k.tick(st, now: now) { st = n }
            for s in [Side.a, .b] where now - at[s]! > 260 { at[s] = now; if let a = k.bot(st, s, now: now), let n = k.act(st, s, a, now: now) { st = n } }
            return stage.paint(st, now: now, clock: t, layout: l, mine: side, looks: [.a: me, .b: them])
        }
    }
    for call in ["", "heave", "hold"] { let st = TugStage(); watch("tug \(call)", secs: 6, from: 0, pop: false) { var l = TugStage.Look(pos: 0.4 * sin($0)); l.call = call; l.tapped = part($0 * 6) / 6; l.theirs = part($0 * 5) / 5; return st.paint(l, me: me, them: them, H: H, top: 26, clock: $0) } }
    for lamp in 0..<3 { let st = DrawStage(); watch("quick draw \(lamp)", secs: 6, from: 0, pop: false) { var l = DrawStage.Look(); if lamp == 1 { l.lamp = .lit; l.litAge = $0; l.mine = true }; if lamp == 2 { l.lamp = .flicker }; return st.paint(l, me: me, them: them, H: H, clock: $0) } }
    do { let st = HandsStage(); watch("paper scissors stone", secs: 6, from: 0, pop: false) { st.paint(HandsStage.Look(), me: me, them: them, H: H, clock: $0) } }
    do { let st = CopyStage(); watch("copy me", secs: 6, from: 0, pop: false) { var l = CopyStage.Look(); l.length = 9; l.beat = Int($0 / 0.55) % 9; l.age = part($0 / 0.55) * 0.55; l.by = 1; l.turn = 1; return st.paint(l, me: me, them: them, H: H, top: 26, clock: $0) } }
    for i in 0..<Snack.houseCount { let st = Snack(plus: true, start: i).initial({ 0.4 }, now: 0); watch("snack \(i + 1)", secs: 8, from: 0, pop: false) { SnackArt.paint(Snack.house(i), eaten: [], chasers: st.chasers, people: [], flare: false, clock: $0, painter: pt) } }
}
print(found == 0 ? "NOTHING FOUND" : "\(found) found")
exit(found == 0 ? 0 : 1)
