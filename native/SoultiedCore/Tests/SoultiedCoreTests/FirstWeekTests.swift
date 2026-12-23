import XCTest
@testable import SoultiedCore

/// a game's rules, counting what its bot does
struct Spy<R: LiveRules>: LiveRules {
    final class Count { var n = 0 }
    let r: R
    let moves = Count()
    init(_ r: R) { self.r = r }
    func initial(_ rng: @escaping Random, now: Double) -> R.S { r.initial(rng, now: now) }
    func initial(_ rng: @escaping Random, now: Double, rule: String?) -> R.S { r.initial(rng, now: now, rule: rule) }
    func act(_ s: R.S, _ seat: Side, _ a: R.A, now: Double) -> R.S? { r.act(s, seat, a, now: now) }
    func tick(_ s: R.S, now: Double) -> R.S? { r.tick(s, now: now) }
    var hasTick: Bool { r.hasTick }
    func result(_ s: R.S) -> LiveResult? { r.result(s) }
    func bot(_ s: R.S, _ seat: Side, now: Double) -> R.A? {
        let a = r.bot(s, seat, now: now)
        if a != nil { moves.n += 1 }
        return a
    }
    var botMs: Double { r.botMs }
    var tickMs: Double { r.tickMs }
    var continuous: Bool { r.continuous }
    func phase(_ s: R.S) -> String { r.phase(s) }
}

/// The first days of a place: practising before your person's here, the free week that waits for them, a letter left
/// for them, two people who each made a place, and the reminders.
@MainActor
final class FirstWeekTests: XCTestCase {
    let day = 24 * 60 * 60 * 1000.0

    func settle() async { for _ in 0..<6 { try? await Task.sleep(nanoseconds: 30_000_000) } }

    func alone(_ db: MemoryBackend, _ uid: String, _ name: String, for partner: String) async throws -> (AppModel, PlaceModel) {
        let auth = FakeAuth()
        let app = AppModel(auth: auth, cloud: { db })
        app.start()
        auth.be(AuthUser(uid: uid, name: name, email: nil))
        await settle()
        await app.createPlace(myName: name, look: Wardrobe.defaultA, placeName: "\(name)’s", partnerName: partner)
        await settle()
        return (app, try XCTUnwrap(app.place))
    }

    /* ---------- practising ---------- */

    /// plays a practice game with no person on the other end, on a clock that runs fast
    func practice<R: LiveRules>(_ p: PlaceModel, _ kind: GameKind, _ rules: R, seconds: Double, me: ((R.S, Double) -> R.A?)? = nil) -> LiveSession<R> {
        var t = Values.nowMs()
        let s = LiveSession(kind: kind, rules: rules, place: p, clock: { t })
        XCTAssertFalse(s.ready)
        s.practise()
        XCTAssertTrue(s.ready)
        let end = t + Play.countdownMs + seconds * 1000
        while t < end && s.end == nil {
            s.pulse()
            if let st = s.state, t > s.startAt, let a = me?(st, t) { s.act(a) }
            t += 25
        }
        return s
    }

    func testPractisingAlone() async throws {
        let db = MemoryBackend()
        let (_, p) = try await alone(db, "ua", "Aanya", for: "Rohan")
        XCTAssertFalse(p.partnerHere)
        XCTAssertNil(p.seatLook(.b))
        let tug = practice(p, .tug, Tug(), seconds: 40)
        // the bot pulls and you don't: it wins, and none of it reaches the place
        XCTAssertEqual(tug.end?.winner, "b")
        XCTAssertEqual(tug.stage(now: .greatestFiniteMagnitude), .over)
        await settle()
        XCTAssertNil(p.games[.tug])
        XCTAssertFalse(p.activities.contains { $0.type == ActivityType.playedGame.rawValue })
        XCTAssertNotNil(p.seatLook(.b), "someone stands in for them")
        XCTAssertEqual(p.practising, .tug)
        // again, then stop
        tug.practise()
        XCTAssertNil(tug.end)
        tug.stopPractising()
        XCTAssertNil(p.practising)
        XCTAssertEqual(tug.stage(), .idle)
        XCTAssertFalse(tug.ready)
    }

