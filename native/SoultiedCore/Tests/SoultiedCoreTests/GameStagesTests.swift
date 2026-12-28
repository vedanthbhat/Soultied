import XCTest
@testable import SoultiedCore

/// The live games' full-screen scenes: every state of each, on a short phone and a tall one, paints without
/// tripping over an edge
final class GameStagesTests: XCTestCase {
    private let me = Wardrobe.defaultA, them = Wardrobe.defaultB

    private func solid(_ b: PixelBuffer, _ H: Int, _ what: String) {
        XCTAssertEqual(b.w, GameStageBase.width)
        XCTAssertEqual(b.h, H)
        XCTAssertFalse(stride(from: 3, to: b.data.count, by: 4).contains { b.data[$0] == 0 }, "a hole in \(what)")
    }

    func testEveryStageFillsTheScreen() {
        XCTAssertEqual(GameStageBase.rows(393, 852), 425)
        for H in [GameStageBase.rows(375, 667), GameStageBase.rows(393, 852), GameStageBase.rows(820, 1180)] {
            let tug = TugStage(), draw = DrawStage(), hands = HandsStage(), copy = CopyStage()
            for k in 0..<12 {
                let t = Double(k) * 0.37
                var a = TugStage.Look(pos: Double(k % 5) / 2 - 1)
                a.call = ["", "hold", "heave"][k % 3]
                a.end = [nil, 1, -1, 0][k % 4]
                a.endAge = t / 3
                a.tapped = t / 9
                solid(tug.paint(a, me: me, them: them, H: H, top: 40, clock: t), H, "Tug of War")
                var d = DrawStage.Look()
                d.lamp = [.dark, .flicker, .lit][k % 3]
                d.litAge = t
                d.won = [nil, 1, -1, 0][k % 4]
                d.mine = k % 2 == 0
                solid(draw.paint(d, me: me, them: them, H: H, clock: t), H, "Quick Draw")
                var h = HandsStage.Look()
                h.mine = Rps.hands[k % 3]
                h.theirs = Rps.hands[(k / 3) % 3]
                h.shown = k % 2 == 0
                h.age = t / 3
                h.won = k % 3 - 1
                h.stake = k % 3 + 1
                solid(hands.paint(h, me: me, them: them, H: H, clock: t), H, "Paper, Scissors, Stone")
                var c = CopyStage.Look()
                c.length = k * 9
                c.done = k * 4
                c.beat = k % 6
                c.age = 0.3
                c.ok = k % 4 != 3
                c.turn = k % 2 == 0 ? 1 : -1
                c.by = c.turn
                solid(copy.paint(c, me: me, them: them, H: H, top: 50, clock: t), H, "Copy Me")
            }
        }
        for h in Rps.hands { XCTAssertGreaterThan(HandsStage.button(h, me).data.filter { $0 > 0 }.count, 800) }
    }

    /// the boards of the games you take turns at, move by move through whole games, at odd moments
    func testEveryBoardThroughAGame() {
        let rnd = seeded(11)
        for kind in [GameKind.fireflies, .noughts, .fence, .lanterns, .boats] {
            var m: Match
            switch kind {
            case .fireflies: m = Play.newFireflies(.a)
            case .noughts: m = Play.newNoughts(.a)
            case .fence: m = Play.newFence(.a)
            case .lanterns: m = Play.newLanterns(.a)
            default: m = Play.newBoats(.a)
            }
            var steps = 0
            while m.status != .over, steps < 400 {
                steps += 1
                for s in [Side.a, .b] where m.status != .over && (m.turn == s || m.status == .setup) { if let n = Play.botAct(m, s, rnd) { m = n } }
                let age = Double(steps % 9) * 0.17, clock = Double(steps) * 0.31, turn = steps % 2 == 0
                switch kind {
                case .fireflies: let s = Fireflies.State(m.state); _ = BoardArt.jar(s.board, line: s.line, last: s.lastCell, age: age, turn: turn, seat: .a, clock: clock)
                case .noughts: let s = Noughts.State(m.state); _ = BoardArt.noughts(s.board, line: s.line ?? [], fading: m.turn.flatMap { s.fading($0) }, last: s.lastCell, age: age, turn: turn, clock: clock)
                case .fence: _ = BoardArt.garden(Fence.State(m.state), age: age, turn: turn, seat: .b, clock: clock)
                case .lanterns: _ = BoardArt.river(Lanterns.State(m.state), age: age, turn: turn, seat: .b, over: m.status == .over, clock: clock)
                default:
                    let s = Boats.State(m.state), sunk = Boats.sunk(s.fleets[.b], s.shots[.a] ?? "")
                    _ = BoardArt.pond(boats: (s.fleets[.b] ?? []).filter { !sunk.contains($0) }, soggy: sunk, shots: s.shots[.a] ?? "", last: s.lastShot?.cell, age: age, aim: turn, mine: !turn, clock: clock)
                }
            }
            XCTAssertEqual(m.status, .over, "\(kind) ends")
        }
    }

