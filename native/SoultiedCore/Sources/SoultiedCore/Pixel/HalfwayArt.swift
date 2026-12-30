import Foundation

/*
 * Meet Me Halfway's strip (Halfway.swift): grass, roads with little cars and vans, rivers with logs, and the two of
 * you as the climbing games draw you. Squares of 24 pixels, nine across and thirteen down; your own side is always at
 * the bottom (`flip` turns the strip round for whoever joined), with you upright either way.
 */

public enum HalfwayArt {
    public static let T = 24
    public static var width: Int { Halfway.cols * T }
    public static var height: Int { Halfway.rows * T }

    public struct Who {
        public var look: AvatarConfig
        public var pos: Halfway.Pos
        /// seconds since your last hop (for the little jump), and since a fall (blinking)
        public var hop: Double
        public var hurt: Double
        public var marker: RGB?
        public init(look: AvatarConfig, pos: Halfway.Pos, hop: Double = 9, hurt: Double = 9, marker: RGB? = nil) {
            self.look = look
            self.pos = pos
            self.hop = hop
            self.hurt = hurt
            self.marker = marker
        }
    }

    static let grassA = RGB("#74b24f"), grassB = RGB("#68a646"), grassDark = RGB("#4f8a37")
    static let road = RGB("#3f3b44"), roadEdge = RGB("#57525e"), roadLine = RGB("#e2d08e")
    static let water = RGB("#3f80bb"), waterDeep = RGB("#356fa6"), ripple = RGB("#8cc3ea")
    static let log = RGB("#8a5a34"), logLight = RGB("#a8723f"), logDark = RGB("#5e3a1f")
    static let carColors = ["#d9534f", "#4f86d9", "#f0c04a", "#3fae9b", "#9a6ad4"].map { RGB($0) }

    /// the strip at `t` seconds into the level, with you and your person on it
    public static func paint(_ L: Halfway.Level, t: Double, me: Who, them: Who?, flip: Bool, clock: Double, painter: PlatformArt.Painter, met: (col: Double, row: Int, age: Double)? = nil) -> PixelBuffer {
        let b = PixelBuffer(width, height)
        // which row of the picture a row of the strip is (yours at the bottom)
        func y(_ row: Int) -> Int { (flip ? row : Halfway.rows - 1 - row) * T }
        for row in 0..<Halfway.rows {
            let lane = L.lanes[row]
            let top = y(row)
            switch lane.kind {
            case .grass: grass(b, top, row, clock)
            case .road: roadRow(b, top, lane, t, flip: flip)
            case .water: waterRow(b, top, lane, t, clock)
            case .rail: railRow(b, top, lane, t)
            }
        }
        // (Night train, and the long way round: it's dark out, and the train's lamp lights the line)
        let night = L.index == 9 || L.index == 11
        if night {
            let blue = RGB("#1a2350")
            for i in stride(from: 0, to: b.data.count, by: 4) {
                b.data[i] = UInt8((Double(b.data[i]) * 0.5 + Double(blue.r) * 0.5).rounded())
                b.data[i + 1] = UInt8((Double(b.data[i + 1]) * 0.5 + Double(blue.g) * 0.5).rounded())
                b.data[i + 2] = UInt8((Double(b.data[i + 2]) * 0.6 + Double(blue.b) * 0.4).rounded())
            }
            for row in 0..<Halfway.rows where L.lanes[row].kind == .road || L.lanes[row].kind == .rail {
                // headlights
                let lane = L.lanes[row], right = lane.dir > 0
                for th in lane.things {
                    let px = lane.x(th, t)
                    for base in [px, px - lane.loop, px + lane.loop] {
                        let front = Int(((right ? base + th.len : base) * Double(T)).rounded()), long = lane.kind == .rail ? 90 : 34
                        if front < -long || front > width + long { continue }
                        for d in 0..<long {
                            let x = right ? front + d : front - d, h = 2 + d / 5
                            if x >= 0 && x < width { b.rect(x, y(row) + 12 - h, 1, h * 2, RGB("#ffe9a0"), 120 * (1 - Double(d) / Double(long))) }
                        }
                    }
                }
            }
        }
        for row in 0..<Halfway.rows where L.lanes[row].kind == .rail { crossing(b, y(row), L.lanes[row], t) }
        // the two sides: a little white fence along each, so you know where you started
        for row in [0, Halfway.rows - 1] {
            let top = y(row)
            let fy = row == 0 ? (flip ? top + 2 : top + T - 6) : (flip ? top + T - 6 : top + 2)
            b.rect(0, fy + 1, width, 1, RGB("#e8dcc0"))
            for x in stride(from: 3, to: width, by: 8) { b.rect(x, fy - 1, 2, 5, RGB("#f4ecd8")) }
        }
        // the two of you: whoever's further down the picture is drawn last
        var people: [Who] = [me]
        if let them { people.append(them) }
        people.sort { y($0.pos.row) < y($1.pos.row) }
        for w in people { person(b, w, top: y(w.pos.row), clock: clock, painter: painter) }
        if let m = met {
            heart(b, x: Int((m.col + 0.5) * Double(T)) - 5, y: y(m.row) - 14 - Int(min(1, m.age) * 10), clock: clock)
        }
        return b
    }

