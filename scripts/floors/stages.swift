import Foundation
import SoultiedCore
let out = CommandLine.arguments[1], only = CommandLine.arguments.count > 2 ? Set(CommandLine.arguments[2].split(separator: ",").map(String.init)) : nil
let me = Wardrobe.defaultA, them = Wardrobe.defaultB, H = 425, top = 26
var n = 0
func save(_ name: String, _ b: PixelBuffer) { try! Data(b.data).write(to: URL(fileURLWithPath: "\(out)/\(name)-\(b.w)x\(b.h).raw")) }
func want(_ s: String) -> Bool { only?.contains(s) ?? true }
if want("tug") {
    for (i, (pos, call, end)) in ([(0.0, "", nil), (0.5, "heave", nil), (-0.9, "hold", nil), (1.0, "", 1), (-1.0, "", -1)] as [(Double, String, Int?)]).enumerated() {
        let st = TugStage(); var l = TugStage.Look(pos: pos); l.call = call; l.end = end; l.endAge = 1.2; l.tapped = 0.02; l.theirs = 0.02
        var b = st.paint(l, me: me, them: them, H: H, top: top, clock: 1)
        for k in 0..<40 { b = st.paint(l, me: me, them: them, H: H, top: top, clock: 1 + Double(k) * 0.016) }
        save("tug\(i)", b)
    }
}
if want("draw") {
    for i in 0..<4 {
        let st = DrawStage(); var l = DrawStage.Look()
        if i == 1 { l.lamp = .lit; l.litAge = 0.1; l.mine = true }
        if i == 2 { l.lamp = .flicker }
        if i == 3 { l.lamp = .lit; l.litAge = 1; l.won = -1; l.age = 1 }
        save("draw\(i)", st.paint(l, me: me, them: them, H: H, clock: 3.2 + Double(i)))
    }
}
if want("hands") {
    for i in 0..<4 {
        let st = HandsStage(); var l = HandsStage.Look()
        if i == 1 { l.mine = .paper; l.theyPicked = true; l.stake = 2 }
        if i == 2 { l.mine = .paper; l.theirs = .stone; l.shown = true; l.age = 0.9; l.won = 1 }
        if i == 3 { l.mine = .scissors; l.theirs = .scissors; l.shown = true; l.age = 0.2 }
        save("hands\(i)", st.paint(l, me: me, them: them, H: H, clock: 0.4 + Double(i)))
    }
    for h in Rps.hands { save("btn-\(h.rawValue)", HandsStage.button(h, me)) }
}
if want("copy") {
    for i in 0..<8 {
        let st = CopyStage(); var l = CopyStage.Look(); l.length = 9; l.done = i; l.turn = i % 2 == 0 ? 1 : -1
        if i < 6 { l.beat = i; l.age = 0.35; l.by = l.turn } else if i == 6 { l.beat = 2; l.ok = false; l.age = 0.4; l.by = 1 }
        save("copy\(i)", st.paint(l, me: me, them: them, H: H, top: top, clock: 2 + Double(i)))
    }
}

