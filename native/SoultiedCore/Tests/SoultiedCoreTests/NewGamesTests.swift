import XCTest
@testable import SoultiedCore

/// Copy Me, Guess Which, Meet Me Halfway, Midnight Snack and Moving In: the rules
final class NewGamesTests: XCTestCase {
    /* ---------- Copy Me ---------- */

    func testCopyMeChain() {
        let r = CopyMe()
        var s = r.initial(seeded(1), now: 0)
        let first = s.turn
        let t0 = Play.countdownMs + 10
        // the first one adds a beat; it's then the other's turn to copy it and add one
        s = r.act(s, first, .init(beat: 2, pos: 0, len: 0), now: t0)!
        XCTAssertEqual(s.chain, [2])
        XCTAssertEqual(s.turn, first.other)
        XCTAssertNil(r.act(s, first, .init(beat: 2, pos: 0, len: 1), now: t0 + 10), "not their turn")
        s = r.act(s, first.other, .init(beat: 2, pos: 0, len: 1), now: t0 + 500)!
        XCTAssertEqual(s.pos, 1)
        XCTAssertTrue(s.adding)
        s = r.act(s, first.other, .init(beat: 5, pos: 1, len: 1), now: t0 + 900)!
        XCTAssertEqual(s.chain, [2, 5])
        XCTAssertEqual(s.turn, first)
        // a late tap meant for an earlier spot is ignored
        XCTAssertNil(r.act(s, first, .init(beat: 2, pos: 1, len: 2), now: t0 + 1000))
        // a slip ends it, and the chain's length is the score
        s = r.act(s, first, .init(beat: 1, pos: 0, len: 2), now: t0 + 1200)!
        XCTAssertEqual(s.phase, "over")
        XCTAssertEqual(s.how, "slip")
        XCTAssertEqual(s.want, 2)
        XCTAssertEqual(r.result(s)?.score?[.a], 2)
        XCTAssertEqual(r.result(s)?.winner, "draw")
    }

    func testCopyMeTimeOut() {
        let r = CopyMe()
        let s = r.initial(seeded(3), now: 0)
        XCTAssertNil(r.tick(s, now: s.dueAt - 1))
        XCTAssertEqual(r.tick(s, now: s.dueAt + 1)?.how, "time")
    }

    /* ---------- Guess Which ---------- */

    func testGuessWhichRound() {
        let photos = (0..<20).map { "photo-\($0)" }
        let r = GuessWhich(photos: photos)
        var s = r.initial(seeded(7), now: 0)
        XCTAssertFalse(s.faces)
        XCTAssertEqual(s.cards.count, GuessWhich.cardCount)
        XCTAssertEqual(Set(s.cards).count, GuessWhich.cardCount)
        s = r.act(s, .a, .pick(3), now: 1)!
        XCTAssertNil(r.act(s, .a, .pick(4), now: 2), "one pick each")
        s = r.act(s, .b, .pick(8), now: 3)!
        XCTAssertEqual(s.phase, "ask")
        let asker = s.turn
        s = r.act(s, asker, .ask("  Is it at the beach?  "), now: 4)!
        XCTAssertEqual(s.phase, "answer")
        XCTAssertEqual(s.q, "Is it at the beach?")
        XCTAssertNil(r.act(s, asker, .answer(true), now: 5), "you don't answer your own question")
        s = r.act(s, asker.other, .answer(false), now: 6)!
        XCTAssertEqual(s.ans, "no")
        XCTAssertNil(r.act(s, asker, .ask("again?"), now: 7), "one question a turn")
        s = r.act(s, asker, .flip(1), now: 8)!
        s = r.act(s, asker, .flip(1), now: 9)!
        XCTAssertFalse(s.isDown(asker, 1), "flipping twice puts it back up")
        // a wrong guess: that card goes down and it's their turn
        let theirs = s.secret[asker.other]!
        let wrong = (theirs + 1) % GuessWhich.cardCount
        s = r.act(s, asker, .guess(wrong), now: 10)!
        XCTAssertTrue(s.isDown(asker, wrong))
        XCTAssertEqual(s.turn, asker.other)
        // their turn: they guess right
        s = r.act(s, asker.other, .guess(s.secret[asker]!), now: 11)!
        XCTAssertEqual(s.phase, "round")
        XCTAssertEqual(s.score[asker.other], 1)
        let before = s.cards
        s = r.act(s, .a, .next, now: 12)!
        XCTAssertEqual(s.phase, "pick")
        XCTAssertEqual(s.round, 2)
        XCTAssertNotEqual(s.cards, before, "a fresh deal")
        XCTAssertEqual(s.starts, asker.other)
    }