    static func grass(_ b: PixelBuffer, _ top: Int, _ row: Int, _ clock: Double) {
        b.rect(0, top, width, T, row % 2 == 0 ? grassA : grassB)
        for c in 0..<Halfway.cols {
            let h = Halfway.h(row * 31 + c, 7)
            if h < 0.35 {
                let x = c * T + 4 + Int(h * 40) % 14, yy = top + 6 + Int(h * 97) % 12
                b.rect(x, yy, 1, 3, grassDark)
                b.rect(x + 2, yy + 1, 1, 2, grassDark)
            } else if h < 0.45 {
                let x = c * T + 8, yy = top + 9
                b.rect(x, yy, 3, 3, h < 0.4 ? RGB("#f4e27a") : RGB("#f29ab8"))
                b.set(x + 1, yy + 1, RGB("#ffffff"))
            }
        }
    }

    static func roadRow(_ b: PixelBuffer, _ top: Int, _ lane: Halfway.Lane, _ t: Double, flip: Bool) {
        b.rect(0, top, width, T, road)
        b.rect(0, top, width, 2, roadEdge)
        b.rect(0, top + T - 2, width, 2, roadEdge)
        var x = 2
        while x < width {
            b.rect(x, top + T / 2 - 1, 8, 2, roadLine, 170)
            x += 18
        }
        for th in lane.things {
            let px = lane.x(th, t)
            for base in [px, px - Halfway.loop, px + Halfway.loop] {
                let sx = Int((base * Double(T)).rounded())
                if sx > width || sx + Int(th.len) * T < 0 { continue }
                car(b, sx, top, th, faceRight: lane.dir > 0)
            }
        }
    }

