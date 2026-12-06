import XCTest
@testable import SoultiedCore

final class InviteKitTests: XCTestCase {
    func testLinkAndMessages() {
        let link = InviteKit.link("ST-ABCD-EFGH-JKMN")
        XCTAssertEqual(link, "https://soultied.app/seat/?c=ST-ABCD-EFGH-JKMN")
        for t in InviteKit.Tone.allCases {
            let m = InviteKit.message(t, name: "Rohan", link: link)
            XCTAssertTrue(m.hasSuffix(link), "\(t) ends with the link")
            XCTAssertLessThan(m.count, 260)
        }
        XCTAssertTrue(InviteKit.message(.sweet, name: "Rohan", link: link).hasPrefix("Rohan 🥺 i made us"))
        XCTAssertTrue(InviteKit.message(.sweet, name: " ", link: link).hasPrefix("🥺 i made us"))
        XCTAssertTrue(InviteKit.message(.playful, name: "", link: link).hasPrefix("ok don’t laugh"))
        let wa = InviteKit.whatsApp("Hi & come: \(link)")?.absoluteString ?? ""
        XCTAssertTrue(wa.hasPrefix("https://wa.me/?text=Hi%20%26%20come"), wa)
    }

    func testCodeFromALink() {
        XCTAssertEqual(Places.cleanCode("https://soultied.app/seat/?c=ST-ABCD-EFGH-JKMN"), "ST-ABCD-EFGH-JKMN")
        XCTAssertEqual(Places.cleanCode("Rohan, I made us a place… https://soultied.app/?join=st-abcd-efgh-jkmn"), "ST-ABCD-EFGH-JKMN")
        XCTAssertEqual(Places.cleanCode("st-abcd efgh-jkmn"), "ST-ABCD-EFGH-JKMN")
    }

    func testStatusLine() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let ms = now.timeIntervalSince1970 * 1000
        XCTAssertNil(InviteStatus().line(name: "Rohan", now: now))
        XCTAssertEqual(InviteStatus(sharedAtMs: ms - 2 * 3600e3, via: "whatsapp").line(name: "Rohan", now: now), "Sent on WhatsApp 2 hours ago. Not opened yet.")
        XCTAssertEqual(InviteStatus(sharedAtMs: ms - 3 * 86400e3, via: "share", openedAtMs: ms - 30 * 60e3).line(name: "Rohan", now: now), "Rohan opened it 30 minutes ago. Nearly there.")
        let s = InviteStatus(seat: ["sharedAtMs": 5.0, "via": "copy", "nudges": 2.0], invite: ["openedAtMs": 9.0])
        XCTAssertEqual(s, InviteStatus(sharedAtMs: 5, via: "copy", openedAtMs: 9, nudges: 2))
    }
}
