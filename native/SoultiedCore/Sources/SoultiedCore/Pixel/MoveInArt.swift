import Foundation

/*
 * Moving In's well and your home going up beside it (MoveIn.swift): the furniture, a square of 12 pixels at a time
 * in its own colours (a red sofa, a blue bed with its pillow, a wooden table, a green plant stand, a shelf of books,
 * a purple wardrobe, a yellow lamp, and the piano), your piece edged in your colour and your person's in theirs, a
 * dotted outline where yours will land, and the floors you've built, one on top of the other, lit up at night.
 */

public enum MoveInArt {
    public static let C = 12
    static let pad = 4
    static let side = 64
    public static var wellW: Int { MoveIn.cols * C }
    public static var wellH: Int { MoveIn.rows * C }
    public static var width: Int { pad + wellW + pad + 4 + side }
    public static var height: Int { pad + wellH + pad }

    public struct Moving {
        public var piece: MoveIn.Piece
        public var color: RGB
        public var ghost: Int?
        public init(piece: MoveIn.Piece, color: RGB, ghost: Int? = nil) {
            self.piece = piece
            self.color = color
            self.ghost = ghost
        }
    }

    static let colors: [MoveIn.Kind: (base: RGB, motif: RGB)] = [
        .sofa: (RGB("#c4453f"), RGB("#e8826f")),
        .bed: (RGB("#4f86d9"), RGB("#f4f1ea")),
        .table: (RGB("#b8864a"), RGB("#e0b77a")),
        .plant: (RGB("#4f9a5a"), RGB("#9ad37a")),
        .shelf: (RGB("#8a5a3a"), RGB("#e8c96a")),
        .wardrobe: (RGB("#6e4a8a"), RGB("#d8b8f0")),
        .lamp: (RGB("#e0b84a"), RGB("#fff3c4")),
        .piano: (RGB("#2b2430"), RGB("#f4f1ea")),
    ]

    public static func paint(board: [Int], pieces: [Moving], piano: MoveIn.Piece?, floors: Int, clock: Double, flash: [Int] = []) -> PixelBuffer {
        let b = PixelBuffer(width, height)
        // the room behind: a dark warm wall, and the well's wooden frame
        b.rect(0, 0, width, height, RGB("#1d1714"))
        b.rect(0, 0, pad * 2 + wellW, height, RGB("#7a5638"))
        b.rect(1, 1, pad * 2 + wellW - 2, 1, RGB("#a8784e"))
        b.rect(pad, pad, wellW, wellH, RGB("#2e2420"))
        for c in 0..<MoveIn.cols { b.rect(pad + c * C, pad, 1, wellH, RGB("#352a25")) }
        for r in 0..<MoveIn.rows { b.rect(pad, pad + r * C, wellW, 1, RGB("#352a25")) }
        // what's in
        for i in 0..<board.count where board[i] != 0 {
            guard let k = MoveIn.Kind(rawValue: board[i]) else { continue }
            cell(b, i % MoveIn.cols, i / MoveIn.cols, k, edge: nil)
        }
        // rows just cleared: a flash
        for r in flash { b.rect(pad, pad + r * C, wellW, C, RGB("#fff3c4"), 160) }
        // where yours will land (a dotted outline), then the pieces
        for m in pieces {
            guard let g = m.ghost else { continue }
            for (c, r) in MoveIn.cells(m.piece.kind, rot: m.piece.rot, x: m.piece.x, y: g) where r >= 0 { dotted(b, c, r, m.color) }
        }
        for m in pieces {
            for (c, r) in m.piece.squares where r >= 0 { cell(b, c, r, m.piece.kind, edge: m.color) }
        }
        if let p = piano {
            for (c, r) in p.squares where r >= 0 { cell(b, c, r, .piano, edge: RGB("#f4d58a")) }
        }
        building(b, floors: floors, clock: clock)
        return b
    }

