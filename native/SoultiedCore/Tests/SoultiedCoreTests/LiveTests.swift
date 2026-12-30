import XCTest
@testable import SoultiedCore

/// The live games: their rules against the website's (scripts/native-fixtures.ts runs whole games the way the
/// host does and writes down every step), and two phones playing each other over the channel.
final class LiveRulesTests: XCTestCase {
    func json(_ v: Any) -> String {
        let d = try! JSONSerialization.data(withJSONObject: ["v": v], options: [.sortedKeys, .fragmentsAllowed])
        return String(decoding: d, as: UTF8.self)
    }

    /// plays a game the way the fixtures did, step for step, and says where it first went differently
    func replay<R: LiveRules>(_ make: (@escaping Random) -> R, _ g: Doc) -> String? {
        let seed = g.int("seed")!, start = g.num("start")!
        let steps = g["steps"] as! [Doc]
        let rules = make(seeded(seed ^ 0x5bd1e995))
        var i = 0
        func check(_ t: Double, _ op: String, _ seat: Side?, _ a: Doc?, _ changed: Bool?, _ s: R.S) -> String? {
            guard i < steps.count else { return "an extra \(op) at \(t)" }
            let w = steps[i]
            i += 1
            if w.num("t") != t || w.str("op") != op || w.str("seat") != seat?.rawValue { return "step \(i - 1): \(op) \(seat?.rawValue ?? "") at \(t), want \(w.str("op") ?? "") \(w.str("seat") ?? "") at \(w.num("t") ?? 0)" }
            if let a, json(a) != json(w["a"]!) { return "step \(i - 1): move \(json(a)) want \(json(w["a"]!))" }
            if let changed, (w["changed"] as? Bool) != changed { return "step \(i - 1): changed \(changed)" }
            if json(s.doc) != json(w["s"]!) { return "step \(i - 1) (\(op) at \(t)): \(json(s.doc)) want \(json(w["s"]!))" }
            return nil
        }
        var s = rules.initial(seeded(seed), now: start, rule: g.str("rule"))
        if let p = check(start, "init", nil, nil, nil, s) { return p }
        let begin = start + Play.countdownMs
        var res: LiveResult?
        var t = begin
        outer: while t < begin + 180_000 && res == nil {
            let el = t - begin
            if rules.hasTick && el.truncatingRemainder(dividingBy: rules.tickMs) == 0 {
                if let n = rules.tick(s, now: t) {
                    s = n
                    if let p = check(t, "tick", nil, nil, nil, s) { return p }
                }
                res = rules.result(s)
                if res != nil { break }
            }
            if el.truncatingRemainder(dividingBy: rules.botMs) == 0 {
                for seat in [Side.a, .b] {
                    guard let a = rules.bot(s, seat, now: t) else { continue }
                    let n = rules.act(s, seat, a, now: t)
                    if let p = check(t, "act", seat, a.doc, n != nil, n ?? s) { return p }
                    if let n { s = n }
                    res = rules.result(s)
                    if res != nil { break outer }
                }
            }
            t += 5
        }
        if i != steps.count { return "stopped after \(i) of \(steps.count) steps" }
        let want = g["result"].flatMap { $0 is NSNull ? nil : $0 }
        if json(res?.doc ?? NSNull()) != json(want ?? NSNull()) { return "result \(json(res?.doc ?? NSNull())) want \(json(want ?? NSNull()))" }
        return nil
    }

    func testRulesMatchTheWebsite() throws {
        guard let games = LettersTests.fx?["live"] as? [Doc] else { throw XCTSkip("no fixtures (set SOULTIED_FIXTURES)") }
        XCTAssertGreaterThanOrEqual(games.count, 24)
        var kinds = Set<String>()
        for g in games {
            let kind = g.str("kind")!
            kinds.insert(kind)
            let problem: String?
            switch kind {
            case "tug": problem = replay({ Tug(rng: $0) }, g)
            case "rps": problem = replay({ Rps(rng: $0) }, g)
            case "quickdraw": problem = replay({ QuickDraw(rng: $0) }, g)
            case "kitchen": problem = replay({ _ in Kitchen() }, g)
            default: problem = "unknown game \(kind)"
            }
            if let problem { XCTFail("\(kind) (seed \(g.int("seed") ?? 0)): \(problem)") }
        }
        XCTAssertEqual(kinds, ["tug", "rps", "quickdraw", "kitchen"])
    }

