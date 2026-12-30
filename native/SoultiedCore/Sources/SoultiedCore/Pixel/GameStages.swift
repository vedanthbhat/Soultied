import Foundation

/*
 * The live games' own screens, as pictures (Vedanth, 28 Dec: some of the games were a green box, a grey panel, a
 * black rectangle). Each fills the phone, edge to edge, 196 pixels across and as tall as it needs, in the same size of
 * pixel as the posters (GameScenes), with the two of you in it:
 *
 *   TugStage        the fair: the rope, the mud, and people watching
 *   DrawStage       the street at sundown, and the lantern
 *   HandsStage      Paper, Scissors, Stone: your two hands, coming in from either side
 *   CopyStage       the theatre: the two of you doing each beat, the chain in lights over you
 *
 * What never moves is painted once and kept. You're always on the left.
 */
public class GameStageBase {
    public static let width = 196
    typealias G = GameScenes
    typealias K = KitchenArt
    private var still: (key: String, data: [UInt8])?
    let W = GameStageBase.width

    public init() {}

    /// the rows a screen of this shape needs
    public static func rows(_ w: Double, _ h: Double) -> Int { max(200, min(520, Int((h / max(1, w) * Double(width)).rounded(.up)))) }

    func begin(_ H: Int, _ key: String, _ paint: (PixelBuffer) -> Void) -> PixelBuffer {
        let b = PixelBuffer(W, H), k = "\(key)|\(H)"
        if let s = still, s.key == k { b.data = s.data } else {
            paint(b)
            still = (k, b.data)
        }
        return b
    }

    /// someone lying down, head to the left (or right)
    static func fallen(_ b: PixelBuffer, _ look: AvatarConfig, _ x: Int, _ y: Int, right: Bool) {
        let r = renderCharacter(look, .stand, CharacterFrame(sleepy: true))
        for j in 0..<r.buf.h {
            for i in 0..<r.buf.w where r.buf.alphaAt(i, j) > 0 {
                let q = (j * r.buf.w + i) * 4
                b.set(right ? x - (j - 26) : x + (j - 26), y + (i - 12), RGB(r.buf.data[q], r.buf.data[q + 1], r.buf.data[q + 2]))
            }
        }
    }

    static func zzz(_ s: Double) -> Double { s - s.rounded(.down) }
}

/* ---------- Tug of War ---------- */

public final class TugStage: GameStageBase {
    public struct Look {
        /// + towards you (you're on the left)
        public var pos: Double
        /// "", "hold" (a heave's coming) or "heave" (now)
        public var call = ""
        /// seconds since your last tap, and theirs
        public var tapped: Double = 9
        public var theirs: Double = 9
        /// 1 you've won, -1 they have, 0 a draw, nil still pulling; and for how long
        public var end: Int?
        public var endAge: Double = 0
        public init(pos: Double) { self.pos = pos }
    }

    private var crowd: [PixelBuffer] = []
    private var shown = 0.0

    /// where the people pulling stand
    public static func ground(_ H: Int) -> Int { Int(Double(H) * 0.6) }

