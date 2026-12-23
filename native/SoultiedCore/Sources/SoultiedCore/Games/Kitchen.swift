import Foundation

/*
 * Kitchen Rush (src/games/kitchen.ts): one of you chops, the other cooks, and the orders keep coming. Ninety
 * seconds, on the same side.
 *
 * The chopper takes vegetables from the crates and chops them (chops taps each); chopped ones go on the pass.
 * The cook puts what an order needs from the pass into the pot, puts it on, stirs (every stir cooks it a little
 * faster) and serves it. Leave a cooked pot too long and it catches fire, and nobody cooks until the two of you
 * have put it out. Every order pays for what's in it, plus a tip for being quick and for serving a few in a row.
 *
 * There are ten shifts, each a little busier, and up to three stars for what you make in each. How it looks is
 * KitchenArt.swift.
 */

public struct Kitchen: LiveRules {
    public static let shiftMs: Double = 90_000
    public static let chops = 4
    public static let cookMs: Double = 3500
    /// a finished pot burns this long after it's done
    public static let burnMs: Double = 7000
    public static let passMax = 4
    public static let potMax = 3
    public static let maxOrders = 4
    /// how much sooner a stir gets the pot done
    public static let stirMs: Double = 250
    /// taps to put out a kitchen fire (either of you)
    public static let fireTaps = 8
    /// what an order pays: this for each vegetable in it, and up to tipMax more the sooner it goes out
    public static let price = 10
    public static let tipMax = 10
    /// serving in a row (nothing burnt, missed or binned in between) pays this much more each time, up to five in a row
    public static let streakPay = 2
    public static let streakMax = 5

    public enum Ing: String, CaseIterable, Sendable {
        case tomato, onion, carrot, mushroom, potato
        public var name: String { rawValue.capitalized }
    }

    public enum Dish: String, CaseIterable, Sendable {
        case tomatoSoup, mushroomSoup, stirFry, stew, minestrone, carrotSoup, curry, pie
        public var name: String {
            switch self {
            case .tomatoSoup: return "Tomato soup"
            case .mushroomSoup: return "Mushroom soup"
            case .stirFry: return "Stir-fry"
            case .stew: return "Potato stew"
            case .minestrone: return "Minestrone"
            case .carrotSoup: return "Carrot soup"
            case .curry: return "Curry"
            case .pie: return "Veggie pie"
            }
        }
        public var needs: [Ing] {
            switch self {
            case .tomatoSoup: return [.tomato, .onion]
            case .mushroomSoup: return [.mushroom, .onion]
            case .stirFry: return [.carrot, .mushroom, .onion]
            case .stew: return [.potato, .carrot, .onion]
            case .minestrone: return [.tomato, .carrot, .potato]
            case .carrotSoup: return [.carrot, .onion]
            case .curry: return [.potato, .tomato, .onion]
            case .pie: return [.potato, .mushroom, .carrot]
            }
        }
    }

    public struct Shift: Sendable {
        public let name: String
        /// what's on the menu (the first two orders are always from the first two)
        public let menu: [Dish]
        /// the gap between new orders: starts at the first, and shrinks to the second as the shift goes on
        public let gap: (Double, Double)
        /// how long an order waits before the customer gives up
        public let patience: Double
        /// what to make for one, two and three stars
        public let stars: [Int]
    }

