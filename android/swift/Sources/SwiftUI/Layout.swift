import Foundation

/* ---------- wrapping one view: a node with one thing inside ---------- */

@MainActor class WrapNode: Node {
    var parts: [Node] = []
    var inner: Node? { parts.first }
    override var inOrder: [Node] { parts }
    func put<V: View>(_ v: V, _ e: EnvironmentValues? = nil) { child(0, v, e) }
    func find() { parts = kids.flatMap(\.leaves) }
    override func measure(_ p: ProposedViewSize) -> CGSize { find(); return many(p) }
    /// (more than one thing inside: they stand in a column, as SwiftUI's own wrappers do for a bare list)
    final func many(_ p: ProposedViewSize) -> CGSize {
        if parts.count == 1 { return parts[0].size(p) }
        var w: CGFloat = 0, h: CGFloat = 0
        for k in parts { let s = k.size(p); w = max(w, s.width); h += s.height }
        return CGSize(width: w, height: h)
    }
    final func putInside(_ r: CGRect, _ p: ProposedViewSize) {
        if parts.isEmpty { find() }
        if parts.count == 1 { parts[0].place(r, p); return }
        var y = r.minY
        for k in parts { let s = k.size(p); k.place(CGRect(x: r.minX, y: y, width: s.width, height: s.height), p); y += s.height }
    }
    override func arrange(_ p: ProposedViewSize) { find(); putInside(bounds, p) }
    override func guide(_ v: VerticalAlignment, _ s: CGSize) -> CGFloat { v.k < 3 ? v.at(s) : (inner.map { $0.guide(v, $0.frame.size == .zero ? s : $0.frame.size) + ($0.placed ? $0.frame.minY : 0) } ?? s.height) }
}

/// one line per wrapper: what it keeps, and how it sizes, places, draws and feels
struct Wrap<C: View, K>: View, Primitive {
    typealias Body = Never
    let content: C, k: K, make: @MainActor (Wrap<C, K>, Seat) -> Node
    func _node(_ c: Seat) -> Node { make(self, c) }
}
@MainActor class KNode<C: View, K>: WrapNode {
    var k: K
    required init(_ v: Wrap<C, K>, _ c: Seat) { k = v.k; super.init(c, Wrap<C, K>.self); setup(); put(v.content, inside(env)) }
    override func apply(_ x: Any) { let v = x as! Wrap<C, K>; let old = k; k = v.k; changed(old); put(v.content, inside(env)) }
    func setup() {}
    func changed(_ old: K) {}
    func inside(_ e: EnvironmentValues) -> EnvironmentValues { e }
}
/// the same, for things that take no part in layout
@MainActor class CNode<C: View, K>: ClearNode {
    var k: K
    required init(_ v: Wrap<C, K>, _ c: Seat) { k = v.k; super.init(c, Wrap<C, K>.self); setup(); child(0, v.content, inside(env)) }
    override func apply(_ x: Any) { let v = x as! Wrap<C, K>; let old = k; k = v.k; changed(old); child(0, v.content, inside(env)) }
    func setup() {}
    func changed(_ old: K) {}
    func inside(_ e: EnvironmentValues) -> EnvironmentValues { e }
}
extension View { func wrap<K>(_ k: K, _ m: @escaping @MainActor (Wrap<Self, K>, Seat) -> Node) -> Wrap<Self, K> { Wrap(content: self, k: k, make: m) } }

/* ---------- padding, frames, offsets ---------- */

