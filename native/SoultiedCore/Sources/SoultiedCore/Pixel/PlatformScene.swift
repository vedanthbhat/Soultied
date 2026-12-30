import Foundation

/*
 * A frame of a climbing game, put together (PlatformArt has the pieces): the sky and what's far off behind the
 * level, the level's tiles, everything that moves or changes, the two of you, the thread, the water, and the little
 * bursts (a coin popping out of a block, a critter squashed, a star found). One painter per game screen keeps what
 * only needs drawing once: each level's tiles, and each of your heads.
 *
 * The runners are your own characters as the room draws them, made small: your own head and hair (and hat and
 * glasses) on a little body in your own clothes, with a run, a jump, a fall and a hang.
 */

public extension PlatformArt {
    /// someone running about, as this frame shows them
    struct Runner {
        public var look: AvatarConfig
        /// their box's top-left, in level units
        public var x: Double
        public var y: Double
        public var vx: Double
        public var vy: Double
        public var g: Bool
        /// which way they face: 1 right, -1 left
        public var f: Double
        /// how far they've run, for the steps
        public var walk: Double
        /// hanging from the thread
        public var hanging: Bool
        /// seconds of being dizzy left (knocked about in a race)
        public var dizzy: Double
        /// not drawn this frame (blinking after a fall)
        public var hidden: Bool
        /// a little arrow over them, in their colour (to tell the two of you apart)
        public var marker: RGB?

        public init(look: AvatarConfig, x: Double, y: Double, vx: Double = 0, vy: Double = 0, g: Bool = true, f: Double = 1, walk: Double = 0, hanging: Bool = false, dizzy: Double = 0, hidden: Bool = false, marker: RGB? = nil) {
            self.look = look
            self.x = x
            self.y = y
            self.vx = vx
            self.vy = vy
            self.g = g
            self.f = f
            self.walk = walk
            self.hanging = hanging
            self.dizzy = dizzy
            self.hidden = hidden
            self.marker = marker
        }
    }

    /// a little burst: where (level units) and when (the painter's clock)
    struct Pop {
        public enum Kind: Sendable { case coin, star, puff, dust, splash, sparkle }
        public var kind: Kind
        public var x: Double
        public var y: Double
        public var at: Double
        public init(_ kind: Kind, x: Double, y: Double, at: Double) {
            self.kind = kind
            self.x = x
            self.y = y
            self.at = at
        }
        public var life: Double {
            switch kind {
            case .coin: return 0.55
            case .star: return 0.7
            case .puff: return 0.4
            case .dust: return 0.3
            case .splash: return 0.6
            case .sparkle: return 0.9
            }
        }
    }

    /// everything a frame shows
    struct Frame {
        public var level: Platform.Level
        public var theme: Theme
        /// the level unit at the top of the picture
        public var top: Double
        /// the picture's height, in art pixels (its width is the level's)
        public var height: Int
        /// seconds into the try (the moving ledges and the critters go by it)
        public var t: Double
        /// a clock that never stops, in seconds (for the coins turning, the water, the snow)
        public var clock: Double
        /// the cracked ledges stood on (tileKey → t)
        public var touched: [Int: Double] = [:]
        /// the blocks bumped (tileKey → clock, or -1 for long ago)
        public var bumped: [Int: Double] = [:]
        /// the springs last bounced on (tileKey → clock)
        public var springs: [Int: Double] = [:]
        /// the loose coins and stars already taken (by number)
        public var coinsTaken: Set<Int> = []
        public var starsTaken: Set<Int> = []
        /// the critters squashed (by number → clock)
        public var stomped: [Int: Double] = [:]
        /// the plates pressed (by number), and the gates (0 shut, 1 open)
        public var plates: Set<Int> = []
        public var gates: Double = 0
        /// the door (0 shut, 1 open)
        public var door: Double = 0
        /// the water's surface, in level units
        public var water: Double? = nil
        /// a thread between the first two runners, this long (level units)
        public var rope: Double? = nil
        public var runners: [Runner] = []
        /// a rocket's fuse (0 to 1), what's over the door, and how far the lights are up (nil: they've not gone out)
        public var fuse: Double = 0
        public var keepsake: Tied.Keepsake = .none
        public var lit: Double? = nil
        public var pops: [Pop] = []
        /// blocks only one of you can see (tileKey → tile): drawn faint, the way a trap you've set looks to you
        public var ghosts: [Int: UInt8] = [:]
        /// tiles that differ from the level's own drawing (tileKey → tile)
        public var over: [Int: UInt8] = [:]
        /// a line of danger coming up from below (level units), drawn as a glowing edge (a race's closing floor)
        public var rising: Double? = nil
        /// Trust Fall: the level's traps (for where they are and what they look like), the ones gone off (both of
        /// you see those), whether this is the seer's screen (who sees them all, outlined in pink), and the seer's
        /// warnings (tileKey → clock); a drop-away ledge stood on goes by `touched`
        public var trust: TrustFall.Level? = nil
        public var revealed: Set<Int> = []
        public var seer = false
        public var pings: [Int: Double] = [:]

        public init(level: Platform.Level, theme: Theme, top: Double, height: Int, t: Double, clock: Double) {
            self.level = level
            self.theme = theme
            self.top = top
            self.height = height
            self.t = t
            self.clock = clock
        }
    }

    /// keeps what's drawn once, and draws each frame
    final class Painter {
        private var tileCache: [String: PixelBuffer] = [:]
        private var heads: [String: (head: PixelBuffer, hairBack: [(x: Int, y: Int, c: RGB)], hair: RGB)] = [:]

        public init() {}

        /// a level's tiles in one look (drawn the first time it's asked for)
        public func tiles(_ L: Platform.Level, _ th: Theme) -> PixelBuffer {
            let key = "\(L.name)|\(th.id)|\(L.height)"
            if let b = tileCache[key] { return b }
            let b = PlatformArt.tiles(L, th)
            tileCache[key] = b
            return b
        }

