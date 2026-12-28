import XCTest
@testable import SoultiedCore

/// Every game's poster, and the escape rooms': there is one, it's full to the edges, and no moment of it falls over
/// (whatever the two of you are wearing).
final class GameScenesTests: XCTestCase {
    func testEveryGameHasAFullPicture() {
        for k in GameKind.allCases {
            guard let b = GamePosters.art(k, me: Wardrobe.defaultA, them: Wardrobe.defaultB, clock: GamePosters.moment(k)) else {
                XCTFail("\(k) has no poster")
                continue
            }
            XCTAssertEqual(b.w, GamePosters.width)
            XCTAssertEqual(b.h, GamePosters.height)
            // (a gap between two parts of a scene shows as a hole)
            let holes = stride(from: 3, to: b.data.count, by: 4).filter { b.data[$0] == 0 }.count
            XCTAssertEqual(holes, 0, "\(k) has \(holes) empty pixels")
        }
        let door = GamePosters.escape(me: Wardrobe.defaultA, them: Wardrobe.defaultB)
        XCTAssertFalse(stride(from: 3, to: door.data.count, by: 4).contains { door.data[$0] == 0 })
    }

    func testEveryMoment() {
        for (n, k) in GameScenes.kinds.enumerated() {
            for i in 0..<48 {
                let c = i % 8 == 7 ? 599.0 - Double(i) * 0.31 : Double(i) * 0.287 + Double(n) * 0.11
                XCTAssertNotNil(GamePosters.art(k, me: Wardrobe.defaultA, them: Wardrobe.defaultB, clock: c))
            }
        }
        for i in 0..<20 { _ = GamePosters.escape(me: Wardrobe.defaultB, them: Wardrobe.defaultA, clock: Double(i) * 0.73) }
    }

    func testAnyClothes() {
        for k in GameScenes.kinds { for _ in 0..<3 { XCTAssertNotNil(GamePosters.art(k, me: Wardrobe.random(), them: Wardrobe.random(), clock: 1.4)) } }
    }
}