struct Pad { var e: EdgeInsets }
@MainActor final class PadNode<C: View>: KNode<C, Pad> {
    override func measure(_ p: ProposedViewSize) -> CGSize { find(); let e = k.e, s = many(ProposedViewSize(width: p.width.map { max(0, $0 - e.w) }, height: p.height.map { max(0, $0 - e.h) })); return CGSize(width: max(0, s.width + e.w), height: max(0, s.height + e.h)) }
    override func arrange(_ p: ProposedViewSize) { find(); let e = k.e; putInside(CGRect(x: e.leading, y: e.top, width: frame.width - e.w, height: frame.height - e.h), ProposedViewSize(width: p.width.map { max(0, $0 - e.w) }, height: p.height.map { max(0, $0 - e.h) })) }
}
struct Fixed { var w: CGFloat?; var h: CGFloat?; var a: Alignment }
@MainActor final class FixedNode<C: View>: KNode<C, Fixed> {
    var mw = Moving(0), mh = Moving(0)
    override func setup() { mw = Moving(Double(k.w ?? 0)); mh = Moving(Double(k.h ?? 0)) }
    override func changed(_ o: Fixed) { if k.w != o.w { if o.w != nil { mw.go(Double(k.w ?? 0), root.now) } else { mw = Moving(Double(k.w ?? 0)) } }; if k.h != o.h { if o.h != nil { mh.go(Double(k.h ?? 0), root.now) } else { mh = Moving(Double(k.h ?? 0)) } } }
    private var now: (CGFloat?, CGFloat?) { if mw.live(root.now) || mh.live(root.now) { root.moving = true; root.resizing = true }; return (k.w == nil ? nil : CGFloat(mw.value(root.now)), k.h == nil ? nil : CGFloat(mh.value(root.now))) }
    override func measure(_ p: ProposedViewSize) -> CGSize { find(); let (w, h) = now; if let w, let h { return CGSize(width: max(0, w), height: max(0, h)) }; let s = many(ProposedViewSize(width: w ?? p.width, height: h ?? p.height)); return CGSize(width: w ?? s.width, height: h ?? s.height) }
    override func arrange(_ p: ProposedViewSize) { find(); let (w, h) = now; let q = ProposedViewSize(width: w ?? p.width, height: h ?? p.height); putInside(fit(many(q), k.a), q) }
}
extension Node {
    /// where something this big sits in this node
    func fit(_ s: CGSize, _ a: Alignment, in r: CGRect? = nil) -> CGRect { let b = r ?? bounds; return CGRect(x: b.minX + a.horizontal.at(b.size) - a.horizontal.at(s), y: b.minY + VerticalAlignment(k: min(a.vertical.k, 3) == 3 ? 0 : a.vertical.k).at(b.size) - VerticalAlignment(k: min(a.vertical.k, 3) == 3 ? 0 : a.vertical.k).at(s), width: s.width, height: s.height) }
}
struct Flex { var minW: CGFloat?; var idealW: CGFloat?; var maxW: CGFloat?; var minH: CGFloat?; var idealH: CGFloat?; var maxH: CGFloat?; var a: Alignment }
@MainActor final class FlexNode<C: View>: KNode<C, Flex> {
    private func ask(_ p: CGFloat?, _ lo: CGFloat?, _ id: CGFloat?, _ hi: CGFloat?) -> CGFloat? { guard let p = p ?? id else { return nil }; return min(max(p, lo ?? 0), hi ?? .infinity) }
    private func end(_ p: CGFloat?, _ c: CGFloat, _ lo: CGFloat?, _ hi: CGFloat?) -> CGFloat {
        // SwiftUI's rule: with a limit on a side, take what's offered within it; without, be as big as what's inside
        guard let p else { return min(max(c, lo ?? 0), hi ?? .infinity) }
        let a = lo ?? min(c, hi ?? .infinity), b = hi ?? max(c, lo ?? 0)
        let v = min(max(p, a), max(a, b))
        return v.isFinite ? v : c
    }
    private func q(_ p: ProposedViewSize) -> ProposedViewSize { ProposedViewSize(width: ask(p.width, k.minW, k.idealW, k.maxW), height: ask(p.height, k.minH, k.idealH, k.maxH)) }
    override func measure(_ p: ProposedViewSize) -> CGSize {
        find(); let s = many(q(p))
        return CGSize(width: k.minW == nil && k.maxW == nil ? s.width : end(p.width, s.width, k.minW, k.maxW), height: k.minH == nil && k.maxH == nil ? s.height : end(p.height, s.height, k.minH, k.maxH))
    }
    override func arrange(_ p: ProposedViewSize) { find(); let w = q(ProposedViewSize(width: k.minW == nil && k.maxW == nil ? p.width : frame.width, height: k.minH == nil && k.maxH == nil ? p.height : frame.height)); putInside(fit(many(w), k.a), w) }
}
struct FixSize { var h: Bool, v: Bool }
@MainActor final class FixSizeNode<C: View>: KNode<C, FixSize> {
    private func q(_ p: ProposedViewSize) -> ProposedViewSize { ProposedViewSize(width: k.h ? nil : p.width, height: k.v ? nil : p.height) }
    override func measure(_ p: ProposedViewSize) -> CGSize { find(); return many(q(p)) }
    override func arrange(_ p: ProposedViewSize) { find(); putInside(bounds, q(p)) }
}
struct Ratio { var r: CGFloat?; var fill: Bool }
@MainActor final class RatioNode<C: View>: KNode<C, Ratio> {
    private func box(_ p: ProposedViewSize) -> CGSize {
        let r: CGFloat; if let x = k.r { r = x } else { let s = many(.unspecified); r = s.height > 0 ? s.width / s.height : 1 }
        switch (p.width, p.height) {
        case (nil, nil): let s = many(.unspecified); return CGSize(width: s.width, height: s.width / r)
        case (let w?, nil): return CGSize(width: w, height: w / r)
        case (nil, let h?): return CGSize(width: h * r, height: h)
        case (let w?, let h?): if !w.isFinite && !h.isFinite { return many(.unspecified) }; return (w / r <= h) != k.fill ? CGSize(width: w, height: w / r) : CGSize(width: h * r, height: h)
        }
    }
    override func measure(_ p: ProposedViewSize) -> CGSize { find(); return many(ProposedViewSize(box(p))) }
    override func arrange(_ p: ProposedViewSize) { find(); let q = ProposedViewSize(box(p)); putInside(fit(many(q), .center), q) }
}
/// a thing that says for itself which of its points lines up with the others'
@MainActor final class GuideNode<C: View>: KNode<C, (ViewDimensions) -> CGSize> {
    override func arrange(_ p: ProposedViewSize) { find(); let d = k(ViewDimensions(width: frame.width, height: frame.height)); putInside(bounds.offsetBy(dx: d.width, dy: d.height), p) }
}
struct Off { var x: CGFloat, y: CGFloat }
@MainActor final class OffNode<C: View>: KNode<C, Off> {
    var mx = Moving(0), my = Moving(0)
    override func setup() { mx = Moving(Double(k.x)); my = Moving(Double(k.y)) }
    override func changed(_ o: Off) { mx.go(Double(k.x), root.now); my.go(Double(k.y), root.now) }
    var at: CGPoint { CGPoint(x: mx.value(root.now), y: my.value(root.now)) }
    override func draw(_ d: Pen) { if mx.live(root.now) || my.live(root.now) { root.moving = true }; d.push(at.x, at.y); super.draw(d); d.pop() }
    override func fromParent(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x - frame.minX - k.x, y: p.y - frame.minY - k.y) }
    override func toParent(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + frame.minX + k.x, y: p.y + frame.minY + k.y) }
}
@MainActor final class PosNode<C: View>: KNode<C, CGPoint> {
    var mx = Moving(0), my = Moving(0)
    override func setup() { mx = Moving(Double(k.x)); my = Moving(Double(k.y)) }
    override func changed(_ o: CGPoint) { mx.go(Double(k.x), root.now); my.go(Double(k.y), root.now) }
    override func measure(_ p: ProposedViewSize) -> CGSize { find(); return p.replacingUnspecifiedDimensions(by: many(p)) }
    override func arrange(_ p: ProposedViewSize) { find(); let q = ProposedViewSize(frame.size), s = many(q); if mx.live(root.now) || my.live(root.now) { root.moving = true; root.resizing = true }; putInside(CGRect(x: mx.value(root.now) - s.width / 2, y: my.value(root.now) - s.height / 2, width: s.width, height: s.height), q) }
}

