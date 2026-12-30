import XCTest
@testable import SoultiedCore

/// Trap Swap: the courses, where traps can go, the closing edge, a runner's every step with your person's traps laid
/// over the course, the demo partner's climb and the host's rules, against src/games/trapSwap.ts and platform.ts
/// (scripts/native-fixtures.ts writes them down).
final class TrapSwapTests: XCTestCase {
    func fixtures() throws -> Doc {
        guard let d = LettersTests.fx?["trap"] as? Doc else { throw XCTSkip("no fixtures (set SOULTIED_FIXTURES)") }
        return d
    }

    func json(_ v: Any) -> String {
        let d = try! JSONSerialization.data(withJSONObject: ["v": v], options: [.sortedKeys, .fragmentsAllowed])
        return String(decoding: d, as: UTF8.self)
    }

    func ints(_ raw: Any?) -> [Int] { ((raw as? [Any]) ?? []).map { ($0 as! NSNumber).intValue } }

    func traps(_ raw: Any?) -> [TrapSwap.Trap] {
        ((raw as? [Doc]) ?? []).map { TrapSwap.Trap(key: $0.int("key")!, kind: TrapSwap.TrapKind(rawValue: $0.str("kind")!)!) }
    }

    func testTheCoursesAreTheWebsites() throws {
        let fx = try fixtures()
        XCTAssertEqual(fx.int("rounds"), TrapSwap.rounds)
        let courses = fx["courses"] as! [Doc]
        XCTAssertEqual(courses.count, TrapSwap.count(1))
        for (i, w) in courses.enumerated() {
            let L = TrapSwap.course(i, levels: 1)
            XCTAssertEqual(L.name, w.str("name"))
            XCTAssertEqual(L.cols, w.int("cols"), "course \(i + 1) cols")
            XCTAssertEqual(L.height, w.int("height"), "course \(i + 1) height")
            let sp = w.map("spawn")
            for s in Side.allCases {
                XCTAssertEqual(L.level.spawn[s]?.x, sp.map(s.rawValue).num("x"), "course \(i + 1) spawn \(s)")
                XCTAssertEqual(L.level.spawn[s]?.y, sp.map(s.rawValue).num("y"), "course \(i + 1) spawn \(s)")
            }
            let d = w.map("door")
            XCTAssertEqual([L.door.x0, L.door.y0, L.door.x1, L.door.y1], [d.num("x0")!, d.num("y0")!, d.num("x1")!, d.num("y1")!], "course \(i + 1) door")
            let coins = (w["coins"] as! [[Any]]).map { $0.map { ($0 as! NSNumber).intValue } }
            XCTAssertEqual(L.level.coins.map { [$0.c, $0.r, $0.block] }, coins, "course \(i + 1) coins")
            let critters = w["critters"] as! [Doc]
            XCTAssertEqual(L.level.critters.count, critters.count, "course \(i + 1) critters")
            for (k, wk) in zip(L.level.critters, critters) {
                for (a, b) in zip([Double(k.c), Double(k.r), k.x0, k.x1, k.y, k.period, k.phase], ["c", "r", "x0", "x1", "y", "period", "phase"].map { wk.num($0)! }) {
                    XCTAssertEqual(a, b, accuracy: 1e-12, "course \(i + 1) critter")
                }
            }
            let movers = w["movers"] as! [Doc]
            XCTAssertEqual(L.level.movers.count, movers.count, "course \(i + 1) movers")
            for (m, wm) in zip(L.level.movers, movers) {
                XCTAssertEqual([m.x, m.y, m.w, m.dx, m.dy, m.period, m.phase], ["x", "y", "w", "dx", "dy", "period", "phase"].map { wm.num($0)! }, "course \(i + 1) mover")
            }
            let cl = w.map("closing")
            XCTAssertEqual([L.closing.wait, L.closing.speed, L.closing.accel], [cl.num("wait")!, cl.num("speed")!, cl.num("accel")!], "course \(i + 1) closing")
            XCTAssertEqual(L.path, (w["path"] as! [Any]).map { ($0 as! NSNumber).doubleValue }, "course \(i + 1) path")
            XCTAssertEqual(L.botTraps, traps(w["botTraps"]), "course \(i + 1) the demo partner's traps")
            for (t, want) in zip([0, 2.5, 3, 5.25, 9, 14.5, 30], w["edges"] as! [Any]) {
                XCTAssertEqual(TrapSwap.edgeAt(L, t), (want as! NSNumber).doubleValue, accuracy: 1e-9, "course \(i + 1) edge at \(t)")
            }
            // where each kind of trap can go: with none set, and next to the demo partner's
            for (set, key) in [([TrapSwap.Trap](), "can"), (L.botTraps, "near")] {
                for (kind, bits) in zip(TrapSwap.TrapKind.allCases, w[key] as! [String]) {
                    var mine = ""
                    for k in 0..<(L.height * 64) { mine += TrapSwap.canTrap(L, kind, k, set) ? "1" : "0" }
                    XCTAssertEqual(mine, bits, "course \(i + 1): where \(kind) can go (\(key))")
                }
            }
        }
    }

    func runner(_ raw: Any?) -> TrapSwap.Runner {
        let d = raw as! Doc
        return TrapSwap.Runner(x: d.num("x")!, y: d.num("y")!, vx: d.num("vx")!, vy: d.num("vy")!, g: d.bool("g"), f: d.num("f")!,
                               coy: d.num("coy")!, buf: d.num("buf")!, reel: d.num("reel")!, on: d.int("on") ?? -1, rx: d.num("rx") ?? 0)
    }

