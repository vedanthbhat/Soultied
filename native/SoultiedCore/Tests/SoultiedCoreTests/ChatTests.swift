import XCTest
@testable import SoultiedCore

/// texting each other: what's sent arrives, is marked seen, and can be taken back; and the shapes the website writes
@MainActor
final class ChatTests: XCTestCase {
    func settle() async {
        for _ in 0..<6 { try? await Task.sleep(nanoseconds: 30_000_000) }
    }

    /// Aanya's place, with Rohan moved in
    func twoPhones() async throws -> (PlaceModel, PlaceModel) {
        let db = MemoryBackend()
        let authA = FakeAuth(), authB = FakeAuth()
        let a = AppModel(auth: authA, cloud: { db })
        let b = AppModel(auth: authB, cloud: { db })
        a.start()
        b.start()
        authA.be(AuthUser(uid: "ua", name: "Aanya", email: nil))
        await settle()
        await a.createPlace(myName: "Aanya", look: Wardrobe.defaultA, placeName: "Our nook", partnerName: "Rohan", togetherSince: "2024-02-14")
        await settle()
        let pa = try XCTUnwrap(a.place)
        authB.be(AuthUser(uid: "ub", name: "Rohan", email: nil))
        await settle()
        let code = try XCTUnwrap(pa.space?.inviteCode)
        let joined = await b.join(code: code, myName: "Rohan", look: Wardrobe.defaultB)
        XCTAssertEqual(joined, .ok)
        await settle()
        return (pa, try XCTUnwrap(b.place))
    }

    func testTalking() async throws {
        let (pa, pb) = try await twoPhones()
        var said: [(String, Doc)] = []
        pa.nudger = { k, a in said.append((k, a)) }
        XCTAssertFalse(pa.say("  \n "))
        XCTAssertTrue(pa.say("  did you eat \n"))
        XCTAssertTrue(pa.say("yes. maggi counts"))
        await settle()
        XCTAssertEqual(said.map(\.0), ["chat", "chat"])
        XCTAssertEqual(said.first?.1["text"] as? String, "did you eat")
        XCTAssertEqual(pb.chat.map(\.text), ["did you eat", "yes. maggi counts"])
        XCTAssertEqual(pb.chatUnread.count, 2)
        XCTAssertEqual(pb.chatDoc.last[pa.me]?.text, "yes. maggi counts")
        XCTAssertNil(pa.chatSeenId)
        pb.markChatSeen()
        pb.say("it does not")
        await settle()
        XCTAssertTrue(pb.chatUnread.isEmpty)
        XCTAssertEqual(pa.chatSeenId, pa.chat[1].id)
        XCTAssertEqual(pa.chatUnread.map(\.text), ["it does not"])
        // taken back: gone for both, and the widget goes back to what was said before it
        pa.unsay(pa.chat[1])
        pa.unsay(pa.chat[2]) // (not yours to take back)
        await settle()
        XCTAssertEqual(pb.chat.map(\.text), ["did you eat", "it does not"])
        XCTAssertEqual(pb.chatDoc.last[pa.me]?.text, "did you eat")
    }

    func testShapes() {
        XCTAssertEqual(Chat.docName(1_798_000_000_000), "chat-2026-12-23")
        XCTAssertEqual(Chat.clean("a\r\n\r\n\r\n\r\nb "), "a\n\nb")
        XCTAssertEqual(Chat.clean(String(repeating: "x", count: 900)).count, Chat.max)
        let day = Chat.day(["m": ["m-1": ["by": "u", "text": "hi", "at": 5], "m-2": ["by": "u", "text": "", "gone": true, "at": 6], "m-3": "no", "m-4": ["text": "nobody"]] as Doc])
        XCTAssertEqual(day, [ChatMessage(id: "m-1", by: "u", text: "hi", at: 5)])
        XCTAssertEqual(ChatDoc(["last": ["u": ["id": "m-1", "text": "hi", "at": 5]], "seen": ["u": 9, "v": "x"]]).seen, ["u": 9])
    }

    /// every game has its music, the same as the list the build makes the files from
    func testGameTracks() async throws {
        XCTAssertEqual(Set(GameTrack.all.keys), Set(GameKind.allCases))
        guard let fx = LettersTests.fx?["gameMusic"] as? [Any] else { throw XCTSkip("no fixtures (set SOULTIED_FIXTURES)") }
        XCTAssertEqual(fx.count, GameKind.allCases.count)
        for case let g as Doc in fx {
            let t = GameTrack.of(try XCTUnwrap(g.str("game").flatMap { GameKind(rawValue: $0) }))
            XCTAssertEqual([t.slug, t.title, t.artist], [g.str("slug"), g.str("title"), g.str("artist")])
            XCTAssertEqual(t.secs, g.num("secs"))
            XCTAssertEqual(t.intense, g.str("intense") != nil)
        }
    }

    /// the kitchen draws every moment of a game, for both jobs and on tall and short phones, and taps land where they should
    func testKitchenPicture() {
        for (H, seat) in [(390, Side.a), (320, .b)] {
            let k = Kitchen(from: { 10 }), stage = KitchenStage()
            let l = KitchenArt.Layout(height: H, top: 45, bottom: 8)
            var s = k.initial(seeded(3), now: 0)
            var t = s.startAt
            while !s.over {
                if let n = k.tick(s, now: t) { s = n }
                // (the cook wanders off now and then, so there's a fire or two)
                for side in [Side.a, .b] where !(side == s.cook && Int(t / 14_000) % 3 == 1) { if let a = k.bot(s, side, now: t), let n = k.act(s, side, a, now: t) { s = n } }
                let b = stage.paint(s, now: t, clock: t / 1000, layout: l, mine: seat, looks: [.a: Wardrobe.defaultA])
                XCTAssertEqual(b.data.count, KitchenArt.W * H * 4)
                t += 400
            }
            XCTAssertGreaterThan(s.served, 0)
            XCTAssertGreaterThan(s.burnt, 0)
            for (i, ing) in Kitchen.Ing.allCases.enumerated() { XCTAssertEqual(KitchenStage.hit(20 + i * 35, l.crates + 10, l, chopping: true), .crate(ing)) }
            for i in 0..<4 { XCTAssertEqual(KitchenStage.hit(24 + i * 44, l.pass + 12, l, chopping: false), .pass(i)) }
            XCTAssertEqual(KitchenStage.hit(90, l.station + 30, l, chopping: true), .board)
            XCTAssertEqual(KitchenStage.hit(90, l.crates, l, chopping: false), .pot)
            XCTAssertEqual(KitchenStage.hit(12, l.crates + 20, l, chopping: false), .bin)
        }
    }
}