/* ---------- stacks ---------- */

struct Stack { var axis: Int; var h: HorizontalAlignment; var v: VerticalAlignment; var gap: CGFloat?, lazy = false }
public struct HStack<Content: View>: View, Primitive { public typealias Body = Never; let s: Stack, content: Content; public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) { s = Stack(axis: 0, h: .center, v: alignment, gap: spacing); self.content = content() }; func _node(_ c: Seat) -> Node { StackNode<Content>(s, content, c, Self.self) } }
public struct VStack<Content: View>: View, Primitive { public typealias Body = Never; let s: Stack, content: Content; public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) { s = Stack(axis: 1, h: alignment, v: .center, gap: spacing); self.content = content() }; func _node(_ c: Seat) -> Node { StackNode<Content>(s, content, c, Self.self) } }
public struct ZStack<Content: View>: View, Primitive { public typealias Body = Never; let s: Stack, content: Content; public init(alignment: Alignment = .center, @ViewBuilder content: () -> Content) { s = Stack(axis: 2, h: alignment.horizontal, v: alignment.vertical, gap: 0); self.content = content() }; func _node(_ c: Seat) -> Node { StackNode<Content>(s, content, c, Self.self) } }
public struct LazyVStack<Content: View>: View, Primitive { public typealias Body = Never; let s: Stack, content: Content; public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) { s = Stack(axis: 1, h: alignment, v: .center, gap: spacing, lazy: true); self.content = content() }; func _node(_ c: Seat) -> Node { StackNode<Content>(s, content, c, Self.self) } }
public struct LazyHStack<Content: View>: View, Primitive { public typealias Body = Never; let s: Stack, content: Content; public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) { s = Stack(axis: 0, h: .center, v: alignment, gap: spacing, lazy: true); self.content = content() }; func _node(_ c: Seat) -> Node { StackNode<Content>(s, content, c, Self.self) } }
protocol StackParts { associatedtype C: View; var s: Stack { get }; var content: C { get } }
extension HStack: StackParts {}; extension VStack: StackParts {}; extension ZStack: StackParts {}; extension LazyVStack: StackParts {}; extension LazyHStack: StackParts {}

