import XCTest
@testable import SoultiedCore

/// Hot has its own letter each night, next to the flirty one.
@MainActor
final class HotTests: XCTestCase {
    func testTheDeck() {
        XCTAssertGreaterThan(Shuffle.hotPool.count, 140)
        var seen: [String] = []
        for d in 0..<(Shuffle.hotPool.count / 3) {
            let k = Day.add("2026-12-29", d)
            let c = Shuffle.cardsFor(.hot, coupleId: "x", dateKey: k, startKey: "2026-12-29")
            XCTAssertEqual(c.count, 3)
            seen += c
            XCTAssertTrue(Shuffle.cardsFor(.afterDark, coupleId: "x", dateKey: k, startKey: "2026-12-29").allSatisfy { $0.hasPrefix("ad-") })
        }
        XCTAssertEqual(Set(seen).count, seen.count, "nothing comes round again until the deck's been through")
        XCTAssertFalse(seen.contains { Shuffle.mildHot.contains(Int($0.dropFirst(4))!) })
        XCTAssertEqual(Cards.of(seen).count, seen.count, "every one's a real card")
    }

    func testBothInOneNight() async throws {
        let db = Demo.backend()
        db.synchronous = true
        let pa = PlaceModel(db: db, sid: Demo.sid, me: Demo.me), pb = PlaceModel(db: db, sid: Demo.sid, me: Demo.them)
        pa.start()
        pb.start()
        for _ in 0..<4 { try? await Task.sleep(nanoseconds: 20_000_000) }
        for kind in [LetterKind.hot, .afterDark] {
            for p in [pa, pb] {
                for c in Cards.of(p.letter(kind).cardIds) { p.answer(kind, p.today, card: c.id, CardAnswer(pick: 0, guess: c.guess ? 1 : nil, text: c.style == .open ? "yes" : nil)) }
                // (the demo room's Rohan may have got to his first)
                XCTAssertTrue(p.letter(kind).sealed(p.me) || p.ready(toSeal: kind, p.today), "\(kind) \(p.me) \(p.letter(kind))")
                p.seal(kind, p.today)
                for _ in 0..<4 { try? await Task.sleep(nanoseconds: 20_000_000) }
            }
        }
        XCTAssertTrue(pa.letter(.hot).opened)
        XCTAssertTrue(pa.letter(.afterDark).opened)
        XCTAssertNotEqual(pa.letter(.hot).cardIds, pa.letter(.afterDark).cardIds)
        XCTAssertTrue(pa.letter(.daily).cardIds.count == 5, "the day's own letter is left alone")
        let kept = try await db.get("spaces/\(Demo.sid)/letters/hot_\(pa.today)")
        XCTAssertEqual(kept?.str("kind"), "afterDark")
        XCTAssertEqual(kept?.str("deck"), "hot")
    }
}