if want("board") {
    var r = Shuffle.Rng(7); let rnd = { r.next() }
    func play(_ k: GameKind, _ n: Int) -> Match { var m = k == .fireflies ? Play.newFireflies(.a) : k == .noughts ? Play.newNoughts(.a) : k == .fence ? Play.newFence(.a) : k == .lanterns ? Play.newLanterns(.a) : Play.newBoats(.a)
        for _ in 0..<n { for s in [Side.a, .b] where m.status != .over { if m.turn == s || m.status == .setup { if let x = Play.botAct(m, s, rnd) { m = x } } } }; return m }
    var m = play(.fireflies, 9); var f = Fireflies.State(m.state)
    save("board-jar1", BoardArt.jar(f.board, line: nil, last: f.lastCell, age: 3, turn: true, seat: .a, clock: 1))
    m = play(.fireflies, 40); f = Fireflies.State(m.state); save("board-jar2", BoardArt.jar(f.board, line: f.line, last: f.lastCell, age: 3, turn: false, seat: .a, clock: 1.2))
    m = play(.noughts, 3); var n = Noughts.State(m.state); save("board-n1", BoardArt.noughts(n.board, line: [], fading: n.fading(.a), last: n.lastCell, age: 3, turn: true, clock: 1))
    save("board-n2", BoardArt.noughts("a.b.ab.ba", line: [0, 4, 8], fading: nil, last: 8, age: 3, turn: false, clock: 1.2)); _ = n
    n = Noughts.State(m.state)
    m = play(.fence, 18); var g = Fence.State(m.state); save("board-f1", BoardArt.garden(g, age: 3, turn: true, seat: .a, clock: 1))
    m = play(.fence, 27); g = Fence.State(m.state); save("board-f2", BoardArt.garden(g, age: 0.3, turn: false, seat: .a, clock: 2))
    m = play(.lanterns, 10); var l = Lanterns.State(m.state); save("board-l1", BoardArt.river(l, age: 3, turn: true, seat: .a, over: false, clock: 1))
    m = play(.lanterns, 22); l = Lanterns.State(m.state); save("board-l2", BoardArt.river(l, age: 0.35, turn: false, seat: .a, over: false, clock: 2))
    m = play(.boats, 22); let o = Boats.State(m.state)
    let sk = Boats.sunk(o.fleets[.a], o.shots[.b]!), up = o.fleets[.a]!.filter { !sk.contains($0) }
    save("board-p1", BoardArt.pond(boats: up, soggy: sk, shots: o.shots[.b]!, last: nil, age: 3, aim: false, mine: true, clock: 1))
    let s2 = Boats.sunk(o.fleets[.b], o.shots[.a]!)
    save("board-p2", BoardArt.pond(boats: [], soggy: s2, shots: o.shots[.a]!, last: o.lastShot?.cell, age: 0.5, aim: true, mine: false, clock: 1))
}

if want("coast") {
    for (i, (w, h)) in [(393.0, 852.0), (375.0, 667.0), (820.0, 1180.0)].enumerated() {
        let st = CoasterStage(), f = CoasterStage.Fit(width: w, height: h, top: i == 1 ? 120 : 145)
        var l = CoasterStage.Look(cap: (60, 70), mine: (50, 130), theirs: (45, 25)); l.trail = (0..<8).map { (60 - Double($0) * 3, 70 + Double($0) * 5) }; l.heat = [0.2, 0.9, 0.5][i]; l.hits = [(45, 38, 0.1)]
        if i == 1 { l.goal = 1; l.goalAge = 0.4 }
        save("coast\(i)", st.paint(l, me: me, them: them, tones: (.a, .b), fit: f, clock: 1))
    }
}

if want("speed") {
    func time(_ n: String, _ f: (Double) -> Void) { f(0); let t = Date(); for i in 0..<200 { f(Double(i) * 0.03) }; print(n, String(format: "%.2f ms", Date().timeIntervalSince(t) * 5)) }
    let a = TugStage(), d = DrawStage(), h = HandsStage(), c = CopyStage(), co = CoasterStage(), fit = CoasterStage.Fit(width: 393, height: 852, top: 145)
    time("tug") { var l = TugStage.Look(pos: 0.2); l.tapped = 0.1; _ = a.paint(l, me: me, them: them, H: H, top: 40, clock: $0) }
    time("draw") { var l = DrawStage.Look(); l.lamp = .lit; l.litAge = 0.2; _ = d.paint(l, me: me, them: them, H: H, clock: $0) }
    time("hands") { _ = h.paint(HandsStage.Look(), me: me, them: them, H: H, clock: $0) }
    time("copy") { var l = CopyStage.Look(); l.length = 12; _ = c.paint(l, me: me, them: them, H: H, top: 50, clock: $0) }
    time("coasters") { _ = co.paint(CoasterStage.Look(cap: (50, 60), mine: (50, 130), theirs: (50, 20)), me: me, them: them, tones: (.a, .b), fit: fit, clock: $0) }
    let full = String(repeating: "ab", count: 21)
    time("jar") { _ = BoardArt.jar(full, line: nil, last: 3, age: 2, turn: false, seat: .a, clock: $0) }
    var ls = Lanterns.State(starter: .a); ls.board = String(repeating: "ab", count: 32)
    time("river") { _ = BoardArt.river(ls, age: 2, turn: false, seat: .a, over: false, clock: $0) }
    time("garden") { _ = BoardArt.garden(Fence.State(), age: 2, turn: true, seat: .a, clock: $0) }
    time("pond") { _ = BoardArt.pond(boats: [Boats.Boat(x: 0, y: 0, len: 4, down: false)], soggy: [], shots: String(repeating: "xo", count: 32), last: 3, age: 2, aim: true, mine: false, clock: $0) }
    time("noughts") { _ = BoardArt.noughts("ab.ab.a..", line: [], fading: 0, last: 1, age: 2, turn: true, clock: $0) }
    let L = Halfway.level(11), pt = PlatformArt.Painter()
    time("halfway night") { _ = HalfwayArt.paint(L, t: $0, me: .init(look: me, pos: Halfway.start(.a)), them: nil, flip: false, clock: $0, painter: pt) }
    for k in [GameKind.fireflies, .tug, .boats] { time("poster \(k)") { _ = GamePosters.art(k, me: me, them: them, clock: $0) } }
}

