import XCTest
@testable import SoultiedCore

/// "Juju's gone to play Trap Swap": one phone opens a game, the other hears about it.
@MainActor
final class GameCallTests: XCTestCase {
    private func settle() async { for _ in 0..<4 { try? await Task.sleep(nanoseconds: 20_000_000) } }

    func testTheyOpenAGame() async throws {
        let db = Demo.backend()
        db.synchronous = true
        db.seed("spaces/\(Demo.sid)/meta/playing", [Demo.them: ["game": "chess", "at": Values.nowMs() - 3_600_000, "since": 1.0]])
        let pa = PlaceModel(db: db, sid: Demo.sid, me: Demo.me), pb = PlaceModel(db: db, sid: Demo.sid, me: Demo.them)
        pa.start()
        pb.start()
        await settle()
        XCTAssertNil(pa.gameCall, "an hour-old line from an app that was closed says nothing")

        pb.sitDown(.trapswap)
        await settle()
        XCTAssertEqual(pa.theirGame, .trapswap)
        let c = try XCTUnwrap(pa.gameCall)
        XCTAssertEqual(c.game, .trapswap)
        XCTAssertFalse(c.invited)
        XCTAssertNil(pb.gameCall, "nothing about yourself")

        // still there a bit later: the same call, not a new one
        pb.sitDown(.trapswap)
        await settle()
        XCTAssertEqual(pa.gameCall?.id, c.id)

        // she asks him along too: now it's an invitation
        let s = LiveSession(kind: .trapswap, rules: TrapSwap(), place: pb)
        s.invite()
        await settle()
        XCTAssertEqual(pa.gameCall?.invited, true)

        // once you're there yourself there's nothing to say
        pa.sitDown(.trapswap)
        await settle()
        XCTAssertNil(pa.gameCall)
        XCTAssertEqual(pb.theirGame, .trapswap)

        // and off again
        pa.sitDown(nil)
        s.cancel()
        pb.sitDown(nil)
        await settle()
        XCTAssertNil(pa.theirGame)
        XCTAssertNil(pa.gameCall)
        s.close()
    }
}
