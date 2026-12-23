import Foundation

/*
 * The music each game plays (src/music/games.json has the same list, and where each one comes from). Loops by Komiku and
 * Loyalty Freak Music, given to the public domain (CC0). scripts/game-audio.mjs gets them ready, soultied.app keeps them,
 * and the app fetches each once (GameMusic.swift).
 */

public struct GameTrack: Equatable, Sendable {
    public let slug: String
    public let title: String
    public let artist: String
    /// exactly how long the loop is (the file has `pad` more at each end, so any stretch this long goes round cleanly)
    public let secs: Double
    /// there's the same music played harder, in step with this (`slug`-intense)
    public var intense = false

    public static let pad = 0.25

    /// its files on soultied.app
    public var files: [String] { intense ? ["\(slug).m4a", "\(slug)-intense.m4a"] : ["\(slug).m4a"] }
    public static func url(_ file: String) -> URL { URL(string: "https://soultied.app/audio/games/\(file)")! }

    public static func of(_ k: GameKind) -> GameTrack { all[k]! }

    public static let all: [GameKind: GameTrack] = [
        // night air, soft
        .fireflies: GameTrack(slug: "night-in-a-seashell", title: "Night in a seashell", artist: "Komiku", secs: 64.0),
        // a sea song
        .boats: GameTrack(slug: "im-on-a-boat", title: "I'm on a boat !", artist: "Komiku", secs: 108.0),
        // a brisk little walk
        .noughts: GameTrack(slug: "walk-of-the-day", title: "Time for the walk of the day", artist: "Komiku", secs: 109.7143),
        // an afternoon in the garden
        .fence: GameTrack(slug: "quiet-saturday", title: "Quiet Saturday", artist: "Komiku", secs: 113.1429),
        // slow and glowing
        .lanterns: GameTrack(slug: "sunset-on-the-beach", title: "Sunset on the beach", artist: "Komiku", secs: 80.0),
        // driving; harder for the last five seconds
        .tug: GameTrack(slug: "road-2", title: "Road 2", artist: "Komiku", secs: 68.0, intense: true),
        // a silly dance-off
        .rps: GameTrack(slug: "dance-contest", title: "Dance contest to the meowsic", artist: "Komiku", secs: 96.0),
        // a standoff
        .quickdraw: GameTrack(slug: "flamenco-circuit", title: "Flamenco Circuit", artist: "Komiku", secs: 118.1539),
        // messing about with instruments
        .doodle: GameTrack(slug: "pick-an-instrument", title: "Pick an instrument, decorate it !", artist: "Komiku", secs: 160.0),
        // a race round the table; faster at match point
        .coasters: GameTrack(slug: "rock-n-roll-circuit", title: "Rock'n Roll Circuit", artist: "Komiku", secs: 92.16),
        // busy and bright; harder when time's short or something's burning
        .kitchen: GameTrack(slug: "road-4", title: "Road 4", artist: "Komiku", secs: 88.0, intense: true),
        // the fair
        .ludo: GameTrack(slug: "weekly-fair", title: "The weekly fair", artist: "Komiku", secs: 80.0),
        // slow, thinking
        .chess: GameTrack(slug: "tea-with-granma", title: "Tea with Granma", artist: "Komiku", secs: 79.0588),
        // an easy afternoon
        .carrom: GameTrack(slug: "little-town", title: "Little town before Big city", artist: "Komiku", secs: 122.4),
        // the climb; harder as the water closes in
        .tied: GameTrack(slug: "cliff-road", title: "Cliff Road", artist: "Komiku", secs: 88.0, intense: true),
        // sly while you set traps, flat out in the race
        .trapswap: GameTrack(slug: "road-1", title: "Road 1", artist: "Komiku", secs: 107.52, intense: true),
        // an old temple
        .trustfall: GameTrack(slug: "the-ruins", title: "The Ruins", artist: "Komiku", secs: 86.4),
        // carrying boxes about
        .movein: GameTrack(slug: "shoe-shop", title: "Shoe shop", artist: "Komiku", secs: 80.0),
        // creeping round a dark house
        .snack: GameTrack(slug: "old-witch-place", title: "The Old Witch Place", artist: "Loyalty Freak Music", secs: 96.0),
        // nipping through traffic
        .halfway: GameTrack(slug: "on-a-scooter", title: "Poupi on a scooter", artist: "Komiku", secs: 67.5377),
        // detective work, on tiptoe
        .guesswho: GameTrack(slug: "treasure-finding", title: "Treasure finding", artist: "Komiku", secs: 80.0),
        // a music box
        .copyme: GameTrack(slug: "music-box", title: "Merfolk Music Box", artist: "Komiku", secs: 63.4641),
    ]
}
