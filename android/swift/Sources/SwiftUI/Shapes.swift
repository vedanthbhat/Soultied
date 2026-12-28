import Foundation

/* ---------- paths ---------- */

public struct CGAffineTransform: Equatable, Sendable {
    public var a = 1.0, b = 0.0, c = 0.0, d = 1.0, tx = 0.0, ty = 0.0
    public init() {}
    public static let identity = CGAffineTransform()
    public init(translationX x: CGFloat, y: CGFloat) { tx = Double(x); ty = Double(y) }
    public init(scaleX x: CGFloat, y: CGFloat) { a = Double(x); d = Double(y) }
    public init(rotationAngle r: CGFloat) { a = cos(Double(r)); b = sin(Double(r)); c = -b; d = a }
    public func concatenating(_ o: CGAffineTransform) -> CGAffineTransform { var t = CGAffineTransform(); t.a = a * o.a + b * o.c; t.b = a * o.b + b * o.d; t.c = c * o.a + d * o.c; t.d = c * o.b + d * o.d; t.tx = tx * o.a + ty * o.c + o.tx; t.ty = tx * o.b + ty * o.d + o.ty; return t }
    public func translatedBy(x: CGFloat, y: CGFloat) -> CGAffineTransform { CGAffineTransform(translationX: x, y: y).concatenating(self) }
    public func scaledBy(x: CGFloat, y: CGFloat) -> CGAffineTransform { CGAffineTransform(scaleX: x, y: y).concatenating(self) }
    public func rotated(by r: CGFloat) -> CGAffineTransform { CGAffineTransform(rotationAngle: r).concatenating(self) }
}
public extension CGPoint { func applying(_ t: CGAffineTransform) -> CGPoint { CGPoint(x: Double(x) * t.a + Double(y) * t.c + t.tx, y: Double(x) * t.b + Double(y) * t.d + t.ty) } }

public struct StrokeStyle: Equatable, Sendable {
    public var lineWidth: CGFloat, lineCap: CGLineCap, lineJoin: CGLineJoin, dash: [CGFloat], dashPhase: CGFloat
    public init(lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, miterLimit: CGFloat = 10, dash: [CGFloat] = [], dashPhase: CGFloat = 0) { self.lineWidth = lineWidth; self.lineCap = lineCap; self.lineJoin = lineJoin; self.dash = dash; self.dashPhase = dashPhase }
}
public enum CGLineCap: Int, Sendable { case butt, round, square }
public enum CGLineJoin: Int, Sendable { case miter, round, bevel }
public struct FillStyle: Sendable { var evenOdd: Bool; public init(eoFill: Bool = false, antialiased: Bool = true) { evenOdd = eoFill } }
public enum RoundedCornerStyle: Sendable { case circular, continuous }