    public func paint(_ s: Look, me: AvatarConfig, them: AvatarConfig, H: Int, top: Int, clock: Double) -> PixelBuffer {
        let g = Self.ground(H), horizon = g - 36
        let b = begin(H, "tug\(top)") { b in
            G.fade(b, 0, horizon + 4, [RGB("#4fa4e0"), RGB("#8fd0ee"), RGB("#e4f4ea")], x1: W)
            for (x, y, w) in [(12, top + 30, 44), (124, top + 22, 52), (74, top + 56, 34)] { G.cloud(b, x, y, w, G.white, RGB("#cfe6f2")) }
            balloon(b, 40, top + 78)
            wheel(b, 142, horizon - 48, 40)
            for x in 0..<W { b.rect(x, horizon - 8 - Int(7 * sin(Double(x) * 0.032 + 1) + 2 * sin(Double(x) * 0.1)), 1, 40, RGB("#9cc98a")) }
            for (x, y, w, c) in [(4, horizon + 4, 46, "#d9475b"), (148, horizon + 4, 46, "#3f78b8"), (80, horizon + 2, 36, "#e8a13a")] as [(Int, Int, Int, String)] { tent(b, x, y, w, RGB(c)) }
            G.fade(b, horizon + 4, H, [RGB("#8fc862"), RGB("#6fae50"), RGB("#4f8a40")], x1: W, bands: 9)
            for k in 0..<130 {
                let x = Int(hash(Double(k) * 5.1) * Double(W)), y = horizon + 10 + Int(hash(Double(k) * 2.7 + 9) * Double(H - horizon - 12)), c = k % 3 == 0 ? RGB("#b9de86") : RGB("#4f8340")
                b.rect(x, y - 2, 1, 3, c)
                b.rect(x + 2, y - 1, 1, 2, c)
                if k % 9 == 0 { b.sprite([".p.", "pyp", ".p."], ["p": k % 2 == 0 ? G.white : RGB("#f2a0b8"), "y": G.amber], x + 5, y - 2) }
            }
            // the mud nobody wants
            K.ellipse(b, 98, g + 4, 33, 11, RGB("#4a2c1c"))
            K.ellipse(b, 98, g + 3, 32, 10, RGB("#7a4a2c"))
            K.ellipse(b, 93, g, 20, 4.5, RGB("#94613a"))
            for (x, y) in [(80, 6), (112, 7), (102, -1), (90, 9)] { K.ellipse(b, x, g + y, 3.4, 1.6, RGB("#a8744a")) }
            // bunting
            for (x0, x1) in [(0, 100), (96, 195)] {
                G.sag(b, x0, top + 6, x1, top + 6, 9, G.ink, each: { x, y, k in
                    let c = [RGB("#d9475b"), RGB("#ffc94a"), RGB("#3f8f5a"), RGB("#3f78b8"), RGB("#fffaf0")][k % 5]
                    for j in 0..<7 { b.rect(x - (7 - j) / 2 - 1, y + 1 + j, 7 - j + 1, 1, j == 0 ? mix(c, G.ink, 0.25) : c) }
                }, every: 11)
            }
        }
        if crowd.isEmpty { crowd = (0..<10).map { k in renderCharacter(Wardrobe.random(seeded(k &* 7919 &+ 41)), .stand).buf } }
        // everyone who came to watch, jumping when it's close to over
        let near = abs(s.pos)
        for (k, c) in crowd.enumerated() {
            let x = 8 + k * 20, hop = s.end != nil ? Int(abs(sin(clock * 7 + Double(k) * 1.7)) * 6) : Int(abs(sin(clock * (3 + near * 4) + Double(k) * 1.3)) * (1 + near * 4))
            b.blit(c, x - 12, horizon + 14 - 46 - hop, flip: k % 2 == 0)
        }
        b.rect(0, horizon + 9, W, 1, RGB("#8a6a3c"))
        for x in stride(from: 6, to: W, by: 23) { b.rect(x, horizon + 4, 2, 12, RGB("#6b4226")); b.rect(x, horizon + 4, 1, 12, RGB("#a8784a")) }
        // (it slides to where it should be, rather than hopping tap by tap)
        shown += (s.pos - shown) * 0.22
        let heave = s.call == "heave" ? sin(clock * 11) * 1.2 : 0
        let off = Int((-shown * 30 + heave).rounded())
        // (at the height of their shoulders)
        let y = g - 11
        let lost = s.end == -1, won = s.end == 1
        let fell = min(1, s.endAge / 0.35)
        // the rope
        if s.end == nil || s.end == 0 || s.endAge < 0.15 {
            for x in (6 + off)...(190 + off) {
                let d = x < 26 + off ? (26 + off - x) / 2 : x > 170 + off ? (x - 170 - off) / 2 : 0
                b.rect(x, y + d - 1, 1, 4, G.ink)
                b.rect(x, y + d, 1, 2, ((x - off) % 5 + 5) % 5 < 2 ? RGB("#c99a5a") : RGB("#edcd98"))
            }
        } else {
            for k in 0..<60 { let x = 98 + off - 30 + k, yy = g + 9 + Int(3 * sin(Double(k) * 0.35)); b.rect(x, yy - 1, 1, 4, G.ink); b.rect(x, yy, 1, 2, k % 5 < 2 ? RGB("#c99a5a") : RGB("#edcd98")) }
        }
        if s.end == nil || s.end == 0 {
            let k = Double(98 + off)
            G.poly(b, [(k - 5, Double(y) + 1), (k + 5, Double(y) + 1), (k + 7, Double(y) + 17), (k, Double(y) + 12), (k - 7, Double(y) + 17)], G.ink)
            G.poly(b, [(k - 4, Double(y) + 1), (k + 4, Double(y) + 1), (k + 6, Double(y) + 15), (k, Double(y) + 10), (k - 6, Double(y) + 15)], RGB("#d9475b"))
            K.box(b, Int(k) - 5, y - 3, 11, 9, RGB("#e8604f"))
            b.rect(Int(k) - 4, y - 2, 9, 1, RGB("#ff9d86"))
        }
        // the two of you: leaning into it, further with every tap
        func puller(_ look: AvatarConfig, _ x: Int, _ dir: Int, _ tapped: Double, _ seed: Double, up: Bool, down: Bool) {
            if down {
                let to = 98, xx = x + Int((Double(to - x) * fell).rounded())
                GameStageBase.fallen(b, look, xx, g - 2 + Int(fell * 3), right: dir > 0)
                for k in 0..<14 where s.endAge < 0.9 {
                    let a = Double(k) / 14 * 3.1416, v = s.endAge * 60
                    b.rect(98 - Int(cos(a) * v), g - Int(sin(a) * v * 0.9 - s.endAge * s.endAge * 60), 3, 3, k % 2 == 0 ? RGB("#7a4a2c") : RGB("#4a2c1c"))
                }
                for k in 0..<5 { b.rect(xx - 14 + k * 7, g + 1 + k % 2 * 2, 4, 3, RGB("#6b3f25")) }
                return
            }
            if up {
                let h = Int(abs(sin(clock * 6 + seed)) * 7)
                let f = G.person(b, look, x, g + 6 - h, clock: clock, seed: seed, flip: dir < 0, free: [-1, 1])
                for s in [-1, 1] { G.reach(b, f, s, f.x + s * 11, f.y - 10) }
                return
            }
            let pull = max(0, 1 - tapped / 0.16), lean = -(0.26 + 0.1 * pull + (s.call == "heave" ? 0.08 : 0)) * Double(dir)
            // (both hands on the rope, one past the other)
            let f = G.person(b, look, x, g + 6, clock: clock, seed: seed, flip: dir < 0, lean: lean, free: [-1, 1])
            G.reach(b, f, -dir, f.x + dir * 6, y)
            G.reach(b, f, dir, f.x + dir * 14, y)
        }
        // (whoever's won comes back out from the edge to enjoy it)
        let back = 1 - min(1, s.endAge / 0.8)
        puller(me, 44 + (won ? Int(Double(off) * back) : off), 1, s.tapped, 0, up: won, down: lost)
        puller(them, 152 + (lost ? Int(Double(off) * back) : off), -1, s.theirs, 2, up: lost, down: won)
        // heels digging in
        if s.end == nil {
            for q in 0..<8 {
                let t = Self.zzz(clock * 1.7 + Double(q) * 0.13), left = q % 2 == 0
                if (left ? s.tapped : s.theirs) > 0.3 { continue }
                let x = Double((left ? 50 : 146) + off) + (left ? 1.0 : -1.0) * t * 12
                b.rect(Int(x), g + 5 - Int(sin(t * 3.14) * 8), 2, 2, RGB("#a8744a"), 230 * (1 - t))
            }
        }
        return b
    }