        public func paint(_ fr: Frame) -> PixelBuffer {
            let L = fr.level, th = fr.theme
            let W = L.cols * T
            let H = Swift.max(1, fr.height)
            let b = PixelBuffer(W, H)
            let camY = Int((fr.top * Double(S)).rounded())
            switch th.style {
            case .neon: PlatformArt.neonBackdrop(b, th, camY: camY, levelH: L.height * T, clock: fr.clock)
            case .paper:
                PlatformArt.paperBackdrop(b, th, camY: camY, levelH: L.height * T, clock: fr.clock)
                PlatformArt.paperShadows(b, L, th, camY: camY, over: fr.over)
            case .classic where th.place != .tower:
                PlatformArt.placeBackdrop(b, th, camY: camY, levelH: L.height * T, clock: fr.clock)
                PlatformArt.placeRigs(b, L, th, camY: camY, t: fr.t)
            case .classic: PlatformArt.backdrop(b, th, camY: camY, levelH: L.height * T, clock: fr.clock)
            case .temple: PlatformArt.templeBackdrop(b, th, camY: camY, levelH: L.height * T, clock: fr.clock)
            case .candy:
                PlatformArt.candyBackdrop(b, th, camY: camY, levelH: L.height * T, clock: fr.clock)
                PlatformArt.placeRigs(b, L, th, camY: camY, t: fr.t)
            }
            // the level's fixed tiles (and, in neon, the glow round them)
            let tl = tiles(L, th)
            blend(tl, into: b, fromRow: camY)
            if th.style == .neon { PlatformArt.neonGlows(b, L, th, camY: camY, over: fr.over, clock: fr.clock) }
            if th.style == .temple { PlatformArt.templeGlows(b, L, th, camY: camY, over: fr.over, clock: fr.clock) }
            // what changes: in view (a tile above or below, for what pokes out)
            let r0 = Swift.max(0, camY / T - 2), r1 = Swift.min(L.height - 1, (camY + H) / T + 2)
            if r0 <= r1 {
                for r in r0...r1 {
                    for c in 0..<L.cols {
                        let k = Platform.tileKey(c, r)
                        let t = fr.over[k] ?? L.at(c, r)
                        let x = c * T, y = r * T - camY
                        switch t {
                        case Platform.coinBlock, Platform.starBlock:
                            let at = fr.bumped[k]
                            var lift = 0
                            if let at, at >= 0 {
                                let a = (fr.clock - at) / 0.22
                                if a >= 0 && a < 1 { lift = Int((7 * (1 - abs(2 * a - 1))).rounded()) }
                            }
                            PlatformArt.block(b, x, y - lift, kind: t, empty: at != nil, t: fr.clock + Double(c) * 0.13, th)
                        case Platform.crumble:
                            let left = L.at(c - 1, r) != Platform.crumble, right = L.at(c + 1, r) != Platform.crumble
                            if let at = fr.touched[k] {
                                let since = fr.t - at
                                if since < 0 || since >= Platform.crumbleAfter + Platform.crumbleBack {
                                    PlatformArt.crumble(b, x, y, shake: 0, fall: -1, left: left, right: right, th)
                                } else if since < Platform.crumbleAfter {
                                    PlatformArt.crumble(b, x, y, shake: Int(fr.clock * 13) % 2 == 0 ? 1 : -1, fall: -1, left: left, right: right, th)
                                } else {
                                    let back = Platform.crumbleAfter + Platform.crumbleBack - since
                                    if back < 0.3 {
                                        // coming back: faint, then whole
                                        PlatformArt.ledge(b, x, y, th, left: left, right: right, crumbly: true, alpha: 255 * (1 - back / 0.3))
                                    } else {
                                        PlatformArt.crumble(b, x, y, shake: 0, fall: (since - Platform.crumbleAfter) / 0.4, left: left, right: right, th)
                                    }
                                }
                            } else {
                                PlatformArt.crumble(b, x, y, shake: 0, fall: -1, left: left, right: right, th)
                            }
                        case Platform.spring:
                            let at = fr.springs[k] ?? -10
                            let a = (fr.clock - at) / 0.25
                            PlatformArt.spring(b, x, y, squash: a >= 0 && a < 1 ? 1 - a : 0, th)
                        case Platform.gate:
                            PlatformArt.gate(b, x, y, open: fr.gates, th)
                        case Platform.air where fr.over[k] != nil && L.at(c, r) == Platform.ledge:
                            // a ledge taken away (a trapdoor gone off): an open hatch where it was
                            PlatformArt.trapdoor(b, x, y, th)
                        case Platform.ground, Platform.bricks, Platform.pipe, Platform.ledge, Platform.spikes:
                            // (a tile that's been changed from the level's own: drawn here, over the fixed one)
                            if fr.over[k] != nil {
                                switch t {
                                case Platform.bricks: PlatformArt.brick(b, x, y, th, top: true)
                                case Platform.ledge: PlatformArt.ledge(b, x, y, th, left: true, right: true, crumbly: false)
                                case Platform.spikes: PlatformArt.spikes(b, x, y, th)
                                default: PlatformArt.brick(b, x, y, th, top: true)
                                }
                            }
                        case Platform.glove, Platform.jam, Platform.mirror: PlatformArt.layTrap(b, x, y, t)
                        case Platform.hidden where fr.seer:
                            PlatformArt.ghost(b, x, y, Platform.bricks, th, clock: fr.clock, outline: nil)
                            PlatformArt.seerMark(b, x, y, T, T, clock: fr.clock)
                        case Platform.popSpikes where fr.seer:
                            PlatformArt.ghost(b, x, y, Platform.spikes, th, clock: fr.clock, outline: nil)
                            PlatformArt.seerMark(b, x, y, T, T, clock: fr.clock)
                        case Platform.invisible:
                            let left = !PlatformArt.ledgy(L.at(c - 1, r)), right = !PlatformArt.ledgy(L.at(c + 1, r))
                            if fr.revealed.contains(k) {
                                PlatformArt.glass(b, x, y, th, left: left, right: right, clock: fr.clock + Double(c) * 0.2)
                            } else if fr.seer {
                                PlatformArt.ghost(b, x, y, Platform.ledge, th, clock: fr.clock, outline: nil)
                                PlatformArt.seerMark(b, x, y - 2, T, 10, clock: fr.clock)
                            }
                        case Platform.fakeLedge:
                            let left = !PlatformArt.ledgy(L.at(c - 1, r)), right = !PlatformArt.ledgy(L.at(c + 1, r))
                            if fr.revealed.contains(k) {
                                // found out: only a painted outline of a ledge
                                PlatformArt.ledge(b, x, y, th, left: left, right: right, crumbly: false, alpha: 55)
                                PlatformArt.dashes(b, x, y, T, 6, RGB("#ffffff"), 150)
                            } else {
                                PlatformArt.ledge(b, x, y, th, left: left, right: right, crumbly: false)
                                if fr.seer { PlatformArt.seerMark(b, x, y - 2, T, 10, clock: fr.clock) }
                            }
                        case Platform.dropAway:
                            let left = !PlatformArt.ledgy(L.at(c - 1, r)), right = !PlatformArt.ledgy(L.at(c + 1, r))
                            var standing = true
                            if let at = fr.touched[k], fr.t - at >= 0 {
                                let since = fr.t - at
                                if since < TrustFall.dropAfter {
                                    PlatformArt.crumble(b, x, y, shake: Int(fr.clock * 13) % 2 == 0 ? 1 : -1, fall: -1, left: left, right: right, th)
                                } else {
                                    standing = false
                                    PlatformArt.crumble(b, x, y, shake: 0, fall: (since - TrustFall.dropAfter) / 0.4, left: left, right: right, th)
                                }
                            } else if fr.revealed.contains(k) {
                                // (it dropped before: cracked now, so you know)
                                PlatformArt.crumble(b, x, y, shake: 0, fall: -1, left: left, right: right, th)
                            } else {
                                PlatformArt.ledge(b, x, y, th, left: left, right: right, crumbly: false)
                            }
                            if fr.seer && standing { PlatformArt.seerMark(b, x, y - 2, T, 10, clock: fr.clock) }
                        default: break
                        }
                        if let g = fr.ghosts[k] { PlatformArt.ghost(b, x, y, g, th, clock: fr.clock) }
                    }
                }
            }
            for (i, p) in L.plates.enumerated() where p.r >= r0 - 1 && p.r <= r1 + 1 {
                PlatformArt.plate(b, p.c * T, p.r * T - camY, pressed: fr.plates.contains(i))
            }
            // the door
            let d = L.door
            let dx = Int((d.x0 * Double(S)).rounded()), dy = Int((d.y0 * Double(S)).rounded()) - camY
            if dy > -40 && dy < H + 8 { PlatformArt.door(b, dx, dy, open: fr.door, t: fr.clock, th) }
            // Trust Fall's door that isn't: just like the real one, until someone tries it
            if let tl = fr.trust, tl.fakeDoor.x1 > tl.fakeDoor.x0 {
                let fx = Int((tl.fakeDoor.x0 * Double(S)).rounded()), fy = Int((tl.fakeDoor.y0 * Double(S)).rounded()) - camY
                let w = Int(((tl.fakeDoor.x1 - tl.fakeDoor.x0) * Double(S)).rounded()), h = Int(((tl.fakeDoor.y1 - tl.fakeDoor.y0) * Double(S)).rounded())
                if fy > -40 && fy < H + 8 {
                    let exposed = tl.traps.contains { $0.kind == .door && fr.revealed.contains($0.key) }
                    PlatformArt.door(b, fx, fy, open: 0, t: fr.clock, th)
                    if exposed { PlatformArt.boarded(b, fx, fy, w, h, th) }
                    if fr.seer && !exposed { PlatformArt.seerMark(b, fx + 2, fy, w - 4, h, clock: fr.clock) }
                }
            }
            // the moving ledges
            for m in L.movers {
                let p = Platform.moverAt(m, fr.t)
                let y = Int((p.y * Double(S)).rounded()) - camY
                if th.place != .tower || m.kind != .slide { if y > -40 && y < H + 40 { PlatformArt.placeMover(b, m, Int((p.x * Double(S)).rounded()), y, Int(m.w) * S, th, t: fr.clock) } } else
                if y > -16 && y < H + 16 { PlatformArt.mover(b, Int((p.x * Double(S)).rounded()), y, Int(m.w) * S, th, t: fr.clock) }
            }
            if !L.rockets.isEmpty { PlatformArt.placeRockets(b, L, th, camY: camY, t: fr.clock, fuse: fr.fuse) }
            // the loose coins and stars
            for (i, it) in L.coins.enumerated() where it.block < 0 && !fr.coinsTaken.contains(i) {
                let y = it.r * T + 8 - camY
                if y > -16 && y < H + 16 { PlatformArt.coin(b, it.c * T + 8, y, t: fr.clock + Double(i) * 0.09) }
            }
            for (i, it) in L.stars.enumerated() where it.block < 0 && !fr.starsTaken.contains(i) {
                let bob = Int((2 * PlatformArt.cosLite(fr.clock * 3 + Double(i))).rounded())
                let y = it.r * T + 8 - camY + bob
                if y > -24 && y < H + 24 { PlatformArt.star(b, it.c * T + 8, y, t: fr.clock + Double(i) * 0.3) }
            }
            // the critters (squashed ones lie flat a moment, then they're gone)
            for (i, k) in L.critters.enumerated() {
                let p = Platform.critterAt(k, fr.t)
                let x = Int((p.x * Double(S)).rounded()), y = Int((p.y * Double(S)).rounded()) - camY
                if y < -20 || y > H + 20 { continue }
                if let at = fr.stomped[i] {
                    if fr.clock - at < 0.5 && fr.clock >= at { PlatformArt.critter(b, x, y, dir: p.dir, t: fr.t, squashed: true, th) }
                } else {
                    PlatformArt.critter(b, x, y, dir: p.dir, t: fr.t, squashed: false, th)
                }
            }
            // the thread between the first two of you, behind you both
            if let rope = fr.rope, fr.runners.count >= 2, !fr.runners[0].hidden || !fr.runners[1].hidden {
                let a = fr.runners[0], c = fr.runners[1]
                let s = Double(S)
                let feet = Swift.max(a.y, c.y) * s + Platform.ch * s - Double(camY)
                PlatformArt.thread(b, ax: (a.x + Platform.cw / 2) * s, ay: (a.y + 7) * s - Double(camY), bx: (c.x + Platform.cw / 2) * s, by: (c.y + 7) * s - Double(camY), rope: rope, feet: feet)
            }
            // you two: the second one drawn behind the first
            for r in fr.runners.reversed() where !r.hidden { runner(b, r, camY: camY, clock: fr.clock) }
            // the wind and the steam, and whatever's coming through
            // (in Trust Fall only the seer sees the wind, or a dart before it flies)
            let sees = fr.trust == nil || fr.seer
            if !L.zones.isEmpty, sees { PlatformArt.placeZones(b, L, th, camY: camY, t: fr.t) }
            if !L.hazards.isEmpty { PlatformArt.placeHazards(b, L, th, camY: camY, t: fr.t, warned: sees) }
            // what's waiting over the door
            if fr.keepsake != .none, fr.door < 1 {
                let k = PlatformArt.keepsake(fr.keepsake), kx = (dx + Int((d.x1 * Double(S)).rounded())) / 2 - (k.rows.first?.count ?? 0) / 2, ky = dy - 20 + Int((2 * PlatformArt.cosLite(fr.clock * 2.4)).rounded())
                if ky > -20 && ky < H { KitchenArt.ellipse(b, kx + 5, ky + 5, 11, 11, RGB("#fff4b0"), 80); b.sprite(k.rows, k.pal, kx, ky) }
            }
            // the seer's warnings, over everything on the level
            for (k, at) in fr.pings { PlatformArt.ping(b, (k % 64) * T, (k / 64) * T - camY, age: fr.clock - at) }
            // the bursts
            for p in fr.pops { PlatformArt.pop(b, p, camY: camY, clock: fr.clock) }
            // the rising danger, then the water, over everything below them
            if let rise = fr.rising {
                let edge = Int((rise * Double(S)).rounded()) - camY
                // (in the candy factory, it's melted chocolate)
                if th.style == .temple { PlatformArt.lava(b, surface: edge, t: fr.clock) } else if th.style == .candy { PlatformArt.chocolate(b, edge: edge, clock: fr.clock) } else { PlatformArt.closing(b, edge: edge, clock: fr.clock) }
            }
            if let w = fr.water { PlatformArt.water(b, surface: Int((w * Double(S)).rounded()) - camY, t: fr.clock, th) }
            if th.snow { PlatformArt.snowfall(b, camY: camY, clock: fr.clock) }
            if let lit = fr.lit {
                var lights: [(x: Double, y: Double, r: Double)] = fr.runners.filter { !$0.hidden }.map { (($0.x + 3) * Double(S), ($0.y + 5) * Double(S) - Double(camY), 44) }
                if lights.count == 2 { lights.append(((lights[0].x + lights[1].x) / 2, (lights[0].y + lights[1].y) / 2, 30)) }
                lights.append((Double(dx) + 16, Double(dy) + 14, 40))
                for m in L.movers { let p = Platform.moverAt(m, fr.t); lights.append(((p.x + m.w / 2) * Double(S), (p.y + 5) * Double(S) - Double(camY), 32)) }
                for (i, p) in L.plates.enumerated() { lights.append((Double(p.c * T + 8), Double(p.r * T + 12 - camY), fr.plates.contains(i) ? 40 : 16)) }
                PlatformArt.placeDark(b, lights.filter { $0.y > -60 && $0.y < Double(H) + 60 }, on: lit)
            }
            // each look's finish: the arcade's scanlines, the page's darker edges
            if th.style == .neon { PlatformArt.scanlines(b) }
            if th.style == .paper { PlatformArt.paperVignette(b, th) }
            if th.style == .temple { PlatformArt.templeShade(b, th) }
            return b
        }