@MainActor final class StackNode<C: View>: ContainerNode {
    var s: Stack
    init(_ s: Stack, _ v: C, _ c: Seat, _ t: Any.Type) { self.s = s; super.init(c, t); child(0, v) }
    override func apply(_ v: Any) { let v = v as! any StackParts; s = v.s; child(0, v.content as! C) }
    private var gap: CGFloat { s.gap ?? 8 }
    private func across(_ z: CGSize) -> CGFloat { s.axis == 0 ? z.height : z.width }
    private func along(_ z: CGSize) -> CGFloat { s.axis == 0 ? z.width : z.height }
    private func ask(_ a: CGFloat?, _ x: CGFloat?) -> ProposedViewSize { s.axis == 0 ? ProposedViewSize(width: a, height: x) : ProposedViewSize(width: x, height: a) }

    /// shares the room out: whoever's least able to stretch is asked first
    private func share(_ p: ProposedViewSize) -> ([CGSize], [ProposedViewSize]) {
        let n = parts.count, x = s.axis == 0 ? p.height : p.width, room = s.axis == 0 ? p.width : p.height
        var sizes = [CGSize](repeating: .zero, count: n), asked = [ProposedViewSize](repeating: .unspecified, count: n)
        guard let room, room.isFinite else {
            for i in 0..<n { asked[i] = ask(room, x); sizes[i] = parts[i].size(asked[i]) }
            return (sizes, asked)
        }
        var left = max(0, room - gap * CGFloat(max(0, n - 1)))
        let pri = parts.map { $0 is SpacerNode ? -Double.infinity : $0.trait(\.priority) ?? 0 }
        var least = [CGFloat](repeating: 0, count: n), most = least
        for i in 0..<n { least[i] = along(parts[i].size(ask(0, x))); most[i] = along(parts[i].size(ask(100_000, x))) }
        for g in Set(pri).sorted(by: >) {
            let mine = (0..<n).filter { pri[$0] == g }.sorted { let a = most[$0] - least[$0], b = most[$1] - least[$1]; return a == b ? $0 < $1 : a < b }
            let later = (0..<n).filter { pri[$0] < g }.reduce(CGFloat(0)) { $0 + least[$1] }
            var here = left - later, m = mine.count
            for i in mine {
                asked[i] = ask(max(0, here / CGFloat(m)), x); sizes[i] = parts[i].size(asked[i])
                here -= along(sizes[i]); left -= along(sizes[i]); m -= 1
            }
        }
        return (sizes, asked)
    }
    override func measure(_ p: ProposedViewSize) -> CGSize {
        collect()
        for k in parts { (k as? SpacerNode)?.axis = s.axis }
        if s.axis == 2 {
            var w: CGFloat = 0, h: CGFloat = 0
            for k in parts { let z = k.size(p); w = max(w, z.width); h = max(h, z.height) }
            return CGSize(width: w, height: h)
        }
        if parts.isEmpty { return .zero }
        let (z, _) = share(p), a = z.reduce(CGFloat(0)) { $0 + along($1) } + gap * CGFloat(parts.count - 1)
        if s.axis == 0, s.v.k >= 3 {
            let up = zip(parts, z).map { $0.guide(s.v, $1) }, top = up.max() ?? 0, down = zip(z, up).map { $0.height - $1 }.max() ?? 0
            return CGSize(width: a, height: top + down)
        }
        let b = z.map(across).max() ?? 0
        return s.axis == 0 ? CGSize(width: a, height: b) : CGSize(width: b, height: a)
    }
    override func arrange(_ p: ProposedViewSize) {
        collect()
        for k in parts { (k as? SpacerNode)?.axis = s.axis }
        if s.axis == 2 {
            for k in parts { let q = p, z = k.size(q); k.place(fit(z, Alignment(horizontal: s.h, vertical: s.v)), q) }
            return
        }
        let q = s.axis == 0 ? ProposedViewSize(width: p.width == nil ? nil : frame.width.rounded(.up) >= (p.width ?? 0) ? p.width : p.width, height: p.height) : p
        let (z, a) = share(q)
        var at: CGFloat = 0
        let top = s.axis == 0 && s.v.k >= 3 ? zip(parts, z).map { $0.guide(s.v, $1) }.max() ?? 0 : 0
        for i in parts.indices {
            let k = parts[i], w = z[i]
            if s.axis == 0 { k.place(CGRect(x: at, y: s.v.k >= 3 ? top - k.guide(s.v, w) : s.v.at(frame.size) - s.v.at(w), width: w.width, height: w.height), a[i]); at += w.width + gap }
            else { k.place(CGRect(x: s.h.at(frame.size) - s.h.at(w), y: at, width: w.width, height: w.height), a[i]); at += w.height + gap }
        }
    }
    override func guide(_ v: VerticalAlignment, _ z: CGSize) -> CGFloat {
        guard v.k >= 3 else { return v.at(z) }
        guard let k = s.axis == 1 && v.k == 4 ? parts.last : parts.first else { return z.height }
        return k.placed ? k.frame.minY + k.guide(v, k.frame.size) : z.height
    }
    override func draw(_ d: Pen) {
        // (long lists: only what's near the screen)
        if s.lazy || parts.count > 30, let r = d.window { let o = d.origin; for k in inOrder { let f = k.frame.offsetBy(dx: o.x, dy: o.y); if f.maxY > r.minY - 60, f.minY < r.maxY + 60 { k.paint(d) } }; return }
        super.draw(d)
    }
}

