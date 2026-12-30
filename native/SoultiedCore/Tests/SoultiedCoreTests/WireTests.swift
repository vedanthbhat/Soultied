import XCTest
@testable import SoultiedCore

/// Firestore closes the app over a list inside a list. So: every game, played by two pretend people for a couple of
/// minutes, and everything it would send looked at on the way.
final class WireTests: XCTestCase {
    private func play<R: LiveRules>(_ name: String, _ rules: R, secs: Double = 120) {
        let start = 1_000_000.0
        var s = rules.initial(seeded(7), now: start), t = start + Play.countdownMs, acts = 0
        let end = t + secs * 1000
        func look(_ d: Doc, _ what: String) {
            if let p = Wire.trouble(d) { XCTFail("\(name): \(what) has a list inside a list at \(p)") }
            // and it reads back the same after a trip through the box
            let there = Wire.open(Wire.pack(d)) as! Doc
            XCTAssertEqual(NSDictionary(dictionary: there), NSDictionary(dictionary: d), "\(name): \(what)")
        }
        look(s.doc, "the start")
        while t < end {
            if rules.hasTick, let n = rules.tick(s, now: t) { s = n }
            if let r = rules.result(s) { look(r.doc, "the result"); break }
            if t.truncatingRemainder(dividingBy: max(50, rules.botMs)) < 50 {
                for seat in [Side.a, .b] {
                    guard let a = rules.bot(s, seat, now: t) else { continue }
                    acts += 1
                    if acts % 7 == 0 { look(a.doc, "a move") }
                    if let n = rules.act(s, seat, a, now: t) { s = n }
                }
            }
            if Int(t / 50) % 40 == 0 {
                look(s.doc, "the game")
                XCTAssertNotNil(R.S(s.doc), "\(name) reads its own game back")
            }
            t += 50
        }
        look(s.doc, "the end")
    }

    func testNoLiveGameSendsAListInsideAList() {
        play("tug", Tug(rng: seeded(3)))
        play("rps", Rps(rng: seeded(3)))
        play("quickdraw", QuickDraw(rng: seeded(3)))
        play("kitchen", Kitchen())
        play("coasters", Coasters())
        play("tied", Tied(plus: true, from: 0, demo: true))
        play("trapswap", TrapSwap())
        play("trustfall", TrustFall(plus: true, from: 0, demo: true))
        play("movein", MoveIn(plus: true))
        play("snack", Snack(plus: true))
        play("halfway", Halfway(plus: true))
        play("guesswho", GuessWhich())
        play("copyme", CopyMe())
    }

    /// the crash of 28 December: Midnight Snack's monsters, there and back
    func testTheMonstersGetThere() throws {
        let s = Snack(plus: true).initial(seeded(1), now: 0)
        XCTAssertGreaterThan(s.chasers.count, 0)
        let back = try XCTUnwrap(Snack.State(Wire.open(Wire.pack(s.doc)) as! Doc))
        XCTAssertEqual(back.chasers, s.chasers)
        XCTAssertNil(Wire.trouble(s.doc))
    }

    func testNoTurnGameKeepsOne() {
        for m in [Play.newFireflies(.a), Play.newBoats(.a), Play.newNoughts(.a), Play.newFence(.a), Play.newLanterns(.a), Play.newLudo(.a), Play.newChess(.a), Play.newDoodle(.a)] {
            XCTAssertNil(Wire.trouble(m.doc), m.kind.rawValue)
        }
    }

    func testTheBox() {
        let d: Doc = ["a": [[1, 2], [3]], "b": ["c": [["x": [[4]]] as Doc]] as Doc, "n": NSNull()]
        XCTAssertNotNil(Wire.trouble(d))
        let p = Wire.pack(d) as! Doc
        XCTAssertNil(Wire.trouble(p))
        XCTAssertEqual(NSDictionary(dictionary: Wire.open(p) as! Doc), NSDictionary(dictionary: d))
    }
}