    static func cell(_ b: PixelBuffer, _ c: Int, _ r: Int, _ k: MoveIn.Kind, edge: RGB?) {
        guard c >= 0, c < MoveIn.cols, r >= 0, r < MoveIn.rows else { return }
        let x = pad + c * C, y = pad + r * C
        let col = colors[k] ?? (RGB("#888888"), RGB("#cccccc"))
        let light = mix(col.base, RGB(255, 255, 255), 0.25), dark = mix(col.base, RGB(0, 0, 0), 0.35)
        b.rect(x, y, C, C, col.base)
        b.rect(x, y, C, 1, light)
        b.rect(x, y, 1, C, light)
        b.rect(x, y + C - 1, C, 1, dark)
        b.rect(x + C - 1, y, 1, C, dark)
        let m = col.motif
        switch k {
        case .sofa:
            b.rect(x + 2, y + 6, C - 4, 1, dark)
            b.rect(x + 2, y + 3, C - 4, 2, m)
        case .bed:
            b.rect(x + 2, y + 2, 7, 4, m)
            b.rect(x + 2, y + 8, C - 4, 1, dark)
        case .table:
            b.rect(x + 1, y + 3, C - 2, 2, m)
            b.rect(x + 3, y + 5, 1, 5, dark)
            b.rect(x + C - 4, y + 5, 1, 5, dark)
        case .plant:
            b.sprite([".l..l.", "lll.ll", ".llll.", "..k..."], ["l": m, "k": dark], x + 3, y + 3)
        case .shelf:
            for (k2, cc) in [RGB("#e8c96a"), RGB("#c4453f"), RGB("#4f86d9"), RGB("#9ad37a")].enumerated() { b.rect(x + 2 + k2 * 2, y + 2, 1, 4, cc) }
            b.rect(x + 1, y + 6, C - 2, 1, dark)
            b.rect(x + 2, y + 7, 3, 3, RGB("#e0b77a"))
        case .wardrobe:
            b.rect(x + 5, y + 2, 1, C - 4, dark)
            b.rect(x + 4, y + 5, 1, 2, m)
            b.rect(x + 7, y + 5, 1, 2, m)
        case .lamp:
            b.sprite(["..mm..", ".mmmm.", "mmmmmm", "..kk..", "..kk.."], ["m": m, "k": dark], x + 3, y + 2)
        case .piano:
            for kx in 0..<5 { b.rect(x + 1 + kx * 2, y + 7, 1, 3, m) }
            b.rect(x + 1, y + 3, C - 2, 1, RGB("#5a4a60"))
        }
        if let e = edge {
            b.rect(x, y, C, 1, e)
            b.rect(x, y + C - 1, C, 1, e)
            b.rect(x, y, 1, C, e)
            b.rect(x + C - 1, y, 1, C, e)
        }
    }

    static func dotted(_ b: PixelBuffer, _ c: Int, _ r: Int, _ e: RGB) {
        guard c >= 0, c < MoveIn.cols, r >= 0, r < MoveIn.rows else { return }
        let x = pad + c * C, y = pad + r * C
        for k in stride(from: 0, to: C, by: 3) {
            b.set(x + k, y, e, 170)
            b.set(x + k, y + C - 1, e, 170)
            b.set(x, y + k, e, 170)
            b.set(x + C - 1, y + k, e, 170)
        }
    }

    /// your home, going up a floor at a time beside the well
    static func building(_ b: PixelBuffer, floors: Int, clock: Double) {
        let x0 = pad * 2 + wellW + 4, w = side
        // the night sky and the ground
        b.rect(x0, 0, w, height, RGB("#1b2340"))
        for k in 0..<12 {
            let sx = x0 + Int(Halfway.h(k, 3) * Double(w)), sy = Int(Halfway.h(k, 9) * Double(height - 40))
            if (clock + Double(k)).truncatingRemainder(dividingBy: 3) > 0.25 { b.set(sx, sy, RGB("#fff3c4")) }
        }
        let ground = height - 10
        b.rect(x0, ground, w, 10, RGB("#3e5a2e"))
        b.rect(x0, ground, w, 2, RGB("#5a7a3e"))
        let fh = 14, bw = 44, bx = x0 + (w - bw) / 2
        let shown = min(floors, (ground - 20) / fh)
        for f in 0..<shown {
            let y = ground - (f + 1) * fh
            b.rect(bx, y, bw, fh, f % 2 == 0 ? RGB("#e8d8b8") : RGB("#dccaa6"))
            b.rect(bx, y + fh - 1, bw, 1, RGB("#b8a07a"))
            // two windows a floor, lit
            for wx in [bx + 7, bx + bw - 15] {
                let on = Halfway.h(f, wx) > 0.15 || floors == f + 1
                b.rect(wx, y + 4, 8, 7, RGB("#5a3f2c"))
                b.rect(wx + 1, y + 5, 6, 5, on ? RGB("#ffd76a") : RGB("#3a3a5a"))
                b.rect(wx + 4, y + 5, 1, 5, RGB("#5a3f2c"))
            }
            // the ground floor's door
            if f == 0 { b.rect(bx + bw / 2 - 3, y + 4, 6, fh - 4, RGB("#8a4b3a")) }
        }
        // the roof on top
        let ry = ground - shown * fh
        if shown > 0 { for k in 0..<8 { b.rect(bx - 3 + k, ry - 1 - k, bw + 6 - k * 2, 1, RGB("#a8574b")) } }
        if floors == 0 {
            // just the plot: a sign
            b.rect(bx + bw / 2 - 1, ground - 12, 2, 12, RGB("#7a5638"))
            b.rect(bx + bw / 2 - 9, ground - 18, 18, 8, RGB("#e8d8b8"))
        }
    }
}