        /// draws the fixed tiles over the sky, from a row of the level's drawing down
        private func blend(_ src: PixelBuffer, into b: PixelBuffer, fromRow: Int) {
            let w = Swift.min(src.w, b.w)
            for y in 0..<b.h {
                var sy = y + fromRow
                if sy < 0 { continue }
                // (below the level: the bottom of its last row of tiles again, as the ground goes on down)
                if sy >= src.h {
                    if src.h < 8 { continue }
                    sy = src.h - 8 + (sy - src.h) % 8
                }
                var si = sy * src.w * 4
                var di = y * b.w * 4
                for _ in 0..<w {
                    let a = src.data[si + 3]
                    if a == 255 {
                        b.data[di] = src.data[si]
                        b.data[di + 1] = src.data[si + 1]
                        b.data[di + 2] = src.data[si + 2]
                        b.data[di + 3] = 255
                    } else if a > 0 {
                        let k = Int(a), j = 255 - k
                        b.data[di] = UInt8((Int(b.data[di]) * j + Int(src.data[si]) * k) / 255)
                        b.data[di + 1] = UInt8((Int(b.data[di + 1]) * j + Int(src.data[si + 1]) * k) / 255)
                        b.data[di + 2] = UInt8((Int(b.data[di + 2]) * j + Int(src.data[si + 2]) * k) / 255)
                        b.data[di + 3] = 255
                    }
                    si += 4
                    di += 4
                }
            }
        }

        /* ---------- the runners ---------- */