    /// every live game has a bot that plays: each one starts, and its bot does something
    func testEveryGameCanBePractised() async throws {
        let (_, p) = try await alone(MemoryBackend(), "ua", "Aanya", for: "Rohan")
        func check<R: LiveRules>(_ k: GameKind, _ r: R, youFirst: Bool = false) {
            let spy = Spy(r)
            let s = practice(p, k, spy, seconds: 12)
            XCTAssertNotNil(s.state, "\(k) starts")
            if !youFirst { XCTAssertGreaterThan(spy.moves.n, 0, "\(k)’s bot plays") }
            s.close()
            XCTAssertNil(p.practising)
        }
        check(.tug, Tug())
        check(.rps, Rps())
        check(.quickdraw, QuickDraw())
        check(.coasters, Coasters())
        // (these two wait for your first move)
        check(.kitchen, Kitchen(), youFirst: true)
        check(.copyme, CopyMe(), youFirst: true)
        check(.guesswho, GuessWhich())
        check(.trapswap, TrapSwap())
        check(.movein, MoveIn(plus: true))
        check(.snack, Snack(plus: true, start: 0))
        check(.halfway, Halfway(plus: true, start: 0))
    }

    /// Tied and Trust Fall's bot follows your path, so the trail's kept while practising (and only then)
    func testTheBotFollowsYouUp() async throws {
        let (_, p) = try await alone(MemoryBackend(), "ua", "Aanya", for: "Rohan")
        let rules = Tied(plus: true, demo: { p.isDemo || p.practising != nil }, from: { 0 })
        XCTAssertFalse(rules.demo)
        let s = practice(p, .tied, rules, seconds: 4) { st, t in
            .pos(Tied.Pos(x: 40 + (t.truncatingRemainder(dividingBy: 1000)) / 50, y: 16, vx: 1, vy: 0, g: true, f: 1, tries: st.tries))
        }
        XCTAssertTrue(rules.demo)
        XCTAssertFalse(s.state?.trail.isEmpty ?? true)
        XCTAssertNotNil(s.state?.at[.b])
        s.close()
        XCTAssertFalse(rules.demo)
    }

    /// your person joins the game you'd invited them to while you were warming up: the real one takes over
    func testWarmingUpMakesWay() async throws {
        let db = MemoryBackend()
        let (_, p) = try await alone(db, "ua", "Aanya", for: "Rohan")
        let authB = FakeAuth()
        let b = AppModel(auth: authB, cloud: { db })
        b.start()
        authB.be(AuthUser(uid: "ub", name: "Rohan", email: nil))
        await settle()
        let joined = await b.join(code: p.space!.inviteCode, myName: "Rohan", look: Wardrobe.defaultB)
        XCTAssertEqual(joined, .ok)
        await settle()
        let q = try XCTUnwrap(b.place)
        let mine = LiveSession(kind: .tug, rules: Tug(), place: p), theirs = LiveSession(kind: .tug, rules: Tug(), place: q)
        mine.invite()
        await settle()
        XCTAssertEqual(mine.stage(), .inviting)
        mine.practise()
        XCTAssertTrue(mine.practising)
        XCTAssertNotNil(mine.state)
        XCTAssertEqual(p.games[.tug]?.status, .setup, "the invitation’s still open")
        theirs.join()
        await settle()
        mine.pulse()
        XCTAssertFalse(mine.practising)
        XCTAssertEqual(mine.match?.id, p.games[.tug]?.id)
        XCTAssertEqual(mine.stage(), .waiting)
    }

    /* ---------- the free week ---------- */