    /// a runner races up a course, step by step, with your person's traps and the closing edge, exactly as on the website
    func testEveryStepIsTheWebsites() throws {
        let fx = try fixtures()
        let runs = fx["runs"] as! [Doc]
        XCTAssertGreaterThan(runs.count, 30)
        var compared = 0
        for (n, run) in runs.enumerated() {
            let L = TrapSwap.course(run.int("course")!, levels: 1)
            let theirs = traps(run["theirs"])
            let base: TrapSwap.Other? = (run["other"] as? Doc).map { TrapSwap.Other(x: $0.num("x")!, y: $0.num("y")!, g: $0.bool("g")) }
            let otherVx = run.num("otherVx") ?? 0
            var c = runner(run["start"])
            var stomped = Set<Int>()
            let t0 = run.num("t0") ?? 0
            let inputs = Array(run.str("inputs")!)
            var marks = (run["marks"] as! [Doc]).makeIterator()
            var mark = marks.next()
            var problem: String?
            for (i, ch) in inputs.enumerated() {
                let dir = ch == "l" || ch == "L" ? -1 : ch == "r" || ch == "R" ? 1 : 0
                let jump = ch == "L" || ch == "R" || ch == "J"
                let other = base.map { TrapSwap.Other(x: $0.x + otherVx * Double(i) * Platform.step, y: $0.y, g: $0.g) }
                let env = TrapSwap.env(L, t0 + Double(i + 1) * Platform.step, theirs: theirs, stomped: stomped)
                let o = TrapSwap.step(L, c, TrapSwap.Input(dir: dir, jump: jump), other, env: env)
                c = o.c
                if o.stomp >= 0 { stomped.insert(o.stomp) }
                if let m = mark, m.int("i") == i {
                    compared += 1
                    let w = runner(m["c"])
                    let close = [c.x - w.x, c.y - w.y, c.vx - w.vx, c.vy - w.vy, c.coy - w.coy, c.buf - w.buf, c.f - w.f, c.rx - w.rx].allSatisfy { abs($0) < 1e-9 }
                    if !close || c.g != w.g || c.on != w.on || o.hurt != m.bool("hurt") || o.under != m.bool("under") || o.door != m.bool("door")
                        || o.coin != m.int("coin") || o.bump != m.int("bump") || o.stomp != m.int("stomp") || o.head != m.bool("head")
                        || o.jumped != m.bool("jumped") || o.landed != m.bool("landed") || o.sprang != m.bool("sprang") {
                        problem = "run \(n) (course \(L.index + 1)) step \(i): \(c) hurt \(o.hurt) under \(o.under) door \(o.door) coin \(o.coin) bump \(o.bump) stomp \(o.stomp) head \(o.head) jumped \(o.jumped) landed \(o.landed), want \(m)"
                        break
                    }
                    mark = marks.next()
                }
                if o.hurt { break }
            }
            if let problem { XCTFail(problem) } else if mark != nil { XCTFail("run \(n): marks left over") }
        }
        XCTAssertGreaterThan(compared, 1500)
    }

    /// the demo partner up its path, stopping at your traps
    func testTheDemoPartnersClimb() throws {
        let fx = try fixtures()
        let bots = fx["bots"] as! [[Doc]]
        for (i, samples) in bots.enumerated() {
            let L = TrapSwap.course(i, levels: 1)
            for s in samples {
                let t = s.num("t")!
                for (key, theirs, sprung) in [("free", [TrapSwap.Trap](), [Int]()), ("trapped", L.botTraps, [L.botTraps.first?.key ?? -1])] {
                    let b = TrapSwap.botAt(L, theirs, sprung, t)
                    let w = s.map(key)
                    XCTAssertEqual(b.x, w.num("x")!, accuracy: 1e-9, "course \(i + 1) \(key) at \(t)")
                    XCTAssertEqual(b.y, w.num("y")!, accuracy: 1e-9, "course \(i + 1) \(key) at \(t)")
                    XCTAssertEqual(b.vx, w.num("vx")!, accuracy: 1e-9, "course \(i + 1) \(key) at \(t)")
                    XCTAssertEqual(b.g, w.bool("g"), "course \(i + 1) \(key) at \(t)")
                    XCTAssertEqual(b.hit, w.int("hit"), "course \(i + 1) \(key) at \(t)")
                    XCTAssertEqual(b.done, w.bool("done"), "course \(i + 1) \(key) at \(t)")
                }
            }
        }
    }

    /// whole games as the host keeps them
    func testTheRulesAreTheWebsites() throws {
        let fx = try fixtures()
        let games = fx["games"] as! [Doc]
        XCTAssertEqual(games.count, 2)
        let rules = TrapSwap()
        for (n, g) in games.enumerated() {
            let ops = g["ops"] as! [Doc]
            var s = rules.initial(seeded(g.int("seed")!), now: ops[0].num("t")!, levels: 1)
            XCTAssertEqual(json(s.doc), json(ops[0]["s"]!), "game \(n) init")
            for (i, op) in ops.enumerated().dropFirst() {
                let t = op.num("t")!
                let seat = op.str("seat").flatMap(Side.init)
                switch op.str("op") {
                case "act":
                    let a = TrapSwap.Act(op.map("a"))!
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
            }
            let want = g["result"].flatMap { $0 is NSNull ? nil : $0 }
            XCTAssertEqual(json(rules.result(s)?.doc ?? NSNull()), json(want ?? NSNull()), "game \(n) result")
        }
    }
}
