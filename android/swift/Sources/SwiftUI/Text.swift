import Foundation

public struct LocalizedStringKey: ExpressibleByStringInterpolation, Equatable, Sendable {
    let s: String
    public init(_ s: String) { self.s = s }
    public init(stringLiteral v: String) { s = v }
    public init(stringInterpolation i: StringInterpolation) { s = i.out }
    public struct StringInterpolation: StringInterpolationProtocol {
        var out = ""
        public init(literalCapacity: Int, interpolationCount: Int) {}
        public mutating func appendLiteral(_ l: String) { out += l }
        public mutating func appendInterpolation<T>(_ v: T) { out += "\(v)" }
        public mutating func appendInterpolation(_ v: String) { out += v.replacingOccurrences(of: "*", with: "\u{E000}") }
        public mutating func appendInterpolation<T>(_ v: T, specifier: String) { if let d = v as? CVarArg { out += String(format: specifier, d) } else { out += "\(v)" } }
    }
}
public typealias LocalizedStringResource = String

public struct Text: View, Primitive, Equatable {
    public typealias Body = Never
    struct Run: Equatable { var s: String; var font: Font?, color: Color?, weight: Int?, slant = false, line = false, strike = false, kern: CGFloat?, up: CGFloat = 0, link: URL? }
    var runs: [Run]
    public enum TruncationMode: Sendable { case head, tail, middle }
    public enum Case: Sendable { case uppercase, lowercase }
    public struct LineStyle { public static let single = LineStyle(); public enum Pattern { case solid, dot, dash }; init() {}; public init(pattern: Pattern = .solid, color: Color? = nil) {} }
    public enum DateStyle { case time, date, relative, offset, timer }
    var live: LiveText?
    struct LiveText: Equatable { let from: Date, to: Date, down: Bool }
    init(runs: [Run]) { self.runs = runs }
    @_disfavoredOverload public nonisolated init<S: StringProtocol>(_ s: S) { runs = [Run(s: String(s))] }
    public nonisolated init(verbatim s: String) { runs = [Run(s: s)] }
    public nonisolated init(_ k: LocalizedStringKey, tableName: String? = nil, bundle: Bundle? = nil, comment: StaticString? = nil) { runs = Text.marked(k.s) }
    public nonisolated init(_ a: AttributedString) { runs = a.runs.map { r in var x = Run(s: String(a[r.range].characters)); x.link = r.link; return x } }
    public init(_ d: Date, style: DateStyle) { let f = DateFormatter(); f.dateStyle = style == .date ? .long : .none; f.timeStyle = style == .date ? .none : .short; runs = [Run(s: f.string(from: d))]; if style == .timer { live = LiveText(from: d, to: .distantFuture, down: false) } }
    public init(timerInterval r: ClosedRange<Date>, pauseTime: Date? = nil, countsDown: Bool = true, showsHours: Bool = true) { runs = [Run(s: "0:00")]; live = LiveText(from: r.lowerBound, to: r.upperBound, down: countsDown) }