public struct Spacer: View, Primitive { public typealias Body = Never; let least: CGFloat?; public init(minLength: CGFloat? = nil) { least = minLength }; func _node(_ c: Seat) -> Node { SpacerNode(self, c) } }
@MainActor final class SpacerNode: Node {
    var least: CGFloat, axis = 1
    init(_ s: Spacer, _ c: Seat) { least = s.least ?? 8; super.init(c, Spacer.self) }
    override func apply(_ v: Any) { least = (v as! Spacer).least ?? 8 }
    override func measure(_ p: ProposedViewSize) -> CGSize {
        if axis == 2 { return p.replacingUnspecifiedDimensions(by: .zero) }
        let a = max(least, (axis == 0 ? p.width : p.height) ?? least); return axis == 0 ? CGSize(width: a, height: 0) : CGSize(width: 0, height: a)
    }
    override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool { false }
}
public struct Divider: View { public init() {}; public var body: some View { Color(0.24, 0.24, 0.26, 0.29).frame(height: 0.5) } }

/* ---------- grids ---------- */

public struct GridItem {
    public enum Size { case fixed(CGFloat), flexible(minimum: CGFloat = 10, maximum: CGFloat = .infinity), adaptive(minimum: CGFloat, maximum: CGFloat = .infinity); public static var flexible: Size { .flexible() } }
    let size: Size, spacing: CGFloat?, alignment: Alignment?
    public init(_ s: Size = .flexible(), spacing: CGFloat? = nil, alignment: Alignment? = nil) { size = s; self.spacing = spacing; self.alignment = alignment }
}
public struct LazyVGrid<Content: View>: View, Primitive {
    public typealias Body = Never
    let cols: [GridItem], al: HorizontalAlignment, gap: CGFloat?, content: Content
    public init(columns: [GridItem], alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) { cols = columns; al = alignment; gap = spacing; self.content = content() }
    func _node(_ c: Seat) -> Node { GridNode<Content>(self, c) }
}
@MainActor final class GridNode<C: View>: ContainerNode {
    var v: LazyVGrid<C>
    init(_ v: LazyVGrid<C>, _ c: Seat) { self.v = v; super.init(c, LazyVGrid<C>.self); child(0, v.content) }
    override func apply(_ x: Any) { v = x as! LazyVGrid<C>; child(0, v.content) }
    private func columns(_ w: CGFloat) -> [(CGFloat, CGFloat, Alignment)] {
        var ws: [(CGFloat?, CGFloat, CGFloat, CGFloat, Alignment)] = []
        for c in v.cols {
            let g = c.spacing ?? 8
            switch c.size {
            case .fixed(let f): ws.append((f, 0, 0, g, c.alignment ?? .center))
            case .flexible(let a, let b): ws.append((nil, a, b, g, c.alignment ?? .center))
            case .adaptive(let m, let b): let n = max(1, Int((w + g) / (m + g))); for _ in 0..<n { ws.append((nil, m, b, g, c.alignment ?? .center)) }
            }
        }
        var left = w - ws.dropLast().reduce(0) { $0 + $1.3 } - ws.reduce(0) { $0 + ($1.0 ?? 0) }, n = ws.filter { $0.0 == nil }.count, out: [(CGFloat, CGFloat, Alignment)] = [], x: CGFloat = 0
        for c in ws { let k: CGFloat; if let f = c.0 { k = f } else { k = min(max(left / CGFloat(max(1, n)), c.1), c.2); left -= k; n -= 1 }; out.append((x, k, c.4)); x += k + c.3 }
        return out
    }
    private func rows(_ w: CGFloat) -> ([(Node, CGRect, ProposedViewSize)], CGFloat) {
        let cs = columns(w); var out: [(Node, CGRect, ProposedViewSize)] = [], y: CGFloat = 0, i = 0
        while i < parts.count {
            var row: [(Node, CGSize, Int, ProposedViewSize)] = [], h: CGFloat = 0, c = 0
            while c < cs.count, i < parts.count { let q = ProposedViewSize(width: cs[c].1, height: nil), s = parts[i].size(q); row.append((parts[i], s, c, q)); h = max(h, s.height); i += 1; c += 1 }
            for (k, s, c, _) in row { let a = cs[c].2; out.append((k, CGRect(x: cs[c].0 + a.horizontal.at(CGSize(width: cs[c].1, height: h)) - a.horizontal.at(s), y: y + a.vertical.at(CGSize(width: 0, height: h)) - a.vertical.at(s), width: s.width, height: s.height), ProposedViewSize(width: cs[c].1, height: h))) }
            y += h + (v.gap ?? 8)
        }
        return (out, max(0, y - (parts.isEmpty ? 0 : (v.gap ?? 8))))
    }
    override func measure(_ p: ProposedViewSize) -> CGSize { collect(); let w = p.width.map { $0.isFinite ? $0 : 400 } ?? 200; return CGSize(width: w, height: rows(w).1) }
    override func arrange(_ p: ProposedViewSize) { collect(); for (k, r, q) in rows(frame.width).0 { k.place(r, q) } }
}