    func testTheWeekWaitsForYourPerson() async throws {
        func place(_ made: Double) -> SpaceDoc { SpaceDoc(["id": "s", "creatorId": "a", "partnerId": "b", "members": ["a", "b"], "createdAt": Values.iso(Date(timeIntervalSince1970: made / 1000))])! }
        let now = Values.nowMs()
        let s = place(now - 6 * day)
        // they sat down today: a whole week from now
        XCTAssertEqual(s.freeWeekUntil(joinedMs: now)!, now + 7 * day, accuracy: 1)
        // couples from before this: as it was
        XCTAssertEqual(s.freeWeekUntil(joinedMs: nil), s.freeWeekUntil)
        // a clock that's wrong, either way
        XCTAssertEqual(s.freeWeekUntil(joinedMs: now + 400 * day), s.freeWeekUntil)
        XCTAssertEqual(s.freeWeekUntil(joinedMs: now - 90 * day), s.freeWeekUntil)
        XCTAssertNil(SpaceDoc(["id": "s"])!.freeWeekUntil(joinedMs: now))
    }

    func testJoiningStartsTheWeekAgain() async throws {
        let db = MemoryBackend()
        let (_, p) = try await alone(db, "ua", "Aanya", for: "Rohan")
        // the place was made nine days ago, and its first week ran out with nobody in the other seat
        try await db.merge("spaces/\(p.sid)", ["createdAt": Values.iso(Date(timeIntervalSinceNow: -9 * 86400))])
        await settle()
        XCTAssertFalse(p.onFreeWeek)
        let authB = FakeAuth()
        let b = AppModel(auth: authB, cloud: { db })
        b.start()
        authB.be(AuthUser(uid: "ub", name: "Rohan", email: nil))
        await settle()
        _ = await b.join(code: p.space!.inviteCode, myName: "Rohan", look: Wardrobe.defaultB)
        await settle()
        XCTAssertTrue(p.onFreeWeek)
        XCTAssertTrue(try XCTUnwrap(b.place).hasPlus)
        // a new name or look doesn't forget the day
        b.place?.setName("Ro")
        await settle()
        XCTAssertTrue(p.onFreeWeek)
    }

    /* ---------- a letter left for them ---------- */

    func testALetterLeftForThem() async throws {
        let db = MemoryBackend()
        let (_, p) = try await alone(db, "ua", "Aanya", for: "Rohan")
        let yesterday = Day.add(p.today, -1)
        try await db.merge("spaces/\(p.sid)", ["createdAt": Values.iso(Date(timeIntervalSinceNow: -2 * 86400))])
        await settle()
        func write(_ q: PlaceModel, _ key: String) async {
            for card in Cards.of(q.letter(.daily, key).cardIds) {
                var a = CardAnswer(pick: 0)
                if card.style == .open { a.text = "words" }
                if card.guess { a.guess = 0 }
                q.answer(.daily, key, card: card.id, a)
            }
            await settle()
            q.seal(.daily, key)
            await settle()
        }
        await write(p, yesterday)
        XCTAssertTrue(p.letter(.daily, yesterday).sealed("ua"))
        XCTAssertNil(p.waitingLetter)
        let authB = FakeAuth()
        let b = AppModel(auth: authB, cloud: { db })
        b.start()
        authB.be(AuthUser(uid: "ub", name: "Rohan", email: nil))
        await settle()
        _ = await b.join(code: p.space!.inviteCode, myName: "Rohan", look: Wardrobe.defaultB)
        await settle()
        let q = try XCTUnwrap(b.place)
        XCTAssertEqual(q.waitingLetter?.dateKey, yesterday)
        XCTAssertNil(p.waitingLetter)
        await write(q, yesterday)
        XCTAssertNil(q.waitingLetter)
        XCTAssertTrue(p.letter(.daily, yesterday).opened)
    }

    /* ---------- you each made a place ---------- */