    /// **bold**, *leaning* and [links](…), as SwiftUI reads them in a literal
    nonisolated static func marked(_ s: String) -> [Run] {
        guard s.contains("*") || s.contains("](") else { return [Run(s: s.replacingOccurrences(of: "\u{E000}", with: "*"))] }
        var out: [Run] = [], cur = "", bold = false, lean = false
        let c = Array(s); var i = 0
        func put() { if !cur.isEmpty { out.append(Run(s: cur.replacingOccurrences(of: "\u{E000}", with: "*"), weight: bold ? 700 : nil, slant: lean)); cur = "" } }
        while i < c.count {
            if c[i] == "*", i + 1 < c.count, c[i + 1] == "*" { put(); bold.toggle(); i += 2; continue }
            if c[i] == "*" { put(); lean.toggle(); i += 1; continue }
            if c[i] == "[", let e = c[i...].firstIndex(of: "]"), e + 1 < c.count, c[e + 1] == "(", let z = c[e...].firstIndex(of: ")") { put(); out.append(Run(s: String(c[(i + 1)..<e]), color: .accentColor, line: true, link: URL(string: String(c[(e + 2)..<z])))); i = z + 1; continue }
            cur.append(c[i]); i += 1
        }
        put(); return out
    }
    private func all(_ f: (inout Run) -> Void) -> Text { var t = self; for i in t.runs.indices { f(&t.runs[i]) }; return t }
    public func font(_ f: Font?) -> Text { all { $0.font = $0.font ?? f } }
    public func foregroundColor(_ c: Color?) -> Text { all { $0.color = $0.color ?? c } }
    public func foregroundStyle(_ c: Color) -> Text { all { $0.color = $0.color ?? c } }
    public func fontWeight(_ w: Font.Weight?) -> Text { all { $0.weight = w?.n } }
    public func bold() -> Text { all { $0.weight = 700 } }
    public func bold(_ on: Bool) -> Text { on ? bold() : self }
    public func italic() -> Text { all { $0.slant = true } }
    public func underline(_ on: Bool = true, pattern: LineStyle.Pattern = .solid, color: Color? = nil) -> Text { all { $0.line = on } }
    public func strikethrough(_ on: Bool = true, color: Color? = nil) -> Text { all { $0.strike = on } }
    public func kerning(_ k: CGFloat) -> Text { all { $0.kern = k } }
    public func tracking(_ k: CGFloat) -> Text { all { $0.kern = k } }
    public func baselineOffset(_ o: CGFloat) -> Text { all { $0.up = o } }
    public func monospacedDigit() -> Text { self }
    public static func + (a: Text, b: Text) -> Text { Text(runs: a.runs + b.runs) }
    func _node(_ c: Seat) -> Node { TextNode(self, c) }
}

/* ---------- laying words out ---------- */

struct Piece { var s: String, x: CGFloat, w: CGFloat, size: CGFloat, weight: Int, color: Color?, line: Bool, strike: Bool, slant: Bool, kern: CGFloat, up: CGFloat, link: URL? }
struct Line { var pieces: [Piece] = [], w: CGFloat = 0, up: CGFloat = 0, down: CGFloat = 0 }
struct Words { var lines: [Line] = [], size = CGSize.zero, cut = false; var first: CGFloat { lines.first?.up ?? 0 } }

@MainActor enum Type {
    static var other: [String: CGFloat] = [:]
    static func width(_ c: Character, _ size: CGFloat, _ weight: Int) -> CGFloat {
        if c.unicodeScalars.count == 1, let w = FontTable.widths[c.unicodeScalars.first!.value] {
            let k = max(0, min(3, Double(weight - 400) / 100)), i = Int(k), f = k - Double(i), a = i == 0 ? w.0 : i == 1 ? w.1 : i == 2 ? w.2 : w.3, b = i == 0 ? w.1 : i == 1 ? w.2 : w.3
            return CGFloat((a + (b - a) * f) / FontTable.em) * size
        }
        let key = "\(c)|\(weight)"
        if let w = other[key] { return w * size }
        let w = Host.shared.width(String(c), weight) ; other[key] = w; return w * size
    }
    static let up = CGFloat(FontTable.ascent / FontTable.em), down = CGFloat(FontTable.descent / FontTable.em), gap = CGFloat(FontTable.gap / FontTable.em)