    /// Kitchen Rush's shifts are the website's: the same menus and stars, opened the same way, paying the same
    func testKitchenShifts() throws {
        guard let fx = LettersTests.fx?["kitchen"] as? Doc else { throw XCTSkip("no fixtures (set SOULTIED_FIXTURES)") }
        let want = fx.list("shifts").compactMap { $0 as? [Any] }
        XCTAssertEqual(want.count, Kitchen.shifts.count)
        for (x, w) in zip(Kitchen.shifts, want) {
            XCTAssertEqual(x.name, w[0] as? String)
            XCTAssertEqual(x.menu.map(\.rawValue), w[1] as? [String])
            XCTAssertEqual([x.gap.0, x.gap.1], (w[2] as! [Any]).map { Values.num($0)! })
            XCTAssertEqual(x.patience, Values.num(w[3]))
            XCTAssertEqual(x.stars.map(Double.init), (w[4] as! [Any]).map { Values.num($0)! })
        }
        for case let p as [Any] in fx.list("opens") { XCTAssertEqual(Kitchen.newest(BestsDoc(["shifts": p[0]]).shifts), Int(Values.num(p[1])!)) }
        for case let p as [Any] in fx.list("pays") {
            let n = p.map { Values.num($0)! }
            XCTAssertEqual(Kitchen.pay(Kitchen.Order(id: 1, dish: .stew, at: 0, until: 45_000), streak: Int(n[0]), now: n[1]), Int(n[2]))
        }
    }

    /// a pot left on catches fire; nobody cooks till it's out, and either of you can put it out
    func testKitchenFire() {
        let k = Kitchen(from: { 3 })
        var s = k.initial(seeded(7), now: 0)
        XCTAssertEqual(s.shift, 3)
        let t = s.startAt + 100
        s.pot = [.potato]
        s.pass = [.onion]
        s.streak = 4
        s = k.act(s, s.cook, .cook, now: t)!
        // stirring only ever brings it forward to done, never past it
        for _ in 0..<40 { s = k.act(s, s.cook, .stir, now: t + 10) ?? s }
        XCTAssertEqual(Kitchen.potState(s, now: t + 10), .done)
        s = k.tick(s, now: t + 10 + Kitchen.burnMs)!
        XCTAssertEqual(s.fire, Kitchen.fireTaps)
        XCTAssertEqual(s.streak, 0)
        XCTAssertEqual(s.burnt, 1)
        XCTAssertNil(k.act(s, s.cook, .add(0), now: t + 20))
        XCTAssertEqual(k.bot(s, s.chop, now: t + 20), .douse)
        for i in 0..<Kitchen.fireTaps { s = k.act(s, i % 2 == 0 ? .a : .b, .douse, now: t + 30)! }
        XCTAssertEqual(s.fire, 0)
        XCTAssertEqual(s.news?.kind, "out")
        XCTAssertNil(k.act(s, .a, .douse, now: t + 40))
        XCTAssertNotNil(k.act(s, s.cook, .add(0), now: t + 40))
    }

    func testRulesBits() {
        // tug: a lead of 28 pulls the ribbon all the way over
        let tug = Tug()
        var s = tug.initial(seeded(1), now: 0)
        s = tug.act(s, .b, Tug.Act(taps: 28), now: 4000)!
        XCTAssertEqual(s.winner, "b")
        XCTAssertEqual(tug.result(s)?.line, "pulled the ribbon all the way over")
        XCTAssertNil(tug.act(s, .a, Tug.Act(taps: 5), now: 4100), "it's over")
        // never more than 40 taps at once
        var t = tug.initial(seeded(1), now: 0)
        t = tug.act(t, .a, Tug.Act(taps: 500), now: 3500)!
        XCTAssertEqual(t.taps[.a], 40)

        // paper, scissors, stone: no pick loses the round
        let rps = Rps()
        var r = rps.initial(seeded(1), now: 0)
        r = rps.act(r, .a, Rps.Act(round: 1, hand: .paper), now: 3500)!
        XCTAssertNil(rps.act(r, .a, Rps.Act(round: 1, hand: .stone), now: 3600), "one pick a round")
        r = rps.tick(r, now: 8000)!
        XCTAssertEqual(r.phase, "show")
        XCTAssertEqual(r.score[.a], 1)
        XCTAssertEqual(r.last?.winner, .a)

        // quick draw: a tap in the dark loses the round straight away
        let q = QuickDraw(rng: { 0.5 })
        var d = q.initial(seeded(1), now: 0)
        XCTAssertEqual(d.litAt, 3000 + 1400 + 1400)
        d = q.act(d, .b, QuickDraw.Act(.early, round: 1), now: 4000)!
        XCTAssertEqual(d.phase, "show")
        XCTAssertEqual(d.score[.a], 1)
        XCTAssertEqual(QuickDraw.Act(["ms": 33.6, "round": 2])?.tap, .ms(34))
    }