    /// a railway line, the lights at each end of it (flashing when a train's coming), and the train
    static func railRow(_ b: PixelBuffer, _ top: Int, _ lane: Halfway.Lane, _ t: Double) {
        b.rect(0, top, width, T, RGB("#8f8578"))
        for k in 0..<70 { b.rect(Int(hash(Double(k) * 3.7) * Double(width)), top + Int(hash(Double(k) * 9.1) * Double(T)), 2, 1, k % 2 == 0 ? RGB("#a89d8e") : RGB("#756c60")) }
        for x in stride(from: 1, to: width, by: 9) { b.rect(x, top + 4, 4, T - 7, RGB("#5e3a1f")); b.rect(x, top + 4, 4, 1, RGB("#8a5a34")) }
        for y in [6, T - 8] { b.rect(0, top + y, width, 3, RGB("#4a4650")); b.rect(0, top + y, width, 1, RGB("#d8d4de")) }
        if lane.bells(t) { b.rect(0, top, width, T, RGB("#e0483a"), 40 + 20 * sin(t * 8)) }
        let right = lane.dir > 0
        for th in lane.things {
            let px = lane.x(th, t)
            for base in [px, px - lane.loop, px + lane.loop] {
                let sx = Int((base * Double(T)).rounded()), w = Int(th.len) * T
                if sx > width || sx + w < 0 { continue }
                let y0 = top + 1
                b.rect(sx, y0 + T - 5, w, 3, RGB(0, 0, 0), 80)
                // three coaches and an engine at the front
                for c in 0..<4 {
                    let cw = w / 4 - 2, cx = sx + c * (w / 4) + 1, engine = right ? c == 3 : c == 0
                    let body = engine ? RGB("#c0392f") : RGB("#2f6b8f")
                    b.rect(cx, y0, cw, T - 5, RGB("#1d1b20"))
                    b.rect(cx + 1, y0 + 1, cw - 2, T - 8, body)
                    b.rect(cx + 1, y0 + 1, cw - 2, 2, mix(body, RGB(255, 255, 255), 0.35))
                    b.rect(cx + 1, y0 + 14, cw - 2, 2, RGB("#f3d9a4"))
                    // (few and wide: a row of little ones, going by this fast, flickers)
                    if engine { b.rect(right ? cx + cw - 13 : cx + 5, y0 + 5, 8, 6, RGB("#ffe9a0")) } else { let ww = cw - 14; b.rect(cx + 7, y0 + 5, ww, 6, RGB("#ffe9a0")); b.rect(cx + 7, y0 + 5, ww, 1, RGB(255, 255, 255)); b.rect(cx + 7 + ww / 2, y0 + 5, 2, 6, body) }
                    for q in [6, cw - 14] { b.rect(cx + q, y0 + T - 7, 8, 4, RGB("#1d1b20")); b.rect(cx + q + 2, y0 + T - 6, 3, 1, RGB("#8f8a96")) }
                }
                b.rect(right ? sx + w - 4 : sx + 1, y0 + 12, 3, 3, RGB("#fffbe0"))
            }
        }
    }

    /// the lights at each end of a line, one then the other when a train's coming
    static func crossing(_ b: PixelBuffer, _ top: Int, _ lane: Halfway.Lane, _ t: Double) {
        let on = lane.bells(t), flash = Int(t * 7) % 2 == 0
        for x in [3, width - 13] {
            b.rect(x + 4, top - 1, 2, 13, RGB("#2a1b18"))
            b.rect(x - 1, top - 8, 12, 8, RGB("#2a1b18"))
            for k in 0..<2 {
                let lit = on && flash == (k == 0)
                b.rect(x + k * 6, top - 7, 4, 6, lit ? RGB("#ff5a48") : RGB("#6a2a26"))
                if lit { b.rect(x + k * 6 + 1, top - 6, 2, 2, RGB("#ffd0c0")); GameScenes.glow(b, x + k * 6 + 2, top - 4, 11, RGB("#ff5a48"), 150) }
            }
        }
    }

    static func car(_ b: PixelBuffer, _ x: Int, _ top: Int, _ th: Halfway.Thing, faceRight: Bool) {
        let w = Int(th.len) * T - 4
        let body = carColors[th.look % carColors.count]
        let dark = mix(body, RGB(0, 0, 0), 0.35), light = mix(body, RGB(255, 255, 255), 0.3)
        let x0 = x + 2, y0 = top + 4
        // shadow, wheels, body, roof and windows
        b.rect(x0 + 1, y0 + 15, w - 2, 2, RGB(0, 0, 0), 70)
        for wx in [x0 + 3, x0 + w - 7] { b.rect(wx, y0 + 12, 4, 4, RGB("#1d1b20")) }
        b.rect(x0, y0 + 5, w, 9, body)
        b.rect(x0, y0 + 5, w, 1, light)
        b.rect(x0, y0 + 13, w, 1, dark)
        let cabW = th.len > 1 ? 14 : w - 8
        let cabX = th.len > 1 ? (faceRight ? x0 + w - cabW - 2 : x0 + 2) : x0 + 4
        b.rect(cabX, y0, cabW, 6, body)
        b.rect(cabX + 2, y0 + 1, cabW - 4, 4, RGB("#bfe3f5"))
        b.rect(cabX + 2, y0 + 1, 2, 4, RGB("#e8f6ff"))
        if th.len > 1 {
            // a van's back: its load
            let bx = faceRight ? x0 + 2 : x0 + 18
            b.rect(bx, y0 + 1, w - 20, 5, RGB("#e8dcc0"))
        }
        // lights at the front
        let fx = faceRight ? x0 + w - 2 : x0
        b.rect(fx, y0 + 7, 2, 2, RGB("#fff3a8"))
    }

