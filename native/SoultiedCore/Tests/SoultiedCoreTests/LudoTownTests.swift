import XCTest
@testable import SoultiedCore

final class LudoTownTests: XCTestCase {
    /// whole games, played by the pretend partner on both sides: nobody gets stuck, nobody's lost, and they end
    func testTheyEnd() {
        var turns: [Int] = [], events: [String: Int] = [:]
        for g in 0..<300 {
            let rng = seeded(g)
            var m = Play.newLudo(g % 2 == 0 ? .a : .b, count: g % 3 == 0 ? 4 : 2, town: true), n = 0
            while m.status == .playing, n < 3000 {
                guard let next = Play.botAct(m, m.turn!, rng) else { return XCTFail("game \(g) stuck: \(m.state)") }
                m = Match(next.doc)!
                n += 1
                let st = Ludo.State(m.state)
                XCTAssertEqual(st.of(.a).count, st.of(.b).count)
                XCTAssertTrue((st.of(.a) + st.of(.b)).allSatisfy { (-1...Ludo.home).contains($0) })
                if let e = st.event, m.last != "x" { events[String(e.prefix(4)), default: 0] += 1 }
                if st.phase == "meet" { XCTAssertNotNil(st.meet) }
            }
            XCTAssertEqual(m.status, .over, "game \(g)")
            if g % 3 != 0 { turns.append(n) }
        }
        print("a quick game: \(turns.reduce(0, +) / turns.count) goes", events)
        for e in ["trai", "pudd", "post", "kiss", "kick"] { XCTAssertGreaterThan(events[e] ?? 0, 20, e) }
    }

    func testTheStopsAreFair() {
        for p in 0...Ludo.last { XCTAssertEqual(Ludo.trackSquare(.a, p).flatMap(Ludo.stop), Ludo.trackSquare(.b, p).flatMap(Ludo.stop)) }
        for s in Ludo.safe { XCTAssertNil(Ludo.stop(s), "a star's a star") }
    }

    func testAKissAndAKick() throws {
        var st = Ludo.State(count: 2, town: true)
        let there = (39 + 14 - 13 + 52) % 52
        st.tokens = [.a: [10, -1], .b: [there, 4]]
        st.phase = "move"
        st.dice = 4
        let met = try XCTUnwrap(Ludo.townMove(st, .a, 0, systemRandom))
        XCTAssertEqual(met.state.phase, "meet")
        XCTAssertEqual(met.state.meet, [0])
        XCTAssertNil(Ludo.decide(met.state, .b, kiss: true), "not theirs to say")
        let kiss = try XCTUnwrap(Ludo.decide(met.state, .a, kiss: true))
        XCTAssertEqual(kiss.state.of(.a), [24, -1])
        XCTAssertEqual(kiss.state.of(.b), [min(Ludo.last, there + 5), 4])
        XCTAssertEqual(kiss.next, .b)
        let kick = try XCTUnwrap(Ludo.decide(met.state, .a, kiss: false))
        XCTAssertEqual(kick.state.of(.b), [-1, 4])
        XCTAssertEqual(kick.next, .a)
        XCTAssertEqual(Ludo.State(kiss.state.doc), kiss.state)
        XCTAssertEqual(Ludo.State(met.state.doc), met.state)
    }

    func testItGoesByItself() {
        var st = Ludo.State(count: 2, town: true)
        st.phase = "move"
        st.dice = 3
        XCTAssertEqual(Ludo.obvious(st, .a), 0)
        st.tokens[.a] = [5, 9]
        XCTAssertNil(Ludo.obvious(st, .a))
        st.tokens[.a] = [5, 5]
        XCTAssertEqual(Ludo.obvious(st, .a), 0)
    }
}
