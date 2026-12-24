import SwiftUI
import SoultiedCore

/*
 * Moving In on the iPhone (the rules are SoultiedCore's MoveIn.swift, the picture MoveInArt): the well and your home
 * going up beside it, and pads under them: ◀ ▶ to slide, ↻ to turn, ▼ held to bring it down faster, and ⤓ to drop it
 * straight down. Your piece moves here, on your phone (it bumps into your person's where they last said it was); when
 * it lands, the host puts it in the well. On moving day the same pads carry the piano, together.
 */

struct MoveInGameView: View {
    let place: PlaceModel
    var body: some View {
        LiveHost(place: place, kind: .movein, rules: MoveIn(plus: place.allOf(.movein))) { session, now in
            MoveInBoard(place: place, session: session, now: now)
        }
    }
}

private final class MoveInMemory {
    var piece: MoveIn.Piece?
    var at: Double = 0
    var sent: Double = 0
    var restSince: Double = -1
    var soft = false
    /// squares slid so far by the finger on the well
    var dragCols = 0
    var dragStart: CGPoint?
    var hold = 0
    var holdAt: Double = 0
    var repeatAt: Double = 0
    /// your piece that's landed but isn't in the host's well yet
    var pending: (n: Int, kind: MoveIn.Kind, cells: [(Int, Int)])?
    var lines = 0
}

private struct MoveInBoard: View {
    /// on FaceTime: the board starts under its window, with the line along the top beside it (CallWatch.swift)
    @Environment(\.callSlot) private var call
    let place: PlaceModel
    let session: LiveSession<MoveIn>
    let now: Double
    @State private var memory = MoveInMemory()

    private var me: Side { place.mySeat }
    static let down = Glyph(["kkkkkkk", ".kkkkk.", "..kkk..", "...k..."], ["k": "#fbf6ec"])
    static let turnGlyph = Glyph(["..kkkk.", ".k....k", "k.....k", "k...k..", "k..kkk.", ".k.kkkk", "..kk..."], ["k": "#fbf6ec"])
    static let dropGlyph = Glyph(["..kkk..", "..kkk..", "kkkkkkk", ".kkkkk.", "..kkk..", "...k...", "kkkkkkk"], ["k": "#fbf6ec"])