    func testTwoPlacesBecomeOne() async throws {
        let db = MemoryBackend()
        let (_, p) = try await alone(db, "ua", "Aanya", for: "Rohan")
        let (b, own) = try await alone(db, "ub", "Rohan", for: "Aanya")
        XCTAssertNotEqual(own.sid, p.sid)
        let look = own.myLook
        // his own code gets him nowhere
        let mine = await b.joinInstead(code: own.space!.inviteCode)
        XCTAssertNotEqual(mine, .ok)
        let r = await b.joinInstead(code: "here: https://soultied.app/seat/?c=\(p.space!.inviteCode)")
        XCTAssertEqual(r, .ok)
        await settle()
        let q = try XCTUnwrap(b.place)
        XCTAssertEqual(q.sid, p.sid)
        XCTAssertEqual(q.myName, "Rohan")
        XCTAssertEqual(q.myLook, look)
        XCTAssertEqual(p.them, "ub")
        // and next time he opens the app, it's theirs that opens
        await b.findPlace()
        await settle()
        XCTAssertEqual(b.place?.sid, p.sid)
        // once there are two of you, an invite doesn't pull you out
        let again = await b.joinInstead(code: own.space!.inviteCode)
        XCTAssertNotEqual(again, .ok)
    }

    /* ---------- reminders ---------- */

    func testReminders() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        func on(_ d: Int, _ h: Int, _ m: Int = 0) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h, minute: m))! }
        typealias F = Reminders.Facts
        func plan(_ f: F, _ now: Date) -> [Reminder] { Reminders.plan(f, now: now, calendar: cal) }
        let noon = on(1, 12)
        // nobody else yet: nothing
        XCTAssertTrue(plan(F(partner: "Rohan", partnerHere: false, letterDone: false), noon).isEmpty)
        // a letter to answer: tonight, then less and less, then never
        let r = plan(F(partner: "Rohan", partnerHere: true, letterDone: false), noon)
        XCTAssertEqual(r.map(\.at), [on(1, 19, 30), on(2, 19, 30), on(3, 19, 30), on(5, 19, 30), on(8, 19, 30)])
        XCTAssertEqual(Set(r.map(\.title)).count, 5)
        XCTAssertTrue(r.allSatisfy { $0.id.hasPrefix(Reminders.prefix) && $0.open == "letters" })
        // answered, or too late tonight: from tomorrow
        XCTAssertEqual(plan(F(partner: "Rohan", partnerHere: true, letterDone: true), noon).first?.at, on(2, 19, 30))
        XCTAssertEqual(plan(F(partner: "Rohan", partnerHere: true, letterDone: false), on(1, 19, 10)).first?.at, on(2, 19, 30))
        XCTAssertEqual(plan(F(partner: "Rohan", partnerHere: true, letterDone: false, streak: 12), noon).first?.title, "Your 12-day fire")
        // the big day wins over the letter: a week before, the day before, and that morning
        let v = plan(F(partner: "Rohan", partnerHere: true, letterDone: true, visitDays: 8, visitWhat: "Goa"), noon)
        XCTAssertEqual(v.filter { $0.id.contains("visit") }.map(\.at), [on(2, 10), on(8, 10), on(9, 9)])
        XCTAssertEqual(Set(v.map { cal.startOfDay(for: $0.at) }).count, v.count, "one a day at most")
        XCTAssertTrue(plan(F(partner: "Rohan", partnerHere: true, letterDone: true, visitDays: 0), on(1, 11)).allSatisfy { !$0.id.contains("visit") })
        // the evening before the free week ends
        let w = plan(F(partner: "Rohan", partnerHere: true, letterDone: true, freeWeekUntil: on(6, 15).timeIntervalSince1970 * 1000), noon)
        XCTAssertEqual(w.first { $0.id.contains("week") }?.at, on(5, 18))
        XCTAssertEqual(w.filter { $0.at > on(5, 0) && $0.at < on(6, 0) }.count, 1)
    }
}
