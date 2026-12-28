import XCTest
@testable import SoultiedCore

/// Meet Me Halfway's difficulty, checked with two pretend players who hop toward each other the careful way most of
/// the time (and now and then take a chance): every level can be done, the first in a few seconds and without a
/// splash, the last much longer with plenty of them. And the demo room's partner comes to you if you wait at home.
final class HalfwayTuningTests: XCTestCase {
    struct Human {
        var seat: Side
        var me: Halfway.Pos
        var look: Double
        var cadence: Double
        var lastHop = 0.0
        var waitSince = 0.0
        var hurtUntil = 0.0
        var falls = 0
    }

    func run(level lvl: Int, seed: Int) -> (met: Bool, secs: Double, falls: Int) {
        let rnd = seeded(seed * 77 + lvl)
        let r = Halfway(plus: true, start: lvl)
        var s = r.initial(rnd, now: 0)
        // (a random moment in the lanes' loop)
        let shift = rnd() * 20_000
        s.levelAt -= shift
        let L = Halfway.level(s.level)
        var hs = [Side.a, Side.b].map { seat -> Human in
            var p = Halfway.start(seat); p.tries = s.tries
            return Human(seat: seat, me: p, look: 0.45 + rnd() * 0.35, cadence: 250 + rnd() * 200)
        }
        var now = s.levelAt + shift
        let t0 = now
        while now < t0 + 180_000 {
            now += 40
            let t = (now - s.levelAt) / 1000
            for i in 0..<2 {
                var h = hs[i]
                defer { hs[i] = h }
                if now < h.hurtUntil { continue }
                let here = Halfway.check(L, col: h.me.col, row: h.me.row, t: t)
                h.me.col += here.carry * 0.04
                let off = h.me.col < -0.4 || h.me.col > Double(Halfway.cols) - 0.6
                if here.fate != .fine || off {
                    h.falls += 1
                    var b = Halfway.start(h.seat); b.tries = s.tries; b.falls = h.falls
                    h.me = b
                    h.hurtUntil = now + Halfway.hurtMs
                    h.waitSince = now + Halfway.hurtMs
                    if let n = r.act(s, h.seat, .pos(h.me), now: now) { s = n }
                    continue
                }
                if now - h.lastHop < h.cadence { continue }
                let them = Halfway.spot(s, h.seat.other)
                let impatient = now - h.waitSince > 3500
                let look = impatient ? 0.15 : h.look
                func safe(_ p: Halfway.Pos) -> Bool { Halfway.safe(L, col: p.col, row: p.row, t: t, look: look) }
                func land(_ p: Halfway.Pos) -> Halfway.Pos {
                    var q = p
                    if L.lanes[q.row].kind != .water { q.col = q.col.rounded() }
                    return q
                }
                var options: [Halfway.Pos] = []
                if them.row == h.me.row {
                    var p = h.me; p.col += them.col > h.me.col ? 1 : -1
                    if abs(them.col - h.me.col) >= 0.6 { options.append(land(p)) }
                } else {
                    var p = h.me; p.row += them.row > h.me.row ? 1 : -1
                    options.append(land(p))
                    // drifting toward an edge on a log: step back the other way
                    if L.lanes[h.me.row].kind == .water && (h.me.col < 1 || h.me.col > Double(Halfway.cols) - 2) {
                        var q = h.me; q.col += h.me.col < 1 ? 1 : -1
                        options.insert(q, at: 0)
                    }
                    if impatient {
                        for d in [-1.0, 1.0] { var q = h.me; q.col += d; options.append(land(q)) }
                    }
                }
                if let p = options.first(where: safe) {
                    h.me = p
                    h.lastHop = now
                    h.waitSince = now
                    if let n = r.act(s, h.seat, .pos(h.me), now: now) { s = n }
                } else if impatient && (seed * 31 + Int(now / 40)) % 30 == 0, let p = options.first, p.row >= 0, p.row < Halfway.rows, p.col >= 0, p.col <= Double(Halfway.cols - 1) {
                    // a risky hop, now and then, the way people do
                    h.me = p
                    h.lastHop = now
                    h.waitSince = now
                    if let n = r.act(s, h.seat, .pos(h.me), now: now) { s = n }
                }
            }
            if s.phase != "play" { return (true, (now - t0) / 1000, hs[0].falls + hs[1].falls) }
        }
        return (false, 180, hs[0].falls + hs[1].falls)
    }

    func testCurve() {
        var medians: [Double] = [], fallMedians: [Int] = []
        for lvl in 0..<Halfway.levelCount {
            var secs: [Double] = [], falls: [Int] = [], stuck = 0
            for seed in 0..<12 {
                let o = run(level: lvl, seed: seed)
                if !o.met { stuck += 1 }
                secs.append(o.secs)
                falls.append(o.falls)
            }
            secs.sort()
            falls.sort()
            medians.append(secs[6])
            fallMedians.append(falls[6])
            print(String(format: "Meet Me Halfway %d (%@): %.0fs, %d falls (median)", lvl + 1, Halfway.level(lvl).name, secs[6], falls[6]))
            XCTAssertLessThanOrEqual(stuck, 1, "level \(lvl + 1) can be done")
        }
        XCTAssertEqual(fallMedians[0], 0, "the first level is gentle")
        XCTAssertGreaterThan(medians[7], medians[0] * 3, "the last level takes a lot longer")
        XCTAssertGreaterThan(fallMedians[7], fallMedians[1] + 3, "and costs a few splashes")
    }

    /// waiting at home while the demo partner comes to you: it gets there (it isn’t up to the eighth level’s river)
    func testWaitAtHome() {
        for lvl in 0..<Halfway.levelCount where lvl != Halfway.oldLevels - 1 {
            let r = Halfway(plus: true, start: lvl)
            var s = r.initial(seeded(1), now: 0)
            var now = s.levelAt
            while now < s.levelAt + 120_000, s.phase == "play" {
                now += r.botMs
                if let a = r.bot(s, .b, now: now), let n = r.act(s, .b, a, now: now) { s = n }
            }
            XCTAssertEqual(s.phase, "clear", "level \(lvl + 1)")
        }
    }
}