        /// your head as the room draws it (with your hair, hat and glasses), cropped at the chin; and the hair that
        /// hangs below it, to go down your back
        private func head(_ look: AvatarConfig, blink: Bool) -> (head: PixelBuffer, hairBack: [(x: Int, y: Int, c: RGB)], hair: RGB) {
            let key = "\(look.hashValue)|\(blink)"
            if let h = heads[key] { return h }
            let rc = renderCharacter(look, .stand, CharacterFrame(blink: blink))
            let full = rc.buf
            var first = 0
            scan: for y in 0..<full.h {
                for x in 0..<full.w where full.alphaAt(x, y) != 0 {
                    first = y
                    break scan
                }
            }
            first = Swift.min(first, rc.headTop)
            let chin = rc.headTop + 11
            let hb = PixelBuffer(full.w, chin - first + 1)
            for y in first...chin {
                for x in 0..<full.w {
                    let i = (y * full.w + x) * 4
                    if full.data[i + 3] == 0 { continue }
                    // (the shoulders and collar are below the chin, except at the very sides: leave them out)
                    if y > rc.headTop + 10 && (x < 5 || x > 18) { continue }
                    hb.set(x, y - first, RGB(full.data[i], full.data[i + 1], full.data[i + 2]), Double(full.data[i + 3]))
                }
            }
            // the hair hanging below the chin (long hair, braids, a hijab): its pixels, by colour
            let hairSw = look.hairStyle == "hijab"
                ? (Wardrobe.clothColors.first { $0.id == look.hairColor } ?? Wardrobe.clothColors[1])
                : Wardrobe.find(Wardrobe.hairColors, look.hairColor)
            let hairCols: Set<RGB> = [hairSw.base, hairSw.light, hairSw.shadow]
            var back: [(x: Int, y: Int, c: RGB)] = []
            if chin + 1 < full.h {
                for y in (chin + 1)..<Swift.min(full.h, chin + 9) {
                    for x in 0..<full.w {
                        let i = (y * full.w + x) * 4
                        if full.data[i + 3] == 0 { continue }
                        let c = RGB(full.data[i], full.data[i + 1], full.data[i + 2])
                        if hairCols.contains(c) && (x <= 7 || x >= 16) { back.append((x: x, y: y - chin, c: c)) }
                    }
                }
            }
            let out = (head: hb, hairBack: back, hair: hairSw.base, top: rc.headTop - first)
            heads[key] = (head: out.head, hairBack: out.hairBack, hair: out.hair)
            headTops[key] = out.top
            return heads[key]!
        }
        private var headTops: [String: Int] = [:]

        private func runner(_ b: PixelBuffer, _ r: Runner, camY: Int, clock: Double) {
            let s = Double(S)
            let bx = Int((r.x * s).rounded()), by = Int((r.y * s).rounded()) - camY
            if by < -40 || by > b.h + 8 { return }
            // a shadow at your feet, on the ground
            if r.g {
                for i in -6...6 {
                    let a = 70.0 * (1 - Double(i * i) / 49)
                    b.set(bx + 6 + i, by + 24, RGB(0, 0, 0), a)
                    if abs(i) < 4 { b.set(bx + 6 + i, by + 25, RGB(0, 0, 0), a * 0.5) }
                }
            }
            // the blink: now and then, for a moment
            let blinkPhase = (clock + Double(r.look.hashValue & 0xff) / 97).truncatingRemainder(dividingBy: 3.4)
            let blink = blinkPhase < 0.12
            let h = head(r.look, blink: blink)
            let top = headTops["\(r.look.hashValue)|\(blink)"] ?? 0
            let sprite = PixelBuffer(28, 36)
            // (the sprite's box starts 8 in and 8 down, so hair and hands can poke out)
            let ox = 8, oy = 8
            let pose = Self.pose(r, clock: clock)
            let body = PixelBuffer(28, 36)
            Self.drawBody(body, r.look, pose: pose, ox: ox, oy: oy, hairBack: h.hairBack)
            body.outline(darken: 0.38)
            sprite.blit(body, 0, 0)
            // the head: its face's top a row below your box's top (lower a row in the bob)
            let headY = oy + 1 + pose.headDrop - top
            sprite.blit(h.head, ox - 6, headY)
            // (hanging: your hands up over your head, holding on)
            if pose.kind == .hang {
                let skin = Wardrobe.find(Wardrobe.skinTones, r.look.skin)
                for hx in [ox + 1, ox + 9] {
                    sprite.rect(hx, oy - 4, 2, 2, skin.base)
                    sprite.set(hx, oy - 3, skin.shadow)
                    sprite.rect(hx, oy - 2, 2, 3, Wardrobe.find(Wardrobe.clothColors, r.look.topColor).base)
                }
            }
            b.blit(sprite, bx - ox, by - oy, flip: r.f < 0)
            // dizzy: little stars going round over your head
            if r.dizzy > 0 {
                for k in 0..<3 {
                    let a = clock * 6 + Double(k) * 2.094
                    let px = bx + 6 + Int((7 * PlatformArt.cosLite(a)).rounded())
                    let py = by - 6 + Int((2 * PlatformArt.cosLite(a - 1.571)).rounded())
                    b.sprite([".y.", "yWy", ".y."], ["y": RGB("#ffd23c"), "W": RGB("#fff8c8")], px - 1, py - 1)
                }
            }
            if let m = r.marker {
                let bob = Int((1.5 * PlatformArt.cosLite(clock * 4)).rounded())
                let my = by - 12 + bob
                b.sprite(["kkkkkkk", "kmmmmmk", ".kmmmk.", "..kmk..", "...k..."], ["k": RGB("#1c1418"), "m": m], bx + 3, my)
            }
        }

        enum PoseKind { case stand, run, jump, fall, hang }
        struct Pose {
            var kind: PoseKind
            /// which step of the run (0–3)
            var step: Int
            /// the head and body a row lower (the bob)
            var headDrop: Int
        }

        /// one of you on your own, for the other games' boards: a 28 × 40 picture with your box's top-left 8 in and
        /// 8 down (so your feet are at y 32, and your shadow under them when you're on the ground)
        public func figure(_ r: Runner, clock: Double) -> PixelBuffer {
            let out = PixelBuffer(28, 40)
            var q = r
            q.x = 8 / Double(S)
            q.y = 8 / Double(S)
            runner(out, q, camY: 0, clock: clock)
            return out
        }

        static func pose(_ r: Runner, clock: Double) -> Pose {
            if !r.g {
                if r.hanging { return Pose(kind: .hang, step: 0, headDrop: 0) }
                return Pose(kind: r.vy < 20 ? .jump : .fall, step: 0, headDrop: 0)
            }
            if abs(r.vx) > 5 {
                // (a step every five and a half units: at three and a half your head shook nine times a second)
                let step = ((Int((r.walk / 5.5).rounded(.down)) % 4) + 4) % 4
                return Pose(kind: .run, step: step, headDrop: step % 2 == 1 ? 1 : 0)
            }
            let breathe = Int((clock / 0.55).rounded(.down)) % 2
            return Pose(kind: .stand, step: 0, headDrop: breathe)
        }

