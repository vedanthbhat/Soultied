import Foundation

/*
 * The new escape rooms (Vedanth, 29 Dec: the old ones were "prehistoric", and no use without a call). A story each, in
 * two halves: you walk about in yours, they walk about in theirs. You find things, use them, send them across, and
 * show each other what you've seen.
 *
 * Everything that's been done is kept with the place (spaces/{sid}/meta/quests), so you can play it live on a call, or
 * a bit each whenever you've a minute: what you do is there when they next look. Nothing's ever undone, so two phones
 * doing different things at once just add up.
 */
public enum QuestId: String, CaseIterable, Sendable, Identifiable {
    case train, hotel
    public var id: String { rawValue }
}

/// something you can carry
public struct QuestItem: Sendable, Identifiable {
    public let id: String
    public let name: String
    /// what you see when you look at it
    public let line: String
    public let rows: [String]
    public let pal: [Character: String]
}

public struct QuestClue: Sendable, Identifiable {
    public let id: String
    public let clue: Clue
}

/// one thing that can happen when you tap something (the first that fits does)
public struct QuestUse: Sendable {
    /// what has to have happened, and what mustn't have
    public var needs: [String] = [], not: [String] = []
    /// what you've to be holding (nil: nothing)
    public var item: String? = nil
    public var say: String
    public var clue: String? = nil
    public var lock: String? = nil
    public var sets: [String] = []
    public var gives: [String] = []
    /// it stays with you after
    public var keeps = false
}

public struct QuestThing: Sendable, Identifiable {
    public let id: String
    public let side: Side
    public let label: String
    /// its middle across the scene (0–128), and its bottom, top and width in scene pixels above the floor
    public let x: Double, low: Double, high: Double, w: Double
    public let uses: [QuestUse]
}

public struct QuestLock: Sendable, Identifiable {
    public var id: String { puzzle.id }
    public let puzzle: Puzzle
    public let sets: [String]
    public let gives: [String]
}

/// two things that go together
public struct QuestPair: Sendable {
    public let a: String, b: String, makes: String
    public let say: String
}

public struct QuestHint: Sendable {
    /// it's about getting this to happen, in this half
    public let until: String
    public let side: Side
    public let lines: [String]
}

public struct Quest: Sendable, Identifiable {
    public let id: QuestId
    public let title: String
    public let kind: String
    public let blurb: String
    public let minutes: String
    /// where each of you is, and what you see first
    public let places: [Side: String]
    public let opens: [Side: String]
    public let things: [QuestThing]
    public let items: [QuestItem]
    public let clues: [QuestClue]
    public let locks: [QuestLock]
    public let pairs: [QuestPair]
    public let hints: [QuestHint]
    /// how you send something across, and how it ends
    public let send: String
    public let ending: String

    public func thing(_ id: String) -> QuestThing? { things.first { $0.id == id } }
    public func item(_ id: String) -> QuestItem? { items.first { $0.id == id } }
    public func clue(_ id: String) -> QuestClue? { clues.first { $0.id == id } }
    public func lock(_ id: String) -> QuestLock? { locks.first { $0.id == id } }
    public static func of(_ id: QuestId) -> Quest { id == .train ? QuestRooms.train : QuestRooms.hotel }
    /// what you both have to do at the end
    public static let ready: [Side: String] = [.a: "ready:a", .b: "ready:b"]
}

/// how far you've got in one
public struct QuestState: Equatable, Sendable {
    /// a new one every time you start it again
    public var run: String
    public var startedAt: Double
    public var finishedAt: Double?
    /// what's happened, and when
    public var flags: [String: Double] = [:]
    /// who's got what ("a", "b", or "used")
    public var items: [String: String] = [:]
    public var hints: [String: Int] = [:]
    /// who did something last, and what it was
    public var lastBy: String?
    public var last: String?

    public init(run: String, startedAt: Double) {
        self.run = run
        self.startedAt = startedAt
    }