    func testKitchenBurnsAndMisses() throws {
        let k = Kitchen()
        var s = k.initial({ 0.25 }, now: 0)
        XCTAssertEqual(s.chop, .a)
        XCTAssertEqual(s.orders.count, 2)
        XCTAssertTrue(s.orders.allSatisfy { $0.dish == .tomatoSoup || $0.dish == .mushroomSoup }, "easy ones first")
        XCTAssertNil(k.act(s, .b, .take(.onion), now: 3500), "the cook doesn't chop")
        s = try XCTUnwrap(k.act(s, .a, .take(.onion), now: 3500))
        for _ in 0..<Kitchen.chops { s = try XCTUnwrap(k.act(s, .a, .chop, now: 3600)) }
        XCTAssertEqual(s.pass, [.onion])
        XCTAssertNil(s.board)
        s = try XCTUnwrap(k.act(s, .b, .add(0), now: 3700))
        s = try XCTUnwrap(k.act(s, .b, .cook, now: 3800))
        XCTAssertNil(k.act(s, .b, .serve, now: 4000), "not cooked yet")
        XCTAssertEqual(Kitchen.potState(s, now: 3800 + Kitchen.cookMs), .done)
        // left on the stove
        s = try XCTUnwrap(k.tick(s, now: 3800 + Kitchen.cookMs + Kitchen.burnMs))
        XCTAssertEqual(s.burnt, 1)
        XCTAssertEqual(s.news?.kind, "burnt")
        XCTAssertTrue(s.pot.isEmpty)
        // nobody served them
        s = try XCTUnwrap(k.tick(s, now: 3000 + Kitchen.shift(1).patience))
        XCTAssertEqual(s.missed, 2)
        XCTAssertEqual(s.news?.kind, "missed")
        s = try XCTUnwrap(k.tick(s, now: s.endsAt))
        XCTAssertTrue(s.over)
        XCTAssertEqual(k.result(s)?.line, "served 0 orders together and made 0 coins")
        XCTAssertEqual(Kitchen.Act(["t": "add", "i": 1.5]), nil, "a whole number")
    }

    func testInvitationAndResult() throws {
        var m = Play.newLive(.rps, starter: .b, wins: [.a: 4])
        XCTAssertEqual(m.status, .setup)
        XCTAssertTrue(Play.needsMe(m, .a))
        XCTAssertFalse(Play.needsMe(m, .b))
        XCTAssertNil(Play.liveJoin(m, .b), "already in")
        m = try XCTUnwrap(Play.liveJoin(m, .a))
        XCTAssertEqual(m.status, .playing)
        XCTAssertEqual(m.state.str("phase"), "live")
        XCTAssertEqual(m.last, "joined")
        let r = LiveResult(winner: "a", line: "won Paper, Scissors, Stone 3–1", score: [.a: 3, .b: 1])
        let done = try XCTUnwrap(Play.liveFinish(m, r))
        XCTAssertEqual(Play.liveResult(Match(done.doc)), r)
        XCTAssertNil(Play.liveFinish(done, r))
        XCTAssertEqual(Play.endLine(done, name: { $0 == .a ? "Aanya" : "Rohan" }), "Aanya won at Paper, Scissors, Stone.")
        let stopped = try XCTUnwrap(Play.liveCancel(m))
        XCTAssertNil(Play.liveResult(stopped))
        XCTAssertEqual(Play.endLine(stopped, name: { _ in "" }), "")
        // the demo partner says yes
        XCTAssertEqual(Play.botAct(Play.newLive(.tug, starter: .a), .b)?.status, .playing)
    }

}

