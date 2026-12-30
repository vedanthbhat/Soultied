import XCTest
@testable import SoultiedCore

/// The new escape rooms: always a way out, and it doesn't matter who's about.
final class QuestTests: XCTestCase {
    /// what you've to have seen to know how a lock opens
    private let told = ["locker": "board", "vend": "poster", "cabinet": "chalk", "power": "rota", "clock": "phone", "safe": "paper", "music": "tune", "clockB": "photo", "tiles": "plan"]

    /// everything two people could do, over and over, until nothing's new; `skip` a flag they don't know how to get
    private func play(_ q: Quest, from start: QuestState, sides: [Side] = [.a, .b], send: Bool = true, rng: inout SystemRandomNumberGenerator) -> QuestState {
        var st = start
        for _ in 0..<60 {

            for s in sides.shuffled(using: &rng) {
                for t in q.things.filter({ $0.side == s }).shuffled(using: &rng) {
                    for h in [nil] + st.carried(by: s, in: q).map({ Optional($0.id) }) {
                        let o = QuestRules.tap(q, st, s, t, holding: h, now: 1000)
                        st = o.state
                        if let l = o.lock, st.notebook(s, in: q).contains(where: { $0.id == told[l.id]! }) { st = QuestRules.solve(q, st, s, l, now: 1000).state }
                    }
                }
                for p in q.pairs { st = QuestRules.pair(q, st, s, p.a, p.b)?.state ?? st }
                if send { for i in st.carried(by: s, in: q) where Bool.random(using: &rng) { st = QuestRules.send(st, s, i.id) ?? st } }
                for c in q.clues { st = QuestRules.show(st, s, c.id, now: 1000) ?? st }
            }
            if st.done { break }
        }
        return st
    }

    func testThereIsAlwaysAWayOut() {
        var rng = SystemRandomNumberGenerator()
        for id in QuestId.allCases {
            let q = Quest.of(id)
            for _ in 0..<40 {
                let end = play(q, from: QuestState(run: "r", startedAt: 0), rng: &rng)
                XCTAssertTrue(end.done, "\(q.title): stuck before \(QuestRules.hint(q, end)?.until ?? "?")")
                XCTAssertNil(QuestRules.hint(q, end))
                XCTAssertEqual(QuestRules.far(q, end), 1)
                XCTAssertEqual(end.notebook(.a, in: q).count, q.clues.count)
            }
            // and nobody gets out on their own
            for s in Side.allCases { XCTAssertFalse(play(q, from: QuestState(run: "r", startedAt: 0), sides: [s], send: false, rng: &rng).done) }
        }
    }

    /// everything it talks about exists, and can be come by in the order the hints say
    func testTheyHangTogether() {
        for id in QuestId.allCases {
            let q = Quest.of(id)
            var made = Set(q.locks.flatMap(\.sets)), gives = Set(q.locks.flatMap(\.gives)).union(q.pairs.map(\.makes))
            for t in q.things { for u in t.uses {
                made.formUnion(u.sets); gives.formUnion(u.gives)
                if let c = u.clue { XCTAssertNotNil(q.clue(c), c) }
                if let l = u.lock { XCTAssertNotNil(q.lock(l), l); XCTAssertEqual(q.lock(l)?.puzzle.side, t.side) }
                if let i = u.item { XCTAssertNotNil(q.item(i), i) }
                XCTAssertFalse(u.say.isEmpty)
            } }
            for t in q.things { for u in t.uses { for f in u.needs + u.not { XCTAssertTrue(made.contains(f), "\(q.title): nothing ever sets \(f)") } } }
            XCTAssertEqual(gives, Set(q.items.map(\.id)))
            for h in q.hints { XCTAssertTrue(made.contains(h.until) || gives.contains(h.until), h.until); XCTAssertFalse(h.lines.isEmpty) }
            for l in q.locks {
                XCTAssertTrue(l.puzzle.isRight(l.puzzle.answer))
                if case .glyphs(let n, let set) = l.puzzle.lock { let a = l.puzzle.answer.split(separator: ","); XCTAssertEqual(a.count, n); XCTAssertTrue(a.allSatisfy { g in set.contains { $0.rawValue == g } }) }
                if case .choice(let o) = l.puzzle.lock { XCTAssertTrue(o.contains { $0.id == l.puzzle.answer }) }
            }
            for i in q.items { XCTAssertEqual(Set(i.rows.map(\.count)).count, 1, i.name) }
            XCTAssertEqual(Set(q.things.map(\.id)).count, q.things.count)
        }
    }