/// Grid and GridRow: columns as wide as their widest
public struct Grid<Content: View>: View { let a: Alignment, hs: CGFloat?, vs: CGFloat?, content: Content; public init(alignment: Alignment = .center, horizontalSpacing: CGFloat? = nil, verticalSpacing: CGFloat? = nil, @ViewBuilder content: () -> Content) { a = alignment; hs = horizontalSpacing; vs = verticalSpacing; self.content = content() }; public var body: some View { _GridLayout(a: a, hs: hs ?? 8, vs: vs ?? 8) { content } } }
public struct GridRow<Content: View>: View { let content: Content; public init(alignment: VerticalAlignment? = nil, @ViewBuilder content: () -> Content) { self.content = content() }; public var body: some View { _RowMark { content } } }
struct _RowMark<C: View>: View, Primitive { typealias Body = Never; let content: C; init(@ViewBuilder _ c: () -> C) { content = c() }; func _node(_ c: Seat) -> Node { RowNode<C>(content, c) } }
@MainActor final class RowNode<C: View>: ContainerNode {
    init(_ v: C, _ c: Seat) { super.init(c, _RowMark<C>.self); child(0, v) }
    override func apply(_ v: Any) { child(0, (v as! _RowMark<C>).content) }
}
struct _GridLayout<C: View>: View, Primitive { typealias Body = Never; let a: Alignment, hs: CGFloat, vs: CGFloat, content: C; init(a: Alignment, hs: CGFloat, vs: CGFloat, @ViewBuilder _ c: () -> C) { self.a = a; self.hs = hs; self.vs = vs; content = c() }; func _node(_ c: Seat) -> Node { RealGridNode<C>(self, c) } }
@MainActor protocol RowLike { func collect(); var parts: [Node] { get } }
extension RowNode: RowLike {}
@MainActor final class RealGridNode<C: View>: ContainerNode {
    var v: _GridLayout<C>
    init(_ v: _GridLayout<C>, _ c: Seat) { self.v = v; super.init(c, _GridLayout<C>.self); child(0, v.content) }
    override func apply(_ x: Any) { v = x as! _GridLayout<C>; child(0, v.content) }
    private func plan(_ p: ProposedViewSize) -> (cols: [CGFloat], rows: [CGFloat]) {
        collect()
        var n = 0
        for r in parts { if let w = r as? RowLike { w.collect(); n = max(n, w.parts.reduce(0) { $0 + ($1.trait(\.columns) ?? 1) }) } }
        let each = p.width.map { max(0, ($0 - v.hs * CGFloat(max(0, n - 1))) / CGFloat(max(1, n))) }
        var cols = [CGFloat](repeating: 0, count: n), rows: [CGFloat] = []
        for r in parts { if let w = r as? RowLike { var c = 0; for k in w.parts { let span = k.trait(\.columns) ?? 1; if span == 1 { cols[c] = max(cols[c], k.size(ProposedViewSize(width: each, height: nil)).width) }; c += span } } }
        for r in parts { if let w = r as? RowLike { var h: CGFloat = 0, c = 0; for k in w.parts { let span = k.trait(\.columns) ?? 1; let cw = cols[c..<min(n, c + span)].reduce(0, +) + v.hs * CGFloat(span - 1); h = max(h, k.size(ProposedViewSize(width: cw, height: nil)).height); c += span }; rows.append(h) } else { rows.append(r.size(ProposedViewSize(width: p.width, height: nil)).height) } }
        return (cols, rows)
    }
    override func measure(_ p: ProposedViewSize) -> CGSize { let g = plan(p); return CGSize(width: g.cols.reduce(0, +) + v.hs * CGFloat(max(0, g.cols.count - 1)), height: g.rows.reduce(0, +) + v.vs * CGFloat(max(0, g.rows.count - 1))) }
    override func arrange(_ p: ProposedViewSize) {
        let g = plan(p); var y: CGFloat = 0
        for (i, r) in parts.enumerated() {
            r.place(CGRect(x: 0, y: y, width: frame.width, height: g.rows[i]), ProposedViewSize(width: frame.width, height: g.rows[i]))
            if let w = r as? RowLike { var x: CGFloat = 0, c = 0; for k in w.parts { let span = k.trait(\.columns) ?? 1, cw = g.cols[c..<min(g.cols.count, c + span)].reduce(0, +) + v.hs * CGFloat(span - 1), q = ProposedViewSize(width: cw, height: g.rows[i]), s = k.size(q); k.place(fit(s, v.a, in: CGRect(x: x, y: 0, width: cw, height: g.rows[i])), q); x += cw + v.hs; c += span } }
            y += g.rows[i] + v.vs
        }
    }
}