    public static let shifts: [Shift] = [
        Shift(name: "Soup night", menu: [.tomatoSoup, .mushroomSoup], gap: (12_000, 8_000), patience: 50_000, stars: [100, 190, 280]),
        Shift(name: "Stir-fry Friday", menu: [.tomatoSoup, .mushroomSoup, .stirFry], gap: (12_000, 7_500), patience: 48_000, stars: [110, 200, 300]),
        Shift(name: "Stew weather", menu: [.mushroomSoup, .tomatoSoup, .stew, .stirFry], gap: (11_500, 7_000), patience: 46_000, stars: [110, 210, 310]),
        Shift(name: "Soup for a crowd", menu: [.carrotSoup, .tomatoSoup, .mushroomSoup], gap: (8_500, 5_500), patience: 38_000, stars: [140, 250, 360]),
        Shift(name: "Curry night", menu: [.tomatoSoup, .carrotSoup, .curry, .stew], gap: (11_000, 6_500), patience: 44_000, stars: [120, 220, 320]),
        Shift(name: "The lunch queue", menu: [.tomatoSoup, .carrotSoup, .stirFry, .curry], gap: (9_000, 5_500), patience: 38_000, stars: [140, 250, 370]),
        Shift(name: "Pie day", menu: [.carrotSoup, .mushroomSoup, .pie, .minestrone, .stew], gap: (10_000, 6_000), patience: 42_000, stars: [130, 240, 350]),
        Shift(name: "The critic", menu: [.mushroomSoup, .tomatoSoup, .curry, .pie, .stirFry], gap: (10_000, 6_500), patience: 30_000, stars: [130, 240, 350]),
        Shift(name: "Everyone’s here", menu: [.tomatoSoup, .carrotSoup, .mushroomSoup, .curry, .stirFry, .stew], gap: (7_500, 5_000), patience: 36_000, stars: [160, 290, 430]),
        Shift(name: "Full house", menu: [.carrotSoup, .tomatoSoup, .minestrone, .pie, .curry, .stew, .stirFry], gap: (7_000, 4_500), patience: 32_000, stars: [170, 300, 440]),
    ]

    /// the shift with this number (1 is the first)
    public static func shift(_ n: Int) -> Shift { shifts[max(0, min(shifts.count - 1, n - 1))] }
    /// how many stars that many coins is, on that shift
    public static func stars(_ n: Int, coins: Int) -> Int { shift(n).stars.filter { coins >= $0 }.count }
    /// the newest shift that's open (1 to 10): a star on one opens the next
    public static func newest(_ stars: [Int: Int]) -> Int {
        var n = 1
        while n < shifts.count, (stars[n] ?? 0) >= 1 { n += 1 }
        return n
    }

    public struct Order: Equatable, Sendable {
        public var id: Int
        public var dish: Dish
        public var at: Double
        public var until: Double
        var doc: Doc { ["id": id, "dish": dish.rawValue, "at": at, "until": until] }
        init(id: Int, dish: Dish, at: Double, until: Double) {
            self.id = id
            self.dish = dish
            self.at = at
            self.until = until
        }
        init?(_ raw: Any?) {
            guard let d = raw as? Doc, let id = d.int("id"), let dish = d.str("dish").flatMap({ Dish(rawValue: $0) }) else { return nil }
            self.id = id
            self.dish = dish
            at = d.num("at") ?? 0
            until = d.num("until") ?? 0
        }
    }

    public struct News: Equatable, Sendable {
        /// "served", "wrong", "burnt", "missed" or "out" (the fire)
        public var kind: String
        public var at: Double
        public var dish: Dish?
        /// what a served order paid
        public var coins: Int?
        var doc: Doc {
            var d: Doc = ["kind": kind, "at": at]
            if let dish { d["dish"] = dish.rawValue }
            if let coins { d["coins"] = coins }
            return d
        }
    }

    public struct State: LiveValue, Equatable {
        public var chop: Side
        public var cook: Side
        /// which shift (1 to 10)
        public var shift: Int
        public var startAt: Double
        public var endsAt: Double
        public var orders: [Order]
        public var nextOrderAt: Double
        public var nextId: Int
        /// the shift's own little random numbers, so new orders are the same on both screens
        public var seed: UInt32
        public var board: (ing: Ing, chops: Int)?
        /// chopped and waiting for the cook
        public var pass: [Ing]
        public var pot: [Ing]
        /// when the pot went on the stove (nil: not cooking); a stir moves it back a little
        public var cookStart: Double?
        /// taps left to put the fire out (0: nothing's on fire)
        public var fire: Int
        public var coins: Int
        /// served in a row
        public var streak: Int
        public var served: Int
        public var missed: Int
        public var burnt: Int
        public var news: News?
        public var over: Bool
        public static func == (l: State, r: State) -> Bool { l.json == r.json }
        var json: String { (try? JSONSerialization.data(withJSONObject: doc, options: [.sortedKeys])).map { String(decoding: $0, as: UTF8.self) } ?? "" }