    public init?(_ raw: Any?) {
        guard let d = raw as? Doc, let run = d.str("run"), let s = d.num("startedAt") else { return nil }
        self.run = run
        startedAt = s
        finishedAt = d.num("finishedAt")
        flags = d.map("flags").compactMapValues { Values.num($0) }
        items = d.map("items").compactMapValues { $0 as? String }
        hints = d.map("hints").compactMapValues { Values.num($0).map { Int($0) } }
        lastBy = d.str("lastBy")
        last = d.str("last")
    }

    public var doc: Doc {
        ["run": run, "startedAt": startedAt, "finishedAt": finishedAt as Any? ?? NSNull(), "flags": flags, "items": items, "hints": hints,
         "lastBy": lastBy as Any? ?? NSNull(), "last": last as Any? ?? NSNull()]
    }

    /// only what's new since `was`, to save: so a phone that's a moment behind never writes an old copy over a new one
    public func news(since was: QuestState) -> Doc {
        guard was.run == run else { return doc }
        var d: Doc = ["run": run, "startedAt": startedAt]
        let f = flags.filter { was.flags[$0.key] != $0.value }, i = items.filter { was.items[$0.key] != $0.value }, h = hints.filter { was.hints[$0.key] != $0.value }
        if !f.isEmpty { d["flags"] = f }
        if !i.isEmpty { d["items"] = i }
        if !h.isEmpty { d["hints"] = h }
        if let finishedAt { d["finishedAt"] = finishedAt }
        if let lastBy { d["lastBy"] = lastBy }
        if let last { d["last"] = last }
        return d
    }

    /// what the other phone's done as well as this one: nothing's undone, so it all adds up (someone who's got something
    /// newer wins only for what they've got). A newer run replaces an older one.
    public func merged(with o: QuestState) -> QuestState {
        if o.run != run { return o.startedAt > startedAt ? o : self }
        var n = self
        for (k, v) in o.flags { n.flags[k] = min(v, n.flags[k] ?? v) }
        // (used up stays used up; otherwise whoever's heard about it changing hands the most times is right)
        for (k, v) in o.items where n.items[k] != "used" {
            if n.items[k] == nil || v == "used" || (o.flags["moved:\(k):n"] ?? 0) > (flags["moved:\(k):n"] ?? 0) { n.items[k] = v }
        }
        for (k, v) in o.flags where k.hasPrefix("moved:") { n.flags[k] = max(v, flags[k] ?? 0) }
        for (k, v) in o.hints { n.hints[k] = max(v, n.hints[k] ?? 0) }
        n.finishedAt = finishedAt ?? o.finishedAt
        n.last = o.last ?? last
        n.lastBy = o.lastBy ?? lastBy
        return n
    }

    public func has(_ f: String) -> Bool { flags[f] != nil }
    public func all(_ f: [String]) -> Bool { f.allSatisfy(has) }
    public func carried(by s: Side, in q: Quest) -> [QuestItem] { q.items.filter { items[$0.id] == s.rawValue } }

    /// what's in someone's notebook: what they've looked at closely, and what they've been shown
    public func notebook(_ s: Side, in q: Quest) -> [QuestClue] {
        q.clues.filter { has("seen:\(s.rawValue):\($0.id)") || (has("shown:\($0.id)") && has("seen:\(s.other.rawValue):\($0.id)")) }
    }

    public var done: Bool { finishedAt != nil }
}

/// what came of tapping something
public struct QuestOutcome: Sendable {
    public var state: QuestState
    /// something was done, for the other phone to hear about
    public var changed: Bool
    public var say: String
    public var clue: QuestClue?
    public var lock: QuestLock?
    /// what you've just been given
    public var got: [QuestItem] = []
}