public struct Path: Equatable, Shape, Sendable {
    enum Step: Equatable, Sendable { case move(CGPoint), line(CGPoint), quad(CGPoint, CGPoint), cubic(CGPoint, CGPoint, CGPoint), close }
    var steps: [Step] = []
    public nonisolated init() {}
    public nonisolated init(_ r: CGRect) { addRect(r) }
    public nonisolated init(ellipseIn r: CGRect) { addEllipse(in: r) }
    public nonisolated init(roundedRect r: CGRect, cornerRadius c: CGFloat, style: RoundedCornerStyle = .circular) { addRoundedRect(in: r, cornerSize: CGSize(width: c, height: c)) }
    public nonisolated init(_ f: (inout Path) -> Void) { f(&self) }
    public nonisolated var isEmpty: Bool { steps.isEmpty }
    /// what it's made of, if that's nothing but upright rectangles
    nonisolated var squares: [CGRect]? {
        guard steps.count % 5 == 0 else { return nil }
        var q: [CGRect] = []; q.reserveCapacity(steps.count / 5); var i = 0
        while i < steps.count {
            guard case .move(let a) = steps[i], case .line(let b) = steps[i + 1], case .line(let c) = steps[i + 2], case .line(let d) = steps[i + 3], case .close = steps[i + 4], a.y == b.y, b.x == c.x, c.y == d.y, d.x == a.x else { return nil }
            q.append(CGRect(x: min(a.x, c.x), y: min(a.y, c.y), width: abs(c.x - a.x), height: abs(c.y - a.y))); i += 5
        }
        return q
    }
    public nonisolated var currentPoint: CGPoint? { for s in steps.reversed() { switch s { case .move(let p), .line(let p), .quad(_, let p), .cubic(_, _, let p): return p; case .close: continue } }; return nil }
    public nonisolated mutating func move(to p: CGPoint) { steps.append(.move(p)) }
    public nonisolated mutating func addLine(to p: CGPoint) { steps.append(.line(p)) }
    public nonisolated mutating func addLines(_ ps: [CGPoint]) { guard let f = ps.first else { return }; move(to: f); ps.dropFirst().forEach { addLine(to: $0) } }
    public nonisolated mutating func addQuadCurve(to p: CGPoint, control c: CGPoint) { steps.append(.quad(c, p)) }
    public nonisolated mutating func addCurve(to p: CGPoint, control1 a: CGPoint, control2 b: CGPoint) { steps.append(.cubic(a, b, p)) }
    public nonisolated mutating func closeSubpath() { steps.append(.close) }
    public nonisolated mutating func addRect(_ r: CGRect) { move(to: CGPoint(x: r.minX, y: r.minY)); addLine(to: CGPoint(x: r.maxX, y: r.minY)); addLine(to: CGPoint(x: r.maxX, y: r.maxY)); addLine(to: CGPoint(x: r.minX, y: r.maxY)); closeSubpath() }
    public nonisolated mutating func addRects(_ rs: [CGRect]) { rs.forEach { addRect($0) } }
    public nonisolated mutating func addPath(_ p: Path, transform t: CGAffineTransform = .identity) { steps += t == .identity ? p.steps : p.applying(t).steps }
    public nonisolated mutating func addEllipse(in r: CGRect) {
        let k = 0.5522847498, a = r.width / 2, b = r.height / 2, x = r.midX, y = r.midY
        move(to: CGPoint(x: x + a, y: y))
        addCurve(to: CGPoint(x: x, y: y + b), control1: CGPoint(x: x + a, y: y + b * k), control2: CGPoint(x: x + a * k, y: y + b))
        addCurve(to: CGPoint(x: x - a, y: y), control1: CGPoint(x: x - a * k, y: y + b), control2: CGPoint(x: x - a, y: y + b * k))
        addCurve(to: CGPoint(x: x, y: y - b), control1: CGPoint(x: x - a, y: y - b * k), control2: CGPoint(x: x - a * k, y: y - b))
        addCurve(to: CGPoint(x: x + a, y: y), control1: CGPoint(x: x + a * k, y: y - b), control2: CGPoint(x: x + a, y: y - b * k))
        closeSubpath()
    }
    public nonisolated mutating func addRoundedRect(in r: CGRect, cornerSize: CGSize, style: RoundedCornerStyle = .circular) {
        let a = min(cornerSize.width, r.width / 2), b = min(cornerSize.height, r.height / 2), k = 1 - 0.5522847498
        if a <= 0 || b <= 0 { addRect(r); return }
        move(to: CGPoint(x: r.minX + a, y: r.minY)); addLine(to: CGPoint(x: r.maxX - a, y: r.minY))
        addCurve(to: CGPoint(x: r.maxX, y: r.minY + b), control1: CGPoint(x: r.maxX - a * k, y: r.minY), control2: CGPoint(x: r.maxX, y: r.minY + b * k)); addLine(to: CGPoint(x: r.maxX, y: r.maxY - b))
        addCurve(to: CGPoint(x: r.maxX - a, y: r.maxY), control1: CGPoint(x: r.maxX, y: r.maxY - b * k), control2: CGPoint(x: r.maxX - a * k, y: r.maxY)); addLine(to: CGPoint(x: r.minX + a, y: r.maxY))
        addCurve(to: CGPoint(x: r.minX, y: r.maxY - b), control1: CGPoint(x: r.minX + a * k, y: r.maxY), control2: CGPoint(x: r.minX, y: r.maxY - b * k)); addLine(to: CGPoint(x: r.minX, y: r.minY + b))
        addCurve(to: CGPoint(x: r.minX + a, y: r.minY), control1: CGPoint(x: r.minX, y: r.minY + b * k), control2: CGPoint(x: r.minX + a * k, y: r.minY)); closeSubpath()
    }
    public nonisolated mutating func addArc(center c: CGPoint, radius r: CGFloat, startAngle s: Angle, endAngle e: Angle, clockwise: Bool, transform: CGAffineTransform = .identity) {
        var a0 = s.radians, a1 = e.radians
        if clockwise { while a1 > a0 { a1 -= 2 * .pi } } else { while a1 < a0 { a1 += 2 * .pi } }
        if abs(a1 - a0) > 2 * .pi { a1 = a0 + (a1 > a0 ? 2 : -2) * .pi }
        let n = max(1, Int(ceil(abs(a1 - a0) / (.pi / 2)))), d = (a1 - a0) / Double(n), k = CGFloat(4.0 / 3 * tan(d / 4))
        func at(_ a: Double) -> CGPoint { CGPoint(x: c.x + r * CGFloat(cos(a)), y: c.y + r * CGFloat(sin(a))) }
        let p0 = at(a0); if isEmpty { move(to: p0) } else { addLine(to: p0) }
        for _ in 0..<n { let p = at(a0), q = at(a0 + d); addCurve(to: q, control1: CGPoint(x: p.x - k * (p.y - c.y), y: p.y + k * (p.x - c.x)), control2: CGPoint(x: q.x + k * (q.y - c.y), y: q.y - k * (q.x - c.x))); a0 += d }
    }
    public nonisolated func applying(_ t: CGAffineTransform) -> Path { var p = Path(); p.steps = steps.map { switch $0 { case .move(let a): .move(a.applying(t)); case .line(let a): .line(a.applying(t)); case .quad(let a, let b): .quad(a.applying(t), b.applying(t)); case .cubic(let a, let b, let c): .cubic(a.applying(t), b.applying(t), c.applying(t)); case .close: .close } }; return p }
    public nonisolated func offsetBy(dx: CGFloat, dy: CGFloat) -> Path { applying(CGAffineTransform(translationX: dx, y: dy)) }
    public nonisolated var boundingRect: CGRect {
        var x0 = CGFloat.infinity, y0 = CGFloat.infinity, x1 = -CGFloat.infinity, y1 = -CGFloat.infinity
        func see(_ p: CGPoint) { x0 = min(x0, p.x); y0 = min(y0, p.y); x1 = max(x1, p.x); y1 = max(y1, p.y) }
        for s in steps { switch s { case .move(let a), .line(let a): see(a); case .quad(let a, let b): see(a); see(b); case .cubic(let a, let b, let c): see(a); see(b); see(c); case .close: break } }
        return x0 > x1 ? .zero : CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }
    /// straight pieces, for trimming and for finding what's inside
    nonisolated func flat() -> [[CGPoint]] {
        var out: [[CGPoint]] = [], cur: [CGPoint] = []
        for s in steps {
            switch s {
            case .move(let p): if cur.count > 1 { out.append(cur) }; cur = [p]
            case .line(let p): cur.append(p)
            case .quad(let c, let p): let a = cur.last ?? c; for i in 1...12 { let t = CGFloat(i) / 12, u = 1 - t; cur.append(CGPoint(x: u * u * a.x + 2 * u * t * c.x + t * t * p.x, y: u * u * a.y + 2 * u * t * c.y + t * t * p.y)) }
            case .cubic(let c, let e, let p): let a = cur.last ?? c; for i in 1...16 { let t = CGFloat(i) / 16, u = 1 - t; let x = u * u * u * a.x + 3 * u * u * t * c.x + 3 * u * t * t * e.x + t * t * t * p.x, y = u * u * u * a.y + 3 * u * u * t * c.y + 3 * u * t * t * e.y + t * t * t * p.y; cur.append(CGPoint(x: x, y: y)) }
            case .close: if let f = cur.first { cur.append(f); out.append(cur); cur = [f] }
            }
        }
        if cur.count > 1 { out.append(cur) }
        return out
    }
    public nonisolated func contains(_ p: CGPoint, eoFill: Bool = false) -> Bool {
        var w = 0
        for l in flat() { for i in 0..<l.count { let a = l[i], b = l[(i + 1) % l.count]; if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { w += eoFill ? 1 : (b.y > a.y ? 1 : -1) } } }
        return eoFill ? w % 2 != 0 : w != 0
    }
    public nonisolated func trimmedPath(from a: CGFloat, to b: CGFloat) -> Path {
        let ls = flat(); func len(_ p: CGPoint, _ q: CGPoint) -> CGFloat { hypot(q.x - p.x, q.y - p.y) }
        let total = ls.reduce(CGFloat(0)) { t, l in t + zip(l, l.dropFirst()).reduce(0) { $0 + len($1.0, $1.1) } }
        let s0 = a * total, s1 = b * total; var at: CGFloat = 0, out = Path()
        for l in ls { var pen = false; for (p, q) in zip(l, l.dropFirst()) { let d = len(p, q); defer { at += d }; if d == 0 || at + d < s0 || at > s1 { pen = false; continue }; let t0 = max(0, (s0 - at) / d), t1 = min(1, (s1 - at) / d); let m = { (t: CGFloat) in CGPoint(x: p.x + (q.x - p.x) * t, y: p.y + (q.y - p.y) * t) }; if !pen { out.move(to: m(t0)); pen = true }; out.addLine(to: m(t1)) } }
        return out
    }
    public nonisolated func path(in r: CGRect) -> Path { self }
}