if want("arms") {
    // a figure on its own, to see where its shoulders and arms are
    for (n, l) in [("a", me), ("b", them)] { let r = renderCharacter(l, .stand); print(n, r.anchor, r.headTop, r.buf.w, r.buf.h); save("arms-fig\(n)", r.buf) }
    let st = DrawStage(); var l = DrawStage.Look(); l.lamp = .lit; l.litAge = 0.1; l.mine = true
    func crop(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ h: Int) -> PixelBuffer { let o = PixelBuffer(w, h); for j in 0..<h { for i in 0..<w { let q = ((y + j) * b.w + x + i) * 4; o.set(i, j, RGB(b.data[q], b.data[q + 1], b.data[q + 2])) } }; return o }
    let g = Int(Double(H) * 0.72)
    save("arms-draw", crop(st.paint(l, me: me, them: them, H: H, clock: 4.2), 14, g - 16, 168, 70))
}

if want("posters") {
    for k in GameKind.allCases { for c in [1.0, 4.6] { if let b = GamePosters.art(k, me: me, them: them, clock: c) { save("post-\(k)-\(Int(c))", b) } } }
    save("post-zescape", GamePosters.escape(me: me, them: them, clock: 1))
}

if want("beats") {
    for i in [0, 4] { for (n, t) in [0.1, 0.2, 0.3, 0.375].enumerated() { let st = CopyStage(); var l = CopyStage.Look(); l.length = 3; l.beat = i; l.age = t; let q = st.paint(l, me: me, them: them, H: H, top: 26, clock: 2), o = PixelBuffer(64, 58); for j in 0..<58 { for x in 0..<64 { let k = ((CopyStage.boards(H) - 42 + j) * q.w + 66 + x) * 4; o.set(x, j, RGB(q.data[k], q.data[k + 1], q.data[k + 2])) } }; save("beat\(i)-\(n)", o) } }
}

if want("zoom") {
    func crop(_ n: String, _ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int = 64, _ h: Int = 58) { let o = PixelBuffer(w, h); for j in 0..<h { for i in 0..<w where x + i >= 0 && x + i < b.w && y + j >= 0 && y + j < b.h { let q = ((y + j) * b.w + x + i) * 4; o.set(i, j, RGB(b.data[q], b.data[q + 1], b.data[q + 2])) } }; save("z-\(n)", o) }
    func P(_ k: GameKind, _ c: Double = 1) -> PixelBuffer { GamePosters.art(k, me: me, them: them, clock: c)! }
    let g = TugStage.ground(H)
    for (n, pos, end) in [("tugA", 0.0, nil), ("tugB", 1.0, 1), ("tugC", -1.0, -1)] as [(String, Double, Int?)] { let st = TugStage(); var l = TugStage.Look(pos: pos); l.end = end; l.endAge = 1.2; l.tapped = 0.02; var b = st.paint(l, me: me, them: them, H: H, top: 26, clock: 1); for k in 0..<40 { b = st.paint(l, me: me, them: them, H: H, top: 26, clock: 1 + Double(k) * 0.016) }; crop(n + "1", b, 12, g - 46); crop(n + "2", b, 120, g - 46) }
    let dg = Int(Double(H) * 0.72) + 44
    for i in 0..<3 { let st = DrawStage(); var l = DrawStage.Look(); if i == 1 { l.lamp = .lit; l.litAge = 0.1; l.mine = true; l.theirs = true }; if i == 2 { l.won = 1; l.age = 1 }; let b = st.paint(l, me: me, them: them, H: H, clock: 3.2); crop("draw\(i)1", b, 14, dg - 52); crop("draw\(i)2", b, 120, dg - 52) }
    for i in 0..<6 { let st = CopyStage(); var l = CopyStage.Look(); l.length = 3; l.beat = i; l.age = 0.375; l.by = i % 2 == 0 ? 1 : -1; l.turn = l.by; crop("copy\(i)", st.paint(l, me: me, them: them, H: H, top: 26, clock: 2), 66, CopyStage.boards(H) - 48) }
    let hs = HandsStage(); var hl = HandsStage.Look(); hl.shown = true; hl.mine = .paper; hl.theirs = .stone; hl.age = 1; hl.won = 1; crop("hands", hs.paint(hl, me: me, them: them, H: H, clock: 1.1), 4, Int(Double(H) * 0.6) - 50)
    for (k, a, y) in [(GameKind.boats, [0, 128], 54), (.carrom, [0, 128], 50), (.coasters, [20, 110], 26), (.copyme, [64], 54), (.doodle, [36], 46), (.fence, [0, 128], 54), (.fireflies, [22, 118], 54), (.guesswho, [130], 54), (.lanterns, [66], 54), (.ludo, [6, 128], 46), (.noughts, [6, 130], 54), (.quickdraw, [30, 100], 54), (.snack, [30], 54), (.tug, [16, 112], 54)] as [(GameKind, [Int], Int)] { for (i, x) in a.enumerated() { crop("p-\(k)\(i)", P(k), x, y) } }
    crop("p-quickdrawlit", P(.quickdraw, 2.9), 30, 54)
    let es = GamePosters.escape(me: me, them: them, clock: 1); crop("p-esc0", es, 14, 54); crop("p-esc1", es, 112, 54)
}



