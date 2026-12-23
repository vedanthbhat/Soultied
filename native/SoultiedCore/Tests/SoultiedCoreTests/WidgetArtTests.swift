import XCTest
@testable import SoultiedCore

/// the widgets' pictures: right sizes, whole (nothing see-through on the home screen), and one colour for the lock screen
final class WidgetArtTests: XCTestCase {
    private func solid(_ b: PixelBuffer) -> Bool {
        for i in 0..<(b.w * b.h) where b.data[i * 4 + 3] != 255 { return false }
        return true
    }
    private func white(_ b: PixelBuffer) -> Bool {
        for i in 0..<(b.w * b.h) where b.data[i * 4 + 3] != 0 {
            for k in 0..<3 where b.data[i * 4 + k] != 255 { return false }
        }
        return true
    }

    func testScenesFillTheirWidgets() {
        for w in [84, 180] {
            for h in stride(from: 0.0, through: 24, by: 0.5) {
                for asleep in [true, false] { XCTAssertTrue(solid(WidgetArt.theirSky(w: w, h: 84, hour: h, asleep: asleep)), "sky at \(h)") }
            }
            for a in [0.0, 0.5, 1.0] { XCTAssertTrue(solid(WidgetArt.trip(w: w, h: 84, along: a, today: a == 1))) }
            // (nobody's look yet: an empty couch)
            var st = RoomState(left: .empty, right: .empty)
            st.bare = true
            let b = WidgetArt.couch(st, w: w, h: 84)
            XCTAssertEqual(b.w, w)
            XCTAssertTrue(solid(b))
        }
    }

    func testEveryMoodAndLook() {
        for m in MOODS { XCTAssertTrue(solid(WidgetArt.portrait(w: 55, h: 55, look: Wardrobe.defaultB, mood: m.id, x: 41, bubble: m.glyph)), "\(m.id)") }
        XCTAssertTrue(solid(WidgetArt.portrait(w: 118, h: 55, look: nil, mood: nil, x: 17)))
        XCTAssertEqual(WidgetArt.cassette([], fresh: true).w, 64)
        XCTAssertEqual(WidgetArt.cassette([9], fresh: false).h, 40)
    }

    func testLockScreenIsOneColour() {
        for s in [0, 1, 7, 400] {
            XCTAssertTrue(white(WidgetArt.lockFire(streak: s, level: min(3, s))))
            XCTAssertTrue(white(WidgetArt.lockWeek(streak: s)))
        }
        for h in stride(from: 0.0, through: 24, by: 1) { XCTAssertTrue(white(WidgetArt.lockSky(hour: h))) }
        for a in [0.0, 0.5, 1.0] {
            XCTAssertTrue(white(WidgetArt.lockCount(along: a)))
            XCTAssertTrue(white(WidgetArt.lockTrip(along: a, today: a == 1)))
        }
        for m in MOODS { XCTAssertTrue(white(WidgetArt.lockGlyph(m.glyph))) }
    }
}