    private func balloon(_ b: PixelBuffer, _ x: Int, _ y: Int) {
        for (k, c) in ["#d9475b", "#ffc94a", "#d9475b", "#ffc94a", "#d9475b"].enumerated() {
            for j in 0..<30 {
                let v = (Double(j) - 13) / 14, w = j < 26 ? 15 * max(0, 1 - v * v).squareRoot() : 4
                let l = -w + Double(k) * w * 0.4, r = l + w * 0.4
                if r - l > 0.2 { b.rect(x + Int(l.rounded()), y + j, max(1, Int(r.rounded()) - Int(l.rounded())), 1, mix(RGB(c), G.ink, k == 4 ? 0.22 : 0)) }
            }
        }
        for s in [-4, 3] { b.rect(x + s, y + 28, 1, 6, G.ink) }
        K.box(b, x - 5, y + 33, 10, 7, RGB("#a8703f"))
    }

    private func wheel(_ b: PixelBuffer, _ x: Int, _ y: Int, _ r: Double) {
        let c = RGB("#8a7ab0"), d = RGB("#6b5c94")
        G.line(b, Double(x), Double(y), Double(x) - 20, Double(y) + r + 12, d, thick: 3)
        G.line(b, Double(x), Double(y), Double(x) + 20, Double(y) + r + 12, d, thick: 3)
        for k in 0..<240 { let a = Double(k) / 240 * 6.283; for q in [r, r - 5] { b.set(x + Int((cos(a) * q).rounded()), y + Int((sin(a) * q).rounded()), c) } }
        for k in 0..<8 {
            let a = Double(k) / 8 * 6.283 + 0.2, px = Double(x) + cos(a) * r, py = Double(y) + sin(a) * r
            G.line(b, Double(x), Double(y), px, py, c)
            let col = [RGB("#d9475b"), RGB("#ffc94a"), RGB("#3f8f5a"), RGB("#3f78b8")][k % 4]
            K.box(b, Int(px) - 5, Int(py), 10, 8, col)
            b.rect(Int(px) - 4, Int(py) + 1, 8, 1, mix(col, G.white, 0.4))
            b.rect(Int(px) - 5, Int(py) - 2, 10, 2, G.ink)
        }
        G.disc(b, x, y, 4, G.ink)
        G.disc(b, x, y, 2.6, G.amber)
    }

    private func tent(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ c: RGB) {
        let m = Double(x) + Double(w) / 2, cream = RGB("#fffaf0")
        b.rect(x + 3, y - 18, w - 6, 20, G.ink)
        for k in 0..<(w - 8) { b.rect(x + 4 + k, y - 17, 1, 19, k / 4 % 2 == 0 ? c : cream) }
        G.poly(b, [(Double(x) - 1, Double(y) - 16), (m, Double(y) - 40), (Double(x + w) + 1, Double(y) - 16)], G.ink)
        for k in 0..<6 {
            let a = Double(x) + Double(w) * Double(k) / 6, z = Double(x) + Double(w) * Double(k + 1) / 6
            G.poly(b, [(a + 0.5, Double(y) - 17), (m, Double(y) - 38), (z, Double(y) - 17)], k % 2 == 0 ? c : cream)
        }
        b.rect(Int(m), y - 47, 1, 8, G.ink)
        b.rect(Int(m) + 1, y - 47, 6, 4, G.amber)
    }
}

/* ---------- Quick Draw ---------- */