        /// the little body, facing right: shoulders, arms, legs and shoes in your own clothes
        static func drawBody(_ b: PixelBuffer, _ look: AvatarConfig, pose: Pose, ox: Int, oy: Int, hairBack: [(x: Int, y: Int, c: RGB)]) {
            let skin = Wardrobe.find(Wardrobe.skinTones, look.skin)
            let top = Wardrobe.find(Wardrobe.clothColors, look.topColor)
            let bot = Wardrobe.find(Wardrobe.clothColors, look.bottomColor)
            let shoe = Wardrobe.find(Wardrobe.clothColors, look.shoesColor)
            let x0 = ox, y0 = oy + pose.headDrop
            // hair down your back, behind everything
            for p in hairBack where p.y <= 7 {
                let x = x0 - 6 + p.x
                b.set(x, y0 + 11 + p.y, p.c)
            }
            // the legs and shoes
            let legTop = oy + 18
            let skirt = look.bottom == "skirt", shorts = look.bottom == "shorts"
            func leg(_ lx: Int, lift: Int, fwd: Int, len: Int = 4) {
                for j in 0..<len {
                    let y = legTop + j - lift
                    let bare = (shorts && j >= 2) || (skirt && j >= 2)
                    let c = bare ? skin.base : bot.base
                    b.rect(lx + (j >= len - 2 ? fwd : 0), y, 3, 1, c)
                    b.set(lx + (j >= len - 2 ? fwd : 0) + 2, y, bare ? skin.shadow : bot.shadow)
                }
                let sy = legTop + len - lift
                let sx = lx + fwd
                let boot = look.shoes == "boots"
                b.rect(sx, sy - (boot ? 1 : 0), 4, boot ? 3 : 2, shoe.base)
                b.rect(sx, sy + (boot ? 1 : 1), 4, 1, shoe.shadow)
                b.set(sx + 3, sy - (boot ? 1 : 0), shoe.light)
                if look.shoes == "bunnies" {
                    b.set(sx, sy - 1, RGB("#f4ecec")); b.set(sx + 1, sy - 1, RGB("#f4b0b8"))
                }
                if look.shoes == "socks" { b.rect(sx, sy, 4, 1, shoe.light) }
            }
            switch pose.kind {
            case .stand:
                leg(x0 + 2, lift: 0, fwd: 0)
                leg(x0 + 7, lift: 0, fwd: 0)
            case .run:
                switch pose.step {
                case 0:
                    leg(x0 + 1, lift: 1, fwd: -1)
                    leg(x0 + 7, lift: 0, fwd: 2)
                case 2:
                    leg(x0 + 7, lift: 1, fwd: -1)
                    leg(x0 + 2, lift: 0, fwd: 2)
                default:
                    leg(x0 + 3, lift: 1, fwd: 0, len: 3)
                    leg(x0 + 6, lift: 0, fwd: 1)
                }
            case .jump:
                leg(x0 + 2, lift: 3, fwd: 2, len: 3)
                leg(x0 + 7, lift: 0, fwd: 1)
            case .fall:
                leg(x0 + 1, lift: 0, fwd: -1)
                leg(x0 + 8, lift: 1, fwd: 1)
            case .hang:
                leg(x0 + 2, lift: 0, fwd: 0)
                leg(x0 + 7, lift: 1, fwd: 1)
            }
            // a skirt: a little flare over the tops of the legs
            if skirt {
                b.rect(x0 + 1, legTop, 10, 2, bot.base)
                b.rect(x0 + 1, legTop + 1, 10, 1, bot.shadow)
                b.set(x0 + 1, legTop, bot.light)
            }
            // the body: your top, shaded, with its own touches
            let ty = y0 + 12
            let th = look.top == "kurta" ? 8 : 6
            b.rect(x0 + 2, ty, 8, th, top.base)
            b.rect(x0 + 2, ty, 1, th, top.light)
            b.rect(x0 + 9, ty, 1, th, top.shadow)
            b.rect(x0 + 2, ty + th - 1, 8, 1, top.shadow)
            switch look.top {
            case "cardigan":
                b.rect(x0 + 5, ty, 2, th - 1, RGB("#efe3cb"))
                b.set(x0 + 4, ty + 2, top.shadow); b.set(x0 + 4, ty + 4, top.shadow)
            case "hoodie":
                b.rect(x0 + 3, ty, 6, 1, top.shadow)
                b.set(x0 + 5, ty + 1, RGB("#efe3cb")); b.set(x0 + 6, ty + 1, RGB("#efe3cb")); b.set(x0 + 5, ty + 2, RGB("#efe3cb"))
                b.rect(x0 + 4, ty + 3, 4, 2, top.shadow)
            case "shirt":
                b.set(x0 + 4, ty, RGB("#f6efe2")); b.set(x0 + 7, ty, RGB("#f6efe2"))
                b.rect(x0 + 5, ty, 2, 1, skin.base)
                b.set(x0 + 6, ty + 2, top.shadow); b.set(x0 + 6, ty + 4, top.shadow)
            case "turtleneck":
                b.rect(x0 + 4, ty, 4, 1, top.light)
            case "tee":
                b.rect(x0 + 5, ty, 2, 1, skin.base)
            case "kurta":
                b.rect(x0 + 5, ty, 2, 3, top.light)
            default:
                // a sweater: a ribbed hem
                b.rect(x0 + 2, ty + th - 2, 8, 1, top.light)
            }
            if look.extra == "scarf" {
                b.rect(x0 + 2, ty, 8, 2, RGB("#a84f4b"))
                b.rect(x0 + 2, ty, 8, 1, RGB("#c4625b"))
                b.rect(x0 + 7, ty + 2, 2, 3, RGB("#a84f4b"))
            }
            // the arms: swinging as you run, up as you jump, out as you fall
            func arm(_ ax: Int, _ ay: Int, len: Int) {
                b.rect(ax, ay, 2, len, top.base)
                b.set(ax + 1, ay + len - 1, top.shadow)
                b.rect(ax, ay + len, 2, 2, skin.base)
                b.set(ax + 1, ay + len + 1, skin.shadow)
            }
            switch pose.kind {
            case .stand:
                arm(x0 + 0, ty + 1, len: 4)
                arm(x0 + 10, ty + 1, len: 4)
            case .run:
                let swing = pose.step == 0 ? 1 : pose.step == 2 ? -1 : 0
                arm(x0 + 0 + (swing > 0 ? -1 : 0), ty + 1 - (swing > 0 ? 1 : 0), len: swing > 0 ? 3 : 4)
                arm(x0 + 10 + (swing < 0 ? 1 : 0), ty + 1 - (swing < 0 ? 1 : 0), len: swing < 0 ? 3 : 4)
            case .jump:
                // the front arm reaching up, the other down
                b.rect(x0 + 10, ty - 4, 2, 5, top.base)
                b.rect(x0 + 10, ty - 6, 2, 2, skin.base)
                arm(x0 + 0, ty + 1, len: 3)
            case .fall:
                b.rect(x0 - 2, ty, 3, 2, top.base)
                b.rect(x0 - 3, ty - 2, 2, 2, skin.base)
                b.rect(x0 + 11, ty, 3, 2, top.base)
                b.rect(x0 + 13, ty - 2, 2, 2, skin.base)
            case .hang:
                b.rect(x0 + 1, ty - 3, 2, 4, top.base)
                b.rect(x0 + 9, ty - 3, 2, 4, top.base)
            }
        }
    }

    /* ---------- the sky, and what's far off ---------- */