        public init?(_ d: Doc) {
            let roles = d.map("roles")
            guard let chop = roles.str("chop").flatMap({ Side(rawValue: $0) }), let startAt = d.num("startAt") else { return nil }
            self.chop = chop
            cook = roles.str("cook").flatMap { Side(rawValue: $0) } ?? chop.other
            // (a game an older app is keeping has no shift, coins or fires)
            shift = d.int("shift") ?? 1
            fire = d.int("fire") ?? 0
            coins = d.int("coins") ?? 0
            streak = d.int("streak") ?? 0
            self.startAt = startAt
            endsAt = d.num("endsAt") ?? startAt + Kitchen.shiftMs
            orders = d.list("orders").compactMap { Order($0) }
            nextOrderAt = d.num("nextOrderAt") ?? 0
            nextId = d.int("nextId") ?? 1
            seed = UInt32(truncatingIfNeeded: Int64(d.num("seed") ?? 0))
            if let b = d["board"] as? Doc, let ing = b.str("ing").flatMap({ Ing(rawValue: $0) }) { board = (ing, b.int("chops") ?? 0) }
            pass = d.list("pass").compactMap { ($0 as? String).flatMap { Ing(rawValue: $0) } }
            pot = d.list("pot").compactMap { ($0 as? String).flatMap { Ing(rawValue: $0) } }
            cookStart = d.num("cookStart")
            served = d.int("served") ?? 0
            missed = d.int("missed") ?? 0
            burnt = d.int("burnt") ?? 0
            if let n = d["news"] as? Doc, let kind = n.str("kind") { news = News(kind: kind, at: n.num("at") ?? 0, dish: n.str("dish").flatMap { Dish(rawValue: $0) }, coins: n.int("coins")) }
            over = d.bool("over")
        }

        init(chop: Side, shift: Int, startAt: Double, seed: UInt32) {
            self.shift = shift
            fire = 0
            coins = 0
            streak = 0
            self.chop = chop
            cook = chop.other
            self.startAt = startAt
            endsAt = startAt + Kitchen.shiftMs
            orders = []
            nextOrderAt = startAt + Kitchen.shift(shift).gap.0
            nextId = 1
            self.seed = seed
            pass = []
            pot = []
            served = 0
            missed = 0
            burnt = 0
            over = false
        }

        public var doc: Doc {
            ["roles": ["chop": chop.rawValue, "cook": cook.rawValue], "shift": shift, "startAt": startAt, "endsAt": endsAt, "orders": orders.map(\.doc), "nextOrderAt": nextOrderAt,
                          "nextId": nextId, "seed": Int(seed), "board": board.map { ["ing": $0.ing.rawValue, "chops": $0.chops] as Doc } as Any? ?? NSNull(),
                          "pass": pass.map(\.rawValue), "pot": pot.map(\.rawValue), "cookStart": cookStart as Any? ?? NSNull(), "fire": fire, "coins": coins, "streak": streak, "served": served, "missed": missed, "burnt": burnt,
                          "news": news?.doc as Any? ?? NSNull(), "over": over]
        }
    }

    public enum Act: LiveValue, Equatable {
        case take(Ing), chop, toss, add(Int), cook, stir, serve, bin, douse

        public init?(_ d: Doc) {
            switch d.str("t") {
            case "take":
                guard let i = d.str("ing").flatMap({ Ing(rawValue: $0) }) else { return nil }
                self = .take(i)
            case "chop": self = .chop
            case "toss": self = .toss
            case "add":
                guard let v = d.num("i"), v == v.rounded(), v.isFinite else { return nil }
                self = .add(Int(v))
            case "cook": self = .cook
            case "stir": self = .stir
            case "douse": self = .douse
            case "serve": self = .serve
            case "bin": self = .bin
            default: return nil
            }
        }

        public var doc: Doc {
            switch self {
            case .take(let i): return ["t": "take", "ing": i.rawValue]
            case .chop: return ["t": "chop"]
            case .toss: return ["t": "toss"]
            case .add(let i): return ["t": "add", "i": i]
            case .cook: return ["t": "cook"]
            case .stir: return ["t": "stir"]
            case .douse: return ["t": "douse"]
            case .serve: return ["t": "serve"]
            case .bin: return ["t": "bin"]
            }
        }
    }

    /// the shift the next game you start is on (asked when it starts)
    private let from: () -> Int
    public init(from: @escaping () -> Int = { 1 }) { self.from = from }

    /// what an order pays, going out now, as the `streak`th in a row
    public static func pay(_ o: Order, streak: Int, now: Double) -> Int {
        let left = max(0, min(1, (o.until - now) / (o.until - o.at)))
        return o.dish.needs.count * price + floorInt(left * Double(tipMax)) + min(streak - 1, streakMax) * streakPay
    }