public final class DrawStage: GameStageBase {
    public enum Lamp: Sendable { case dark, flicker, lit }
    public struct Look {
        public var lamp: Lamp = .dark
        /// seconds since it lit
        public var litAge: Double = 9
        /// your hand's gone for it, and theirs
        public var mine = false
        public var theirs = false
        /// who took the round: 1 you, -1 them, 0 nobody (nil while it's on)
        public var won: Int?
        public var age: Double = 0
        public init() {}
    }

    /// the lantern's middle (a little lower on a short screen, clear of the words)
    public static func lantern(_ H: Int) -> Int { Int(Double(H) * 0.36) + max(0, (400 - H) / 5) }

    public func paint(_ s: Look, me: AvatarConfig, them: AvatarConfig, H: Int, clock: Double) -> PixelBuffer {
        let g = Int(Double(H) * 0.72), ly = Self.lantern(H)
        let b = begin(H, "draw") { b in
            G.fade(b, 0, g, [RGB("#2a1a4a"), RGB("#5e2c66"), RGB("#b8456a"), RGB("#f5813f"), RGB("#ffc45a")], x1: W)
            for k in 0..<40 { b.set(Int(hash(Double(k) * 5.9) * Double(W)), Int(hash(Double(k) * 2.3 + 1) * Double(H) * 0.26), G.cream, 60 + hash(Double(k) * 4) * 130) }
            G.glow(b, 98, g - 12, 96, RGB("#ffe89a"), 150)
            G.disc(b, 98, g - 14, 34, RGB("#ffd36a"))
            G.disc(b, 98, g - 14, 31, RGB("#fff0b0"))
            for k in 0..<5 { b.rect(58, g - 24 + k * 7, 80, 1 + k / 2, RGB("#f79a4a")) }
            for (x, y, w) in [(30, 26, 34), (126, 32, 38)] { G.poly(b, [(Double(x) - 8, Double(g)), (Double(x), Double(g - y)), (Double(x + w), Double(g - y)), (Double(x + w) + 10, Double(g))], RGB("#a8456a")) }
            front(b, -8, 50, g - 118, g, RGB("#7a3f4a"), "SALOON", left: true)
            front(b, 154, 50, g - 100, g, RGB("#5f3a5e"), "STORE", left: false)
            G.fade(b, g, H, [RGB("#e09a58"), RGB("#c0744a"), RGB("#8f4a38")], x1: W, bands: 8)
            for k in 0..<60 { b.rect(Int(hash(Double(k) * 3.7) * Double(W)), g + 4 + Int(hash(Double(k) * 9.1) * Double(H - g - 5)), 4 + k % 7, 1, k % 2 == 0 ? RGB("#eda662") : RGB("#8f4a34")) }
            // the wheel ruts, running off towards the sun
            for s in [-1.0, 1.0] { G.poly(b, [(98 + s * 6, Double(g)), (98 + s * 8, Double(g)), (98 + s * 46, Double(H)), (98 + s * 36, Double(H))], RGB("#a85f40"), 130) }
            for (x, s) in [(44, -1.0), (152, 1.0)] { G.poly(b, [(Double(x) - 6, Double(g + 44)), (Double(x) + 6, Double(g + 44)), (Double(x) + 6 + s * 44, Double(g + 70)), (Double(x) - 10 + s * 44, Double(g + 70))], RGB("#5e2a30"), 150) }
            // the post, and the arm the lantern hangs from
            b.rect(95, ly - 38, 6, g - ly + 44, G.ink)
            b.rect(96, ly - 38, 2, g - ly + 44, RGB("#a8703f"))
            b.rect(98, ly - 38, 2, g - ly + 44, RGB("#7a4a2c"))
            b.rect(70, ly - 36, 56, 5, G.ink)
            b.rect(71, ly - 35, 54, 2, RGB("#a8703f"))
            K.box(b, 90, g + 2, 16, 7, RGB("#6b4226"))
        }
        let lit = s.lamp == .lit, flash = lit ? (max(0, 1 - s.litAge / 0.7) * 7).rounded() / 7 : 0
        if lit {
            G.glow(b, 98, ly, 90, RGB("#fff3b0"), 110 + 145 * flash)
            for k in 0..<14 {
                let a = Double(k) / 14 * 6.283 + 0.13, r0 = 28.0, r1 = 40 + 22 * flash + Double(k % 2) * 9
                G.line(b, 98 + cos(a) * r0, Double(ly) + sin(a) * r0, 98 + cos(a) * r1, Double(ly) + sin(a) * r1, RGB("#fffbe0"), 225, thick: 2)
            }
        } else if s.lamp == .flicker { G.glow(b, 98, ly, 40, RGB("#ff8ac0"), 170) }
        // the lantern
        let sway = Int((sin(clock * 1.6) * 1.4).rounded())
        b.rect(97, ly - 31, 2, 12, G.ink)
        let c: (RGB, RGB, RGB) = lit ? (RGB("#ffe14a"), G.white, RGB("#ffb03a")) : s.lamp == .flicker ? (RGB("#e07ab0"), RGB("#ffd0e6"), RGB("#a8487c")) : (RGB("#4a3c58"), RGB("#7a6a8c"), RGB("#352a42"))
        let lx = 98 + sway
        G.poly(b, [(Double(lx) - 12, Double(ly) - 13), (Double(lx) - 5, Double(ly) - 22), (Double(lx) + 5, Double(ly) - 22), (Double(lx) + 12, Double(ly) - 13)], G.ink)
        G.poly(b, [(Double(lx) - 10, Double(ly) - 14), (Double(lx) - 4, Double(ly) - 21), (Double(lx) + 4, Double(ly) - 21), (Double(lx) + 10, Double(ly) - 14)], RGB("#8a6a4a"))
        K.box(b, lx - 13, ly - 13, 27, 28, c.0)
        b.rect(lx - 10, ly - 10, 6, 12, c.1)
        b.rect(lx + 7, ly - 11, 5, 24, c.2)
        b.rect(lx - 11, ly + 10, 23, 3, c.2)
        b.rect(lx - 4, ly - 12, 1, 26, G.ink, 150)
        b.rect(lx + 5, ly - 12, 1, 26, G.ink, 150)
        K.box(b, lx - 11, ly + 14, 23, 5, RGB("#8a6a4a"))
        // the two of you, thirty paces apart (near enough)
        let feet = g + 44
        func duellist(_ look: AvatarConfig, _ x: Int, _ dir: Int, _ went: Bool, _ outcome: Int?, _ seed: Double) {
            let hop = outcome == 1 ? Int(abs(sin(clock * 7)) * 6) : 0, slump = outcome == -1 ? min(1, s.age / 0.3) : 0
            let f = G.person(b, look, x, feet - hop, clock: clock, seed: seed, flip: dir < 0, lean: went ? 0.13 * Double(dir) : -0.16 * slump * Double(dir), free: outcome == -1 ? [] : [dir])
            if outcome == 1 {
                let h = G.reach(b, f, dir, f.x + dir * 10, f.y - 12)
                G.star(b, h.x + 1, h.y - 6)
            } else if outcome == -1 {
                for k in 0..<3 { let a = clock * 5 + Double(k) * 2.1; b.rect(x + Int(cos(a) * 11), feet - 49 + Int(sin(a) * 3), 2, 2, RGB("#ffe14a")) }
            } else if went { G.reach(b, f, dir, f.x + dir * 20, f.y - 3) } else {
                let tw = s.lamp == .dark ? Int(clock * 11 + seed) % 2 : 0
                // (by their side, ready)
                G.reach(b, f, dir, f.x + dir * 9, f.y + 8 + tw)
            }
        }
        duellist(me, 44, 1, s.mine, s.won, 0)
        duellist(them, 152, -1, s.theirs, s.won.map { -$0 }, 2)
        // a tumbleweed, unbothered
        let x = Int((clock * 21).truncatingRemainder(dividingBy: 300)) - 30, y = feet + 14 - Int(abs(sin(clock * 3)) * 8)
        for k in 0..<44 { let a = Double(k) * 2.4 + clock * 4, r = 2 + Double(k % 5) * 1.7; b.rect(x + Int(cos(a) * r), y + Int(sin(a) * r), 2, 1, k % 2 == 0 ? RGB("#6b4226") : RGB("#c99a5a")) }
        return b
    }