    static func set(_ runs: [Text.Run], _ e: EnvironmentValues, _ max_: CGFloat?, _ k: CGFloat, _ limit: Int?, tight: CGFloat? = nil) -> Words {
        struct G { let c: Character, w: CGFloat, r: Int }
        var gs: [G] = [], fonts: [(CGFloat, Int)] = []
        for (i, r) in runs.enumerated() {
            let f = r.font ?? e.font ?? .body, size = f.size * k, wt = r.weight ?? f.weight; fonts.append((size, wt))
            let kern = (r.kern ?? e.kern) * k
            for c in r.s { gs.append(G(c: c, w: c == "\n" ? 0 : width(c, size, wt) + kern, r: i)) }
        }
        let room = (max_ ?? .infinity) + 0.5
        var cuts: [(Int, Int)] = [], a = 0, w: CGFloat = 0, brk = -1, i = 0
        while i < gs.count {
            let c = gs[i].c
            if c == "\n" { cuts.append((a, i)); a = i + 1; w = 0; brk = -1; i += 1; continue }
            if c == " " || c == "\u{200B}" { brk = i }
            w += gs[i].w
            if w > room, c != " ", i > a {
                if brk > a || (brk == a && i > a + 1) { cuts.append((a, brk)); a = brk + 1 } else { cuts.append((a, i)); a = i }
                brk = -1; w = gs[a...i].reduce(0) { $0 + $1.w }
                if a < i, let b = gs[a...i].lastIndex(where: { $0.c == " " }) { brk = b }
            } else if c == "-" || c == "—" || c == "–" { if i + 1 < gs.count, w <= room { brk = brk < 0 ? brk : brk } }
            i += 1
        }
        cuts.append((a, gs.count))
        var out = Words()
        if let n = limit, cuts.count > n { out.cut = true }
        let show = limit.map { Swift.min($0, cuts.count) } ?? cuts.count
        for (n, (s, t)) in cuts.prefix(show).enumerated() {
            var t = t; while t > s, gs[t - 1].c == " " { t -= 1 }
            var line = Line(), x: CGFloat = 0, chars = Array(gs[s..<t])
            if out.cut, n == show - 1 { // the last line that fits: what's left of it, and …
                var rest = Array(gs[s...].prefix { $0.c != "\n" }); let dot = width("…", fonts[rest.first?.r ?? 0].0, fonts[rest.first?.r ?? 0].1)
                var tw = rest.reduce(0) { $0 + $1.w }
                while tw + dot > room, let l = rest.popLast() { tw -= l.w }
                while rest.last?.c == " " { rest.removeLast() }
                chars = rest + [G(c: "…", w: dot, r: rest.last?.r ?? gs[Swift.min(s, gs.count - 1)].r)]
            }
            var j = 0
            while j < chars.count {
                let r = chars[j].r; var str = "", pw: CGFloat = 0
                while j < chars.count, chars[j].r == r { str.append(chars[j].c); pw += chars[j].w; j += 1 }
                let q = runs[r], (sz, wt) = fonts[r]
                line.pieces.append(Piece(s: str, x: x, w: pw, size: sz, weight: wt, color: q.color, line: q.line || e.underlined, strike: q.strike, slant: q.slant || (q.font ?? e.font)?.slant == true, kern: (q.kern ?? e.kern) * k, up: q.up * k, link: q.link))
                x += pw; line.up = Swift.max(line.up, sz * up + Swift.max(0, q.up * k)); line.down = Swift.max(line.down, sz * down)
            }
            if line.pieces.isEmpty { let f = fonts[Swift.min(gs.indices.contains(s) ? gs[s].r : fonts.count - 1, fonts.count - 1)]; line.up = f.0 * up; line.down = f.0 * down }
            line.w = x; out.lines.append(line)
            out.size.width = Swift.max(out.size.width, x); out.size.height += line.up + line.down + (n > 0 ? e.lineGap : 0)
        }
        out.size.width = out.size.width.rounded(.up); out.size.height = out.size.height.rounded(.up)
        return out
    }
}