    /// the sky (darker up top, dithered in bands the way old skies were), and each look's own distance:
    /// clouds and a sun over hills; towers and a low sun at dusk; stars, a moon and snowy roofs at night
    static func backdrop(_ b: PixelBuffer, _ th: Theme, camY: Int, levelH: Int, clock: Double) {
        let W = b.w, H = b.h
        // the sky: a gradient in 10 dithered bands
        let bands = 10.0
        for y in 0..<H {
            let v = Double(y) / Double(Swift.max(1, H - 1)) * bands
            let lo = v.rounded(.down)
            let frac = v - lo
            let c0 = mix(th.skyTop, th.skyBottom, lo / bands)
            let c1 = mix(th.skyTop, th.skyBottom, Swift.min(1, (lo + 1) / bands))
            for x in 0..<W {
                let c = frac > BAYER4[y & 3][x & 3] ? c1 : c0
                let i = (y * W + x) * 4
                b.data[i] = c.r
                b.data[i + 1] = c.g
                b.data[i + 2] = c.b
                b.data[i + 3] = 255
            }
        }
        // the bottom of the level, as far layers see it
        let camBottom = Swift.max(0, levelH - H)
        switch th.id {
        case "garden":
            // the sun, high on the right
            disc(b, W - 34, 28, r: 11, RGB("#fff6c8"), glow: RGB("#fff2a8"))
            clouds(b, camY: camY, k: 0.12, seed: 1, scale: 0.7, white: RGB("#eef8ff"), shade: RGB("#bfe0f6"), clock: clock)
            hills(b, camY: camY, camBottom: camBottom, k: 0.35, base: 40, height: 46, seed: 3, th.far, th.far)
            clouds(b, camY: camY, k: 0.3, seed: 2, scale: 1, white: RGB("#ffffff"), shade: RGB("#cfe6f8"), clock: clock)
            hills(b, camY: camY, camBottom: camBottom, k: 0.55, base: 8, height: 30, seed: 4, th.near, mix(th.near, RGB("#2e6a3c"), 0.25))
        case "castle":
            disc(b, 46, H * 3 / 5, r: 16, RGB("#ffd9a0"), glow: RGB("#ff9a6a"))
            towers(b, camY: camY, k: 0.18, seed: 5, body: mix(th.far, th.skyBottom, 0.55), windows: mix(RGB("#ffcf7a"), th.skyBottom, 0.3), clock: clock)
            clouds(b, camY: camY, k: 0.3, seed: 6, scale: 0.9, white: RGB("#f6c2b4"), shade: RGB("#b27c98"), clock: clock)
            towers(b, camY: camY, k: 0.4, seed: 7, body: mix(mix(th.near, th.far, 0.25), th.skyBottom, 0.3), windows: RGB("#ffe29a"), clock: clock)
            hills(b, camY: camY, camBottom: camBottom, k: 0.55, base: 8, height: 34, seed: 10, th.near, th.far)
        default:
            stars(b, camY: camY, clock: clock)
            disc(b, 40, 34, r: 10, RGB("#f4f2e4"), glow: RGB("#9fb8e8"))
            // (the moon's craters)
            b.rect(36, 30, 3, 2, RGB("#d8d4c4")); b.rect(43, 37, 2, 2, RGB("#d8d4c4")); b.set(41, 29, RGB("#d8d4c4"))
            roofs(b, camY: camY, camBottom: camBottom, k: 0.3, base: 56, seed: 8, body: th.far, snow: RGB("#c8d8f0"), windows: RGB("#ffd27a"), clock: clock)
            roofs(b, camY: camY, camBottom: camBottom, k: 0.55, base: 10, seed: 9, body: th.near, snow: RGB("#e8f0ff"), windows: RGB("#ffe08a"), clock: clock)
        }
    }

    static func disc(_ b: PixelBuffer, _ cx: Int, _ cy: Int, r: Int, _ c: RGB, glow: RGB) {
        let g = r * 3
        for j in -g...g {
            for i in -g...g {
                let d = Double(i * i + j * j).squareRoot()
                if d <= Double(r) { b.set(cx + i, cy + j, c) }
                else if d < Double(g) {
                    let a = (1 - (d - Double(r)) / Double(g - r))
                    if a * a * 0.45 > BAYER4[(cy + j) & 3][(cx + i) & 3] * 0.6 { b.set(cx + i, cy + j, glow, 90 * a) }
                }
            }
        }
    }

    /// puffy clouds in a layer that repeats every 300 pixels going up, drifting slowly
    static func clouds(_ b: PixelBuffer, camY: Int, k: Double, seed: Int, scale: Double, white: RGB, shade: RGB, clock: Double) {
        let period = 300
        let shift = Int((Double(camY) * k).rounded())
        for n in 0..<5 {
            let w = Int((28 + h2(n, seed, 1) * 30) * scale)
            let drift = clock * (2 + h2(n, seed, 2) * 3)
            let cx = Int((h2(n, seed, 3) * Double(b.w + w) + drift).truncatingRemainder(dividingBy: Double(b.w + w * 2))) - w
            let ly = Int(h2(n, seed, 4) * Double(period))
            for rep in -1...2 {
                let cy = ly + rep * period - shift % period
                if cy < -30 || cy > b.h + 30 { continue }
                cloud(b, cx, cy, w: w, white: white, shade: shade, seed: n * 7 + seed)
            }
        }
    }

    static func cloud(_ b: PixelBuffer, _ cx: Int, _ cy: Int, w: Int, white: RGB, shade: RGB, seed: Int) {
        // round puffs (the middle one biggest) sitting on a flat bottom at cy
        let puffs = 3 + Int(h2(seed, 1) * 2)
        var circles: [(x: Double, y: Double, r: Double)] = []
        for p in 0..<puffs {
            let mid = 1 - abs(Double(p) - Double(puffs - 1) / 2) / Double(puffs)
            let r = Double(w) * (0.14 + 0.1 * mid + 0.05 * h2(seed, p, 5))
            let x = Double(w) * (Double(p) + 0.5) / Double(puffs)
            circles.append((x: x, y: -r * 0.55, r: r))
        }
        let topY = Int(circles.map { $0.y - $0.r }.min() ?? -10) - 1
        for j in topY...0 {
            for i in 0..<w {
                var inside = false, lit = false
                for c in circles {
                    let dx = Double(i) - c.x, dy = Double(j) - c.y
                    let d2 = dx * dx + dy * dy
                    if d2 <= c.r * c.r {
                        inside = true
                        // lit up and to the left inside each puff
                        let ldx = dx + c.r * 0.3, ldy = dy + c.r * 0.35
                        if ldx * ldx + ldy * ldy <= c.r * c.r * 0.45 { lit = true }
                    }
                }
                if !inside { continue }
                let c = j >= -2 ? shade : lit ? white : mix(white, shade, 0.35)
                b.set(cx + i, cy + j, c)
            }
        }
    }

    /// rolling hills at the bottom of the level, in a far layer
    static func hills(_ b: PixelBuffer, camY: Int, camBottom: Int, k: Double, base: Int, height: Int, seed: Int, _ body: RGB, _ top: RGB) {
        // the hills' foot sits at the bottom of the picture when you're at the bottom, and goes down slower than you
        let foot = b.h + base + Int((Double(camBottom - camY) * k).rounded())
        if foot - height > b.h { return }
        for x in 0..<b.w {
            var hgt = 0.0
            for n in 0..<3 {
                let cx = Double(b.w) * h2(n, seed, 1), r = Double(height) * (0.6 + 0.5 * h2(n, seed, 2))
                let dx = Double(x) - cx
                if abs(dx) < r * 1.6 { hgt = Swift.max(hgt, r * (1 - (dx * dx) / (r * r * 2.56))) }
            }
            let ytop = foot - Int(hgt) - base
            if ytop >= b.h { continue }
            for y in Swift.max(0, ytop)..<b.h {
                let c = y == ytop ? mix(top, RGB("#ffffff"), 0.25) : (y - ytop) % 9 == 4 && x % 7 == 0 ? mix(body, RGB("#000000"), 0.12) : body
                b.set(x, y, c)
            }
        }
    }

    /// far-off castle towers: tall, with lit slit windows, in a layer that repeats going up
    static func towers(_ b: PixelBuffer, camY: Int, k: Double, seed: Int, body: RGB, windows: RGB, clock: Double) {
        let shift = Int((Double(camY) * k).rounded())
        for n in 0..<2 {
            let w = 10 + Int(h2(n, seed, 1) * 8)
            let x0 = Int(h2(n, seed, 2) * Double(b.w - w))
            // the tower runs the whole height, with a pointed roof every 260 pixels or so
            let period = 220 + Int(h2(n, seed, 3) * 80)
            let roof = Int(h2(n, seed, 4) * Double(period))
            for y in 0..<b.h {
                let wy = ((y + shift - roof) % period + period) % period
                // a roof in the first rows of each repeat, the tower body below it
                if wy < w {
                    let half = wy / 2
                    for i in (w / 2 - half)...(w / 2 + half) where i >= 0 && i < w { b.set(x0 + i, y, body) }
                    continue
                }
                for i in 0..<w { b.set(x0 + i, y, body) }
                // battlements just under the roof, and windows in pairs
                if wy == w + 2 { for i in stride(from: 0, to: w, by: 3) { b.set(x0 + i, y, mix(body, RGB("#000000"), 0.2)) } }
                if wy % 26 > 14 && wy % 26 < 20 {
                    let lit = h2(n, (y + shift) / 26, 6) > 0.35
                    if lit {
                        b.rect(x0 + w / 2 - 3, y, 2, 1, windows)
                        b.rect(x0 + w / 2 + 1, y, 2, 1, windows)
                    }
                }
            }
        }
    }

