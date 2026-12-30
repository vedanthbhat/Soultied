import XCTest
@testable import SoultiedCore

/// The climbing games' new levels (2.3), and playing them with a phone that hasn't got them.
@MainActor
final class PlacesTests: XCTestCase {
    /// a phone from before 2.3 is sent nothing it doesn't know
    func testAnOldPhoneGetsTheOldLevels() {
        for s in [Tied(plus: true, from: 4, demo: false).initial(systemRandom, now: 0, levels: 1).doc,
                  TrustFall(plus: true, from: 4, demo: false).initial(systemRandom, now: 0, levels: 1).doc,
                  TrapSwap().initial(systemRandom, now: 0, levels: 1).doc] {
            XCTAssertNil(s["levels"])
        }
        // and what an old phone hosts is climbed as it is there
        var d = Tied(plus: true, from: 0, demo: false).initial(systemRandom, now: 0, levels: 1).doc
        XCTAssertEqual(Tied.State(d)?.here.name, "The garden wall")
        d = Tied(plus: true, from: 0, demo: false).initial(systemRandom, now: 0).doc
        XCTAssertEqual(Tied.State(d)?.here.name, "The balcony")
        let old = TrapSwap().initial(systemRandom, now: 0, levels: 1), L = old.course
        for r in 0..<L.height { for c in 0..<12 { XCTAssertNil(TrapSwap().act(old, .a, .place(Platform.tileKey(c, r), .glove), now: 1)) } }
    }

    /// the wire says which levels this phone has
    func testTheySayWhichLevelsTheyHave() {
        final class Pipe: LiveChannel {
            var heard: ((Doc) -> Void)?, sent: [Doc] = []
            var isLocal: Bool { true }
            func send(_ e: Doc) { sent.append(e) }
            func subscribe(_ fn: @escaping (Doc) -> Void) { heard = fn }
            func close() {}
        }
        let p = Pipe(), l = GameLink(chan: p, me: "me", seat: .a, mid: "m", onMessage: { _ in }, onChange: {})
        l.start()
        XCTAssertEqual(p.sent.first?.int("v"), GameLink.levels)
        p.heard?(["t": "hi", "by": "you", "sid": "x", "mid": "m"])
        XCTAssertEqual(l.partnerLevels, 1)
        p.heard?(["t": "hi", "by": "you", "sid": "x", "mid": "m", "v": 2])
        XCTAssertEqual(l.partnerLevels, 2)
    }

    /// every machine: the demo partner finds somewhere for all its traps, sets off yours, and gets to the door
    func testTheMachines() {
        for i in 0..<TrapSwap.courseCount {
            let rules = TrapSwap()
            var s = rules.initial(systemRandom, now: 0)
            s.order = [i, i, i]
            var now = s.phaseAt
            while s.phase == "set", now < s.phaseAt + 19_000 {
                if let a = rules.bot(s, .b, now: now) { s = rules.act(s, .b, a, now: now) ?? s }
                now += 100
            }
            XCTAssertEqual(s.trapsOf(.b).count, TrapSwap.trapsEach, s.course.name)
            XCTAssertTrue(s.trapsOf(.b).contains { [.glove, .jam, .mirror].contains($0.kind) }, s.course.name)
            XCTAssertGreaterThan(s.course.path.count, 100, "no way up for the demo partner on \(s.course.name)")
            let end = TrapSwap.botAt(s.course, [], [], 200)
            XCTAssertTrue(end.done)
            XCTAssertTrue(TrapSwap.edgeAt(s.course, Double(s.course.path.count / 3) * TrapSwap.pathDt * TrapSwap.botPace) > end.y, "\(s.course.name): the chocolate always wins")
        }
    }