/* ---------- the app's own layouts ---------- */

@MainActor public struct LayoutSubview {
    let n: Node
    public func sizeThatFits(_ p: ProposedViewSize) -> CGSize { n.size(p) }
    public func dimensions(in p: ProposedViewSize) -> CGSize { n.size(p) }
    public func place(at o: CGPoint, anchor: UnitPoint = .topLeading, proposal: ProposedViewSize) { let s = n.size(proposal); n.place(CGRect(x: o.x - s.width * anchor.x, y: o.y - s.height * anchor.y, width: s.width, height: s.height), proposal) }
    public var priority: Double { n.trait(\.priority) ?? 0 }
}
public typealias LayoutSubviews = [LayoutSubview]
@MainActor @preconcurrency public protocol Layout {
    typealias Subviews = LayoutSubviews
    associatedtype Cache = Void
    func makeCache(subviews: Subviews) -> Cache
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache)
}
public extension Layout where Cache == Void { func makeCache(subviews: Subviews) {} }
public extension Layout { func callAsFunction<V: View>(@ViewBuilder _ c: () -> V) -> some View { _LayoutView(l: self, content: c()) } }
struct _LayoutView<L: Layout, C: View>: View, Primitive { typealias Body = Never; let l: L, content: C; func _node(_ c: Seat) -> Node { OwnLayoutNode<L, C>(self, c) } }
@MainActor final class OwnLayoutNode<L: Layout, C: View>: ContainerNode {
    var l: L
    init(_ v: _LayoutView<L, C>, _ c: Seat) { l = v.l; super.init(c, _LayoutView<L, C>.self); child(0, v.content) }
    override func apply(_ x: Any) { let v = x as! _LayoutView<L, C>; l = v.l; child(0, v.content) }
    override func measure(_ p: ProposedViewSize) -> CGSize { collect(); let s = parts.map { LayoutSubview(n: $0) }; var c = l.makeCache(subviews: s); return l.sizeThatFits(proposal: p, subviews: s, cache: &c) }
    override func arrange(_ p: ProposedViewSize) { collect(); let s = parts.map { LayoutSubview(n: $0) }; var c = l.makeCache(subviews: s); l.placeSubviews(in: bounds, proposal: p, subviews: s, cache: &c) }
}

/* ---------- behind and in front ---------- */