    /// stars, twinkling (they hardly move as you climb)
    static func stars(_ b: PixelBuffer, camY: Int, clock: Double) {
        let shift = Int((Double(camY) * 0.05).rounded())
        for n in 0..<46 {
            let x = Int(h2(n, 1, 11) * Double(b.w))
            let y = ((Int(h2(n, 2, 12) * 400) - shift) % 400 + 400) % 400
            if y >= b.h { continue }
            let tw = 0.5 + 0.5 * cosLite(clock * (1.5 + h2(n, 3, 13) * 2) + Double(n))
            let big = h2(n, 4, 14) > 0.85
            b.set(x, y, RGB("#ffffff"), 120 + 135 * tw)
            if big && tw > 0.6 {
                b.set(x - 1, y, RGB("#cfe0ff"), 120); b.set(x + 1, y, RGB("#cfe0ff"), 120)
                b.set(x, y - 1, RGB("#cfe0ff"), 120); b.set(x, y + 1, RGB("#cfe0ff"), 120)
            }
        }
    }

    /// snowy rooftops and chimneys at the bottom of the level, with lit windows
    static func roofs(_ b: PixelBuffer, camY: Int, camBottom: Int, k: Double, base: Int, seed: Int, body: RGB, snow: RGB, windows: RGB, clock: Double) {
        let foot = b.h + Int((Double(camBottom - camY) * k).rounded())
        var x = -Int(h2(seed, 1) * 20)
        var n = 0
        while x < b.w {
            let w = 26 + Int(h2(n, seed, 2) * 22)
            let hgt = base + Int(h2(n, seed, 3) * 34)
            let top = foot - hgt
            if top < b.h {
                // a pointed roof (a third of the width) over the house
                let peak = w / 3
                for i in 0..<w {
                    let rise = peak - abs(i - w / 2) * peak * 2 / w
                    let ry = top - Swift.max(0, rise)
                    for y in Swift.max(0, ry)..<b.h { b.set(x + i, y, body) }
                    // snow on the roof
                    if ry >= 0 && ry < b.h {
                        b.set(x + i, ry, snow)
                        if ry + 1 < b.h { b.set(x + i, ry + 1, snow, 150) }
                    }
                }
                // a chimney
                if h2(n, seed, 4) > 0.4 {
                    let cxp = x + w / 4
                    let cy = top - peak / 2 - 6
                    b.rect(cxp, cy, 5, 10, body)
                    b.rect(cxp - 1, cy, 7, 2, snow)
                }
                // windows, warm
                for wy in stride(from: top + 6, to: Swift.min(b.h, foot - 4), by: 10) {
                    for wx in stride(from: x + 5, to: x + w - 6, by: 9) where h2(wx, wy, seed) > 0.4 {
                        b.rect(wx, wy, 3, 4, windows)
                        b.rect(wx, wy + 2, 3, 1, mix(windows, body, 0.4))
                    }
                }
            }
            x += w + Int(h2(n, seed, 5) * 6)
            n += 1
        }
    }

    /// snow falling in front of everything, a few flakes
    static func snowfall(_ b: PixelBuffer, camY: Int, clock: Double) {
        for n in 0..<36 {
            let speed = 14 + h2(n, 5, 21) * 16
            let near = h2(n, 6, 22) > 0.7
            let y = ((Int(h2(n, 7, 23) * Double(b.h + 40) + clock * speed) - Int(Double(camY) * (near ? 0.15 : 0.08))) % (b.h + 40) + b.h + 40) % (b.h + 40) - 20
            let sway = 3 * cosLite(clock * 1.3 + Double(n))
            let x = Int(h2(n, 8, 24) * Double(b.w) + sway)
            b.set(x, y, RGB("#ffffff"), near ? 230 : 150)
            if near { b.set(x + 1, y, RGB("#ffffff"), 140); b.set(x, y + 1, RGB("#ffffff"), 140) }
        }
    }

    /* ---------- the bursts ---------- */

    static func pop(_ b: PixelBuffer, _ p: Pop, camY: Int, clock: Double) {
        let a = (clock - p.at) / p.life
        if a < 0 || a >= 1 { return }
        let x = Int((p.x * Double(S)).rounded()), y = Int((p.y * Double(S)).rounded()) - camY
        switch p.kind {
        case .coin:
            // up out of the block and spinning, then gone in a glint
            let up = Int((44 * (1 - (1 - a) * (1 - a))).rounded())
            if a < 0.8 { coin(b, x, y - up, t: clock * 3) } else { sparkleAt(b, x, y - up, k: (a - 0.8) / 0.2) }
        case .star:
            for n in 0..<8 {
                let ang = Double(n) * 0.785
                let r = 4 + a * 22
                sparkleAt(b, x + Int((r * cosLite(ang)).rounded()), y + Int((r * cosLite(ang - 1.571)).rounded()), k: a)
            }
        case .puff:
            for n in 0..<5 {
                let ang = Double(n) * 1.257 + 0.3
                let r = 3 + a * 10
                let px = x + Int((r * cosLite(ang)).rounded()), py = y + Int((r * 0.5 * cosLite(ang - 1.571)).rounded())
                let s = Int(((1 - a) * 3).rounded()) + 1
                for j in -s...s { for i in -s...s where i * i + j * j <= s * s { b.set(px + i, py + j, RGB("#ffffff"), 200 * (1 - a)) } }
            }
        case .dust:
            for n in [-1, 1] {
                let px = x + n * Int((2 + a * 8).rounded()), py = y - Int((a * 3).rounded())
                b.rect(px - 1, py - 1, 2, 2, RGB("#f0e8dc"), 180 * (1 - a))
            }
        case .splash:
            for n in 0..<7 {
                let dx = Double(n - 3) * 3
                let h = (1 - abs(Double(n - 3)) / 4) * 18
                let py = y - Int((h * 4 * a * (1 - a)).rounded())
                b.rect(x + Int(dx * (0.6 + a)), py, 2, 2, RGB("#d8f2ff"), 230 * (1 - a))
            }
        case .sparkle:
            for n in 0..<10 {
                let px = x + Int((h2(n, 1, 31) - 0.5) * 40), py = y + Int((h2(n, 2, 32) - 0.5) * 30) - Int(a * 10)
                sparkleAt(b, px, py, k: Swift.min(1, a + h2(n, 3, 33) * 0.3))
            }
        }
    }

    /// a four-pointed glint, shrinking as k goes from 0 to 1
    static func sparkleAt(_ b: PixelBuffer, _ x: Int, _ y: Int, k: Double) {
        let s = Int(((1 - k) * 3).rounded())
        b.set(x, y, RGB("#ffffff"))
        if s >= 1 {
            for i in 1...s {
                let al = 255 * (1 - Double(i) / Double(s + 1))
                b.set(x + i, y, RGB("#fff6b0"), al); b.set(x - i, y, RGB("#fff6b0"), al)
                b.set(x, y + i, RGB("#fff6b0"), al); b.set(x, y - i, RGB("#fff6b0"), al)
            }
        }
    }

