import Foundation

/*
 * The little reminders this phone gives you by itself (Push.swift hands them to iOS each time the app closes; the rest
 * of the notifications come from your person doing something, functions/push.js). They're for the days neither of you
 * has opened Soultied, when nothing else would say a word:
 *
 *   - today's letter, in the evening, if you haven't answered it; then tomorrow, in two days, four and seven. After
 *     that they stop: someone who hasn't come back in a week doesn't want an eighth
 *   - the day you'll see each other: a week before, the day before, and that morning
 *   - the free week, the evening before it ends
 *
 * One a day at most, and what's rarest wins. Each time the app closes they're all worked out again, so a letter you've
 * answered never nags.
 */

public struct Reminder: Equatable, Sendable, Identifiable {
    public let id: String
    public let at: Date
    public let title: String
    public let body: String
    /// where a tap goes (as in functions/push.js)
    public let open: String
}

public enum Reminders {
    /// every id starts with this, so the app can take them back
    public static let prefix = "soultied.reminder."
    /// days from today a letter reminder comes, if you stay away
    public static let letterDays = [0, 1, 2, 4, 7]
    /// the evening one: half past seven, your time
    public static let evening = (hour: 19, minute: 30)

    public struct Facts: Sendable {
        public var partner: String
        public var partnerHere: Bool
        /// you've sealed today's letter
        public var letterDone: Bool
        /// letters in a row, opened together
        public var streak: Int
        /// days until you're together, and what for
        public var visitDays: Int?
        public var visitWhat: String
        /// when the free week ends (ms), while you're on it
        public var freeWeekUntil: Double?

        public init(partner: String, partnerHere: Bool, letterDone: Bool, streak: Int = 0, visitDays: Int? = nil, visitWhat: String = "", freeWeekUntil: Double? = nil) {
            self.partner = partner
            self.partnerHere = partnerHere
            self.letterDone = letterDone
            self.streak = streak
            self.visitDays = visitDays
            self.visitWhat = visitWhat
            self.freeWeekUntil = freeWeekUntil
        }
    }

    /// what to say, and when, from now on (soonest first)
    public static func plan(_ f: Facts, now: Date = Date(), calendar: Calendar = .current) -> [Reminder] {
        // (before there are two of you, the server's nudges about the empty seat are enough: functions/seat.js)
        guard f.partnerHere else { return [] }
        var days: [Int: Reminder] = [:]
        func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date? {
            guard let d = calendar.date(byAdding: .day, value: day, to: calendar.startOfDay(for: now)),
                  let t = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: d), t > now.addingTimeInterval(30 * 60) else { return nil }
            return t
        }
        func add(_ day: Int, _ t: Date?, _ what: String, _ title: String, _ body: String, _ open: String) {
            guard let t else { return }
            days[day] = Reminder(id: "\(prefix)\(what).\(day)", at: t, title: title, body: body, open: open)
        }

        for (i, day) in letterDays.enumerated() where !(day == 0 && f.letterDone) {
            let w = letterWords(i, f)
            add(day, at(day, evening.hour, evening.minute), "letter", w.0, w.1, "letters")
        }
        if let end = f.freeWeekUntil {
            let d = Date(timeIntervalSince1970: end / 1000)
            let gap = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: d)).day ?? -1
            if gap >= 1 {
                add(gap - 1, at(gap - 1, 18), "week", "Your free week ends tomorrow", "Tonight’s a good night for a movie, or the games you haven’t tried yet.", "play")
            }
        }
        if let n = f.visitDays {
            let what = f.visitWhat.trimmingCharacters(in: .whitespaces)
            if n >= 7 { add(n - 7, at(n - 7, 10), "visit", "One week to go", what.isEmpty ? "Seven days until you’re with \(f.partner)." : "Seven days until \(what), with \(f.partner).", "home") }
            if n >= 1 { add(n - 1, at(n - 1, 10), "visit", "Tomorrow!", what.isEmpty ? "You’re with \(f.partner) tomorrow. Packed?" : "\(what), with \(f.partner). Packed?", "home") }
            add(n, at(n, 9), "visit", "It’s today", what.isEmpty ? "Go and be with \(f.partner). We’ll keep the fire going." : "\(what). Go and be with \(f.partner); we’ll keep the fire going.", "home")
        }
        return days.values.sorted { $0.at < $1.at }
    }

    /// the letter reminder's words: the first says what it is, the later ones are shorter and never tell you off
    static func letterWords(_ i: Int, _ f: Facts) -> (String, String) {
        switch i {
        case 0:
            return f.streak >= 2
                ? ("Your \(f.streak)-day fire", "Today’s letter keeps it burning. Two minutes, all taps.")
                : ("Today’s letter ✉", "Five little questions for you and \(f.partner). Two minutes, all taps.")
        case 1: return ("What would \(f.partner) say?", "Five new questions tonight. Guess their answers.")
        case 2: return ("The couch is still warm", "Leave \(f.partner) a letter to find.")
        case 3: return ("\(f.partner)’s seat is next to yours", "Send a hug. It buzzes in their pocket.")
        default: return ("Your place is just as you left it", "Come and see what \(f.partner) thinks of tonight’s questions.")
        }
    }
}

public extension PlaceModel {
    /// this place's reminders, as things stand
    func reminders(now: Date = Date(), calendar: Calendar = .current) -> [Reminder] {
        guard !isDemo, ready else { return [] }
        return Reminders.plan(Reminders.Facts(
            partner: theirName, partnerHere: partnerHere, letterDone: letter(.daily).sealed(me), streak: streak.current,
            visitDays: visitDays, visitWhat: visit.what, freeWeekUntil: onFreeWeek ? freeWeekUntil : nil
        ), now: now, calendar: calendar)
    }
}