/* ---------- shapes ---------- */

public protocol Shape: View, Animatable { nonisolated func path(in r: CGRect) -> Path }
public extension Shape { var body: ShapeFill<Self> { ShapeFill(shape: self, style: nil, rule: FillStyle()) } }
public protocol InsettableShape: Shape { associatedtype InsetShape: InsettableShape; nonisolated func inset(by a: CGFloat) -> InsetShape }

public struct Rectangle: InsettableShape, Sendable { public nonisolated init() {}; public nonisolated func path(in r: CGRect) -> Path { Path(r) }; public nonisolated func inset(by a: CGFloat) -> Inset<Rectangle> { Inset(shape: self, by: a) } }
public struct Circle: InsettableShape, Sendable { public nonisolated init() {}; public nonisolated func path(in r: CGRect) -> Path { let d = min(r.width, r.height); return Path(ellipseIn: CGRect(x: r.midX - d / 2, y: r.midY - d / 2, width: d, height: d)) }; public nonisolated func inset(by a: CGFloat) -> Inset<Circle> { Inset(shape: self, by: a) } }
public struct Ellipse: InsettableShape, Sendable { public nonisolated init() {}; public nonisolated func path(in r: CGRect) -> Path { Path(ellipseIn: r) }; public nonisolated func inset(by a: CGFloat) -> Inset<Ellipse> { Inset(shape: self, by: a) } }
public struct Capsule: InsettableShape, Sendable { public nonisolated init(style: RoundedCornerStyle = .continuous) {}; public nonisolated func path(in r: CGRect) -> Path { Path(roundedRect: r, cornerRadius: min(r.width, r.height) / 2) }; public nonisolated func inset(by a: CGFloat) -> Inset<Capsule> { Inset(shape: self, by: a) } }
public struct RoundedRectangle: InsettableShape, Sendable { let c: CGFloat; public nonisolated init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) { c = cornerRadius }; public nonisolated func path(in r: CGRect) -> Path { Path(roundedRect: r, cornerRadius: c) }; public nonisolated func inset(by a: CGFloat) -> Inset<RoundedRectangle> { Inset(shape: RoundedRectangle(cornerRadius: max(0, c - a)), by: a) } }
public struct Inset<S: Shape>: InsettableShape { let shape: S, by: CGFloat; public nonisolated func path(in r: CGRect) -> Path { shape.path(in: r.insetBy(dx: min(by, r.width / 2), dy: min(by, r.height / 2))) }; public nonisolated func inset(by a: CGFloat) -> Inset<S> { Inset(shape: shape, by: by + a) } }
public struct Trimmed<S: Shape>: Shape { let shape: S; var a: CGFloat, b: CGFloat; public nonisolated func path(in r: CGRect) -> Path { shape.path(in: r).trimmedPath(from: a, to: b) }; public var animatableData: CGFloat { get { b } set { b = newValue } } }
public struct Outlined<S: Shape>: Shape { let shape: S, style: StrokeStyle; public nonisolated func path(in r: CGRect) -> Path { shape.path(in: r) }; public var body: ShapeStroke<S, Color> { ShapeStroke<S, Color>(shape: shape, color: nil, style: style, inset: 0) } }