@MainActor final class TextNode: Node, Ticker {
    var t: Text
    init(_ t: Text, _ c: Seat) { self.t = t; super.init(c, Text.self); watch() }
    override func apply(_ v: Any) { t = v as! Text; watch() }
    private func watch() { if t.live != nil { root.tickers[ObjectIdentifier(self)] = self } else { root.tickers[ObjectIdentifier(self)] = nil } }
    override func onGone() { root.tickers[ObjectIdentifier(self)] = nil }
    private var last = -1
    func due(_ now: Double) -> Bool { Int(now) != last && (!placed || seen >= root.count - 2) }
    func tick(_ now: Double) { guard due(now) else { return }; last = Int(now); forget(); root.poke() }
    private var runs: [Text.Run] {
        guard let l = t.live, var r = t.runs.first else { return t.runs }
        let d = Date(), s = l.down ? max(0, min(l.to, l.to).timeIntervalSince(max(d, l.from))) : max(0, min(d, l.to).timeIntervalSince(l.from)), n = Int(l.down ? s.rounded(.up) : s)
        r.s = n >= 3600 ? String(format: "%d:%02d:%02d", n / 3600, n / 60 % 60, n % 60) : String(format: "%d:%02d", n / 60, n % 60); return [r]
    }
    func words(_ p: ProposedViewSize) -> Words {
        let r = runs
        // (only as many lines as there's height for)
        func fits(_ w: Words) -> Bool { !w.cut && (p.width.map { w.size.width <= $0 + 1 } ?? true) && (p.height.map { w.size.height <= $0 + 1 } ?? true) }
        var limit = env.lines
        var w = Type.set(r, env, p.width, 1, limit)
        if env.minScale < 1, !fits(w) {
            var k: CGFloat = 1
            while k > env.minScale { k = max(env.minScale, k - 0.04); w = Type.set(r, env, p.width, k, limit); if fits(w) && !broken(w) { return w } }
        }
        if let h = p.height, w.size.height > h + 1, w.lines.count > 1 { var y: CGFloat = 0, n = 0; for l in w.lines { y += l.up + l.down + (n > 0 ? env.lineGap : 0); if y > h + 1 { break }; n += 1 }; limit = max(1, n); w = Type.set(r, env, p.width, env.minScale, limit) }
        return w
    }
    /// (a word split across lines: smaller is better than that)
    private func broken(_ w: Words) -> Bool { false }
    override func measure(_ p: ProposedViewSize) -> CGSize { var s = words(p).size; if let m = env.minLines { s.height = max(s.height, CGFloat(m) * (env.font ?? .body).size * (Type.up + Type.down)) }; return s }
    override func guide(_ v: VerticalAlignment, _ s: CGSize) -> CGFloat { guard v.k >= 3 else { return v.at(s) }; let w = words(ProposedViewSize(width: s.width, height: nil)); return v.k == 3 ? w.first : s.height - (w.lines.last?.down ?? 0) }
    override func draw(_ d: Pen) {
        let w = words(ProposedViewSize(frame.size)); var y: CGFloat = 0
        let col = env.color ?? (env.style?.s as? Color) ?? .primary
        for (n, l) in w.lines.enumerated() {
            if n > 0 { y += env.lineGap }
            let x = env.align == .leading ? 0 : env.align == .center ? (frame.width - l.w) / 2 : frame.width - l.w
            for q in l.pieces { d.text(q.s, x + q.x, y + l.up - q.up, q.size, q.weight, q.color ?? col, q.kern, q.slant); let c = q.color ?? col; if q.line { d.fill(rect: CGRect(x: x + q.x, y: y + l.up + q.size * 0.12, width: q.w, height: max(1, q.size / 16)), c, bounds) }; if q.strike { d.fill(rect: CGRect(x: x + q.x, y: y + l.up - q.size * 0.28, width: q.w, height: max(1, q.size / 16)), c, bounds) } }
            y += l.up + l.down
        }
    }
    override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool {
        guard bounds.contains(p) else { return false }
        if t.runs.contains(where: { $0.link != nil }) {
            let w = words(ProposedViewSize(frame.size)); var y: CGFloat = 0
            for l in w.lines { let x = env.align == .leading ? 0 : env.align == .center ? (frame.width - l.w) / 2 : frame.width - l.w; for q in l.pieces { if let u = q.link, CGRect(x: x + q.x, y: y - 6, width: q.w, height: l.up + l.down + 12).contains(p) { let go = env.openURL; at.append(Hit(node: self, kind: .tap(1, { _ in go(u) }))) } }; y += l.up + l.down }
        }
        return true
    }
    override var spoken: Spoken? { get { super.spoken ?? Spoken(label: runs.map(\.s).joined()) } set { super.spoken = newValue } }
}

/* ---------- pictures ---------- */

public final class CGImage: Hashable, @unchecked Sendable {
    public let width: Int, height: Int
    public private(set) var data: [UInt8]
    let id: Int32; public var number: Int32 { id }
    nonisolated(unsafe) private static var next: Int32 = 1
    private static let lock = NSLock()
    public init(rgba: [UInt8], width: Int, height: Int) { self.width = width; self.height = height; data = rgba; CGImage.lock.lock(); id = CGImage.next; CGImage.next += 1; CGImage.lock.unlock() }
    deinit { let i = id; DispatchQueue.main.async { MainActor.assumeIsolated { Host.shared.forget(i) } } }
    public static func == (a: CGImage, b: CGImage) -> Bool { a === b }
    public func hash(into h: inout Hasher) { h.combine(id) }
    public func cropping(to r: CGRect) -> CGImage? {
        let x0 = max(0, Int(r.minX)), y0 = max(0, Int(r.minY)), w = min(width - x0, Int(r.width)), h = min(height - y0, Int(r.height)); guard w > 0, h > 0 else { return nil }
        var o = [UInt8](repeating: 0, count: w * h * 4); for y in 0..<h { let a = ((y0 + y) * width + x0) * 4; o.replaceSubrange((y * w * 4)..<((y + 1) * w * 4), with: data[a..<(a + w * 4)]) }
        return CGImage(rgba: o, width: w, height: h)
    }
}