    private func front(_ b: PixelBuffer, _ x: Int, _ w: Int, _ top: Int, _ g: Int, _ c: RGB, _ sign: String, left: Bool) {
        b.rect(x, top, w, g - top + 6, G.ink)
        b.rect(x + 1, top + 1, w - 2, g - top + 4, c)
        for y in stride(from: top + 4, to: g + 4, by: 4) { b.rect(x + 1, y, w - 2, 1, mix(c, G.ink, 0.3)) }
        K.box(b, x + 5, top + 7, w - 10, 14, RGB("#e8c79a"))
        // (its name, more or less)
        for k in 0..<sign.count where x + 9 + k * 6 < x + w - 9 { b.rect(x + 9 + k * 6, top + 11, 4, 6, RGB("#7f3835")); b.rect(x + 10 + k * 6, top + 13 + k % 2, 2, 2, RGB("#e8c79a")) }
        for r in 0..<2 {
            for k in 0..<2 {
                let wx = x + 7 + k * (w - 25), wy = top + 28 + r * 26
                if wy + 18 > g - 28 { continue }
                K.box(b, wx, wy, 12, 17, RGB("#ffd27a"))
                b.rect(wx + 5, wy + 1, 1, 15, G.ink)
                b.rect(wx + 1, wy + 8, 10, 1, G.ink)
            }
        }
        // the porch, and the swing doors
        let px = left ? x : x - 8, roof = g - 34
        K.box(b, x + w / 2 - 9, g - 22, 8, 20, mix(c, G.ink, 0.45))
        K.box(b, x + w / 2 + 1, g - 22, 8, 20, mix(c, G.ink, 0.45))
        b.rect(px, roof, w + 8, 5, G.ink)
        b.rect(px, roof, w + 8, 2, mix(c, G.white, 0.25))
        for k in 0..<2 { let xx = px + 3 + k * (w - 1); b.rect(xx, roof + 4, 4, g - roof + 2, G.ink); b.rect(xx + 1, roof + 4, 1, g - roof + 2, mix(c, G.white, 0.2)) }
    }
}

