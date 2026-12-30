import XCTest
@testable import SoultiedCore

/// Trust Fall: the levels and their traps, a runner's every step with the traps going off as they would in the app,
/// and the host's rules, against src/games/trustFall.ts and platform.ts (scripts/native-fixtures.ts writes them down).
final class TrustFallTests: XCTestCase {
    func fixtures() throws -> Doc {
        guard let d = LettersTests.fx?["trust"] as? Doc else { throw XCTSkip("no fixtures (set SOULTIED_FIXTURES)") }
        return d
    }

    func json(_ v: Any) -> String {
        let d = try! JSONSerialization.data(withJSONObject: ["v": v], options: [.sortedKeys, .fragmentsAllowed])
        return String(decoding: d, as: UTF8.self)
    }

    func ints(_ raw: Any?) -> [Int] { ((raw as? [Any]) ?? []).map { ($0 as! NSNumber).intValue } }

    func testTheLevelsAreTheWebsites() throws {
        let fx = try fixtures()
        XCTAssertEqual(fx.int("free"), TrustFall.freeLevels)
        let levels = fx["levels"] as! [Doc]
        XCTAssertEqual(levels.count, TrustFall.count(1))
        for (i, w) in levels.enumerated() {
            let L = TrustFall.level(i, levels: 1)
            XCTAssertEqual(L.name, w.str("name"))
            XCTAssertEqual(L.line, w.str("line"))
            XCTAssertEqual(L.cols, w.int("cols"), "level \(i + 1) cols")
            XCTAssertEqual(L.height, w.int("height"), "level \(i + 1) height")
            XCTAssertEqual(TrustFall.seerOf(i).rawValue, w.str("seer"), "level \(i + 1) seer")
            let sp = w.map("spawn")
            for s in Side.allCases {
                XCTAssertEqual(L.level.spawn[s]?.x, sp.map(s.rawValue).num("x"), "level \(i + 1) spawn \(s)")
                XCTAssertEqual(L.level.spawn[s]?.y, sp.map(s.rawValue).num("y"), "level \(i + 1) spawn \(s)")
            }
            let d = w.map("door")
            XCTAssertEqual([L.door.x0, L.door.y0, L.door.x1, L.door.y1], [d.num("x0")!, d.num("y0")!, d.num("x1")!, d.num("y1")!], "level \(i + 1) door")
            let f = w.map("fakeDoor")
            XCTAssertEqual([L.fakeDoor.x0, L.fakeDoor.y0, L.fakeDoor.x1, L.fakeDoor.y1], [f.num("x0")!, f.num("y0")!, f.num("x1")!, f.num("y1")!], "level \(i + 1) fake door")
            let coins = (w["coins"] as! [[Any]]).map { $0.map { ($0 as! NSNumber).intValue } }
            XCTAssertEqual(L.level.coins.map { [$0.c, $0.r, $0.block] }, coins, "level \(i + 1) coins")
            XCTAssertEqual(L.level.critters.count, (w["critters"] as! [Any]).count, "level \(i + 1) critters")
            let movers = w["movers"] as! [Doc]
            XCTAssertEqual(L.level.movers.count, movers.count, "level \(i + 1) movers")
            for (m, wm) in zip(L.level.movers, movers) {
                XCTAssertEqual([m.x, m.y, m.w, m.dx, m.dy, m.period, m.phase], ["x", "y", "w", "dx", "dy", "period", "phase"].map { wm.num($0)! }, "level \(i + 1) mover")
            }
            let traps = (w["traps"] as! [Doc]).map { TrustFall.Trap(key: $0.int("key")!, kind: TrustFall.Kind(rawValue: $0.str("kind")!)!) }
            XCTAssertEqual(L.traps, traps, "level \(i + 1) traps")
            // every trap gone off, laid over the level
            let over = TrustFall.over(L, L.traps.map(\.key))
            let mine = (over ?? [:]).reduce(into: [String: String]()) { $0[String($1.key)] = String(UnicodeScalar($1.value)) }
            XCTAssertEqual(json(over == nil ? NSNull() : mine), json(w["over"] ?? NSNull()), "level \(i + 1) over")
        }
        for (best, want) in zip([0, 1, 2, 3, 4, 7, 9, 10, 11], fx["nexts"] as! [[Any]]) {
            XCTAssertEqual([TrustFall.nextFrom(best, plus: false), TrustFall.nextFrom(best, plus: true)], want.map { ($0 as! NSNumber).intValue }, "next from \(best)")
        }
    }

    func runner(_ raw: Any?) -> TrustFall.Runner {
        let d = raw as! Doc
        return TrustFall.Runner(x: d.num("x")!, y: d.num("y")!, vx: d.num("vx")!, vy: d.num("vy")!, g: d.bool("g"), f: d.num("f")!,
                                coy: d.num("coy")!, buf: d.num("buf")!, reel: d.num("reel")!, on: d.int("on") ?? -1, rx: d.num("rx") ?? 0)
    }