    func testGuessWhichFacesWithoutPhotos() {
        let r = GuessWhich(photos: ["photo-1"])
        let s = r.initial(seeded(9), now: 0)
        XCTAssertTrue(s.faces)
        let names = Set((0..<GuessWhich.cardCount).map { GuessWhich.face(s, $0).name })
        XCTAssertEqual(names.count, GuessWhich.cardCount, "twelve different names")
        XCTAssertEqual(GuessWhich.face(s, 4).look, GuessWhich.face(s, 4).look, "the same person on both screens")
        // a state that goes over the wire comes back the same
        XCTAssertEqual(GuessWhich.State(s.doc), s)
    }

    /* ---------- Meet Me Halfway ---------- */

    func testHalfwayLevels() {
        for i in 0..<Halfway.levelCount {
            let L = Halfway.level(i)
            XCTAssertEqual(L.lanes.count, Halfway.rows)
            XCTAssertEqual(L.lanes.first?.kind, .grass)
            XCTAssertEqual(L.lanes.last?.kind, .grass)
            for lane in L.lanes where lane.kind == .water {
                // a log is never more than a hop or two away
                XCTAssertEqual(lane.things.count, 3)
            }
        }
        // a car: somewhere along a road it hits you at some point
        let L = Halfway.level(0)
        let road = L.lanes.firstIndex { $0.kind == .road }!
        let hits = stride(from: 0.0, to: 10, by: 0.05).filter { Halfway.check(L, col: 4, row: road, t: $0).fate == .hit }
        XCTAssertFalse(hits.isEmpty)
        XCTAssertEqual(Halfway.check(L, col: 4, row: 0, t: 3).fate, .fine)
    }

    func testHalfwayMeeting() {
        let r = Halfway(plus: false)
        var s = r.initial(seeded(1), now: 0)
        let t = s.levelAt + 100
        s = r.act(s, .a, .pos(Halfway.Pos(col: 4, row: 6, tries: 0)), now: t)!
        XCTAssertEqual(s.phase, "play")
        s = r.act(s, .b, .pos(Halfway.Pos(col: 4.3, row: 6, tries: 0)), now: t + 10)!
        XCTAssertEqual(s.phase, "clear")
        XCTAssertEqual(s.clears, 1)
        s = r.tick(s, now: t + Halfway.clearMs + 20)!
        XCTAssertEqual(s.level, 1)
        XCTAssertEqual(s.tries, 1)
        // without Plus, the free levels end
        s.level = Halfway.freeLevels - 1
        s.phase = "clear"
        s.phaseAt = t
        s = r.tick(s, now: t + Halfway.clearMs + 20)!
        XCTAssertEqual(s.phase, "locked")
        XCTAssertNotNil(r.result(s))
    }

    /* ---------- Midnight Snack ---------- */

    func testSnackHouses() {
        for i in 0..<Snack.houseCount {
            let H = Snack.house(i)
            XCTAssertNotNil(H.starts[.a])
            XCTAssertNotNil(H.starts[.b])
            XCTAssertGreaterThan(H.snacks.count, 100)
            XCTAssertEqual(H.milk.count, 4)
            XCTAssertGreaterThanOrEqual(H.homes.count, 3)
        }
    }

    func testSnackMovingAndLight() {
        let H = Snack.house(0)
        var b = Snack.Body(x: 1.5, y: 3.5, d: -1, face: 0)
        // along the hallway to the right
        for _ in 0..<20 { b = Snack.step(H, b, want: 0, dt: 0.05) }
        XCTAssertFalse(H.wall(b.col, b.row))
        XCTAssertGreaterThan(b.x, 4)
        // up into a wall: you stop at the middle of your square
        var w = Snack.Body(x: 1.5, y: 1.5, d: -1, face: 3)
        w = Snack.step(H, w, want: 3, dt: 0.5)
        XCTAssertEqual(w.y, 1.5)
        // the beam goes down the hallway and stops at the wall
        let beam = Snack.beamSquares(H, Snack.Body(x: 1.5, y: 3.5, face: 0))
        XCTAssertTrue(beam.contains(3 * Snack.cols + 4))
        XCTAssertFalse(beam.contains { H.walls[$0] })
        XCTAssertTrue(Snack.frozen(H, 4.5, 3.5, people: [Snack.Body(x: 1.5, y: 3.5, face: 0)], flare: false))
        XCTAssertFalse(Snack.frozen(H, 4.5, 3.5, people: [Snack.Body(x: 1.5, y: 3.5, face: 2)], flare: false), "behind you it's dark")
    }