extension GameScenes {
    static func star(_ b: PixelBuffer, _ x: Int, _ y: Int) {
        b.sprite(["....k....", "...kyk...", "kkkyyykkk", "kyyyyyyyk", ".kyyyyyk.", "..kyyyk..", ".kyykyyk.", ".kk...kk."], ["k": RGB("#8f5a1c"), "y": RGB("#ffd84a")], x - 4, y - 4)
    }
}

/* ---------- Paper, Scissors, Stone ---------- */

public final class HandsStage: GameStageBase {
    public struct Look {
        public var mine: Rps.Hand?
        public var theirs: Rps.Hand?
        /// they've picked, and it's still a secret
        public var theyPicked = false
        public var shown = false
        /// seconds since the reveal
        public var age: Double = 9
        /// 1 you, -1 them, 0 the same (or nobody)
        public var won = 0
        /// what this round's worth
        public var stake = 1
        public init() {}
    }

    /// the line the hands come in along
    public static func table(_ H: Int) -> Int { Int(Double(H) * 0.36) }

    public func paint(_ s: Look, me: AvatarConfig, them: AvatarConfig, H: Int, clock: Double) -> PixelBuffer {
        let cy = Self.table(H)
        let b = begin(H, "hands") { b in
            for y in 0..<H {
                for x in 0..<W {
                    let z = y / 10 % 2 == 0 ? 5 - y % 10 : y % 10 - 5, edge = 98 + (cy - y) / 5 + z
                    let mine = x < edge, dx = Double(x - 98), dy = Double(y - cy), a = atan2(dy, dx), d = (dx * dx + dy * dy).squareRoot()
                    let n = (a / 6.2832 + 0.5) * 60, ray = Int(n) % 2 == 0 && d > 34 + hash(Double(Int(n))) * 50
                    let c = mine ? (ray ? RGB("#ffb84a") : RGB("#ef8f3a")) : (ray ? RGB("#5fc4b8") : RGB("#2f8f8a"))
                    b.set(x, y, mix(c, mine ? RGB("#8f3336") : RGB("#163a4c"), min(0.7, d / 330)))
                    if abs(x - edge) < 4 { b.set(x, y, abs(x - edge) < 2 ? G.white : RGB("#ffe9a8")) }
                }
            }
        }
        // on the count they pump; at the reveal they clash; then whoever's lost gets shoved back
        let secs = clock
        var my = Double(cy), ty = Double(cy), mx = 50.0, tx = 146.0
        if s.shown {
            let k = min(1, s.age / 0.12), pop = max(0, 1 - s.age / 0.3)
            mx = 44 + 8 * k
            tx = 152 - 8 * k
            my -= pop * 5
            ty -= pop * 5
            if s.age > 0.45 {
                let w = min(1, (s.age - 0.45) / 0.25)
                if s.won == 1 { mx += 12 * w; tx += 16 * w; ty += 7 * w + 2 * sin(secs * 30) * (1 - w) } else if s.won == -1 { tx -= 12 * w; mx -= 16 * w; my += 7 * w }
            }
        } else {
            let pump = -abs(sin(secs * 4.2)) * 9
            my += s.mine == nil ? pump : 0
            ty += s.theyPicked ? 0 : -abs(sin(secs * 4.2 + 0.5)) * 9
        }
        // (yours shows on your own screen once you've picked; theirs stays a fist until you both have)
        G.hand(b, s.shown ? s.mine ?? .stone : s.mine ?? .stone, me, mx, my, 1)
        G.hand(b, s.shown ? s.theirs ?? .stone : .stone, them, tx, ty, -1)
        if !s.shown && s.theyPicked { b.sprite(["......g", ".....gg", "g...gg.", "gg.gg..", ".ggg...", "..g...."], ["g": G.white], 143, cy - 26) }
        if s.shown && s.age < 1.1 {
            for k in 0..<12 {
                let a = Double(k) / 12 * 6.283 + 0.3, r = 8 + s.age * 70
                b.rect(98 + Int(cos(a) * r), cy + Int(sin(a) * r * 0.8), 3, 3, k % 2 == 0 ? G.white : RGB("#ffe14a"), 255 * max(0, 1.1 - s.age))
            }
        }
        // what it's worth, when a tie's been piling up
        if s.stake > 1 {
            let x = 98 - s.stake * 6
            G.glow(b, 98, cy - 44, 30, RGB("#fff0b0"), 140)
            for k in 0..<s.stake { G.star(b, x + 6 + k * 12, cy - 44 + Int((sin(secs * 4 + Double(k)) * 2).rounded())) }
        }
        let feet = Int(Double(H) * 0.6)
        func fan(_ look: AvatarConfig, _ x: Int, _ dir: Int, _ r: Int, _ seed: Double) {
            let up = s.shown && s.age > 0.5 && r == 1, h = up ? Int(abs(sin(clock * 7)) * 6) : 0
            let f = G.person(b, look, x, feet - h, clock: clock, seed: seed, flip: dir < 0, lean: s.shown && s.age > 0.5 && r == -1 ? -0.14 * Double(dir) : 0, free: up ? [-1, 1] : [])
            if up { for s in [-1, 1] { G.reach(b, f, s, f.x + s * 11, f.y - 10) } }
        }
        fan(me, 34, 1, s.won, 0)
        fan(them, 162, -1, -s.won, 2)
        return b
    }