    /// the coffee table fits every screen, with the whole of it showing
    func testCoasterTableFits() {
        for (w, h) in [(320.0, 568.0), (375, 667), (393, 852), (440, 956), (820, 1180), (1180, 820)] {
            let f = CoasterStage.Fit(width: w, height: h, top: 130)
            XCTAssertGreaterThanOrEqual(f.x, 0)
            XCTAssertLessThanOrEqual(f.y + CoasterStage.tableH, f.h, "\(w) x \(h)")
            XCTAssertGreaterThanOrEqual(Double(f.y) * f.unit, 126)
            var l = CoasterStage.Look(cap: (0, 0), mine: (92, 152), theirs: (8, 8))
            l.trail = [(0, 0), (100, 160)]
            l.goal = 1
            l.goalAge = 0.3
            solid2(CoasterStage().paint(l, me: me, them: them, tones: (.a, .b), fit: f, clock: 2))
        }
    }

    private func solid2(_ b: PixelBuffer) { XCTAssertFalse(stride(from: 3, to: b.data.count, by: 4).contains { b.data[$0] == 0 }) }

    /// Vedanth, 28 Dec: "the hand floats away from the character". Whatever they're wearing, however tall they are and
    /// wherever they're reaching, a figure and its arms are one piece, and no arm's longer than an arm
    func testArmsAreJoinedOn() {
        var looks: [AvatarConfig] = [me, them]
        for seed in 0..<60 { looks.append(Wardrobe.random(seeded(seed &* 131 &+ 7))) }
        for (n, look) in looks.enumerated() {
            for flip in [false, true] {
                for lean in [-0.36, 0, 0.36] {
                    for k in 0..<8 {
                        let b = PixelBuffer(90, 90), a = Double(k) / 8 * 6.283
                        let f = GameScenes.person(b, look, 45, 70, clock: Double(k), flip: flip, lean: lean, shadow: false, free: [-1, 1])
                        for s in [-1, 1] {
                            let far = k % 2 == 0 ? 40.0 : 7.0, sx = f.x + (s < 0 ? -5 : 4)
                            let h = GameScenes.reach(b, f, s, sx + Int(cos(a) * far), f.y + Int(sin(a) * far))
                            let dx = Double(h.x - sx), dy = Double(h.y - f.y)
                            XCTAssertLessThanOrEqual((dx * dx + dy * dy).squareRoot(), GameScenes.armLength + 1.5)
                        }
                        XCTAssertEqual(pieces(b), 1, "look \(n), flip \(flip), lean \(lean), reaching \(k)")
                    }
                }
            }
        }
    }

    /// how many separate bits a picture's in (three pixels or fewer don't count: a glint, some steam)
    private func pieces(_ b: PixelBuffer) -> Int {
        var seen = [Bool](repeating: false, count: b.w * b.h), n = 0
        for i in seen.indices where !seen[i] && b.data[i * 4 + 3] > 0 {
            var todo = [i], size = 0
            seen[i] = true
            while let q = todo.popLast() {
                size += 1
                let x = q % b.w, y = q / b.w
                for (dx, dy) in [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)] {
                    let X = x + dx, Y = y + dy
                    if X < 0 || Y < 0 || X >= b.w || Y >= b.h { continue }
                    let j = Y * b.w + X
                    if !seen[j] && b.data[j * 4 + 3] > 0 { seen[j] = true; todo.append(j) }
                }
            }
            if size > 3 { n += 1 }
        }
        return n
    }
}
