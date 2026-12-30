import SwiftUI
import SoultiedCore

/*
 * "Juju’s gone to play Trap Swap. Join": a card along the top of whatever you're looking at (a tab, a page, another
 * game, an escape room, a show), the moment your person opens a game or asks you to one. One tap and you're there with
 * them, and the game starts. (What to say comes from SoultiedCore's GameCall.swift.)
 */

@Observable
final class GameCalls {
    static let shared = GameCalls()
    /// calls you've waved away (or answered)
    private(set) var done: Set<String> = []
    /// the game to go to: the main screen opens it
    var go: GameKind?
    /// you've said yes to this one: its screen joins (or asks them) by itself
    var joining: GameKind?
    /// goes up when everything that's open over the tabs should close, to make way
    private(set) var makeWay = 0

    func clear() { makeWay += 1 }

    func later(_ c: GameCall) { done.insert(c.id) }

    func join(_ c: GameCall) {
        // (and the "they're there" call for the same game, when it was an invitation)
        done.insert(c.id)
        joining = c.game
        go = c.game
    }

    func call(_ place: PlaceModel) -> GameCall? {
        if Launch.gameCall, place.myGame != .trapswap, !done.contains("demo") { return GameCall(game: .trapswap, invited: false, id: "demo") }
        guard let c = place.gameCall, !done.contains(c.id) else { return nil }
        // you've just said later to their invitation: no second card because they're still sitting there
        if !c.invited, done.contains(where: { $0.hasPrefix("asked-") }), place.games[c.game].map({ done.contains("asked-\($0.id)") }) ?? false { return nil }
        return c
    }
}

struct GameCallCard: View {
    let place: PlaceModel
    let call: GameCall
    @State private var drag: CGFloat = 0

    var body: some View {
        let who = place.theirName, game = call.game.info.name
        HStack(spacing: 12) {
            // the game's own picture, with them looking out of it
            GamePosterArt(kind: call.game, place: place, animated: false)
                .frame(width: 84)
                .overlay(Rectangle().strokeBorder(Color.ink, lineWidth: 2))
                .overlay(alignment: .bottomTrailing) {
                    BustView(look: place.theirLook ?? Wardrobe.defaultB, size: 34)
                        .background(Color.paperHi)
                        .overlay(Rectangle().strokeBorder(Color.ink, lineWidth: 2))
                        .offset(x: 8, y: 8)
                }
            VStack(alignment: .leading, spacing: 3) {
                Text(call.invited ? "\(who) wants to play" : "\(who)’s gone to play").font(.pxSmall).foregroundStyle(Color.muted)
                Text(game).font(.px(19, 700)).foregroundStyle(Color.inkSoft).lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 8) {
                    Button("Join \(who)") {
                        Haptics.success()
                        GameCalls.shared.join(call)
                    }
                    .buttonStyle(.px(.sage, small: true, wide: true))
                    Button("Later") {
                        Haptics.tap()
                        GameCalls.shared.later(call)
                    }
                    .buttonStyle(.px(.paper, small: true))
                }
                .padding(.top, 3)
            }
            .padding(.leading, 4)
        }
        .padding(12)
        .pxBox(.paper, shadow: true)
        .padding(.horizontal, 12)
        .offset(y: min(0, drag))
        // (pushed back up out of the way)
        .gesture(DragGesture(minimumDistance: 12)
            .onChanged { drag = $0.translation.height }
            .onEnded { v in
                if v.translation.height < -30 { GameCalls.shared.later(call) }
                drag = 0
            })
        .accessibilityElement(children: .contain)
        .accessibilityLabel(call.invited ? "\(who) wants to play \(game)" : "\(who)’s gone to play \(game)")
    }
}

/// the card, over whatever's on the screen
struct GameCallOver: ViewModifier {
    let place: PlaceModel
    @State private var calls = GameCalls.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let c = calls.call(place)
        content
            .overlay(alignment: .top) {
                if let c {
                    GameCallCard(place: place, call: c)
                        .padding(.top, 6)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .id(c.id)
                }
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.4), value: c?.id)
            .onChange(of: c?.id) { _, id in
                guard id != nil else { return }
                Haptics.success()
                Chiptune.shared.game(.go)
            }
    }
}

extension View {
    /// your person going off to play comes up here
    func gameCalls(_ place: PlaceModel) -> some View { modifier(GameCallOver(place: place)) }
}
