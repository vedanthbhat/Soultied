import XCTest
@testable import SoultiedCore

/// What Soultied Plus opens (the website's src/plus/rules.ts says the same).
final class PlusTests: XCTestCase {
    func testRules() {
        // the website's six, and Copy Me, Guess Which, Tied and Meet Me Halfway (iPhone only, for now)
        XCTAssertEqual(PlusRules.freeGames.count, 10)
        XCTAssertTrue(PlusRules.freeGames.isSuperset(of: [.rps, .tug, .quickdraw, .doodle, .fireflies, .noughts]))
        XCTAssertTrue(PlusRules.freeGames.isSuperset(of: [.tied, .halfway]))
        XCTAssertFalse(PlusRules.freeGames.contains(.coasters))
        // one hook per kind: what's more of the same is Plus
        for k in PlusRules.freeGames {
            for m in PlusRules.moreLike(k) { XCTAssertFalse(PlusRules.freeGames.contains(m), "\(m) is Plus") }
        }
        XCTAssertEqual(PlusRules.moreLike(.tied), [.trustfall, .trapswap])
        XCTAssertTrue(PlusRules.partlyFree.isEmpty)
        XCTAssertEqual(PlusRules.moreLine(.tied), "Liked it? Trust Fall and Trap Swap are more of it, with Soultied Plus.")
        XCTAssertEqual(PlusRules.moreLine(.tug), "Liked it? Coasters is more of it, with Soultied Plus.")
        XCTAssertNil(PlusRules.moreLine(.chess))
        XCTAssertEqual(PlusRules.freeRooms, [.attic])
        XCTAssertEqual(PlusRules.month("2026-11-11"), "2026-11")
        XCTAssertEqual(PlusRules.bonusKey("2026-11-11"), "plus-2026-11")
    }

    /// every new place's first week is Plus, free; paid Plus outlasts it; a place without a date gets none
    func testFreeWeek() {
        let day = 24 * 60 * 60 * 1000.0
        func place(madeDaysAgo d: Double?, paidFor p: Double? = nil) -> SpaceDoc {
            var doc: Doc = ["id": "s1", "creatorId": "a", "members": ["a"]]
            if let d { doc["createdAt"] = Values.iso(Date(timeIntervalSince1970: (Values.nowMs() - d * day) / 1000)) }
            if let p { doc["plus"] = ["until": Values.nowMs() + p * day] as Doc }
            return SpaceDoc(doc)!
        }
        let fresh = place(madeDaysAgo: 2)
        XCTAssertTrue(fresh.onFreeWeek)
        XCTAssertTrue(fresh.hasPlus)
        XCTAssertFalse(fresh.paidPlus)
        XCTAssertEqual(fresh.freeWeekUntil! - fresh.createdMs!, 7 * day)
        let over = place(madeDaysAgo: 8)
        XCTAssertFalse(over.onFreeWeek)
        XCTAssertFalse(over.hasPlus)
        let paid = place(madeDaysAgo: 2, paidFor: 30)
        XCTAssertTrue(paid.paidPlus)
        XCTAssertFalse(paid.onFreeWeek)
        XCTAssertTrue(paid.hasPlus)
        let undated = place(madeDaysAgo: nil)
        XCTAssertNil(undated.freeWeekUntil)
        XCTAssertFalse(undated.hasPlus)
    }

    func testNights() {
        var d = PlusDoc(["nights": ["2026-11": ["2026-11-01": true, "2026-11-03": true, "2026-11-04": false], "2026-10": ["2026-10-30": true]]] as Doc)
        XCTAssertEqual(d.used("2026-11"), 2)
        XCTAssertEqual(d.used("2026-10"), 1)
        // one left this month
        XCTAssertEqual(nightCheck(d, today: "2026-11-11", plus: false), NightCheck(ok: true, left: 1, already: false))
        d.nights["2026-11", default: []].insert("2026-11-11")
        // tonight's had: carry on
        XCTAssertEqual(nightCheck(d, today: "2026-11-11", plus: false), NightCheck(ok: true, left: 0, already: true))
        // a fourth night: no, unless Plus
        XCTAssertFalse(nightCheck(d, today: "2026-11-12", plus: false).ok)
        XCTAssertTrue(nightCheck(d, today: "2026-11-12", plus: true).ok)
        // a new month starts fresh
        XCTAssertEqual(nightCheck(d, today: "2026-12-01", plus: false), NightCheck(ok: true, left: 3, already: false))
        XCTAssertEqual(PlusDoc(nil), PlusDoc())
    }
}