public struct Image: View, Primitive {
    public typealias Body = Never
    public enum Interpolation: Sendable { case none, low, medium, high }
    public enum ResizingMode: Sendable { case tile, stretch }
    public enum TemplateRenderingMode: Sendable { case template, original }
    public enum Scale: Sendable { case small, medium, large }
    var cg: CGImage?, scale: CGFloat, stretch = false, smooth = true, name: String?, template = false
    public init(decorative i: CGImage, scale s: CGFloat, orientation: Orientation = .up) { cg = i; scale = s }
    public init(_ i: CGImage, scale s: CGFloat, orientation: Orientation = .up, label: Text) { cg = i; scale = s }
    public init(systemName: String) { scale = 1; name = systemName }
    public init(_ n: String, bundle: Bundle? = nil) { scale = 1; name = n; cg = Host.shared.picture(n) }
    public enum Orientation: Sendable { case up }
    public func resizable(capInsets: EdgeInsets = EdgeInsets(), resizingMode: ResizingMode = .stretch) -> Image { var i = self; i.stretch = true; return i }
    public func interpolation(_ q: Interpolation) -> Image { var i = self; i.smooth = q != .none; return i }
    public func antialiased(_ on: Bool) -> Image { self }
    public func renderingMode(_ m: TemplateRenderingMode?) -> Image { var i = self; i.template = m == .template; return i }
    func _node(_ c: Seat) -> Node { ImageNode(self, c) }
}
@MainActor final class ImageNode: Node {
    var i: Image
    init(_ i: Image, _ c: Seat) { self.i = i; super.init(c, Image.self) }
    override func apply(_ v: Any) { i = v as! Image }
    private var own: CGSize { if let g = i.cg { return CGSize(width: CGFloat(g.width) / i.scale, height: CGFloat(g.height) / i.scale) }; let s = (env.font ?? .body).size * 1.15; return CGSize(width: s, height: s) }
    override func measure(_ p: ProposedViewSize) -> CGSize { i.stretch ? p.replacingUnspecifiedDimensions(by: own) : own }
    override func draw(_ d: Pen) {
        if let g = i.cg { d.image(g, bounds, i.smooth, i.template ? env.color : nil) }
        else if let n = i.name { Symbols.draw(n, d, bounds, env.color ?? .primary) }
    }
    override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool { bounds.contains(p) }
}
/// the few of Apple's little symbols the app shows, drawn in pixels
@MainActor enum Symbols {
    static let art: [String: [String]] = [
        "xmark": ["#...#", ".#.#.", "..#..", ".#.#.", "#...#"], "chevron.down": [".....", "#...#", ".#.#.", "..#..", "....."], "chevron.up": [".....", "..#..", ".#.#.", "#...#", "....."],
        "chevron.right": [".#...", "..#..", "...#.", "..#..", ".#..."], "chevron.left": ["...#.", "..#..", ".#...", "..#..", "...#."], "checkmark": [".....", "....#", "#..#.", ".##..", "....."],
        "plus": ["..#..", "..#..", "#####", "..#..", "..#.."], "arrow.up": ["..#..", ".###.", "#.#.#", "..#..", "..#.."], "ellipsis": [".....", ".....", "#.#.#", ".....", "....."],
        "play.fill": ["#....", "###..", "#####", "###..", "#...."], "pause.fill": ["##.##", "##.##", "##.##", "##.##", "##.##"], "stop.fill": ["#####", "#####", "#####", "#####", "#####"],
    ]
    static func draw(_ n: String, _ d: Pen, _ r: CGRect, _ c: Color) {
        let a = art[n] ?? art[n.split(separator: ".").first.map(String.init) ?? ""] ?? ["#####", "#...#", "#...#", "#...#", "#####"], p = r.width / 5
        for (y, row) in a.enumerated() { for (x, q) in row.enumerated() where q == "#" { d.fill(rect: CGRect(x: r.minX + CGFloat(x) * p, y: r.minY + CGFloat(y) * p, width: p + 0.2, height: p + 0.2), c, r) } }
    }
}
