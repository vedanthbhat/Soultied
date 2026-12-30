import XCTest
@testable import SoultiedCore

/// Tied and the little platformer under it: the floors, a climber's every step, the water, the crumbling ledges, the
/// critters and the host's rules, against src/games/tied.ts and platform.ts (scripts/native-fixtures.ts writes them
/// down).
final class TiedTests: XCTestCase {
    func fixtures() throws -> Doc {
        guard let d = LettersTests.fx?["tied"] as? Doc else { throw XCTSkip("no fixtures (set SOULTIED_FIXTURES)") }
        return d
    }

    func json(_ v: Any) -> String {
        let d = try! JSONSerialization.data(withJSONObject: ["v": v], options: [.sortedKeys, .fragmentsAllowed])
        return String(decoding: d, as: UTF8.self)
    }

    func ints(_ raw: Any?) -> [Int] { ((raw as? [Any]) ?? []).map { ($0 as! NSNumber).intValue } }

    func testTheFloorsAreTheWebsites() throws {
        let fx = try fixtures()
        XCTAssertEqual((fx.num("step") ?? 0), Tied.step, accuracy: 1e-15)
        let floors = fx["floors"] as! [Doc]
        XCTAssertEqual(floors.count, Tied.count(1))
        for (i, w) in floors.enumerated() {
            let f = Tied.floor(i, levels: 1)
            XCTAssertEqual(Tied.floorDefs[i].rows, w["rows"] as? [String], "floor \(i + 1) rows")
            XCTAssertEqual(f.name, w.str("name"))
            let sp = w.map("spawn")
            for s in Side.allCases {
                XCTAssertEqual(f.level.spawn[s]?.x, sp.map(s.rawValue).num("x"), "floor \(i + 1) spawn \(s)")
                XCTAssertEqual(f.level.spawn[s]?.y, sp.map(s.rawValue).num("y"), "floor \(i + 1) spawn \(s)")
            }
            let d = w.map("door")
            XCTAssertEqual([f.door.x0, f.door.y0, f.door.x1, f.door.y1], [d.num("x0")!, d.num("y0")!, d.num("x1")!, d.num("y1")!], "floor \(i + 1) door")
            let L = f.level
            XCTAssertEqual(L.cols, w.int("cols"), "floor \(i + 1) cols")
            func pairs(_ k: String) -> [[Int]] { (w[k] as! [[Any]]).map { $0.map { ($0 as! NSNumber).intValue } } }
            XCTAssertEqual(L.plates.map { [$0.c, $0.r] }, pairs("plates"), "floor \(i + 1) plates")
            XCTAssertEqual(L.gates.map { [$0.c, $0.r] }, pairs("gates"), "floor \(i + 1) gates")
            XCTAssertEqual(L.stars.map { [$0.c, $0.r, $0.block] }, pairs("stars"), "floor \(i + 1) stars")
            XCTAssertEqual(L.coins.map { [$0.c, $0.r, $0.block] }, pairs("coins"), "floor \(i + 1) coins")
            let critters = w["critters"] as! [Doc]
            XCTAssertEqual(L.critters.count, critters.count, "floor \(i + 1) critters")
            for (k, wk) in zip(L.critters, critters) {
                let mine = [Double(k.c), Double(k.r), k.x0, k.x1, k.y, k.period, k.phase]
                for (a, b) in zip(mine, ["c", "r", "x0", "x1", "y", "period", "phase"].map { wk.num($0)! }) {
                    XCTAssertEqual(a, b, accuracy: 1e-12, "floor \(i + 1) critter")
                }
            }
            let tide = w.map("tide")
            XCTAssertEqual(f.tide.wait, tide.num("wait"), "floor \(i + 1) tide")
            XCTAssertEqual(f.tide.speed, tide.num("speed"), "floor \(i + 1) tide")
            let movers = w["movers"] as! [Doc]
            XCTAssertEqual(L.movers.count, movers.count, "floor \(i + 1) movers")
            for (m, wm) in zip(L.movers, movers) {
                XCTAssertEqual([m.x, m.y, m.w, m.dx, m.dy, m.period, m.phase],
                               ["x", "y", "w", "dx", "dy", "period", "phase"].map { wm.num($0)! }, "floor \(i + 1) mover")
            }
        }
    }

    /// the water, and the crumbling ledges going and coming back
    func testTheWaterAndTheCrumbles() throws {
        let fx = try fixtures()
        let tides = fx["tides"] as! [[Any]]
        for (i, row) in tides.enumerated() {
            for (t, want) in zip([0, 2, 4.5, 9, 30], row) {
                XCTAssertEqual(Tied.tideAt(Tied.floor(i, levels: 1), t), (want as! NSNumber).doubleValue, accuracy: 1e-9, "floor \(i + 1) water at \(t)")
            }
        }
        let touched: [Int: Double] = [41: 0, 57: 0.3, 100: 1]
        for c in fx["crumbles"] as! [Doc] {
            XCTAssertEqual(Platform.crumbled(touched, c.num("t")!).sorted(), ints(c["gone"]), "crumbled at \(c.num("t")!)")
        }
        // the critters' walks
        let walks = fx["critters"] as! [[[Doc]]]
        for (i, floor) in walks.enumerated() {
            for (k, samples) in floor.enumerated() {
                let critter = Tied.floor(i, levels: 1).level.critters[k]
                for (t, want) in zip([0, 1.3, 2.7, 5, 11.1, 40.25], samples) {
                    let p = Platform.critterAt(critter, t)
                    XCTAssertEqual(p.x, want.num("x")!, accuracy: 1e-9, "floor \(i + 1) critter \(k) at \(t)")
                    XCTAssertEqual(p.y, want.num("y")!, "floor \(i + 1) critter \(k) at \(t)")
                    XCTAssertEqual(p.dir, want.num("dir")!, "floor \(i + 1) critter \(k) at \(t)")
                }
            }
        }
    }