    /// ten of each, each its own; the first three free
    func testTen() {
        XCTAssertEqual(Tied.floorCount, 10)
        XCTAssertEqual(TrustFall.levelCount, 10)
        XCTAssertEqual(Set(Tied.allFloors.map(\.place)).count, 10)
        XCTAssertEqual(Set(Tied.allFloors.map(\.keepsake)).count, 10)
        for f in Tied.allFloors { XCTAssertFalse(PlatformArt.keepsake(f.keepsake).rows.isEmpty); XCTAssertTrue(f.level.tiles.allSatisfy { $0.count == 12 }, f.name) }
        for L in TrustFall.allLevels { XCTAssertFalse(L.traps.isEmpty && L.level.hazards.isEmpty && !L.dark && L.level.zones.isEmpty, L.name) }
    }

    /// a rocket goes when you're both on it, and not before
    func testTheRocket() {
        let f = Tied.floor(0), k = f.level.rockets[0]
        var c = Platform.Body(x: Double(k.c) * 8 + 2, y: Double(k.r) * 8 - Platform.ch)
        func wait(_ o: Platform.Other?) -> Bool {
            for i in 0..<180 { let s = Tied.stepClimber(f, c, Platform.Input(dir: 0, jump: false), o, open: false, env: Tied.env(f, Double(i) * Platform.step)); c = s.c; if s.launched { return true } }
            return false
        }
        XCTAssertFalse(wait(nil))
        XCTAssertFalse(wait(Platform.Other(x: 60, y: c.y + 40, g: true)))
        XCTAssertTrue(wait(Platform.Other(x: c.x + 6, y: c.y, g: true)))
    }

    /// the podium says something for every game, won, lost or drawn
    func testTheBrags() {
        for k in GameKind.allCases { for won in [true, false, nil] as [Bool?] {
            let b = Brag.make(k, won: won, together: false, partner: "Juju", seed: "x\(k)")
            XCTAssertFalse(b.title.isEmpty || b.quip.isEmpty || b.dare.isEmpty)
            XCTAssertLessThan(b.quip.count, 64, b.quip)
        } }
        XCTAssertEqual(Brag.make(.chess, won: true, together: false, partner: "Juju", seed: "7"), Brag.make(.chess, won: true, together: false, partner: "Juju", seed: "7"))
    }
}

final class RidingTests: XCTestCase {
    /// your person on a moving ledge is drawn on it, wherever it's got to since their phone last said; and nowhere else
    func testTheyStayOnWhatTheyreRiding() {
        let L = Tied.floor(0).level, m = L.movers[0]
        for t in stride(from: 0.0, to: 9, by: 0.05) {
            let then = Platform.moverAt(m, t - 0.1), now = Platform.moverAt(m, t)
            XCTAssertEqual(Platform.riding(L, x: then.x + 8, y: then.y - Platform.ch, g: true, t: t), now.y - Platform.ch, accuracy: 0.001)
            // in the air, they're where they say they are
            XCTAssertEqual(Platform.riding(L, x: then.x + 8, y: then.y - Platform.ch, g: false, t: t), then.y - Platform.ch)
        }
        // on the ground by the pot, with the flower going up and down over them
        let foot = L.spawn[.a]!
        for t in stride(from: 0.0, to: 9, by: 0.1) { XCTAssertEqual(Platform.riding(L, x: foot.x, y: foot.y, g: true, t: t), foot.y) }
    }

    /// a clock can be a hair before zero on a screen's first frame: nothing minds
    func testNothingMindsAClockBeforeZero() {
        let p = PlatformArt.Painter()
        for t in [-3.0, -0.4, -0.001] {
            for f in Tied.allFloors { _ = p.paint(PlatformArt.Frame(level: f.level, theme: PlatformArt.theme(f), top: 0, height: 420, t: t, clock: t)) }
            for i in 0..<TrustFall.levelCount { _ = p.paint(PlatformArt.Frame(level: TrustFall.level(i).level, theme: PlatformArt.trustTheme(i), top: 0, height: 420, t: t, clock: t)) }
            for c in TrapSwap.allCourses { _ = p.paint(PlatformArt.Frame(level: c.level, theme: PlatformArt.trapTheme(c.index), top: 0, height: 420, t: t, clock: t)) }
            for k in GameKind.allCases { _ = GamePosters.art(k, me: Wardrobe.defaultA, them: Wardrobe.defaultB, clock: t) }
        }
    }
}