if want("cmfilm") {
    // Copy Me's stage for a short game, 20 pictures a second: (when, beat, who, how long the chain is, how far along, whose turn after)
    let taps: [(Double, Int, Int, Int, Int, Int)] = [(0.9, 0, 1, 1, 0, -1), (2.0, 0, -1, 1, 1, -1), (2.9, 5, -1, 2, 0, 1), (4.0, 0, 1, 2, 1, 1), (4.8, 5, 1, 2, 2, 1), (5.6, 1, 1, 3, 0, -1)]
    let st = CopyStage()
    for n in 0..<130 {
        let t = Double(n) / 20; var l = CopyStage.Look(); l.turn = 1
        if let p = taps.last(where: { $0.0 <= t }) { l.beat = p.1; l.by = p.2; l.age = t - p.0; l.length = p.3; l.done = p.4; l.turn = l.age < 0.75 ? p.2 : p.5 }
        let b = st.paint(l, me: me, them: them, H: 426, top: 62, clock: 1 + t)
        try! Data(b.data).write(to: URL(fileURLWithPath: "\(out)/f\(String(format: "%03d", n))-\(b.w)x\(b.h).raw"))
    }
}

if want("qdfilm") {
    // Quick Draw's stage for one round, 20 pictures a second: the wait, the lamp, you're first
    let st = DrawStage()
    for n in 0..<130 {
        let t = Double(n) / 20; var l = DrawStage.Look()
        l.lamp = t < 1.6 ? .dark : .lit; l.litAge = t < 1.6 ? 9 : t - 1.6; l.mine = t >= 1.85; l.theirs = t >= 2.0
        if t >= 2.3 { l.won = 1; l.age = t - 2.3 }
        let b = st.paint(l, me: me, them: them, H: 426, clock: 1 + t)
        try! Data(b.data).write(to: URL(fileURLWithPath: "\(out)/f\(String(format: "%03d", n))-\(b.w)x\(b.h).raw"))
    }
}

if want("victory") {
    func put(_ n: String, _ b: PixelBuffer) { try! Data(b.data).write(to: URL(fileURLWithPath: "\(out)/\(n)-\(b.w)x\(b.h).raw")) }
    put("a-me", VictoryArt.paint(won: .me, me: me, them: them, tint: RGB("#b8407a"), clock: 1.12))
    put("b-them", VictoryArt.paint(won: .them, me: me, them: them, tint: RGB("#3e6f8a"), clock: 1.5))
    put("c-both", VictoryArt.paint(won: .both, me: me, them: them, tint: RGB("#5d7a48"), stars: 2, clock: 1.1))
    put("d-draw", VictoryArt.paint(won: .nobody, me: me, them: them, tint: RGB("#8f4b3a"), clock: 1.1))
}