/// Two phones playing each other over the channel (and the demo room's partner).
@MainActor
final class LiveSessionTests: XCTestCase {
    func settle() async {
        for _ in 0..<4 { try? await Task.sleep(nanoseconds: 20_000_000) }
    }

    /// two phones on one place, with a clock the test moves along
    func twoPhones() async -> (PlaceModel, PlaceModel, () -> Double, (Double) -> Void) {
        let db = Demo.backend()
        db.synchronous = true
        let pa = PlaceModel(db: db, sid: Demo.sid, me: Demo.me)
        let pb = PlaceModel(db: db, sid: Demo.sid, me: Demo.them)
        pa.start()
        pb.start()
        await settle()
        final class Clock { var t: Double = 1_790_000_000_000 }
        let c = Clock()
        return (pa, pb, { c.t }, { c.t += $0 })
    }

    func testTwoPhonesPlayTugOfWar() async throws {
        let (pa, pb, now, wait) = await twoPhones()
        XCTAssertEqual(pa.mySeat, .a)
        XCTAssertEqual(pb.mySeat, .b)
        let sa = LiveSession(kind: .tug, rules: Tug(), place: pa, clock: now)
        let sb = LiveSession(kind: .tug, rules: Tug(), place: pb, clock: now)

        // Rohan invites, so his phone keeps the game this time
        sb.invite()
        await settle()
        sa.sync()
        sb.sync()
        XCTAssertEqual(sb.stage(), .inviting)
        XCTAssertEqual(sa.stage(), .invited)
        XCTAssertTrue(sb.host)
        XCTAssertFalse(sa.host)
        sa.join()
        await settle()
        sa.sync()
        sb.sync()
        XCTAssertEqual(pa.games[.tug]?.status, .playing)
        for _ in 0..<2 {
            sb.pulse()
            sa.pulse()
        }
        XCTAssertTrue(sa.partnerHere)
        XCTAssertTrue(sb.partnerHere)
        XCTAssertEqual(sa.mode, .local)
        XCTAssertEqual(sb.stage(), .count)
        XCTAssertEqual(sa.stage(), .count, "the guest has the game too")

        // tapping before the countdown's over does nothing
        sa.act(Tug.Act(taps: 1), fast: true)
        XCTAssertEqual(sb.state?.taps[.a], 0)
        wait(3000)
        sa.pulse()
        sb.pulse()
        XCTAssertEqual(sa.stage(), .play)

        // Aanya taps faster
        var na = 0, nb = 0
        for i in 0..<400 where sb.end == nil {
            wait(50)
            if i % 2 == 0 {
                na += 1
                sa.act(Tug.Act(taps: na), fast: true)
            }
            if i % 3 == 0 {
                nb += 1
                sb.act(Tug.Act(taps: nb))
            }
            sa.pulse()
            sb.pulse()
        }
        let end = try XCTUnwrap(sb.end)
        XCTAssertEqual(end.winner, "a")
        sa.pulse()
        sb.pulse()
        await settle()
        sa.sync()
        XCTAssertEqual(sa.result?.winner, "a")
        XCTAssertEqual(sa.stage(), .over)
        XCTAssertEqual(pa.games[.tug]?.status, .over)
        XCTAssertEqual(pa.games[.tug]?.wins[.a], 1)
        XCTAssertTrue(pa.activities.contains { $0.description == "Aanya won at Tug of War." })
        sa.close()
        sb.close()
    }