public extension Shape {
    nonisolated func fill<S: ShapeStyle>(_ s: S, style: FillStyle = FillStyle()) -> ShapeFill<Self> { ShapeFill(shape: self, style: AnyShapeStyle(s), rule: style) }
    nonisolated func fill(style: FillStyle = FillStyle()) -> ShapeFill<Self> { ShapeFill(shape: self, style: nil, rule: style) }
    nonisolated func stroke<S: ShapeStyle>(_ s: S, lineWidth: CGFloat = 1) -> ShapeStroke<Self, S> { ShapeStroke(shape: self, color: s, style: StrokeStyle(lineWidth: lineWidth), inset: 0) }
    nonisolated func stroke<S: ShapeStyle>(_ s: S, style: StrokeStyle) -> ShapeStroke<Self, S> { ShapeStroke(shape: self, color: s, style: style, inset: 0) }
    nonisolated func stroke(lineWidth: CGFloat = 1) -> Outlined<Self> { Outlined(shape: self, style: StrokeStyle(lineWidth: lineWidth)) }
    nonisolated func stroke(style: StrokeStyle) -> Outlined<Self> { Outlined(shape: self, style: style) }
    nonisolated func trim(from a: CGFloat = 0, to b: CGFloat = 1) -> Trimmed<Self> { Trimmed(shape: self, a: a, b: b) }
}
public extension InsettableShape {
    nonisolated func strokeBorder<S: ShapeStyle>(_ s: S, lineWidth: CGFloat = 1, antialiased: Bool = true) -> ShapeStroke<Self, S> { ShapeStroke(shape: self, color: s, style: StrokeStyle(lineWidth: lineWidth), inset: lineWidth / 2) }
    nonisolated func strokeBorder<S: ShapeStyle>(_ s: S, style: StrokeStyle, antialiased: Bool = true) -> ShapeStroke<Self, S> { ShapeStroke(shape: self, color: s, style: style, inset: style.lineWidth / 2) }
    nonisolated func strokeBorder(style: StrokeStyle) -> ShapeStroke<Self, Color> { ShapeStroke(shape: self, color: nil, style: style, inset: style.lineWidth / 2) }
    nonisolated func strokeBorder(lineWidth: CGFloat = 1) -> ShapeStroke<Self, Color> { ShapeStroke(shape: self, color: nil, style: StrokeStyle(lineWidth: lineWidth), inset: lineWidth / 2) }
}
public struct ShapeFill<S: Shape>: View, Primitive {
    public typealias Body = Never
    let shape: S, style: AnyShapeStyle?, rule: FillStyle
    func _node(_ c: Seat) -> Node { ShapeNode<S>(shape, style, rule, nil, 0, c, ShapeFill<S>.self) }
    public nonisolated func fill<T: ShapeStyle>(_ s: T) -> ShapeFill<S> { ShapeFill(shape: shape, style: AnyShapeStyle(s), rule: rule) }
    public nonisolated func stroke<T: ShapeStyle>(_ s: T, lineWidth: CGFloat = 1) -> some View { overlay(ShapeStroke<S, T>(shape: shape, color: s, style: StrokeStyle(lineWidth: lineWidth), inset: 0)) }
}
public struct ShapeStroke<S: Shape, C: ShapeStyle>: View, Primitive {
    public typealias Body = Never
    let shape: S, color: C?, style: StrokeStyle, inset: CGFloat
    func _node(_ c: Seat) -> Node { ShapeNode<S>(shape, color.map { AnyShapeStyle($0) }, FillStyle(), style, inset, c, ShapeStroke<S, C>.self) }
}
protocol ShapeParts { var parts: (Any, AnyShapeStyle?, FillStyle, StrokeStyle?, CGFloat) { get } }
extension ShapeFill: ShapeParts { var parts: (Any, AnyShapeStyle?, FillStyle, StrokeStyle?, CGFloat) { (shape, style, rule, nil, 0) } }
extension ShapeStroke: ShapeParts { var parts: (Any, AnyShapeStyle?, FillStyle, StrokeStyle?, CGFloat) { (shape, color.map { AnyShapeStyle($0) }, FillStyle(), style, inset) } }