    /// a runner climbs, step by step, with the traps going off (and staying off), exactly as on the website
    func testEveryStepIsTheWebsites() throws {
        let fx = try fixtures()
        let runs = fx["runs"] as! [Doc]
        XCTAssertGreaterThan(runs.count, 100)
        var compared = 0
        var sprung = 0
        for (n, run) in runs.enumerated() {
            let L = TrustFall.level(run.int("level")!, levels: 1)
            let other: TrustFall.Other? = (run["other"] as? Doc).map { TrustFall.Other(x: $0.num("x")!, y: $0.num("y")!, g: $0.bool("g")) }
            var c = runner(run["start"])
            var touched: [Int: Double] = [:]
            var revealed: [Int] = []
            let inputs = Array(run.str("inputs")!)
            var marks = (run["marks"] as! [Doc]).makeIterator()
            var mark = marks.next()
            var problem: String?
            for (i, ch) in inputs.enumerated() {
                let dir = ch == "l" || ch == "L" ? -1 : ch == "r" || ch == "R" ? 1 : 0
                let jump = ch == "L" || ch == "R" || ch == "J"
                let t = Double(i + 1) * Platform.step
                let o = TrustFall.step(L, c, TrustFall.Input(dir: dir, jump: jump), other, t: t, touched: touched, revealed: revealed)
                let now = TrustFall.sprung(L, c, o, touched: touched, t: t).filter { !revealed.contains($0) }
                TrustFall.touch(&touched, o.stand, t: t)
                revealed = (revealed + now).sorted()
                c = o.c
                let fell = o.hurt || TrustFall.inFakeDoor(L, c.x, c.y)
                if let m = mark, m.int("i") == i {
                    compared += 1
                    sprung += now.count
                    let w = runner(m["c"])
                    let close = [c.x - w.x, c.y - w.y, c.vx - w.vx, c.vy - w.vy, c.coy - w.coy, c.buf - w.buf, c.f - w.f, c.rx - w.rx].allSatisfy { abs($0) < 1e-9 }
                    if !close || c.g != w.g || c.on != w.on || o.hurt != m.bool("hurt") || o.door != m.bool("door") || o.bump != m.int("bump")
                        || o.head != m.bool("head") || o.jumped != m.bool("jumped") || o.landed != m.bool("landed") || o.stand != ints(m["stand"])
                        || now != ints(m["sprung"]) || fell != m.bool("fell") {
                        problem = "run \(n) (level \(L.index + 1)) step \(i): \(c) hurt \(o.hurt) door \(o.door) bump \(o.bump) stand \(o.stand) sprung \(now) fell \(fell), want \(m)"
                        break
                    }
                    mark = marks.next()
                } else if !now.isEmpty || fell {
                    problem = "run \(n) (level \(L.index + 1)) step \(i): sprung \(now) fell \(fell) where the website had nothing"
                    break
                }
                if fell { break }
            }
            if let problem { XCTFail(problem) } else if mark != nil { XCTFail("run \(n): marks left over") }
        }
        XCTAssertGreaterThan(compared, 5000)
        XCTAssertGreaterThan(sprung, 300)
    }

    /// whole climbs as the host keeps them
    func testTheRulesAreTheWebsites() throws {
        let fx = try fixtures()
        let games = fx["games"] as! [Doc]
        XCTAssertEqual(games.count, 4)
        for (n, g) in games.enumerated() {
            let o = g.map("opts")
            let rules = TrustFall(plus: o.bool("plus"), from: o.int("from")!, demo: o.bool("demo"))
            let ops = g["ops"] as! [Doc]
            var s = rules.initial(seeded(1), now: ops[0].num("t")!, levels: 1)
            XCTAssertEqual(json(s.doc), json(ops[0]["s"]!), "game \(n) init")
            for (i, op) in ops.enumerated().dropFirst() {
                let t = op.num("t")!
                let seat = op.str("seat").flatMap(Side.init)
                switch op.str("op") {
                case "act":
                    let a = TrustFall.Act(op.map("a"))!
                    s = rules.act(s, seat!, a, now: t) ?? s
                case "tick":
                    s = rules.tick(s, now: t) ?? s
                case "bot":
                    let b = rules.bot(s, seat!, now: t)
                    XCTAssertEqual(json(b?.doc ?? NSNull()), json(op["a"] ?? NSNull()), "game \(n) op \(i): the pretend partner's move")
                    if let b { s = rules.act(s, seat!, b, now: t) ?? s }
                default:
                    XCTFail("op \(op)")
                }
                if json(s.doc) != json(op["s"]!) {
                    XCTFail("game \(n) op \(i) (\(op.str("op") ?? "")): \(json(s.doc)) want \(json(op["s"]!))")
                    break
                }
                // the state reads back as itself
                XCTAssertEqual(TrustFall.State(s.doc), s, "game \(n) op \(i) round trip")
            }
            let want = g["result"].flatMap { $0 is NSNull ? nil : $0 }
            XCTAssertEqual(json(rules.result(s)?.doc ?? NSNull()), json(want ?? NSNull()), "game \(n) result")
        }
    }
}
