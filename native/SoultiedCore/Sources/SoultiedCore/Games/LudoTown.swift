import Foundation

/*
 * Ludo, the Soultied way (Vedanth, 29 Dec: the board looked primitive, and it was anybody's Ludo): your two homes at
 * either end of a little town, with the roads between them. It's Ludo underneath (Ludo.swift), and:
 *
 *   - you each start with someone already out, and a one gets the next one out as well as a six
 *   - stations: step onto one and the train takes you on to the next
 *   - puddles: a splash, and two steps back
 *   - letter boxes: there's something in the post, good or bad, or something to do
 *   - land on your person and you choose: kick them back home and roll again, or kiss them and you both go on
 *
 * A game started on a phone from before 2.3 is plain Ludo (`State.town`).
 */
extension Ludo {
    public enum Stop: Sendable { case station, puddle, post }

    /// what's on a square of the road (0–51, the same for both of you): the same for each of you from where you start
    public static func stop(_ square: Int) -> Stop? {
        switch square % 13 {
        case 3: return .station
        case 5: return .puddle
        case 10: return .post
        default: return nil
        }
    }

    /// something in the post
    public struct Letter: Sendable {
        public let title: String
        public let words: String
        /// how your person reads it, when it was you who got it
        public let theirs: String
        /// how far you go because of it, how far they do, and whether you roll again
        public let you: Int, them: Int
        public let again: Bool
        init(_ title: String, _ words: String, _ you: Int, them: Int = 0, again: Bool = false, theirs: String? = nil) { self.theirs = theirs ?? words; self.title = title; self.words = words; self.you = you; self.them = them; self.again = again }
    }

    /// (`{p}` is the other one's name, for both of them)
    public static let letters: [Letter] = [
        Letter("Upgraded!", "First class, all the way. Feet up.", 7),
        Letter("Wrong bus", "You were on the phone to {p} and got on the wrong one.", -4, theirs: "They were on the phone to you and got on the wrong one."),
        Letter("Say it out loud", "Tell {p} three things you like about them. Then go on.", 6, theirs: "{p} has to tell you three things they like about you. Hold them to it."),
        Letter("Flight delayed", "Three hours, and one plug socket.", -3),
        Letter("Chai stop", "Never not worth it. Roll again.", 0, again: true),
        Letter("Meet me halfway", "You both set off at the same time.", 3, them: 3),
        Letter("Left your charger", "Back you go.", -5),
        Letter("Sing for it", "One line of your song, to {p}, with feeling.", 6, theirs: "{p} owes you one line of your song, with feeling."),
        Letter("Ran for the train", "And made it. Hair everywhere.", 5),
        Letter("A care package", "{p} sent snacks. You can’t run on an empty stomach.", 4, theirs: "You sent them snacks. Look at them go."),
        Letter("Time zones", "You set the alarm for their morning, not yours.", -2, theirs: "They set the alarm for your morning, not theirs."),
        Letter("Surprise visit", "{p} had no idea. Go, go, go!", 8, theirs: "{p}’s on the way, and you’re not supposed to know."),
        Letter("Tell the truth", "What’s the last thing you looked up? Tell {p}, then go on.", 5, theirs: "Ask {p} what they looked up last. They have to say."),
        Letter("It’s raining", "You both stop under the same awning.", 1, them: 1),
    ]

    /// Move one of your people by what you rolled, and see what's there.
    public static func townMove(_ st: State, _ seat: Side, _ token: Int, _ rng: Random) -> Step? {
        guard st.town, st.phase == "move", let dice = st.dice, st.of(seat).indices.contains(token) else { return nil }
        let from = st.of(seat)[token], them = seat.other
        guard canMove(from, dice, town: true) else { return nil }
        var to = landing(from, dice)
        var s = st
        s.sixes = 0
        s.sent = nil
        s.via = nil
        s.event = nil
        s.meet = nil
        s.kissed = nil
        // face to face: what now?
        if let sq = trackSquare(seat, to), !safe.contains(sq) {
            let met = st.of(them).indices.filter { trackSquare(them, st.of(them)[$0]) == sq }
            if !met.isEmpty {
                s.tokens[seat]?[token] = to
                s.moved = Moved(seat: seat, token: token, from: from, to: to)
                s.meet = met
                s.phase = "meet"
                return Step(state: s, next: seat, over: false, winner: nil, line: "bumped into you")
            }
        }
        var again = dice == 6, line = from == -1 ? "set off from home" : "went \(dice) \(dice == 1 ? "step" : "steps")"
        if let sq = trackSquare(seat, to), let here = stop(sq) {
            switch here {
            case .station where to + 13 <= last:
                s.via = to
                s.event = "train"
                to += 13
                line = "took the train"
            case .station: break
            case .puddle:
                s.via = to
                s.event = "puddle"
                to = max(0, to - 2)
                line = "fell in a puddle"
            case .post:
                let n = min(letters.count - 1, Int(rng() * Double(letters.count))), l = letters[n]
                s.event = "post:\(n)"
                if l.you != 0 { s.via = to }
                to = max(0, min(to + l.you, home - 1))
                if l.them > 0, let i = st.of(them).indices.filter({ (0...last).contains(st.of(them)[$0]) }).max(by: { st.of(them)[$0] < st.of(them)[$1] }) {
                    s.tokens[them]?[i] = min(last, st.of(them)[i] + l.them)
                }
                again = again || l.again
                line = "got a letter: \(l.title.lowercased())"
            }
        }
        s.tokens[seat]?[token] = to
        let won = s.of(seat).allSatisfy { $0 == home }
        if to == home { again = true; line = won ? "got everyone home" : "got someone home" }
        s.moved = Moved(seat: seat, token: token, from: from, to: to)
        s.phase = "roll"
        s.sixes = again && dice == 6 ? st.sixes : 0
        return Step(state: s, next: won ? nil : again ? seat : them, over: won, winner: won ? seat.rawValue : nil, line: line)
    }

    public static let kissYou = 10, kissThem = 5

    /// You've bumped into them: a kiss (you go ten on, they go five), or a kick (back home with them, and you roll again)
    public static func decide(_ st: State, _ seat: Side, kiss: Bool) -> Step? {
        guard st.town, st.phase == "meet", let met = st.meet, let mv = st.moved, mv.seat == seat else { return nil }
        let them = seat.other
        var s = st
        s.phase = "roll"
        s.meet = nil
        s.via = nil
        s.event = kiss ? "kiss" : "kick"
        let again: Bool
        if kiss {
            // (up to the end of the road: not up anyone's path, so nobody's kissed all the way home)
            let to = min(last, mv.to + kissYou)
            s.tokens[seat]?[mv.token] = to
            for i in met { s.tokens[them]?[i] = min(last, st.of(them)[i] + kissThem) }
            s.moved = Moved(seat: seat, token: mv.token, from: mv.to, to: to)
            s.kissed = met
            again = st.dice == 6
        } else {
            for i in met { s.tokens[them]?[i] = -1 }
            s.moved = nil
            s.sent = met
            again = true
        }
        s.sixes = again && st.dice == 6 ? st.sixes : 0
        return Step(state: s, next: again ? seat : them, over: false, winner: nil, line: kiss ? "gave you a kiss, and you both went on" : "kicked you back home")
    }

    /// whether it doesn't matter which one you move (there's only one that can, or they're all in the same spot): then
    /// it goes by itself
    public static func obvious(_ st: State, _ seat: Side) -> Int? {
        guard st.phase == "move", let dice = st.dice else { return nil }
        let can = movable(st, seat, dice)
        return Set(can.map { st.of(seat)[$0] }).count == 1 ? can.first : nil
    }
}