    /// an open trapdoor where a ledge was: a dark gap, the two flaps hanging down
    static func trapdoor(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, alpha: Double = 255) {
        b.rect(x, y, T, 6, RGB("#140c10"), alpha * 0.85)
        b.rect(x, y, T, 1, th.ink, alpha)
        // the flaps, swung down on their hinges at either end
        for (hx, dir) in [(x, 1), (x + T - 1, -1)] {
            for j in 0..<7 {
                let fx = hx + dir * (j / 3)
                b.set(fx, y + 1 + j, th.woodDark, alpha)
                b.set(fx + dir, y + 1 + j, th.wood, alpha)
            }
            b.rect(hx - (dir < 0 ? 1 : 0), y, 2, 2, RGB("#8c94a8"), alpha)
        }
    }

    /// a trap you've set (or a block only you can see): faint and shimmering
    static func ghost(_ b: PixelBuffer, _ x: Int, _ y: Int, _ t: UInt8, _ th: Theme, clock: Double, outline: RGB? = RGB("#ffffff")) {
        let tmp = PixelBuffer(T, T)
        switch t {
        case Platform.spikes: spikes(tmp, 0, 0, th)
        case Platform.ledge: ledge(tmp, 0, 0, th, left: true, right: true, crumbly: false)
        case Platform.air: trapdoor(tmp, 0, 0, th)
        case Platform.glove, Platform.jam, Platform.mirror: layTrap(tmp, 0, 0, t)
        default: brick(tmp, 0, 0, th, top: true)
        }
        let a = 0.35 + 0.15 * cosLite(clock * 4)
        for j in 0..<T {
            for i in 0..<T {
                let si = (j * T + i) * 4
                if tmp.data[si + 3] == 0 { continue }
                b.set(x + i, y + j, RGB(tmp.data[si], tmp.data[si + 1], tmp.data[si + 2]), 255 * a)
            }
        }
        // a dashed outline round it
        guard let outline else { return }
        for i in stride(from: 0, to: T, by: 3) {
            b.set(x + i, y, outline, 150); b.set(x + i, y + T - 1, outline, 150)
            b.set(x, y + i, outline, 150); b.set(x + T - 1, y + i, outline, 150)
        }
    }

    /// a trap as the seer sees it: tinted pink, in a pink box with its dashes marching round
    static func seerMark(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ h: Int, clock: Double) {
        let pulse = 0.5 + 0.5 * cosLite(clock * 5)
        b.rect(x + 1, y + 1, w - 2, h - 2, seerPink, 45 + 35 * pulse)
        let step = Int(clock * 12) % 4
        let per = 2 * (w + h) - 4
        for n in 0..<per {
            let (px, py): (Int, Int) = n < w ? (x + n, y) : n < w + h - 1 ? (x + w - 1, y + n - w + 1) : n < 2 * w + h - 2 ? (x + w - 1 - (n - (w + h - 2)), y + h - 1) : (x, y + h - 1 - (n - (2 * w + h - 3)))
            let on = (n + step) % 4 < 2
            b.set(px, py, on ? seerPink : RGB("#ffffff"), on ? 255 : 150)
        }
    }

    /* ---------- Trust Fall's traps ---------- */

    /// what the seer sees the traps in
    static let seerPink = RGB("#ff4fa3")

    /// the tiles that look like a ledge (for where a ledge's ends go)
    static func ledgy(_ t: UInt8) -> Bool { t == Platform.ledge || t == Platform.fakeLedge || t == Platform.dropAway }

    /// a dashed box, w × h pixels
    static func dashes(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGB, _ a: Double) {
        for i in stride(from: 0, to: w, by: 3) { b.set(x + i, y, c, a); b.set(x + i, y + h - 1, c, a) }
        for j in stride(from: 0, to: h, by: 3) { b.set(x, y + j, c, a); b.set(x + w - 1, y + j, c, a) }
    }

    /// a ledge you couldn't see, found: glassy, with a glint going along it
    static func glass(_ b: PixelBuffer, _ x: Int, _ y: Int, _ th: Theme, left: Bool, right: Bool, clock: Double) {
        let x0 = left ? 1 : 0, x1 = right ? T - 1 : T
        let ice = RGB("#bfefff"), edge = RGB("#ffffff"), deep = RGB("#6cc6e8")
        b.rect(x + x0, y, x1 - x0, 5, ice, 120)
        b.rect(x + x0, y, x1 - x0, 1, edge, 230)
        b.rect(x + x0, y + 4, x1 - x0, 1, deep, 200)
        if left { b.rect(x, y, 1, 5, edge, 200) }
        if right { b.rect(x + T - 1, y, 1, 5, edge, 200) }
        let g = Int((clock * 9).truncatingRemainder(dividingBy: 40))
        if g < T { b.rect(x + g, y + 1, 2, 3, edge, 200) }
    }

    /// the door that isn't: boarded over, with a red cross
    static func boarded(_ b: PixelBuffer, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ th: Theme) {
        for (yy, tilt) in [(y + 11, 1), (y + 20, -1)] {
            for i in 4..<(w - 4) {
                let dy = tilt * (i - w / 2) / 6
                b.rect(x + i, yy + dy, 1, 4, th.woodDark)
                b.rect(x + i, yy + dy, 1, 1, th.woodLight)
            }
        }
        let red = RGB("#e0303c")
        for i in 0..<14 {
            for d in 0..<2 {
                b.set(x + w / 2 - 7 + i + d, y + h / 2 - 9 + i, red, 230)
                b.set(x + w / 2 + 6 - i + d, y + h / 2 - 9 + i, red, 230)
            }
        }
    }

    /// the seer's warning on a tile: a ring closing in, and a "!" bobbing over it (for PINGS seconds)
    static func ping(_ b: PixelBuffer, _ x: Int, _ y: Int, age: Double) {
        let life = TrustFall.pingMs / 1000
        if age < 0 || age >= life { return }
        let fade = age > life - 0.5 ? (life - age) / 0.5 : 1
        let yellow = RGB("#ffd23c"), ink = RGB("#3a1a06")
        // the ring: three pulses inward
        let k = (age * 2.2).truncatingRemainder(dividingBy: 1)
        let r = 16 - k * 8
        let cx = Double(x) + 7.5, cy = Double(y) + 7.5
        for n in 0..<64 {
            let a = Double(n) / 64 * 6.283
            for (dr, c) in [(1.0, ink), (0.0, yellow), (-1.0, yellow)] {
                b.set(Int((cx + (r + dr) * cos(a)).rounded()), Int((cy + (r + dr) * sin(a)).rounded()), c, (dr > 0 ? 140 : 240) * (1 - k * 0.6) * fade)
            }
        }
        // the tile, lit
        dashes(b, x, y, T, T, yellow, 200 * fade)
        // the "!" over it
        let bob = Int((2 * cosLite(age * 8)).rounded())
        let ex = x + 6, ey = y - 14 + bob
        b.rect(ex - 1, ey - 1, 6, 13, ink, 220 * fade)
        b.rect(ex, ey, 4, 7, yellow, 255 * fade)
        b.rect(ex, ey + 8, 4, 3, yellow, 255 * fade)
    }

    /// what's closing in from below: a glowing, crackling edge, and dark under it
    static func closing(_ b: PixelBuffer, edge: Int, clock: Double) {
        if edge >= b.h + 4 { return }
        // (the edge can sit a few pixels under the picture, its glow still showing: then there's no dark to draw)
        let top = Swift.min(Swift.max(0, edge), b.h)
        for y in top..<b.h {
            let d = y - edge
            let a = Swift.min(235.0, 120 + Double(d) * 6)
            for x in 0..<b.w { b.set(x, y, RGB("#2a0c22"), a) }
        }
        for x in 0..<b.w {
            let flick = cosLite(Double(x) * 0.5 + clock * 9) * 0.5 + 0.5
            let h = 1 + Int((flick * 3).rounded())
            for j in 0..<h { b.set(x, edge - j, j == 0 ? RGB("#ff7ad0") : RGB("#ffb8e6"), 220 - Double(j) * 50) }
            if h2(x, Int(clock * 12), 41) > 0.93 { b.set(x, edge - h - 2, RGB("#ffe0f4"), 200) }
        }
    }
}