    static func rand(_ seed: UInt32) -> (next: UInt32, r: Double) {
        let next = seed &* 1_664_525 &+ 1_013_904_223
        return (next, Double(next) / 4_294_967_296)
    }

    /// same ingredients, in any order
    public static func sameDish(_ a: [Ing], _ b: [Ing]) -> Bool { a.count == b.count && a.map(\.rawValue).sorted() == b.map(\.rawValue).sorted() }

    /// can this pot still become that dish?
    public static func fitsDish(_ pot: [Ing], _ dish: Dish) -> Bool {
        var left = dish.needs
        for i in pot {
            guard let k = left.firstIndex(of: i) else { return false }
            left.remove(at: k)
        }
        return true
    }

    public enum Pot: String, Sendable { case empty, filling, cooking, done, burning }

    public static func potState(_ s: State, now: Double) -> Pot {
        guard let c = s.cookStart else { return s.pot.isEmpty ? .empty : .filling }
        let t = now - c
        if t < cookMs { return .cooking }
        return t < cookMs + burnMs * 0.6 ? .done : .burning
    }

    static func newOrder(_ s: State, _ now: Double, easy: Bool) -> State {
        let (next, r) = rand(s.seed)
        let shift = Self.shift(s.shift)
        let list = easy ? Array(shift.menu.prefix(2)) : shift.menu
        let dish = list[floorInt(r * Double(list.count)) % list.count]
        var n = s
        n.seed = next
        n.nextId = s.nextId + 1
        n.orders.append(Order(id: s.nextId, dish: dish, at: now, until: now + shift.patience))
        return n
    }

    /// what the orders still need, less what's chopped, on the board or in the pot (the demo partner uses it)
    public static func stillNeeded(_ s: State) -> [Ing] {
        var need = s.orders.flatMap { $0.dish.needs }
        for have in s.pass + s.pot + (s.board.map { [$0.ing] } ?? []) {
            if let k = need.firstIndex(of: have) { need.remove(at: k) }
        }
        return need
    }

    public func initial(_ rng: @escaping Random, now: Double) -> State { initial(rng, now: now, rule: nil) }

    /// (`rule`: the shift's number, for the tests; otherwise the one that's picked)
    public func initial(_ rng: @escaping Random, now: Double, rule: String?) -> State {
        let startAt = now + Play.countdownMs
        let chop: Side = rng() < 0.5 ? .a : .b
        let shift = max(1, min(Self.shifts.count, rule.flatMap { Int($0) } ?? from()))
        var s = State(chop: chop, shift: shift, startAt: startAt, seed: UInt32(floorInt(rng() * 4_294_967_296)))
        s = Self.newOrder(s, startAt, easy: true)
        s = Self.newOrder(s, startAt, easy: true)
        return s
    }

    public func act(_ s: State, _ seat: Side, _ a: Act, now: Double) -> State? {
        if s.over || now >= s.endsAt { return nil }
        var n = s
        // a fire: either of you can put it out
        if a == .douse {
            guard s.fire > 0 else { return nil }
            n.fire -= 1
            if n.fire == 0 { n.news = News(kind: "out", at: now, dish: nil) }
            return n
        }
        if seat == s.chop {
            switch a {
            case .take(let ing) where s.board == nil:
                n.board = (ing, 0)
                return n
            case .toss where s.board != nil:
                n.board = nil
                return n
            case .chop:
                guard let b = s.board, b.chops < Self.chops else { return nil }
                let chops = b.chops + 1
                if chops >= Self.chops && s.pass.count < Self.passMax {
                    n.board = nil
                    n.pass.append(b.ing)
                } else {
                    n.board = (b.ing, chops)
                }
                return n
            default:
                return nil
            }
        }
        // the cook (nothing cooks while the stove's on fire)
        if s.fire > 0 { return nil }
        switch a {
        case .add(let i):
            if s.cookStart != nil || s.pot.count >= Self.potMax || i < 0 || i >= s.pass.count { return nil }
            n.pot.append(n.pass.remove(at: i))
            return n
        case .cook where s.cookStart == nil && !s.pot.isEmpty:
            n.cookStart = now
            return n
        case .stir:
            guard let c = s.cookStart, now - c < Self.cookMs else { return nil }
            n.cookStart = max(c - Self.stirMs, now - Self.cookMs)
            return n
        case .bin where !s.pot.isEmpty || s.cookStart != nil:
            n.pot = []
            n.cookStart = nil
            return n
        case .serve:
            guard let c = s.cookStart, now - c >= Self.cookMs else { return nil }
            n.pot = []
            n.cookStart = nil
            guard let o = s.orders.first(where: { Self.sameDish($0.dish.needs, s.pot) }) else {
                n.streak = 0
                n.news = News(kind: "wrong", at: now, dish: nil)
                return n
            }
            let coins = Self.pay(o, streak: s.streak + 1, now: now)
            n.coins += coins
            n.streak += 1
            n.served = s.served + 1
            n.orders = s.orders.filter { $0.id != o.id }
            n.news = News(kind: "served", at: now, dish: o.dish, coins: coins)
            return n
        default:
            return nil
        }
    }