@MainActor final class ShapeNode<S: Shape>: Node {
    var shape: S, style: AnyShapeStyle?, rule: FillStyle, line: StrokeStyle?, inset: CGFloat
    var from: S.AnimatableData?, move = Moving(1)
    init(_ s: S, _ st: AnyShapeStyle?, _ r: FillStyle, _ l: StrokeStyle?, _ i: CGFloat, _ c: Seat, _ t: Any.Type) { shape = s; style = st; rule = r; line = l; inset = i; super.init(c, t) }
    override func apply(_ v: Any) {
        let p = (v as! ShapeParts).parts, new = p.0 as! S
        if S.AnimatableData.self != EmptyAnimatableData.self, new.animatableData != shape.animatableData, Mem.tx.animation != nil { from = shown.animatableData; move = Moving(0); move.go(1, root.now) }
        shape = new; style = p.1; rule = p.2; line = p.3; inset = p.4
    }
    private var shown: S {
        guard let f = from, move.live(root.now) else { return shape }
        root.moving = true
        var s = shape, d = shape.animatableData - f; d.scale(by: move.value(root.now)); s.animatableData = f + d; return s
    }
    override func measure(_ p: ProposedViewSize) -> CGSize {
        let s = p.replacingUnspecifiedDimensions()
        if S.self == Circle.self { let d = min(p.width ?? s.height, p.height ?? s.width); return CGSize(width: d, height: d) }
        return s
    }
    override func draw(_ d: Pen) {
        let r = inset > 0 ? bounds.insetBy(dx: min(inset, bounds.width / 2), dy: min(inset, bounds.height / 2)) : bounds
        let st = style?.s ?? env.style?.s ?? env.color ?? Color.primary
        if S.self == Rectangle.self, line == nil { d.fill(rect: r, st, bounds); return }
        let q = shown.path(in: r)
        if let l = line { d.stroke(q, l, st, bounds) } else { d.fill(q, st, bounds, rule.evenOdd) }
    }
    override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool {
        guard bounds.contains(p), shape.path(in: bounds).contains(p) else { return false }
        // (a border only takes touches along its line, as on the iPhone: a frame drawn over a board used to take every tap meant for it)
        guard let l = line else { return true }
        let w = max(l.lineWidth, 1) + inset, r = bounds.insetBy(dx: w, dy: w)
        return r.width <= 0 || r.height <= 0 || !shape.path(in: r).contains(p)
    }
}