public struct _Layered<C: View, O: View>: View, Primitive {
    public typealias Body = Never
    let content: C, other: O, a: Alignment, front: Bool, bleed: Bool
    func _node(_ c: Seat) -> Node { LayeredNode<C, O>(self, c) }
}
@MainActor final class LayeredNode<C: View, O: View>: WrapNode {
    var a: Alignment, front: Bool, bleed: Bool, others: [Node] = []
    init(_ v: _Layered<C, O>, _ c: Seat) { a = v.a; front = v.front; bleed = v.bleed; super.init(c, _Layered<C, O>.self); child(0, v.content); child(1, v.other) }
    override func apply(_ x: Any) { let v = x as! _Layered<C, O>; a = v.a; child(0, v.content); child(1, v.other) }
    override func find() { parts = kids[0].leaves; others = kids[1].leaves }
    override func arrange(_ p: ProposedViewSize) {
        find(); putInside(bounds, p)
        var b = bounds
        if bleed { // a plain colour behind something at the edge of the screen runs under the bars, as SwiftUI's does
            let o = toWindow(.zero), z = root.size, s = root.safe
            if abs(o.y - s.top) < 1 { b.origin.y -= s.top; b.size.height += s.top }
            if abs(o.y + frame.height - (z.height - s.bottom)) < 1 { b.size.height += s.bottom }
        }
        let q = ProposedViewSize(b.size)
        for k in others { let s = k.size(q); k.place(fit(s, a, in: b), q) }
    }
    override var inOrder: [Node] { front ? parts + others : others + parts }
    override var spoken: Spoken? { get { super.spoken } set { super.spoken = newValue } }
}

/* ---------- finding out how big it is ---------- */

public struct GeometryReader<Content: View>: View, Primitive {
    public typealias Body = Never
    let content: (GeometryProxy) -> Content
    public init(@ViewBuilder content: @escaping (GeometryProxy) -> Content) { self.content = content }
    func _node(_ c: Seat) -> Node { GeoNode<Content>(self, c) }
}
public enum CoordinateSpace { case global, local, named(AnyHashable) }
public protocol CoordinateSpaceProtocol { var space: CoordinateSpace { get } }
public struct GlobalSpace: CoordinateSpaceProtocol { public var space: CoordinateSpace { .global } }
public struct LocalSpace: CoordinateSpaceProtocol { public var space: CoordinateSpace { .local } }
public struct NamedSpace: CoordinateSpaceProtocol { let n: AnyHashable; public var space: CoordinateSpace { .named(n) } }
public extension CoordinateSpaceProtocol where Self == GlobalSpace { static var global: GlobalSpace { GlobalSpace() } }
public extension CoordinateSpaceProtocol where Self == LocalSpace { static var local: LocalSpace { LocalSpace() } }
public extension CoordinateSpaceProtocol where Self == NamedSpace { static func named(_ n: AnyHashable) -> NamedSpace { NamedSpace(n: n) } }
@MainActor @preconcurrency public struct GeometryProxy {
    public let size: CGSize
    public let safeAreaInsets: EdgeInsets
    let n: Node
    public func frame(in s: CoordinateSpace) -> CGRect { switch s { case .local: CGRect(origin: .zero, size: size); case .global: CGRect(origin: n.toWindow(.zero), size: size); case .named(let k): n.named(k, size) } }
    public func frame(in s: some CoordinateSpaceProtocol) -> CGRect { frame(in: s.space) }
    public subscript(_ a: Anchor<CGRect>) -> CGRect { let o = n.toWindow(.zero), r = a.value(); return r.offsetBy(dx: -o.x, dy: -o.y) }
}
extension Node {
    func named(_ k: AnyHashable, _ s: CGSize) -> CGRect {
        var m: Node? = self
        while let x = m { if let c = x as? Spaced, c.spaceName == k { let a = toWindow(.zero), b = x.toWindow(.zero); return CGRect(x: a.x - b.x, y: a.y - b.y, width: s.width, height: s.height) }; m = x.parent }
        return CGRect(origin: toWindow(.zero), size: s)
    }
}
@MainActor protocol Spaced { var spaceName: AnyHashable { get } }
@MainActor final class GeoNode<C: View>: ContainerNode {
    var f: (GeometryProxy) -> C, last = CGSize(width: -1, height: -1), stale = true
    init(_ v: GeometryReader<C>, _ c: Seat) { f = v.content; super.init(c, GeometryReader<C>.self) }
    override func apply(_ v: Any) { f = (v as! GeometryReader<C>).content; stale = true }
    override func refresh() { stale = true }
    override func measure(_ p: ProposedViewSize) -> CGSize { p.replacingUnspecifiedDimensions() }
    override func arrange(_ p: ProposedViewSize) {
        if stale || last != frame.size {
            last = frame.size; stale = false
            let g = GeometryProxy(size: frame.size, safeAreaInsets: env.insets, n: self)
            let v = withObservationTracking { f(g) } onChange: { [weak self] in if Thread.isMainThread { MainActor.assumeIsolated { self?.invalidate() } } else { DispatchQueue.main.async { MainActor.assumeIsolated { self?.invalidate() } } } }
            child(0, v)
            for k in kids { k.forget() }
        }
        collect()
        let q = ProposedViewSize(frame.size)
        for k in parts { let s = k.size(q); k.place(CGRect(origin: .zero, size: s), q) }
    }
}
