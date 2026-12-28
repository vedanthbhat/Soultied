import Foundation

/*
 * Midnight Snack's house (Snack.swift): the hallways at night, dark blue and only just there, and wherever a lantern
 * shines (down the hallway each of you faces, round you when you're together, and all round you both when the milk
 * makes them flare), warm wooden floors, cookies and the things in the dark, held still. Outside the light they're
 * only two glinting eyes. Squares of 16 pixels, fifteen across and seventeen down.
 */

public enum SnackArt {
    public static let T = 16
    public static var width: Int { Snack.cols * T }
    public static var height: Int { Snack.rows * T }

    public struct Who {
        public var look: AvatarConfig
        public var b: Snack.Body
        /// facing left or right (for the figure), seconds since caught (blinking), and how far you've walked
        public var f: Double
        public var hurt: Double
        public var walk: Double
        public var moving: Bool
        public var marker: RGB?
        public init(look: AvatarConfig, b: Snack.Body, f: Double = 1, hurt: Double = 9, walk: Double = 0, moving: Bool = false, marker: RGB? = nil) {
            self.look = look
            self.b = b
            self.f = f
            self.hurt = hurt
            self.walk = walk
            self.moving = moving
            self.marker = marker
        }
    }

    // the dark, and the same things in the light
    static let nightFloor = RGB("#171425"), nightCrumb = RGB("#a8845a")
    /// each house has a night of its own: its walls, and the light along the top of them
    static let nights: [(wall: RGB, top: RGB)] = [("#332c56", "#5f55a0"), ("#1f3d4a", "#3f7d8c"), ("#45294a", "#8c5290"), ("#2a4434", "#54896a"), ("#4a3428", "#96694c"), ("#2c3a62", "#5a78bc")].map { (RGB($0.0), RGB($0.1)) }
    static let dayFloor = RGB("#6b4d36"), dayFloorLine = RGB("#5a3f2c"), dayWall = RGB("#a07650"), dayWallTop = RGB("#c99a6a"), dayWallDark = RGB("#7a5638")

    public static func paint(_ H: Snack.House, eaten: Set<Int>, chasers: [Snack.Chaser], people: [Who], flare: Bool, clock: Double, painter: PlatformArt.Painter) -> PixelBuffer {
        let W = width, Hh = height
        let bodies = people.map(\.b)
        // how lit each square is (0 dark to 1), from the beams
        var beamLit = [Double](repeating: 0, count: Snack.cols * Snack.rows)
        for p in bodies {
            for (k, sq) in Snack.beamSquares(H, p).enumerated() { beamLit[sq] = max(beamLit[sq], 1 - Double(k) * 0.09) }
        }
        let together = bodies.count == 2 && Snack.close(bodies[0], bodies[1])
        let mid = together ? ((bodies[0].x + bodies[1].x) / 2, (bodies[0].y + bodies[1].y) / 2) : (0, 0)
        let flick = 0.04 * sin(clock * 9) + 0.03 * sin(clock * 23)
        func light(_ px: Double, _ py: Double) -> Double {
            let sq = Int(py) * Snack.cols + Int(px)
            var l = sq >= 0 && sq < beamLit.count ? beamLit[sq] : 0
            for p in bodies {
                let d = hypot(px - p.x, py - p.y)
                l = max(l, 1 - smooth(1.0, 1.9, d))
                if flare { l = max(l, 1 - smooth(Snack.flareGlow - 0.6, Snack.flareGlow + 0.4, d)) }
            }
            if together {
                let d = hypot(px - mid.0, py - mid.1)
                l = max(l, 1 - smooth(Snack.glow - 0.8, Snack.glow + 0.3, d))
            }
            return min(1, max(0, l + flick))
        }

        let night = PixelBuffer(W, Hh), day = PixelBuffer(W, Hh)
        let n = nights[H.index % nights.count]
        for r in 0..<Snack.rows {
            for c in 0..<Snack.cols {
                let x = c * T, y = r * T
                if H.wall(c, r) {
                    wall(night, x, y, n.wall, n.top, n.wall, open: !H.wall(c, r + 1))
                    wall(day, x, y, dayWall, dayWallTop, dayWallDark, open: !H.wall(c, r + 1))
                } else {
                    night.rect(x, y, T, T, nightFloor)
                    day.rect(x, y, T, T, dayFloor)
                    // floorboards
                    for k in 0..<2 { day.rect(x, y + 4 + k * 8, T, 1, dayFloorLine) }
                    day.rect(x + ((c + r) % 2 == 0 ? 5 : 11), y, 1, 4, dayFloorLine)
                    day.rect(x + ((c + r) % 2 == 0 ? 11 : 5), y + 8, 1, 4, dayFloorLine)
                }
            }
        }
        // the snacks: cookies, and warm milk
        for (i, sq) in H.snacks.enumerated() where !eaten.contains(i) {
            let x = (sq % Snack.cols) * T, y = (sq / Snack.cols) * T
            if H.milk.contains(i) {
                let bob = Int((sin(clock * 4 + Double(i)) * 1).rounded())
                milk(day, x + 4, y + 3 + bob, bright: true)
                milk(night, x + 4, y + 3 + bob, bright: false)
            } else {
                cookie(day, x + 6, y + 6, bright: true)
                // (you can just about see where they are)
                let glint = Int(clock * 2 + Double(i) * 0.7) % 9 == 0
                night.rect(x + 6, y + 6, 4, 4, mix(nightCrumb, nightFloor, 0.62))
                night.rect(x + 7, y + 7, 2, 2, glint ? RGB("#ffe0a0") : nightCrumb)
            }
        }
        // put the light on: day where it's lit, night elsewhere
        let out = PixelBuffer(W, Hh)
        let nd = night.data, dd = day.data
        var px = [UInt8](repeating: 255, count: W * Hh * 4)
        // (the light in 2-pixel steps: it's soft anyway, and that's a quarter of the work)
        for y in stride(from: 0, to: Hh, by: 2) {
            for x in stride(from: 0, to: W, by: 2) {
                let l = light((Double(x) + 1) / Double(T), (Double(y) + 1) / Double(T))
                // (in steps, for a pixel-art glow)
                let q = (l * 5).rounded() / 5
                for yy in y..<min(Hh, y + 2) {
                    for xx in x..<min(W, x + 2) {
                        let i = (yy * W + xx) * 4
                        px[i] = UInt8(Double(nd[i]) * (1 - q) + Double(dd[i]) * q)
                        px[i + 1] = UInt8(Double(nd[i + 1]) * (1 - q) + Double(dd[i + 1]) * q)
                        px[i + 2] = UInt8(Double(nd[i + 2]) * (1 - q) + Double(dd[i + 2]) * q)
                    }
                }
            }
        }
        out.data = px
        // the things in the dark
        for (k, ch) in chasers.enumerated() {
            let lit = light(ch.x, ch.y) > 0.35
            chaser(out, ch, lit: lit, clock: clock, k: k)
        }
        // the two of you
        for w in people.sorted(by: { $0.b.y < $1.b.y }) { person(out, w, clock: clock, painter: painter) }
        return out
    }