    /// two phones that each did something while the other wasn't looking
    func testItAddsUp() throws {
        let q = Quest.of(.train)
        let st = QuestState(run: "r", startedAt: 5)
        let a = QuestRules.tap(q, st, .a, q.thing("coat")!, holding: nil, now: 10).state
        let b = QuestRules.solve(q, st, .b, q.lock("locker")!, now: 11).state
        for m in [a.merged(with: b), b.merged(with: a)] {
            XCTAssertEqual(m.items, ["torch": "a", "coin": "b"])
            XCTAssertTrue(m.has("coat") && m.has("locker"))
        }
        let sent = try XCTUnwrap(QuestRules.send(b, .b, "coin"))
        XCTAssertEqual(b.merged(with: sent).items["coin"], "a")
        XCTAssertEqual(sent.merged(with: b).items["coin"], "a", "an old copy doesn't take it back")
        XCTAssertNil(QuestRules.send(sent, .b, "coin"), "it's not yours any more")
        XCTAssertEqual(QuestState(sent.doc), sent)
        XCTAssertEqual(Wire.trouble(sent.doc), nil)
        let again = QuestState(run: "s", startedAt: 99)
        XCTAssertEqual(sent.merged(with: again), again)
        XCTAssertEqual(again.merged(with: sent), again)
    }

    /// two phones in one place, playing at the same moment, through the database: they end up with the same room
    @MainActor
    func testTwoPhonesAtOnce() async throws {
        let db = Demo.backend()
        db.synchronous = true
        let pa = PlaceModel(db: db, sid: Demo.sid, me: Demo.me), pb = PlaceModel(db: db, sid: Demo.sid, me: Demo.them)
        pa.start()
        pb.start()
        func settle() async { for _ in 0..<5 { try? await Task.sleep(nanoseconds: 10_000_000) } }
        pa.beginQuest(.train)
        await settle()
        XCTAssertEqual(pb.quests[.train], pa.quests[.train])
        let q = Quest.of(.train)
        // the same moment: she opens the locker, he goes through the coat
        let one = try XCTUnwrap(pa.quests[.train])
        pa.saveQuest(.train, QuestRules.tap(q, one, .a, q.thing("coat")!, holding: nil, now: 1).state)
        pb.saveQuest(.train, QuestRules.solve(q, one, .b, q.lock("locker")!, now: 2).state)
        await settle()
        // and again: she sends the coin over while he's reading the board
        let a = try XCTUnwrap(pa.quests[.train]), b = try XCTUnwrap(pb.quests[.train])
        pb.saveQuest(.train, try XCTUnwrap(QuestRules.send(b, .b, "coin")))
        pa.saveQuest(.train, QuestRules.tap(q, a, .a, q.thing("board")!, holding: nil, now: 3).state)
        await settle()
        let kept = QuestState(try await db.get("spaces/\(Demo.sid)/meta/quest-train"))
        for s in [pa.quests[.train], pb.quests[.train], kept] {
            XCTAssertEqual(s?.items, ["torch": "a", "coin": "a"])
            XCTAssertEqual(s?.has("seen:a:board"), true)
        }
        // starting it again starts it again, on both
        pb.beginQuest(.train)
        await settle()
        XCTAssertEqual(pa.quests[.train]?.items, [:])
        XCTAssertEqual(pa.quests[.train]?.flags, [:])
        pa.stop()
        pb.stop()
    }
}