    /// Guess Which used to vanish 15 minutes in, and 37 seconds after either of you popped out to a call
    func testALongThinkIsFine() async throws {
        let (pa, pb, _, _) = await twoPhones()
        final class Clock { var t: Double = Values.nowMs() }
        let c = Clock(), now = { c.t }
        let sa = LiveSession(kind: .guesswho, rules: GuessWhich(), place: pa, clock: now)
        let sb = LiveSession(kind: .guesswho, rules: GuessWhich(), place: pb, clock: now)
        sa.invite()
        await settle()
        sb.sync()
        sb.join()
        await settle()
        for _ in 0..<3 {
            sa.pulse()
            sb.pulse()
        }
        c.t += 4000
        sa.act(.pick(3))
        sb.act(.pick(5))
        XCTAssertEqual(sb.state?.phase, "ask")
        // forty minutes of thinking, both still there
        for i in 0..<2400 {
            c.t += 1000
            sa.pulse()
            sb.pulse()
            XCTAssertTrue(sa.partnerHere && sb.partnerHere, "both still there after \(i) seconds")
            if !sa.partnerHere || !sb.partnerHere { break }
        }
        await settle()
        sa.sync()
        sb.sync()
        XCTAssertEqual(sa.stage(), .play)
        XCTAssertEqual(sb.stage(), .play)
        XCTAssertEqual(sb.state?.secret[.b], 5)
        // he's on a call for five minutes, with the app behind it
        for _ in 0..<300 {
            c.t += 1000
            sa.pulse()
        }
        XCTAssertFalse(sa.partnerHere)
        XCTAssertEqual(sa.stage(), .play, "it waits")
        for _ in 0..<3 {
            c.t += 1100
            sb.pulse()
            sa.pulse()
        }
        XCTAssertTrue(sa.partnerHere)
        let who = try XCTUnwrap(sa.state?.turn)
        (who == .a ? sa : sb).act(.ask("Glasses?"))
        XCTAssertEqual(sb.state?.phase, "answer")
        XCTAssertEqual(sa.state?.phase, "answer")
        sa.close()
        sb.close()
    }

    func testTwoPhonesPlayQuickDrawAndOneWalksAway() async throws {
        let (pa, pb, now, wait) = await twoPhones()
        let sa = LiveSession(kind: .quickdraw, rules: QuickDraw(), place: pa, clock: now)
        let sb = LiveSession(kind: .quickdraw, rules: QuickDraw(), place: pb, clock: now)
        sa.invite()
        await settle()
        sb.sync()
        sb.join()
        await settle()
        for _ in 0..<3 {
            sa.pulse()
            sb.pulse()
        }
        XCTAssertEqual(sb.stage(), .count)
        // a round: the lantern lights; Rohan is quicker
        let lit = try XCTUnwrap(sb.state?.litAt)
        wait(sb.local(lit) - now() + 10)
        sb.act(QuickDraw.Act(.ms(210), round: 1))
        sa.act(QuickDraw.Act(.ms(340), round: 1))
        sa.pulse()
        sb.pulse()
        XCTAssertEqual(sb.state?.phase, "show")
        XCTAssertEqual(sb.state?.score[.b], 1)
        XCTAssertEqual(sa.state?.last?.taps[.a], .ms(340))

        // Rohan's phone goes quiet: the game stops after a while
        sb.close()
        await settle()
        for _ in 0..<80 {
            wait(1000)
            sa.pulse()
        }
        await settle()
        sa.sync()
        XCTAssertEqual(pa.games[.quickdraw]?.status, .over)
        XCTAssertEqual(pa.games[.quickdraw]?.last, "stopped the game")
        XCTAssertNil(sa.result)
        XCTAssertEqual(sa.stage(), .over)
        sa.close()
    }

    func testDemoPartnerPlaysPaperScissorsStone() async throws {
        let db = Demo.backend()
        db.synchronous = true
        let p = PlaceModel(db: db, sid: Demo.sid, me: Demo.me, demo: true)
        p.start()
        await settle()
        final class Clock { var t: Double = 1_790_000_000_000 }
        let c = Clock()
        let s = LiveSession(kind: .rps, rules: Rps(), place: p, clock: { c.t })
        s.invite()
        await settle()
        // (the demo partner joins after a moment; here, straight away)
        p.saveGame(try XCTUnwrap(Play.liveJoin(try XCTUnwrap(p.games[.rps]), .b)))
        await settle()
        s.pulse()
        XCTAssertTrue(s.host)
        XCTAssertEqual(s.stage(), .count)
        for _ in 0..<2000 where s.end == nil {
            c.t += 50
            if let st = s.state, st.phase == "pick", st.picks[.a] == nil { s.act(Rps.Act(round: st.round, hand: .stone)) }
            s.pulse()
        }
        XCTAssertNotNil(s.end)
        await settle()
        XCTAssertEqual(p.games[.rps]?.status, .over)
        s.close()
    }
}