    func climber(_ raw: Any?) -> Tied.Climber {
        let d = raw as! Doc
        return Tied.Climber(x: d.num("x")!, y: d.num("y")!, vx: d.num("vx")!, vy: d.num("vy")!, g: d.bool("g"), f: d.num("f")!,
                            coy: d.num("coy")!, buf: d.num("buf")!, reel: d.num("reel")!, on: d.int("on") ?? -1, rx: d.num("rx") ?? 0)
    }

    /// a climber runs and jumps through a floor, step by step, exactly as on the website
    func testEveryStepIsTheWebsites() throws {
        let fx = try fixtures()
        let runs = fx["runs"] as! [Doc]
        XCTAssertGreaterThan(runs.count, 40)
        var compared = 0
        for (n, run) in runs.enumerated() {
            let f = Tied.floor(run.int("floor")!, levels: 1)
            let seat = Side(rawValue: run.str("seat")!)!
            let base: Tied.Other? = (run["other"] as? Doc).map { Tied.Other(x: $0.num("x")!, y: $0.num("y")!, g: $0.bool("g")) }
            let otherVx = run.num("otherVx") ?? 0
            let start = climber(run["start"])
            var c = start
            var stomped = Set<Int>()
            let t0 = run.num("t0") ?? 0
            let gone = Set(ints(run["gone"]))
            let inputs = Array(run.str("inputs")!)
            var marks = (run["marks"] as! [Doc]).makeIterator()
            var mark = marks.next()
            var problem: String?
            for (i, ch) in inputs.enumerated() {
                let dir = ch == "l" || ch == "L" ? -1 : ch == "r" || ch == "R" ? 1 : 0
                let jump = ch == "L" || ch == "R" || ch == "J"
                let other = base.map { Tied.Other(x: $0.x + otherVx * Double(i) * Tied.step, y: $0.y, g: $0.g) }
                let open = Platform.gatesOpen(f.level, Tied.Other(x: c.x, y: c.y, g: c.g), other)
                let o = Tied.stepClimber(f, c, Tied.Input(dir: dir, jump: jump), other, open: open, env: Tied.env(f, t0 + Double(i + 1) * Tied.step, gone: gone, stomped: stomped))
                c = o.c
                if o.stomp >= 0 { stomped.insert(o.stomp) }
                if let m = mark, m.int("i") == i {
                    compared += 1
                    let w = climber(m["c"])
                    let close = [c.x - w.x, c.y - w.y, c.vx - w.vx, c.vy - w.vy, c.coy - w.coy, c.buf - w.buf, c.reel - w.reel, c.f - w.f, c.rx - w.rx].allSatisfy { abs($0) < 1e-9 }
                    if !close || c.g != w.g || c.on != w.on || o.hurt != m.bool("hurt") || o.under != m.bool("under") || o.door != m.bool("door")
                        || o.star != m.int("star") || o.coin != m.int("coin") || o.bump != m.int("bump") || o.stomp != m.int("stomp") || o.head != m.bool("head")
                        || o.stand != ints(m["stand"]) || o.jumped != m.bool("jumped") || o.reeled != m.bool("reeled")
                        || o.landed != m.bool("landed") || o.sprang != m.bool("sprang") || open != m.bool("open") {
                        problem = "run \(n) (floor \(f.index + 1)) step \(i): \(c) hurt \(o.hurt) under \(o.under) door \(o.door) star \(o.star) coin \(o.coin) bump \(o.bump) stomp \(o.stomp) head \(o.head) stand \(o.stand) jumped \(o.jumped) landed \(o.landed) open \(open), want \(m)"
                        break
                    }
                    mark = marks.next()
                }
                if o.hurt {
                    // after a fall: start again where the run began, stop, or carry on (as the fixture says)
                    if run.str("onHurt") == "stop" { break }
                    if run.str("onHurt") == "restart" {
                        c = start
                        stomped = []
                    }
                }
            }
            if let problem { XCTFail(problem) } else if mark != nil { XCTFail("run \(n): marks left over") }
        }
        XCTAssertGreaterThan(compared, 5000)
    }

    /// whole climbs as the host keeps them
    func testTheRulesAreTheWebsites() throws {
        let fx = try fixtures()
        let games = fx["games"] as! [Doc]
        XCTAssertEqual(games.count, 4)
        for (n, g) in games.enumerated() {
            let o = g.map("opts")
            let rules = Tied(plus: o.bool("plus"), from: o.int("from") ?? 0, demo: o.bool("demo"))
            let ops = g["ops"] as! [Doc]
            var s = rules.initial({ 0.5 }, now: ops[0].num("t")!, levels: 1)
            XCTAssertEqual(json(s.doc), json(ops[0]["s"]!), "game \(n) init")
            for (i, op) in ops.enumerated().dropFirst() {
                let t = op.num("t")!
                let seat = op.str("seat").flatMap(Side.init)
                switch op.str("op") {
                case "act":
                    let a = Tied.Act(op.map("a"))!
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

    /// where the next climb starts
    func testNextFrom() {
        XCTAssertEqual(Tied.nextFrom(0, plus: false), 0)
        XCTAssertEqual(Tied.nextFrom(2, plus: false), 2)
        XCTAssertEqual(Tied.nextFrom(3, plus: false), 2)
        XCTAssertEqual(Tied.nextFrom(3, plus: true), 3)
        XCTAssertEqual(Tied.nextFrom(Tied.floorCount, plus: true), 0)
    }
}