// whole levels, top to bottom: tower (Tied), trust, trap
for (k, n) in [("tower", Tied.floorCount), ("trust", TrustFall.levelCount), ("trap", TrapSwap.allCourses.count)] where want(k) {
    for i in 0..<n {
        let L = k == "tower" ? Tied.floor(i).level : k == "trust" ? TrustFall.level(i).level : TrapSwap.allCourses[i].level
        var fr = PlatformArt.Frame(level: L, theme: k == "tower" ? PlatformArt.theme(Tied.floor(i)) : k == "trust" ? PlatformArt.trustTheme(i) : PlatformArt.trapTheme(i), top: 0, height: L.height * PlatformArt.T, t: 1.3, clock: 1.3)
        let a = L.spawn[.a]!, z = L.spawn[.b]!
        fr.runners = [PlatformArt.Runner(look: me, x: a.x, y: a.y, vx: 0, vy: 0, g: true, f: 1, walk: 0), PlatformArt.Runner(look: them, x: z.x, y: z.y, vx: 0, vy: 0, g: true, f: -1, walk: 0)]
        if k == "tower" { fr.keepsake = Tied.floor(i).keepsake; if Tied.floor(i).tide.speed > 0 { fr.water = Tied.tideAt(Tied.floor(i), 6) } }
        if k == "trust" { fr.trust = TrustFall.level(i); fr.seer = true; if TrustFall.level(i).rise > 0 { fr.rising = Double(L.height) * 8 - 10 } }
        let b = PlatformArt.Painter().paint(fr)
        try! Data(b.data).write(to: URL(fileURLWithPath: "\(out)/\(String(format: "%02d", i))-\(b.w)x\(b.h).raw"))
    }
}

