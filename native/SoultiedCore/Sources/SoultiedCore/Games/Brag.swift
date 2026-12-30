import Foundation

/*
 * What a finished game says on the podium, and on the picture for a story (VictoryArt, VictoryViews): who demolished
 * whom, at what, and one line about it. The line's picked by the game's own id, so both the screen and the picture
 * say the same thing, and the next game says another.
 */
public struct Brag: Equatable, Sendable {
    /// "I demolished Juju"
    public let title: String
    /// "at Quick Draw"
    public let game: String
    /// "Juju blinked. I didn’t."
    public let quip: String
    /// what it says to whoever's watching the story
    public let dare: String

    public init(title: String, game: String, quip: String, dare: String) { self.title = title; self.game = game; self.quip = quip; self.dare = dare }

    /// `won`: true you did, false they did, nil it was a draw. `line`: how the game itself put it, for the ones you
    /// play on the same side ("climbed 3 floors together")
    public static func make(_ k: GameKind, won: Bool?, together: Bool, partner: String, line: String = "", seed: String) -> Brag {
        let n = seed.unicodeScalars.reduce(7) { ($0 &* 31 &+ Int($1.value)) & 0xffffff }
        func pick(_ a: [String]) -> String { a[n % a.count] }
        let at = "at \(k.info.name)"
        if together { return Brag(title: pick(["Better together", "What a team", "Us against the game"]), game: k.info.name, quip: pick(teamQuips(k)), dare: "Could you two?") }
        guard let won else {
            return Brag(title: "Too close to call", game: at, quip: pick(["One of us let the other off. We’re not saying who.", "A draw. Neither of us is happy about it."]), dare: "Settle yours.")
        }
        if won {
            return Brag(title: "I \(pick(["demolished", "flattened", "destroyed", "humbled", "schooled"])) \(partner)", game: at, quip: pick(winQuips(k, partner)), dare: "Go beat yours.")
        }
        return Brag(title: pick(["\(partner) demolished me", "\(partner) flattened me", "I lost to \(partner)"]), game: at,
                    quip: pick(["I’d like a recount.", "My thumb slipped. For the whole game.", "I let them win. That’s my story.", "We won’t be discussing this."]), dare: "Do better than me.")
    }

    static func winQuips(_ k: GameKind, _ p: String) -> [String] {
        switch k {
        case .fireflies: return ["Four in a row. \(p) never saw it.", "\(p) was looking at the pretty lights."]
        case .boats: return ["Not one of \(p)’s boats made it home.", "\(p)’s navy is now a reef."]
        case .noughts: return ["It’s a children’s game. I’ll be telling everyone.", "Three in a row, and \(p) in a mood."]
        case .fence: return ["My garden’s in bloom. \(p) has a fence.", "\(p) built the fence. I kept the garden."]
        case .lanterns: return ["Every light \(p) had is mine now.", "I turned the whole board on \(p)."]
        case .tug: return ["\(p) should let go sooner next time.", "\(p) is still face down in the mud."]
        case .quickdraw: return ["\(p) blinked. I didn’t.", "\(p) is still waiting for the light."]
        case .rps: return ["I can read \(p)’s mind. It says stone.", "\(p) is very easy to read."]
        case .coasters: return ["\(p) guards a goal like an open door.", "\(p) spent the game fetching the puck."]
        case .ludo: return ["Everyone home. \(p)’s are still walking.", "\(p) says it’s all luck. It isn’t."]
        case .chess: return ["Checkmate. \(p) wants to see the replay.", "I thought two moves ahead. \(p) thought about lunch."]
        case .carrom: return ["\(p) mostly potted the striker.", "The queen’s mine. So is the couch."]
        case .trapswap: return ["\(p) found all three of my traps. With their face.", "\(p) and that boxing glove have met."]
        case .guesswho: return ["I know \(p)’s camera roll better than \(p) does.", "\(p)’s poker face needs work."]
        default: return ["\(p) wants a rematch.", "It wasn’t even close."]
        }
    }

    static func teamQuips(_ k: GameKind) -> [String] {
        switch k {
        case .tied: return ["Tied together. Only one of us kept falling.", "One thread, two climbers, a lot of shouting."]
        case .trustfall: return ["“Jump left.” Their left. Still together, somehow.", "One of us could see the traps. One of us had faith."]
        case .kitchen: return ["Nobody cried. The soup nearly did.", "We can run a kitchen. We can’t agree on dinner."]
        case .movein: return ["We moved in together and the sofa fits.", "Not one argument about the wardrobe. Two about the lamp."]
        case .snack: return ["We robbed a fridge together. Romance.", "Caught whispering, never caught."]
        case .halfway: return ["Crossed eight lanes of traffic for a hug.", "We met in the middle. Eventually."]
        case .copyme: return ["We share one brain cell, and it has a great memory.", "Hug, kiss, boop, repeat."]
        case .doodle: return ["One of us can draw. We’re not saying who.", "“It’s a horse.” It was not a horse."]
        default: return ["We didn’t even argue."]
        }
    }
}