    /// one hand on its own, for its button
    public static func button(_ h: Rps.Hand, _ look: AvatarConfig) -> PixelBuffer {
        let b = PixelBuffer(66, 40)
        G.hand(b, h, look, h == .stone ? 32 : 22, 18, 1)
        return b
    }
}

/* ---------- Copy Me ---------- */

public final class CopyStage: GameStageBase {
    /// each beat's colour (the touches, in their order)
    public static let colors = ["#ff8a6a", "#ff5f8a", "#c78aff", "#ffc94a", "#5fcfae", "#6db4ff"].map { RGB($0) }

    public struct Look {
        /// how many beats the chain has, and how many of them have been copied this turn
        public var length = 0
        public var done = 0
        /// the beat being done, by whom (1 you, -1 them), how long ago, and whether it was right
        public var beat: Int?
        public var by = 1
        public var age: Double = 9
        public var ok = true
        /// whose turn it is (1 you, -1 them)
        public var turn = 1
        public init() {}
    }

    /// where the two of you stand
    public static func boards(_ H: Int) -> Int { Int(Double(H) * 0.5) }

    public func paint(_ s: Look, me: AvatarConfig, them: AvatarConfig, H: Int, top: Int, clock: Double) -> PixelBuffer {
        let g = Self.boards(H)
        let b = begin(H, "copy\(top)") { b in
            G.fade(b, 0, g + 2, [RGB("#24122c"), RGB("#4a2348"), RGB("#7a3858")], x1: W)
            for x in stride(from: 40, to: 160, by: 10) { b.rect(x, top, 1, g - top, RGB("#8a4a68"), 60) }
            G.fade(b, g, H, [RGB("#b87a4a"), RGB("#8a5232"), RGB("#4a2a1c")], x1: W, bands: 8)
            b.rect(0, g - 1, W, 2, RGB("#e8b57c"))
            for x in stride(from: -200, to: W + 200, by: 22) { G.line(b, Double(98 + (x - 98) / 2), Double(g + 1), Double(98 + (x - 98) * 2), Double(H), RGB("#6b3a24"), 150) }
            // the curtains, all the way down
            for side in 0..<2 {
                for y in 0..<(g + 16) {
                    let tie = g - 40, w = y < tie ? 40 - (y * y) * 22 / max(1, tie * tie) : 18 + (y - tie) / 5
                    for i in 0..<w {
                        let x = side == 0 ? i : W - 1 - i, f = (i + y / 11) % 9
                        b.set(x, y, i == w - 1 ? RGB("#3a0f1a") : f < 2 ? RGB("#d9525e") : f < 5 ? RGB("#b83a4a") : RGB("#862638"))
                    }
                }
                b.rect(side == 0 ? 0 : W - 20, g - 42, 20, 5, G.amber)
                b.rect(side == 0 ? 0 : W - 20, g - 38, 20, 1, G.amberDark)
            }
            for k in 0..<13 {
                let x = k * 16 - 4
                for j in 0..<10 { let h = Int((81 - Double((j - 1) * (j - 1))).squareRoot()); b.rect(x + 8 - h, top + j, h * 2, 1, j > 7 ? G.amber : (k % 2 == 0 ? RGB("#c23f50") : RGB("#a83246"))) }
            }
            b.rect(0, 0, W, top + 1, RGB("#862638"))
            for x in stride(from: 0, to: W, by: 9) { b.rect(x, 0, 2, top, RGB("#b83a4a")) }
        }
        // the lights: on whoever's turn it is, in the beat's colour while it's done
        let fresh = s.age < 0.7, tint = s.beat.map { Self.colors[$0 % 6] } ?? RGB("#ffe6b0"), light = fresh ? mix(tint, RGB("#ffe6b0"), 0.3) : RGB("#ffe6b0")
        let mid = s.turn == 1 ? 76.0 : 120.0
        for y in (top + 10)..<(g + 14) {
            let k = Double(y - top) / Double(g - top), w = 7 + 24 * k, c = 98 + (mid - 98) * k
            for x in Int(c - w)...Int(c + w) where (x + y) % 2 == 0 { b.set(x, y, light, (fresh ? 105 : 66) * (1 - 0.4 * k)) }
        }
        K.ellipse(b, Int(mid), g + 13, 29, 7, light, 130)
        // the chain, in lights along the top
        let n = min(s.length, 60), per = 14
        for k in 0..<max(n, 0) {
            let row = k / per, cols = min(per, n - row * per), x = 98 - cols * 4 + (k % per) * 8 + 4, y = top + 20 + row * 8
            let on = k < s.done
            if on { G.glow(b, x, y, 6, RGB("#ffe08a"), 170) }
            G.disc(b, x, y, 2.6, G.ink)
            G.disc(b, x, y, 1.6, on ? RGB("#ffe14a") : RGB("#7a5068"))
        }
        act(b, s, me, them, g + 12, clock)
        return b
    }