public enum QuestRules {
    /// You've tapped something, holding something (or not).
    public static func tap(_ q: Quest, _ st: QuestState, _ side: Side, _ thing: QuestThing, holding: String?, now: Double) -> QuestOutcome {
        guard thing.side == side, !st.done else { return QuestOutcome(state: st, changed: false, say: "") }
        let fits = thing.uses.first { $0.item == holding && st.all($0.needs) && !$0.not.contains(where: st.has) }
        guard let u = fits else {
            let what = holding.flatMap { q.item($0)?.name.lowercased() }
            return QuestOutcome(state: st, changed: false, say: what.map { "The \($0)? Not on this." } ?? "Nothing more to do here.")
        }
        var s = st
        var o = QuestOutcome(state: st, changed: false, say: u.say)
        for f in u.sets where !s.has(f) { s.flags[f] = now; o.changed = true }
        if let h = holding, !u.keeps { s.items[h] = "used"; o.changed = true }
        for g in u.gives where s.items[g] == nil { s.items[g] = side.rawValue; o.got += q.item(g).map { [$0] } ?? []; o.changed = true }
        if let c = u.clue {
            o.clue = q.clue(c)
            if !s.has("seen:\(side.rawValue):\(c)") { s.flags["seen:\(side.rawValue):\(c)"] = now; o.changed = true }
        }
        o.lock = u.lock.flatMap(q.lock)
        finish(&s, now)
        if o.changed { s.lastBy = side.rawValue; s.last = o.got.first.map { "found \($0.name.lowercased())" } ?? s.last }
        o.state = s
        return o
    }

    /// You've opened a lock.
    public static func solve(_ q: Quest, _ st: QuestState, _ side: Side, _ lock: QuestLock, now: Double) -> QuestOutcome {
        var s = st
        for f in lock.sets { s.flags[f] = s.flags[f] ?? now }
        var got: [QuestItem] = []
        for g in lock.gives where s.items[g] == nil { s.items[g] = side.rawValue; got += q.item(g).map { [$0] } ?? [] }
        s.lastBy = side.rawValue
        s.last = lock.puzzle.solved
        finish(&s, now)
        return QuestOutcome(state: s, changed: true, say: lock.puzzle.solved, got: got)
    }

    /// Two things you're carrying, tried together.
    public static func pair(_ q: Quest, _ st: QuestState, _ side: Side, _ a: String, _ b: String) -> QuestOutcome? {
        guard a != b, st.items[a] == side.rawValue, st.items[b] == side.rawValue,
              let p = q.pairs.first(where: { ($0.a == a && $0.b == b) || ($0.a == b && $0.b == a) }) else { return nil }
        var s = st
        s.items[a] = "used"
        s.items[b] = "used"
        s.items[p.makes] = side.rawValue
        s.lastBy = side.rawValue
        return QuestOutcome(state: s, changed: true, say: p.say, got: q.item(p.makes).map { [$0] } ?? [])
    }

    /// Something of yours, sent across.
    public static func send(_ st: QuestState, _ side: Side, _ item: String) -> QuestState? {
        guard st.items[item] == side.rawValue else { return nil }
        var s = st
        s.items[item] = side.other.rawValue
        s.flags["moved:\(item):n"] = (st.flags["moved:\(item):n"] ?? 0) + 1
        s.lastBy = side.rawValue
        return s
    }

    /// Something you've seen, shown to them: it goes in their notebook.
    public static func show(_ st: QuestState, _ side: Side, _ clue: String, now: Double) -> QuestState? {
        guard st.has("seen:\(side.rawValue):\(clue)"), !st.has("shown:\(clue)") else { return nil }
        var s = st
        s.flags["shown:\(clue)"] = now
        s.lastBy = side.rawValue
        return s
    }

    private static func finish(_ s: inout QuestState, _ now: Double) {
        if s.finishedAt == nil, s.has("ready:a"), s.has("ready:b") { s.finishedAt = now }
    }

    /// what to nudge them about: the first thing that hasn't happened yet
    public static func hint(_ q: Quest, _ st: QuestState) -> QuestHint? { q.hints.first { !st.has($0.until) && !(st.items[$0.until] != nil) } }

    /// how far through you are, 0 to 1
    public static func far(_ q: Quest, _ st: QuestState) -> Double {
        if st.done { return 1 }
        let n = q.hints.filter { st.has($0.until) || st.items[$0.until] != nil }.count
        return Double(n) / Double(max(1, q.hints.count))
    }
}