    var body: some View {
        let s = session.state
        let partner = place.theirName
        LiveFrame(place: place, session: session, title: "Moving In",
                  points: ["Two pieces fall at once, one each. Slide, turn and drop yours.", "Every four rows you clear builds a floor of your home.", "Moving day: carry the piano together. It only turns if you both press ↻."],
                  playing: say(("Floor \((s?.floors ?? 0) + 1)", true), (" · \(s?.lines ?? 0) rows", false)), now: now,
                  outcome: { r in outcome(r, s) },
                  coop: { side in note(side, s) },
                  fullBleed: true) {
            poster
        } content: {
            GeometryReader { g in
                let top = max(CallSize.screenTop, 44) + 52
                let bottom = max(g.safeAreaInsets.bottom, 12) + 136
                let boardTop: CGFloat = call.map { max(top + 40, $0.maxY - g.frame(in: .global).minY + 40) } ?? top + 40
                let scale = min(g.size.width / CGFloat(MoveInArt.width), (g.size.height - boardTop - bottom) / CGFloat(MoveInArt.height))
                ZStack(alignment: .top) {
                    Color(hex: "#1d1714").ignoresSafeArea()
                    well(s, scale: scale)
                        .contentShape(Rectangle())
                        .gesture(wellGesture(cell: CGFloat(MoveInArt.C) * scale))
                        .padding(.top, boardTop)
                    // (over the board: the line under the name comes and goes, and was hidden behind it)
                    hud(s, partner)
                        .padding(.top, top)
                        .padding(.trailing, call.map { $0.width + 8 } ?? 0)
                        .allowsHitTesting(false)
                    pads(live: session.stage(now: now) == .play && s?.phase == "play")
                        .padding(.bottom, max(g.safeAreaInsets.bottom, 12) + 8)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .frame(width: g.size.width, height: g.size.height)
            }
        }
        .onChange(of: now) { _, t in advance(t) }
        .onChange(of: s?.lines ?? 0) { _, n in
            if n > memory.lines { Haptics.success() }
            memory.lines = n
        }
    }

    private var poster: some View {
        var board = [Int](repeating: 0, count: MoveIn.cols * MoveIn.rows)
        let kinds: [Int] = [1, 1, 2, 2, 3, 0, 4, 4, 5, 6, 6, 7]
        for r in (MoveIn.rows - 4)..<MoveIn.rows {
            for c in 0..<MoveIn.cols where (c * 7 + r * 3) % 11 != 0 { board[r * MoveIn.cols + c] = kinds[(c + r) % kinds.count] == 0 ? 3 : kinds[(c + r) % kinds.count] }
        }
        let a = MoveInArt.Moving(piece: MoveIn.Piece(kind: .sofa, x: 2, y: 9, n: 0), color: RGB("#ffc94a"), ghost: 14)
        let b = MoveInArt.Moving(piece: MoveIn.Piece(kind: .bed, rot: 0, x: 8, y: 6, n: 0), color: RGB("#7ee0c3"))
        let img = Pixels.image(MoveInArt.paint(board: board, pieces: [a, b], piano: nil, floors: 3, clock: 1))
        return PixelImage(image: img, scale: 0.7).frame(height: 174).clipped()
    }

    /* ---------- the well ---------- */

    private func well(_ s: MoveIn.State?, scale: CGFloat) -> some View {
        let mem = memory
        var board = s?.board ?? [Int](repeating: 0, count: MoveIn.cols * MoveIn.rows)
        if let p = mem.pending, let s, (s.locks[me] ?? 0) <= p.n {
            for (c, r) in p.cells where r >= 0 && r < MoveIn.rows && c >= 0 && c < MoveIn.cols { board[r * MoveIn.cols + c] = p.kind.rawValue }
        }
        var pieces: [MoveInArt.Moving] = []
        if let p = mem.piece { pieces.append(MoveInArt.Moving(piece: p, color: RGB("#ffc94a"), ghost: ghost(board, p))) }
        if let s, let t = s.at[me.other], t.n == (s.locks[me.other] ?? 0) { pieces.append(MoveInArt.Moving(piece: t, color: RGB("#7ee0c3"))) }
        let img = Pixels.image(MoveInArt.paint(board: board, pieces: pieces, piano: s?.piano, floors: s?.floors ?? 0, clock: now / 1000))
        return Group {
            if let img { Image(decorative: img, scale: 1).resizable().interpolation(.none) } else { Color(hex: "#1d1714") }
        }
        .frame(width: CGFloat(MoveInArt.width) * scale, height: CGFloat(MoveInArt.height) * scale)
        .accessibilityLabel("The well, with your piece edged in gold and \(place.theirName)’s in green, and your home beside it, \(s?.floors ?? 0) floors high.")
    }

    private func ghost(_ board: [Int], _ p: MoveIn.Piece) -> Int {
        var y = p.row
        while MoveIn.fits(board, MoveIn.cells(p.kind, rot: p.rot, x: p.x, y: y + 1)) { y += 1 }
        return y
    }

    private func hud(_ s: MoveIn.State?, _ partner: String) -> some View {
        VStack(spacing: 6) {
            HudRow {
                Text("Floor \((s?.floors ?? 0) + 1)")
                    .font(.px(14, 700)).foregroundStyle(.white)
                    .padding(.horizontal, 12).frame(height: 28)
                    .background(Capsule().fill(Color.black.opacity(0.45)))
            } trailing: {
                Text("\(s?.lines ?? 0) rows · next: \(s.map { $0.next(me).name } ?? "")")
                    .font(.px(13, 700)).foregroundStyle(.white).lineLimit(1)
                    .padding(.horizontal, 12).frame(height: 28)
                    .background(Capsule().fill(Color.black.opacity(0.45)))
            }
            .padding(.horizontal, 12)
            if let h = hint(s, partner) {
                Text(h).font(.px(13, 600)).foregroundStyle(.white).multilineTextAlignment(.center)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.45)))
                    .frame(maxWidth: 340)
                    .id(h)
            }
        }
    }

    private func hint(_ s: MoveIn.State?, _ partner: String) -> String? {
        guard let s, s.phase == "play" else { return nil }
        switch s.moving {
        case "wait": return "Moving day! Put your piece down: the piano’s coming."
        case "carry":
            let mine = now - session.local(s.turnAt[me] ?? 0) < MoveIn.bothMs
            let theirs = now - session.local(s.turnAt[me.other] ?? 0) < MoveIn.bothMs
            if mine && !theirs { return "Waiting for \(partner) to press ↻ too…" }
            if theirs && !mine { return "\(partner) wants to turn it: press ↻!" }
            return "Carry the piano together. To turn it, you both press ↻."
        default:
            if session.hostTime(now) - s.phaseAt < 4000 { return "Your pieces are gold, \(partner)’s are green." }
            return nil
        }
    }

    /* ---------- the pads ---------- */

    /// sliding under your left thumb; under your right, Turn (the big one), then Drop and Faster beside it
    private func pads(live: Bool) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            GamePad(glyph: GamePad.left, label: "Slide left", size: 64, caption: "Left", dim: !live) { press(-1, $0) }
            GamePad(glyph: GamePad.right, label: "Slide right", size: 64, caption: "Right", dim: !live) { press(1, $0) }
            Spacer(minLength: 4)
            GamePad(glyph: Self.down, label: "Down faster", size: 52, caption: "Faster", dim: !live) { soft($0) }
            GamePad(glyph: Self.dropGlyph, label: "Drop", size: 52, caption: "Drop", dim: !live) { if $0 { drop() } }
            GamePad(glyph: Self.turnGlyph, label: "Turn", size: 76, caption: "Turn", dim: !live) { if $0 { turn() } }
        }
        .padding(.horizontal, 12)
        .allowsHitTesting(live)
    }

    /// the well itself: tap to turn, drag sideways to slide (a square at a time as your finger goes), drag down for
    /// faster, flick down to drop
    private func wellGesture(cell: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                let mem = memory
                guard session.state?.phase == "play" else { return }
                // (a new finger: iOS may have taken the last one away without its drag ending)
                if mem.dragStart != v.startLocation {
                    mem.dragStart = v.startLocation
                    mem.dragCols = 0
                }
                let cols = Int((v.translation.width / max(1, cell)).rounded(.towardZero))
                while mem.dragCols < cols { slide(1); mem.dragCols += 1 }
                while mem.dragCols > cols { slide(-1); mem.dragCols -= 1 }
                let downward = v.translation.height > cell * 1.5 && abs(v.translation.width) < cell * 1.2
                if downward != mem.soft { soft(downward) }
            }
            .onEnded { v in
                let mem = memory
                defer { mem.dragCols = 0 }
                guard session.stage(now: now) == .play, session.state?.phase == "play" else { return }
                let dx = v.translation.width, dy = v.translation.height
                let flick = v.predictedEndTranslation.height - dy
                if mem.soft { soft(false) }
                if dx * dx + dy * dy < 12 * 12 && mem.dragCols == 0 {
                    turn()
                } else if dy > cell && flick > cell * 4 {
                    drop()
                }
            }
    }

    private func press(_ dir: Int, _ down: Bool) {
        let mem = memory
        if down {
            mem.hold = dir
            mem.holdAt = now
            mem.repeatAt = now + 220
            slide(dir)
        } else if mem.hold == dir {
            mem.hold = 0
        }
    }

    private func soft(_ down: Bool) {
        memory.soft = down
        if down, session.state?.moving == "carry" { session.act(.down) }
    }

    private func slide(_ dir: Int) {
        guard let s = session.state else { return }
        if s.moving == "carry" {
            session.act(.slide(dir))
            return
        }
        guard var p = memory.piece else { return }
        p.x += dir
        if MoveIn.fits(board(s), p.squares, others: MoveIn.theirs(s, me)) {
            memory.piece = p
            memory.restSince = -1
            send(force: true)
        }
    }

    private func turn() {
        guard let s = session.state else { return }
        if s.moving == "carry" {
            Haptics.tap()
            session.act(.turn)
            return
        }
        guard let p = memory.piece else { return }
        let others = MoveIn.theirs(s, me)
        for kick in [0, -1, 1, -2, 2] {
            var q = p
            q.rot = (q.rot + 1) % 4
            q.x += kick
            if MoveIn.fits(board(s), q.squares, others: others) {
                memory.piece = q
                memory.restSince = -1
                Haptics.tap()
                send(force: true)
                return
            }
        }
    }

    private func drop() {
        guard let s = session.state, var p = memory.piece else { return }
        let b = board(s), others = MoveIn.theirs(s, me)
        while MoveIn.fits(b, MoveIn.cells(p.kind, rot: p.rot, x: p.x, y: p.row + 1), others: others) { p.y = Double(p.row + 1) }
        memory.piece = p
        Haptics.tap()
        // straight down onto the furniture lands it now; onto your person's piece, it waits
        if !MoveIn.fits(b, MoveIn.cells(p.kind, rot: p.rot, x: p.x, y: p.row + 1)) { land(s, p) } else { send(force: true) }
    }

    /* ---------- a frame ---------- */

    /// the well as the host has it, with your landed piece in it until the host says so
    private func board(_ s: MoveIn.State) -> [Int] {
        var b = s.board
        if let p = memory.pending, (s.locks[me] ?? 0) <= p.n {
            for (c, r) in p.cells where r >= 0 && r < MoveIn.rows && c >= 0 && c < MoveIn.cols { b[r * MoveIn.cols + c] = p.kind.rawValue }
        }
        return b
    }

    private func advance(_ t: Double) {
        let mem = memory
        let dt = max(0, min(0.1, (t - mem.at) / 1000))
        mem.at = t
        guard let s = session.state, s.phase == "play", session.stage(now: t) == .play, session.hostTime(t) >= s.phaseAt else { return }
        if let p = mem.pending, (s.locks[me] ?? 0) > p.n { mem.pending = nil }
        let n = s.locks[me] ?? 0
        // the next piece: once the last one's in, and not on moving day
        if mem.piece == nil || (mem.piece!.n < n) {
            mem.piece = nil
            if s.holding || mem.pending != nil { return }
            let k = s.next(me)
            mem.piece = MoveIn.Piece(kind: k, x: MoveIn.spawnX(me, k), y: 0, n: n)
            mem.restSince = -1
        }
        guard var p = mem.piece, s.moving != "carry" else { return }
        let b = board(s), others = MoveIn.theirs(s, me)
        // held ◀ or ▶: again and again
        if mem.hold != 0, t >= mem.repeatAt {
            mem.repeatAt = t + 90
            slide(mem.hold)
            p = mem.piece ?? p
        }
        let speed = mem.soft ? max(16, s.fall) : s.fall
        let target = p.y + speed * dt
        var moved = false
        while Double(p.row + 1) <= target, MoveIn.fits(b, MoveIn.cells(p.kind, rot: p.rot, x: p.x, y: p.row + 1), others: others) {
            p.y = Double(p.row + 1)
            moved = true
        }
        if MoveIn.fits(b, MoveIn.cells(p.kind, rot: p.rot, x: p.x, y: p.row + 1), others: others) {
            p.y = target
            mem.restSince = -1
        } else {
            p.y = Double(p.row)
            if mem.restSince < 0 { mem.restSince = t }
            // resting on the furniture long enough: it lands (on your person's piece, it waits for them)
            if t - mem.restSince >= MoveIn.lockMs, !MoveIn.fits(b, MoveIn.cells(p.kind, rot: p.rot, x: p.x, y: p.row + 1)) {
                mem.piece = p
                land(s, p)
                return
            }
        }
        mem.piece = p
        send(force: moved)
    }

    private func land(_ s: MoveIn.State, _ p: MoveIn.Piece) {
        memory.pending = (p.n, p.kind, p.squares)
        memory.piece = nil
        memory.restSince = -1
        Haptics.soft()
        session.act(.land(p))
    }

    private func send(force: Bool) {
        let mem = memory
        guard let p = mem.piece, force || now - mem.sent > 66 else { return }
        mem.sent = now
        session.act(.pos(p), fast: true)
    }

    /* ---------- what's said ---------- */

    private func outcome(_ r: LiveResult, _ s: MoveIn.State?) -> Text {
        if s?.phase == "locked" { return say(("Moved in!", true), (" You \(r.line). Floors past \(MoveIn.freeFloors) come with Soultied Plus.", false)) }
        return say(("Home sweet home.", true), (" You \(r.line).", false))
    }

    private func note(_ side: Side, _ s: MoveIn.State?) -> String {
        guard let s else { return "" }
        if s.moving == "carry" { return "carrying" }
        return "\(s.locks[side] ?? 0) placed"
    }
}