    /// the two of you doing a beat
    private func act(_ b: PixelBuffer, _ s: Look, _ me: AvatarConfig, _ them: AvatarConfig, _ feet: Int, _ clock: Double) {
        let on = s.beat != nil && s.age < 0.75
        let k = on ? sin(min(1, s.age / 0.75) * 3.1416) : 0
        let kind = s.beat.map { TouchKind.allCases[$0 % TouchKind.allCases.count] }
        var gap = 24.0, hop = 0.0, leanA = 0.0, leanB = 0.0
        if on, let kind {
            switch kind {
            case .hug: gap = 24 - 17 * k; leanA = 0.06 * k; leanB = -0.06 * k
            case .kiss: gap = 24 - 12 * k; leanA = 0.12 * k; leanB = -0.12 * k
            case .forehead: gap = 24 - 12 * k; leanA = 0.16 * k
            case .highfive: gap = 24 - 12 * k; hop = 7 * k
            case .hands: gap = 24 - 11.5 * k
            case .boop: gap = 24 - 13 * k; leanB = s.by == 1 ? 0.1 * k : 0; leanA = s.by == 1 ? 0 : -0.1 * k
            }
        }
        if on && !s.ok { gap = 24; hop = 0; leanA = 0; leanB = 0 }
        let ax = 98 - Int(gap.rounded()), bx = 98 + Int(gap.rounded()), y = feet - Int(hop)
        // (who's using an arm for it)
        let good = on && s.ok, both = good && (kind == .hug || kind == .highfive || kind == .hands)
        let fb = G.person(b, them, bx, y, clock: clock, seed: 2, flip: true, lean: leanB, free: both || (good && kind == .boop && s.by == -1) ? [-1] : [])
        let fa = G.person(b, me, ax, y, clock: clock, lean: leanA, free: both || (good && kind == .boop && s.by == 1) ? [1] : [])
        guard on, let kind else {
            if s.turn == 1 { b.sprite(["kkkkkkk", "kyyyyyk", ".kyyyk.", "..kyk..", "...k..."], ["k": G.ink, "y": G.amber], ax - 3, y - 54 + Int(sin(clock * 5) * 1.5)) } else { b.sprite(["kkkkkkk", "kyyyyyk", ".kyyyk.", "..kyk..", "...k..."], ["k": G.ink, "y": G.mint], bx - 3, y - 54 + Int(sin(clock * 5) * 1.5)) }
            return
        }
        if !s.ok {
            // oh no
            let x = s.by == 1 ? ax : bx
            for q in 0..<3 { let a = clock * 6 + Double(q) * 2.1; b.rect(x + Int(cos(a) * 12), y - 49 + Int(sin(a) * 3), 2, 2, RGB("#ffe14a")) }
            b.sprite(["r...r", "rr.rr", ".rrr.", "rr.rr", "r...r"], ["r": RGB("#ff5f5f")], x - 2, y - 62)
            return
        }
        switch kind {
        case .hug:
            // their arm round your back; yours goes behind them, and only the hand comes out the other side
            if k > 0.75 {
                G.hand(b, me, fb.x + 3, fb.y + 3)
                G.reach(b, fb, -1, fa.x - 5, fa.y + 1, long: 14)
            } else {
                G.reach(b, fb, -1, fa.x, fa.y + 1)
                G.reach(b, fa, 1, fb.x, fb.y + 1)
            }
        case .kiss: b.sprite(G.smallHeart, G.smallPal, 95, y - 40 - Int(s.age * 22))
        case .forehead: b.sprite(G.smallHeart, G.smallPal, 97, y - 48 - Int(s.age * 18))
        case .highfive:
            G.reach(b, fa, 1, 96, fa.y - 9)
            G.reach(b, fb, -1, 99, fb.y - 9)
            for q in 0..<6 { let a = Double(q) / 6 * 6.283, r = 4 + s.age * 16; b.rect(98 + Int(cos(a) * r), fa.y - 9 + Int(sin(a) * r), 2, 2, RGB("#ffe14a")) }
        case .hands:
            // (arms down and straight: held out in front they sagged like a rope)
            let low = max(fa.y, fb.y) + 10
            let p = G.reach(b, fa, 1, 96, low), q = G.reach(b, fb, -1, 98, low)
            if k > 0.7 { G.clasp(b, me, them, (p.x + q.x) / 2, (p.y + q.y) / 2) }
        case .boop:
            if s.by == 1 { G.reach(b, fa, 1, fb.x - 5, fb.y - 7) } else { G.reach(b, fb, -1, fa.x + 5, fa.y - 7) }
            b.rect(s.by == 1 ? bx - 6 : ax + 5, y - 38, 1, 4, G.white)
            b.rect((s.by == 1 ? bx - 6 : ax + 5) + 3, y - 37, 1, 3, G.white)
        }
    }
}