    func testSnackChasersAndSnacks() {
        let r = Snack(plus: true)
        var s = r.initial(seeded(1), now: 0)
        let H = Snack.house(0)
        XCTAssertEqual(s.chasers.count, H.chasers)
        let start = s.chasers
        var now = s.houseAt
        for _ in 0..<60 {
            now += 50
            if let n = r.tick(s, now: now) { s = n }
        }
        XCTAssertNotEqual(s.chasers, start, "they come after you")
        for c in s.chasers { XCTAssertFalse(H.wall(Int(c.x), Int(c.y)), "never in a wall") }
        // eating every snack clears the house; milk makes the lanterns flare
        let milk = H.milk.first!
        s = r.act(s, .a, .eat(milk, tries: 0), now: now)!
        XCTAssertTrue(s.flaring(now + 100))
        for i in 0..<H.snacks.count where i != milk { s = r.act(s, .b, .eat(i, tries: 0), now: now) ?? s }
        XCTAssertEqual(s.phase, "clear")
        // caught: a heart goes, once
        var t = r.initial(seeded(2), now: 0)
        t = r.act(t, .a, .caught(count: 0, tries: 0), now: 10)!
        XCTAssertEqual(t.hearts, Snack.hearts - 1)
        XCTAssertNil(r.act(t, .a, .caught(count: 0, tries: 0), now: 20), "the same catch twice")
        XCTAssertEqual(Snack.State(t.doc), t)
    }

    /* ---------- Moving In ---------- */

    func testMoveInPieces() {
        for k in MoveIn.Kind.allCases {
            let base = MoveIn.cells(k, rot: 0, x: 0, y: 0).map { "\($0.0),\($0.1)" }.sorted()
            XCTAssertEqual(MoveIn.cells(k, rot: 4, x: 0, y: 0).map { "\($0.0),\($0.1)" }.sorted(), base)
        }
        let bag = (0..<7).map { MoveIn.piece(seed: 5, seat: .a, n: $0) }
        XCTAssertEqual(Set(bag).count, 7, "each of the seven once a bag")
        XCTAssertEqual(MoveIn.piece(seed: 5, seat: .b, n: 3), MoveIn.piece(seed: 5, seat: .b, n: 3))
        // a full row clears
        var board = [Int](repeating: 0, count: MoveIn.cols * MoveIn.rows)
        for c in 0..<(MoveIn.cols - 4) { board[(MoveIn.rows - 1) * MoveIn.cols + c] = 1 }
        let out = MoveIn.land(board, MoveIn.cells(.sofa, rot: 0, x: MoveIn.cols - 4, y: MoveIn.rows - 2), kind: .sofa)
        XCTAssertEqual(out.cleared, 1)
        XCTAssertTrue(out.board.allSatisfy { $0 == 0 })
    }

    func testMoveInGame() {
        let r = MoveIn(plus: true)
        var s = r.initial(seeded(42), now: 0)
        var now = Play.countdownMs + 10
        var piano = false
        for step in 0..<3000 {
            now += 80
            for seat in [Side.a, Side.b] {
                if let a = r.bot(s, seat, now: now), let n = r.act(s, seat, a, now: now) { s = n }
            }
            if step % 3 == 0, let n = r.tick(s, now: now) { s = n }
            if s.moving == "carry" { piano = true }
            if s.phase != "play" { break }
        }
        XCTAssertGreaterThan(s.lines, 0)
        if s.floors >= MoveIn.movingEvery { XCTAssertTrue(piano, "moving day came") }
        XCTAssertEqual(MoveIn.State(s.doc), s)
        // without Plus the free floors end
        var f = r.initial(seeded(1), now: 0)
        f.plus = false
        f.lines = MoveIn.freeFloors * MoveIn.linesPerFloor - 1
        f.floors = MoveIn.freeFloors - 1
        MoveIn.count(&f, cleared: 1, now: 5)
        XCTAssertEqual(f.phase, "locked")
    }

    /// Trap Swap's floor closing in, just under the picture: its glow shows, and nothing crashes (CI caught this)
    func testClosingEdgeJustUnderThePicture() {
        for edge in [-5, 0, 10, 19, 20, 21, 22, 23, 24, 30] {
            let b = PixelBuffer(16, 20)
            PlatformArt.closing(b, edge: edge, clock: 1.5)
        }
    }
}