    public func tick(_ s: State, now: Double) -> State? {
        if s.over || now < s.startAt { return nil }
        var n = s
        if now >= s.endsAt {
            n.over = true
            return n
        }
        var changed = false
        // a pot left on the stove catches fire
        if let c = n.cookStart, now - c >= Self.cookMs + Self.burnMs {
            n.pot = []
            n.cookStart = nil
            n.fire = Self.fireTaps
            n.streak = 0
            n.burnt += 1
            n.news = News(kind: "burnt", at: now, dish: nil)
            changed = true
        }
        // customers who gave up
        let late = n.orders.filter { $0.until <= now }
        if let first = late.first {
            n.orders = n.orders.filter { $0.until > now }
            n.missed += late.count
            n.streak = 0
            n.news = News(kind: "missed", at: now, dish: first.dish)
            changed = true
        }
        // new orders, more often as the shift goes on
        if now >= n.nextOrderAt {
            let k = min(1, (now - n.startAt) / Self.shiftMs)
            let g = Self.shift(n.shift).gap
            let gap = g.0 + (g.1 - g.0) * k
            if n.orders.count < Self.maxOrders { n = Self.newOrder(n, now, easy: n.served + n.missed < 1) }
            n.nextOrderAt = now + gap
            changed = true
        }
        // something chopped, waiting for room on the pass
        if let b = n.board, b.chops >= Self.chops, n.pass.count < Self.passMax {
            n.board = nil
            n.pass.append(b.ing)
            changed = true
        }
        return changed ? n : nil
    }

    public func result(_ s: State) -> LiveResult? {
        guard s.over else { return nil }
        return LiveResult(winner: "draw", line: "served \(s.served) \(s.served == 1 ? "order" : "orders") together and made \(s.coins) coins", score: [.a: s.served, .b: s.served])
    }

    /// the demo room's partner plays whichever job they were given
    public func bot(_ s: State, _ seat: Side, now: Double) -> Act? {
        if s.over || now < s.startAt { return nil }
        if s.fire > 0 { return .douse }
        if seat == s.chop {
            if let b = s.board { return b.chops < Self.chops ? .chop : nil }
            if s.pass.count >= Self.passMax { return nil }
            let need = Self.stillNeeded(s)
            guard let ing = need.first ?? s.orders.first?.dish.needs.first else { return nil }
            return .take(ing)
        }
        let pot = Self.potState(s, now: now)
        if pot == .done || pot == .burning { return .serve }
        if pot == .cooking { return .stir }
        let fits = s.orders.filter { Self.fitsDish(s.pot, $0.dish) }
        if fits.isEmpty { return s.pot.isEmpty ? nil : .bin }
        if fits.contains(where: { Self.sameDish(s.pot, $0.dish.needs) }) { return .cook }
        // add something from the pass that one of those orders still needs
        for o in fits {
            var want = o.dish.needs
            for i in s.pot { if let k = want.firstIndex(of: i) { want.remove(at: k) } }
            if let i = s.pass.firstIndex(where: { want.contains($0) }) { return .add(i) }
        }
        // the pass is full of things nobody wants: clear some of it through the pot
        if s.pass.count >= Self.passMax && s.pot.count < Self.potMax { return .add(0) }
        return nil
    }

    public var botMs: Double { 480 }
    public var tickMs: Double { 200 }
    public func phase(_ s: State) -> String { s.over ? "over" : "shift" }
}