    static func waterRow(_ b: PixelBuffer, _ top: Int, _ lane: Halfway.Lane, _ t: Double, _ clock: Double) {
        b.rect(0, top, width, T, water)
        b.rect(0, top + T - 3, width, 3, waterDeep)
        let drift = Int((clock * 6).rounded()) % 12
        for k in 0..<(width / 12 + 2) {
            let x = k * 12 - drift + (top / T % 2) * 6
            b.rect(x, top + 6 + (k % 3) * 5, 4, 1, ripple, 150)
        }
        for th in lane.things {
            let px = lane.x(th, t)
            for base in [px, px - Halfway.loop, px + Halfway.loop] {
                let sx = Int((base * Double(T)).rounded())
                if sx > width || sx + Int(th.len) * T < 0 { continue }
                logAt(b, sx, top, Int(th.len) * T)
            }
        }
    }

    static func logAt(_ b: PixelBuffer, _ x: Int, _ top: Int, _ w: Int) {
        let y0 = top + 4
        b.rect(x + 1, y0 + 15, w - 2, 2, RGB(0, 0, 0), 60)
        b.rect(x + 1, y0, w - 2, 15, log)
        b.rect(x + 1, y0, w - 2, 2, logLight)
        b.rect(x + 1, y0 + 13, w - 2, 2, logDark)
        var k = x + 6
        while k < x + w - 6 {
            b.rect(k, y0 + 5, 5, 1, logDark)
            k += 11
        }
        // the cut ends
        for ex in [x, x + w - 5] {
            b.rect(ex, y0, 5, 15, RGB("#c99560"))
            b.rect(ex + 1, y0 + 4, 3, 7, RGB("#a8723f"))
            b.set(ex + 2, y0 + 7, RGB("#8a5a34"))
        }
    }

    static func person(_ b: PixelBuffer, _ w: Who, top: Int, clock: Double, painter: PlatformArt.Painter) {
        if w.hurt < Halfway.hurtMs / 1000, Int(w.hurt * 10) % 2 == 0 { return }
        let lift = w.hop < 0.18 ? Int((sin(w.hop / 0.18 * Double.pi) * 6).rounded()) : 0
        let fig = painter.figure(PlatformArt.Runner(look: w.look, x: 0, y: 0, g: lift == 0, f: w.pos.f), clock: clock)
        let cx = Int(((w.pos.col + 0.5) * Double(T)).rounded())
        // feet a little above the square's bottom edge
        b.blit(fig, cx - 14, top + T - 4 - 32 - lift)
        if let m = w.marker {
            let mx = cx - 3, my = top + T - 4 - 32 - lift - 2
            b.sprite(["kkkkkkk", ".kmmmk.", "..kmk..", "...k..."], ["k": RGB("#2a1d1c"), "m": m], mx, my)
        }
    }

    static func heart(_ b: PixelBuffer, x: Int, y: Int, clock: Double) {
        b.sprite([".rr.rr.", "rRrrrrr", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."], ["r": RGB("#e0485f"), "R": RGB("#ffb3c1")], x, y)
    }
}
