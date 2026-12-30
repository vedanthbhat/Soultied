import Foundation

/*
 * Who's gone to play what. Opening a game says so to your person (spaces/{id}/meta/playing: a line each, freshened
 * every so often while the game's open), and their app puts up a card, whatever they're in the middle of: "Juju’s gone
 * to play Trap Swap. Join". An invitation to a live game puts up the same card, and says it's you they want.
 */

/// a game your person has open
public struct GameSeat: Equatable, Sendable {
    public var game: GameKind
    /// when they opened it (their clock: only told apart, never compared with ours)
    public var since: Double
    /// when this phone last heard they were still there (ours)
    public var heard: Double
}

/// something to tell you about: they're at a game, or they've asked you to one
public struct GameCall: Equatable, Sendable, Identifiable {
    public let game: GameKind
    /// they've sent an invitation (or it's just that they've gone in)
    public let invited: Bool
    public let id: String
    public init(game: GameKind, invited: Bool, id: String) {
        self.game = game
        self.invited = invited
        self.id = id
    }
}

public extension PlaceModel {
    /// said again this often while a game's open
    static var seatEvery: Double { 40_000 }
    /// and gone if it's not been said for this long
    static var seatFor: Double { 100_000 }

    /// you've opened a game (or closed it: nil)
    func sitDown(_ k: GameKind?) {
        let fresh = myGame != k
        myGame = k
        guard !isDemo else { return }
        let at = Values.nowMs()
        var line: Doc = ["game": k?.rawValue ?? NSNull(), "at": at]
        if fresh { line["since"] = at }
        save(meta("playing"), [me: line], "where you are")
    }

    internal func heardPlaying(_ d: Doc?) {
        let first = !loaded.contains("playing")
        loaded.insert("playing")
        guard let t = them, let l = d?[t] as? Doc, let k = l.str("game").flatMap(GameKind.init), let at = l.num("at") else {
            theirSeat = nil
            return
        }
        let now = Values.nowMs()
        // (the first look is at whatever was left there: an app that was closed in the middle of a game never said it left)
        if first, now - at > Self.seatFor {
            theirSeat = nil
            return
        }
        theirSeat = GameSeat(game: k, since: l.num("since") ?? at, heard: first ? min(now, at) : now)
    }

    /// the game your person's at right now
    var theirGame: GameKind? {
        guard let s = theirSeat, now.timeIntervalSince1970 * 1000 - s.heard < Self.seatFor else { return nil }
        return s.game
    }

    /// what to tell you about, if anything (nothing about the game you're already in)
    var gameCall: GameCall? {
        guard partnerHere else { return nil }
        let t = now.timeIntervalSince1970 * 1000
        let asked = GameKind.allCases.filter { ($0.info.mode == .live) && ($0 != myGame || practising == $0) && Play.needsMe(games[$0], mySeat, now: t) && games[$0]?.status == .setup }
        if let k = asked.max(by: { (games[$0]?.updatedAt ?? 0) < (games[$1]?.updatedAt ?? 0) }), let m = games[k] {
            return GameCall(game: k, invited: true, id: "asked-\(m.id)")
        }
        guard let k = theirGame, k != myGame, let s = theirSeat else { return nil }
        return GameCall(game: k, invited: false, id: "there-\(k.rawValue)-\(Int(s.since))")
    }
}