    static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = max(0, min(1, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }

    static func wall(_ b: PixelBuffer, _ x: Int, _ y: Int, _ base: RGB, _ top: RGB, _ dark: RGB, open: Bool) {
        b.rect(x, y, T, T, base)
        b.rect(x, y, T, 2, top)
        // a wall with floor below it shows its face
        if open { b.rect(x, y + T - 4, T, 4, mix(dark, RGB(0, 0, 0), 0.25)) }
    }

    static func cookie(_ b: PixelBuffer, _ x: Int, _ y: Int, bright: Bool) {
        b.sprite([".cc.", "cdcc", "ccdc", ".cc."], ["c": RGB("#e3b06a"), "d": RGB("#6a3e22")], x, y)
    }

    static func milk(_ b: PixelBuffer, _ x: Int, _ y: Int, bright: Bool) {
        if bright {
            b.sprite(["..ww....", ".wWWw...", "kwWWwk..", "kWWWWkkk", "kWWWWk.k", "kWWWWkkk", "kWWWWk..", ".kkkk..."], ["k": RGB("#6a5a50"), "w": RGB("#ffffff"), "W": RGB("#f4ecd8")], x, y)
        } else {
            b.sprite(["........", "........", ".kkkk...", ".kWWk...", ".kWWk...", ".kkkk...", "........", "........"], ["k": RGB("#3b3550"), "W": RGB("#5a5478")], x, y)
        }
    }

    static func chaser(_ b: PixelBuffer, _ c: Snack.Chaser, lit: Bool, clock: Double, k: Int) {
        let cx = Int((c.x * Double(T)).rounded()), cy = Int((c.y * Double(T)).rounded())
        let look = c.d == 0 ? 1 : c.d == 2 ? -1 : 0
        if lit {
            // held still: a grey, puffy little shadow, wobbling
            let wob = c.still ? Int((sin(clock * 14 + Double(k)) * 1).rounded()) : 0
            b.sprite(["...kkkkk...", "..kSSSSSk..", ".kSSSSSSSk.", ".kSwkSwkSk.", ".kSSSSSSSk.", "kSSSSSSSSSk", "kSSSSSSSSSk", "kSkSSkSSkSk", ".k.kk.kk.k."],
                     ["k": RGB("#1b1726"), "S": c.still ? RGB("#8b8aa6") : RGB("#4a4366"), "w": RGB("#ffffff")], cx - 5 + wob, cy - 6)
            if c.still {
                // little sparks: frozen in the light
                let t = Int(clock * 6 + Double(k)) % 3
                b.set(cx + 6, cy - 6 - t, RGB("#fff3c4"))
                b.set(cx - 7, cy - 4 + t % 2, RGB("#fff3c4"))
            }
        } else {
            // in the dark: two eyes
            let blink = (clock + Double(k) * 1.3).truncatingRemainder(dividingBy: 4) < 0.15
            if !blink {
                for ex in [cx - 3 + look, cx + 1 + look] { b.rect(ex, cy - 2, 2, 2, RGB("#ffe066")) }
            }
        }
    }

    static func person(_ b: PixelBuffer, _ w: Who, clock: Double, painter: PlatformArt.Painter) {
        if w.hurt < Snack.safeMs / 1000, Int(w.hurt * 10) % 2 == 0 { return }
        let fig = painter.figure(PlatformArt.Runner(look: w.look, x: 0, y: 0, vx: w.moving ? 40 : 0, g: true, f: w.f, walk: w.walk), clock: clock)
        let cx = Int((w.b.x * Double(T)).rounded()), cy = Int((w.b.y * Double(T)).rounded())
        // feet a little below the square's middle
        b.blit(fig, cx - 14, cy + 6 - 32)
        // the lantern, in your hand
        let lx = cx + (w.f > 0 ? 5 : -7)
        b.sprite([".k.", "kyk", "kyk", ".k."], ["k": RGB("#3a2a1a"), "y": RGB("#ffd96a")], lx, cy - 6)
        if let m = w.marker {
            b.sprite(["kkkkk", ".kmk.", "..k.."], ["k": RGB("#2a1d1c"), "m": m], cx - 2, cy - 30)
        }
    }
}