// climbs every new level by itself, to be sure there's always a way: solve [tied|trap|trust][number]
func climb(_ name: String, _ L: Platform.Level, from side: Side, rise: (Double) -> Double, down: Bool = false, air: Double = 0, cap: Int = 1_500_000, path: Bool = false, dodge: Bool = true) -> [Double]? {
    struct N { var b: Platform.Body; var t: Double; var from: Int; var how: Int }
    let began = Date(); var ns = [N(b: Platform.spawn(L, side), t: 0, from: -1, how: 0)], seen = Set<Int>(), done = -1, best = down ? -1e9 : 1e9
    var heap: [[Int]] = Array(repeating: [], count: L.height + 4)
    func bucket(_ b: Platform.Body) -> Int { let k = max(0, min(L.height + 3, Int(b.y / 8) + 1)); return down ? L.height + 3 - k : k }
    heap[bucket(ns[0].b)].append(0)
    var heads = Array(repeating: 0, count: heap.count), turn = 0, rng = SystemRandomNumberGenerator()
    func run(_ n: N, _ how: Int, each: ((Platform.Body, Int) -> Void)? = nil) -> (N, Bool, Bool) {
        var b = n.b, t = n.t, door = false; let dir = how % 3 - 1, jump = how >= 3
        for k in 0..<12 {
            t += Platform.step
            let env = Platform.Env(t: t, bottom: rise(t))
            let o = Platform.stepBody(L, b, Platform.Input(dir: dir, jump: jump && k == 0), L.rockets.isEmpty ? nil : Platform.Other(x: b.x, y: b.y, g: b.g), open: true, env: env, rules: Platform.Rules(rope: 0, heads: .none))
            b = o.c; each?(b, k)
            if o.hurt { return (N(b: b, t: t, from: 0, how: how), true, false) }
            if o.door && b.g { door = true; break }
        }
        return (N(b: b, t: t, from: 0, how: how), false, door)
    }
    while ns.count < cap {
        turn += 1; var pick = -1
        if turn % 4 == 1 { let r = Int.random(in: 0..<heap.count, using: &rng); if heads[r] < heap[r].count { pick = r } }
        if pick < 0 { for k in (turn % 4 == 0 ? Array((0..<heap.count).reversed()) : Array(0..<heap.count)) where heads[k] < heap[k].count { pick = k; break } }
        if pick < 0 { break }
        let i = heap[pick][heads[pick]]; heads[pick] += 1
        for how in 0..<6 {
            if how >= 3 && ns[i].b.coy <= 0 && !ns[i].b.g { continue }
            var (n, hurt, door) = run(ns[i], how); if hurt { continue }
            n.from = i; let b = n.b
            let key = ((((Int(b.x) * 700 + Int(b.y / 2)) * 40 + Int(b.vy / 40) + 12) * 4 + (b.fly > 0 ? 2 : b.fuse > 0.3 ? 3 : 0) + (b.g ? 1 : 0)) * 256) + Int(n.t / 0.0999) % 240
            if !seen.insert(key).inserted { continue }
            ns.append(n); heap[bucket(b)].append(ns.count - 1); best = down ? max(best, b.y) : min(best, b.y)
            if door { done = ns.count - 1; break }
        }
        if done >= 0 { break }
    }
    print(name, done >= 0 ? "DOOR in \(String(format: "%.1f", ns[done].t)) s" : "NO WAY: got to u=\(L.height - 1 - Int(best / 8) - 1)", "nodes", ns.count, String(format: "%.0fs", Date().timeIntervalSince(began)))
    guard done >= 0, path else { return nil }
    var hows: [Int] = [], i = done; while ns[i].from >= 0 { hows.append(ns[i].how); i = ns[i].from }
    var n = ns[0], out = [n.b.x, n.b.y, 1.0], step = 0
    for h in hows.reversed() { n = run(n, h) { b, _ in step += 1; if step % 8 == 0 { out += [(b.x * 2).rounded() / 2, (b.y * 2).rounded() / 2, b.g ? 1 : 0] } }.0 }
    return out
}
if out == "so", let a = CommandLine.arguments.dropFirst(2).first, a.hasPrefix("solve") {
    let w = a.dropFirst(5), n = Int(w.filter(\.isNumber))
    func on(_ k: String, _ i: Int) -> Bool { (w.isEmpty || w.hasPrefix(k)) && (n == nil || n == i + 1) }
    for f in Tied.allFloors where on("tied", f.index) { _ = climb("tied \(f.index + 1) \(f.name)", f.level, from: .a, rise: { Tied.tideAt(f, $0) }) }
    var paths: [String: [Double]] = [:]
    for L in TrapSwap.allCourses where on("trap", L.index) { if let p = climb("trap \(L.index + 1) \(L.name)", L.level, from: .b, rise: { _ in .infinity }, path: true) { paths[L.name] = p } }
    if !paths.isEmpty, n == nil { try! JSONSerialization.data(withJSONObject: paths).write(to: URL(fileURLWithPath: "paths.json")) }
    for L in TrustFall.allLevels where on("trust", L.index) { _ = climb("trust \(L.index + 1) \(L.name)", L.level, from: .a, rise: { L.lava($0) }, down: L.door.y0 > Double(L.height) * 4) }
}
if want("ludotown") {
    let b = LudoTownArt.paint(me: .a, clock: 2.2), p = PlatformArt.Painter()
    for (s, l, r, c) in [(Side.a, me, 13.0, 1.2), (.a, me, 8.5, 4.5), (.b, them, 4.0, 10.4), (.b, them, 6.5, 2.5), (.a, me, 13.0, 2.4)] { let f = LudoTownArt.person(l, s, painter: p, clock: 1); b.blit(f, Int(c * 16) - 15, Int(r * 16) - 26) }
    try! Data(b.data).write(to: URL(fileURLWithPath: "\(out)/a-240x240.raw"))
}
if want("quest") {
    func st(_ f: [String], _ done: Bool = false) -> QuestState { var s = QuestState(run: "r", startedAt: 0); for x in f { s.flags[x] = 1 }; if done { s.finishedAt = Values.nowMs() - 1500 }; s.items["score"] = "used"; return s }
    func put(_ n: String, _ b: PixelBuffer) { try! Data(b.data).write(to: URL(fileURLWithPath: "\(out)/\(n)-\(b.w)x\(b.h).raw")) }
    let early: [String] = [], late = ["coat", "locker", "paid", "vend", "beam", "cabinet", "levered", "power", "clock", "ready:a", "ready:b"], lateH = ["books", "planted", "desk", "played", "music", "safe", "wound", "clockB", "tools", "hid", "hole", "tiles"]
    for (n, id, side, f) in [("a1", QuestId.train, Side.a, early), ("a2", .train, .a, late), ("b1", .train, .b, early), ("b2", .train, .b, late), ("c1", .hotel, .a, early), ("c2", .hotel, .a, lateH), ("d1", .hotel, .b, early), ("d2", .hotel, .b, lateH)] {
        put(n, QuestArt.paint(id, side, st(f), H: 277, me: QuestArt.Who(look: side == .a ? me : them, x: 56), them: QuestArt.Who(look: side == .a ? them : me, x: 88, left: true), clock: 2.3))
    }
}