/// a colour or a gradient by itself fills the room it's given
extension Color: Primitive { func _node(_ c: Seat) -> Node { PaintNode(self, c, Color.self) } }
extension LinearGradient: Primitive { func _node(_ c: Seat) -> Node { PaintNode(self, c, LinearGradient.self) } }
extension RadialGradient: Primitive { func _node(_ c: Seat) -> Node { PaintNode(self, c, RadialGradient.self) } }
@MainActor final class PaintNode: Node {
    var s: any ShapeStyle
    var before: Color?, move = Moving(1)
    init(_ s: any ShapeStyle, _ c: Seat, _ t: Any.Type) { self.s = s; super.init(c, t) }
    override func apply(_ v: Any) {
        let n = v as! any ShapeStyle
        if let a = s as? Color, let b = n as? Color, a != b, Mem.tx.animation != nil { before = a; move = Moving(0); move.go(1, root.now) }
        s = n
    }
    override func measure(_ p: ProposedViewSize) -> CGSize { p.replacingUnspecifiedDimensions() }
    override func draw(_ d: Pen) {
        if let a = before, let b = s as? Color, move.live(root.now) { let k = move.value(root.now); root.moving = true; d.fill(rect: bounds, Color(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, a.a + (b.a - a.a) * k), bounds); return }
        d.fill(rect: bounds, s, bounds)
    }
    override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool { if let c = s as? Color, c.a == 0 { return false }; return bounds.contains(p) }
}
