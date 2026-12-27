import Foundation

/* ---------- how something looks, once it's placed ---------- */

@MainActor final class FadeNode<C: View>: KNode<C, Double> {
    var m = Moving(1)
    override func setup() { m = Moving(k) }
    override func changed(_ o: Double) { m.go(k, root.now) }
    override func draw(_ d: Pen) { if m.live(root.now) { root.moving = true }; let a = m.value(root.now); if a <= 0.003 { return }; if a >= 0.997 { super.draw(d) } else { d.fade(a, bounds); super.draw(d); d.pop() } }
    override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool { k <= 0.01 ? false : super.hit(p, &at) }
}
struct Zoom { var x: CGFloat, y: CGFloat, a: UnitPoint }
@MainActor final class ZoomNode<C: View>: KNode<C, Zoom> {
    var mx = Moving(1), my = Moving(1)
    override func setup() { mx = Moving(Double(k.x)); my = Moving(Double(k.y)) }
    override func changed(_ o: Zoom) { mx.go(Double(k.x), root.now); my.go(Double(k.y), root.now) }
    override func draw(_ d: Pen) { if mx.live(root.now) || my.live(root.now) { root.moving = true }; let x = mx.value(root.now), y = my.value(root.now); if x == 1, y == 1 { super.draw(d); return }; d.save(); d.scale(CGFloat(x), CGFloat(y), bounds.width * k.a.x, bounds.height * k.a.y); super.draw(d); d.pop() }
    override func fromParent(_ p: CGPoint) -> CGPoint { let q = super.fromParent(p), ax = frame.width * k.a.x, ay = frame.height * k.a.y; return CGPoint(x: k.x == 0 ? -1e6 : (q.x - ax) / k.x + ax, y: k.y == 0 ? -1e6 : (q.y - ay) / k.y + ay) }
    override func toParent(_ p: CGPoint) -> CGPoint { let ax = frame.width * k.a.x, ay = frame.height * k.a.y; return super.toParent(CGPoint(x: (p.x - ax) * k.x + ax, y: (p.y - ay) * k.y + ay)) }
}
struct Turn { var a: Angle; var p: UnitPoint; var flat: CGFloat? }
@MainActor final class TurnNode<C: View>: KNode<C, Turn> {
    var m = Moving(0)
    override func setup() { m = Moving(k.a.radians) }
    override func changed(_ o: Turn) { m.go(k.a.radians, root.now) }
    override func draw(_ d: Pen) {
        if m.live(root.now) { root.moving = true }
        let a = m.value(root.now); if a == 0 { super.draw(d); return }
        d.save(); let x = bounds.width * k.p.x, y = bounds.height * k.p.y
        if let f = k.flat { let c = CGFloat(cos(a)); if f == 1 { d.scale(c, 1, x, y) } else { d.scale(1, c, x, y) } } else { d.rotate(Angle(radians: a), x, y) }
        super.draw(d); d.pop()
    }
}
struct Clip { var shape: any Shape, plain: Bool }
@MainActor final class ClipNode<C: View>: KNode<C, Clip> {
    override func draw(_ d: Pen) { d.save(); if k.plain { d.clip(bounds) } else { d.clip(k.shape.path(in: bounds)) }; super.draw(d); d.pop() }
    override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool { bounds.contains(p) ? super.hit(p, &at) : false }
}
struct Shade { var c: Color, r: CGFloat, x: CGFloat, y: CGFloat }
@MainActor final class ShadeNode<C: View>: KNode<C, Shade> { override func draw(_ d: Pen) { if k.c.a <= 0 { super.draw(d); return }; d.shadow(k.r, k.x, k.y, k.c, bounds); super.draw(d); d.pop() } }
@MainActor final class BlurNode<C: View>: KNode<C, CGFloat> {
    var m = Moving(0)
    override func setup() { m = Moving(Double(k)) }
    override func changed(_ o: CGFloat) { m.go(Double(k), root.now) }
    override func draw(_ d: Pen) { if m.live(root.now) { root.moving = true }; let r = m.value(root.now); if r < 0.2 { super.draw(d) } else { d.blur(CGFloat(r), bounds); super.draw(d); d.pop() } }
}
@MainActor final class ToneNode<C: View>: KNode<C, [Double]> { override func draw(_ d: Pen) { d.tone(k, bounds); super.draw(d); d.pop() } }
struct Masked<C: View, M: View>: View, Primitive { typealias Body = Never; let content: C, mask: M, a: Alignment; func _node(_ c: Seat) -> Node { MaskNode<C, M>(self, c) } }
@MainActor final class MaskNode<C: View, M: View>: WrapNode {
    var others: [Node] = [], a: Alignment
    init(_ v: Masked<C, M>, _ c: Seat) { a = v.a; super.init(c, Masked<C, M>.self); child(0, v.content); child(1, v.mask) }
    override func apply(_ x: Any) { let v = x as! Masked<C, M>; child(0, v.content); child(1, v.mask) }
    override func find() { parts = kids[0].leaves; others = kids[1].leaves }
    override func arrange(_ p: ProposedViewSize) { find(); putInside(bounds, p); let q = ProposedViewSize(frame.size); for k in others { k.place(fit(k.size(q), a), q) } }
    override func draw(_ d: Pen) { d.mask(bounds); for k in parts { k.paint(d) }; d.maskWith(bounds); for k in others { k.paint(d) }; d.maskDone() }
}

/* ---------- drawing by hand ---------- */

public struct Canvas<S>: View, Primitive {
    public typealias Body = Never
    let f: (inout GraphicsContext, CGSize) -> Void
    public init(opaque: Bool = false, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) where S == EmptyView { f = renderer }
    func _node(_ c: Seat) -> Node { CanvasNode(f, c, Self.self) }
}
protocol CanvasParts { var f: (inout GraphicsContext, CGSize) -> Void { get } }
extension Canvas: CanvasParts {}
@MainActor final class CanvasNode: Node {
    var f: (inout GraphicsContext, CGSize) -> Void
    init(_ f: @escaping (inout GraphicsContext, CGSize) -> Void, _ c: Seat, _ t: Any.Type) { self.f = f; super.init(c, t) }
    override func apply(_ v: Any) { f = (v as! CanvasParts).f }
    override func measure(_ p: ProposedViewSize) -> CGSize { p.replacingUnspecifiedDimensions() }
    override func draw(_ d: Pen) {
        d.save(); d.clip(bounds)
        var g = GraphicsContext(pen: d, env: env)
        withObservationTracking { f(&g, frame.size) } onChange: { [weak self] in DispatchQueue.main.async { MainActor.assumeIsolated { self?.root.wake() } } }
        g.end(); d.pop()
    }
    override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool { bounds.contains(p) }
}
@MainActor @preconcurrency public struct GraphicsContext {
    let pen: Pen, env: EnvironmentValues
    var saves = 0
    public var opacity = 1.0
    public var environment: EnvironmentValues { env }
    public struct Shading { let s: any ShapeStyle; public static func color(_ c: Color) -> Shading { Shading(s: c) }; public static func style<S: ShapeStyle>(_ s: S) -> Shading { Shading(s: s) }
        public static func linearGradient(_ g: Gradient, startPoint: CGPoint, endPoint: CGPoint) -> Shading { Shading(s: LinearGradient(gradient: g, startPoint: UnitPoint(x: startPoint.x, y: startPoint.y), endPoint: UnitPoint(x: endPoint.x, y: endPoint.y))) }
        public static func radialGradient(_ g: Gradient, center: CGPoint, startRadius: CGFloat, endRadius: CGFloat) -> Shading { Shading(s: RadialGradient(gradient: g, center: UnitPoint(x: center.x, y: center.y), startRadius: startRadius, endRadius: endRadius)) } }
    // (gradients here are in points already: a unit square makes that work)
    private var unit: CGRect { CGRect(x: 0, y: 0, width: 1, height: 1) }
    private func dim(_ s: any ShapeStyle) -> any ShapeStyle { if opacity < 1, let c = s as? Color { return c.opacity(opacity) }; return s }
    public func fill(_ p: Path, with s: Shading, style: FillStyle = FillStyle()) { pen.fill(p, dim(s.s), unit, style.evenOdd) }
    public func stroke(_ p: Path, with s: Shading, lineWidth: CGFloat = 1) { pen.stroke(p, StrokeStyle(lineWidth: lineWidth), dim(s.s), unit) }
    public func stroke(_ p: Path, with s: Shading, style: StrokeStyle) { pen.stroke(p, style, dim(s.s), unit) }
    public struct ResolvedImage { var i: Image; public var size: CGSize { i.cg.map { CGSize(width: CGFloat($0.width) / i.scale, height: CGFloat($0.height) / i.scale) } ?? .zero } }
    public struct ResolvedText { let t: Text, w: Words; public func measure(in s: CGSize) -> CGSize { w.size } }
    public func resolve(_ i: Image) -> ResolvedImage { ResolvedImage(i: i) }
    public func resolve(_ t: Text) -> ResolvedText { ResolvedText(t: t, w: Type.set(t.runs, env, nil, 1, nil)) }
    public func draw(_ i: Image, in r: CGRect) { if let g = i.cg { pen.image(g, r, i.smooth, nil, opacity) } }
    public func draw(_ i: ResolvedImage, in r: CGRect) { draw(i.i, in: r) }
    public func draw(_ i: Image, at p: CGPoint, anchor a: UnitPoint = .center) { let s = resolve(i).size; draw(i, in: CGRect(x: p.x - s.width * a.x, y: p.y - s.height * a.y, width: s.width, height: s.height)) }
    public func draw(_ t: Text, at p: CGPoint, anchor a: UnitPoint = .center) { draw(resolve(t), at: p, anchor: a) }
    public func draw(_ t: ResolvedText, at p: CGPoint, anchor a: UnitPoint = .center) { var y = p.y - t.w.size.height * a.y; for l in t.w.lines { for q in l.pieces { let c = q.color ?? env.color ?? .primary; pen.text(q.s, p.x - t.w.size.width * a.x + q.x, y + l.up, q.size, q.weight, opacity < 1 ? c.opacity(opacity) : c, q.kern, q.slant) }; y += l.up + l.down } }
    private mutating func hold() { pen.save(); saves += 1 }
    public mutating func translateBy(x: CGFloat, y: CGFloat) { pen.push(x, y); saves += 1 }
    public mutating func scaleBy(x: CGFloat, y: CGFloat) { hold(); pen.scale(x, y, 0, 0) }
    public mutating func rotate(by a: Angle) { hold(); pen.rotate(a, 0, 0) }
    public mutating func clip(to p: Path, style: FillStyle = FillStyle()) { hold(); pen.clip(p) }
    public func drawLayer(_ f: (inout GraphicsContext) -> Void) { pen.save(); var g = GraphicsContext(pen: pen, env: env); g.opacity = opacity; f(&g); g.end(); pen.pop() }
    public enum BlendMode { case normal, multiply, screen, plusLighter, overlay }
    public var blendMode: BlendMode { get { .normal } nonmutating set {} }
    func end() { for _ in 0..<saves { pen.pop() } }
}

/* ---------- the time ---------- */

public protocol TimelineSchedule { func step(_ now: Double) -> Double?; func paused() -> Bool }
public struct PeriodicTimelineSchedule: TimelineSchedule { let from: Date, by: Double; public init(from: Date, by: TimeInterval) { self.from = from; self.by = by }; public func step(_ now: Double) -> Double? { by }; public func paused() -> Bool { false } }
public struct AnimationTimelineSchedule: TimelineSchedule { let gap: Double, stop: Bool; public init(minimumInterval: Double? = nil, paused: Bool = false) { gap = minimumInterval ?? 1 / 60; stop = paused }; public func step(_ now: Double) -> Double? { gap }; public func paused() -> Bool { stop } }
public struct EveryMinuteTimelineSchedule: TimelineSchedule { public func step(_ now: Double) -> Double? { 60 - now.truncatingRemainder(dividingBy: 60) }; public func paused() -> Bool { false } }
public extension TimelineSchedule where Self == PeriodicTimelineSchedule { static func periodic(from: Date, by: TimeInterval) -> PeriodicTimelineSchedule { PeriodicTimelineSchedule(from: from, by: by) } }
public extension TimelineSchedule where Self == AnimationTimelineSchedule { static var animation: AnimationTimelineSchedule { AnimationTimelineSchedule() }; static func animation(minimumInterval: Double? = nil, paused: Bool = false) -> AnimationTimelineSchedule { AnimationTimelineSchedule(minimumInterval: minimumInterval, paused: paused) } }
public extension TimelineSchedule where Self == EveryMinuteTimelineSchedule { static var everyMinute: EveryMinuteTimelineSchedule { EveryMinuteTimelineSchedule() } }
public struct TimelineViewDefaultContext { public let date: Date; public enum Cadence { case live, seconds, minutes }; public var cadence: Cadence { .live } }
public struct TimelineView<S: TimelineSchedule, Content: View>: View, Primitive {
    public typealias Body = Never
    public typealias Context = TimelineViewDefaultContext
    let s: S, content: (TimelineViewDefaultContext) -> Content
    public init(_ s: S, @ViewBuilder content: @escaping (TimelineViewDefaultContext) -> Content) { self.s = s; self.content = content }
    func _node(_ c: Seat) -> Node { TimeNode<S, Content>(self, c) }
}
@MainActor final class TimeNode<S: TimelineSchedule, C: View>: ClearNode, Ticker {
    var v: TimelineView<S, C>, next = 0.0
    init(_ v: TimelineView<S, C>, _ c: Seat) { self.v = v; super.init(c, TimelineView<S, C>.self); again(); arm() }
    override func apply(_ x: Any) { v = x as! TimelineView<S, C>; again(); arm() }
    override func refresh() { again() }
    override func onGone() { root.tickers[ObjectIdentifier(self)] = nil }
    private func arm() { if v.s.paused() { root.tickers[ObjectIdentifier(self)] = nil } else { root.tickers[ObjectIdentifier(self)] = self; if next == 0 { next = Mem.now + (v.s.step(Mem.now) ?? 1) }; root.wake() } }
    /// (nothing that can't be seen: another tab's, scrolled away, or behind a game)
    private var out: Bool { let l = leaves; return l.isEmpty || l.contains { !$0.placed || $0.seen >= root.count - 2 } }
    func due(_ now: Double) -> Bool { now >= next - 0.004 && out }
    func tick(_ now: Double) { guard due(now) else { return }; next = max(next + (v.s.step(now) ?? 1), now); invalidate(Transaction()) }
    private func again() {
        let x = withObservationTracking { v.content(.init(date: Date())) } onChange: { [weak self] in if Thread.isMainThread { MainActor.assumeIsolated { self?.invalidate() } } else { DispatchQueue.main.async { MainActor.assumeIsolated { self?.invalidate() } } } }
        child(0, x)
    }
}

/* ---------- coming, going and changing ---------- */

@MainActor final class EnvNode<C: View>: CNode<C, (inout EnvironmentValues) -> Void> { override func inside(_ e: EnvironmentValues) -> EnvironmentValues { var x = e; k(&x); return x } }
@MainActor final class TraitNode<C: View>: CNode<C, (inout Traits) -> Void> { override func setup() { k(&traits) }; override func changed(_ o: @escaping (inout Traits) -> Void) { k(&traits) } }
struct Life { var on: (() -> Void)?; var off: (() -> Void)? }
@MainActor final class LifeNode<C: View>: CNode<C, Life> {
    override func setup() { if let f = k.on { root.after.append(f) } }
    override func onGone() { if let f = k.off { root.after.append(f); root.poke() } }
}
struct Watch<V: Equatable> { var v: V; var first: Bool; var f: (V, V) -> Void }
@MainActor final class WatchNode<C: View, V: Equatable>: CNode<C, Watch<V>> {
    override func setup() { if k.first { let f = k.f, v = k.v; root.after.append { f(v, v) } } }
    override func changed(_ o: Watch<V>) { if o.v != k.v { let f = k.f, a = o.v, b = k.v, tx = Mem.tx; root.after.append { withTransaction(tx) { f(a, b) } } } }
}
struct Job { var id: AnyHashable?; var f: @Sendable @MainActor () async -> Void }
@MainActor final class JobNode<C: View>: CNode<C, Job> {
    var t: Task<Void, Never>?
    private func go() { t?.cancel(); let f = k.f; t = Task { @MainActor in await f() } }
    override func setup() { root.after.append { [weak self] in if self?.gone == false { self?.go() } } }
    override func changed(_ o: Job) { if o.id != k.id { go() } }
    override func onGone() { t?.cancel() }
}
struct Animated<V: Equatable> { var a: Animation?; var v: V }
@MainActor final class AnimNode<C: View, V: Equatable>: CNode<C, Animated<V>> {
    override func apply(_ x: Any) {
        let v = x as! Wrap<C, Animated<V>>
        guard v.k.v != k.v else { super.apply(x); return }
        let was = Mem.tx; Mem.tx = Transaction(animation: v.k.a); if let a = v.k.a { root.layoutTx = a }
        super.apply(x); Mem.tx = was
    }
}
@MainActor final class IdNode<C: View>: CNode<C, AnyHashable> {
    override func setup() { traits.tag = k }
    override func apply(_ x: Any) { let v = x as! Wrap<C, AnyHashable>; if v.k != k { trim(0); traits.tag = v.k }; super.apply(x) }
}
/// a transition: how it comes in (going is drawn by the root, once it's left)
@MainActor final class EnterNode<C: View>: KNode<C, AnyTransition> {
    var start = 0.0, anim: Animation?
    override func setup() { traits.transition = k; if !root.quiet, let a = k.animation ?? Mem.tx.animation, !Mem.tx.disablesAnimations { anim = a; start = root.now } }
    override func changed(_ o: AnyTransition) { traits.transition = k }
    override func draw(_ d: Pen) {
        if let a = anim, !a.done(root.now - start) { root.moving = true; k.apply(d, a.at(root.now - start), frame.size) { super.draw(d) } } else { super.draw(d) }
    }
}

/* ---------- messages from inside to outside ---------- */

public protocol PreferenceKey { associatedtype Value; static var defaultValue: Value { get }; static func reduce(value: inout Value, nextValue: () -> Value) }
public struct Anchor<V> { let value: @MainActor () -> V; public struct Source { let f: @MainActor (Node) -> V } }
public extension Anchor.Source where V == CGRect { static var bounds: Anchor<CGRect>.Source { .init { n in CGRect(origin: n.toWindow(.zero), size: n.frame.size) } } }
@MainActor protocol Teller { func tell<K: PreferenceKey>(_ k: K.Type, _ v: inout K.Value) }
struct Pref<K: PreferenceKey> { var set: @MainActor (Node, inout K.Value) -> Void }
@MainActor final class PrefNode<C: View, K: PreferenceKey>: KNode<C, Pref<K>>, Teller { func tell<Q: PreferenceKey>(_ q: Q.Type, _ v: inout Q.Value) { if Q.self == K.self, var x = v as? K.Value { k.set(self, &x); v = x as! Q.Value } } }
extension Node {
    func heard<K: PreferenceKey>(_ k: K.Type) -> K.Value {
        var v = K.defaultValue
        func walk(_ n: Node) { for c in n.kids { walk(c) }; if let t = n as? Teller { t.tell(k, &v) } }
        walk(self); return v
    }
}
struct Hear<K: PreferenceKey> { var f: (K.Value) -> Void }
@MainActor final class HearNode<C: View, K: PreferenceKey>: KNode<C, Hear<K>> where K.Value: Equatable {
    var last: K.Value?
    override func arrange(_ p: ProposedViewSize) { super.arrange(p); let v = heard(K.self); if last != v { last = v; let f = k.f; root.after.append { f(v) } } }
}
struct OverPref<C: View, K: PreferenceKey, O: View>: View, Primitive { typealias Body = Never; let content: C, f: (K.Value) -> O, a: Alignment; func _node(_ c: Seat) -> Node { OverPrefNode<C, K, O>(self, c) } }
@MainActor final class OverPrefNode<C: View, K: PreferenceKey, O: View>: WrapNode {
    var v: OverPref<C, K, O>, others: [Node] = []
    init(_ v: OverPref<C, K, O>, _ c: Seat) { self.v = v; super.init(c, OverPref<C, K, O>.self); child(0, v.content) }
    override func apply(_ x: Any) { v = x as! OverPref<C, K, O>; child(0, v.content) }
    override func refresh() { root.full = true }
    override func find() { parts = kids[0].leaves }
    override func arrange(_ p: ProposedViewSize) { find(); putInside(bounds, p); child(1, watching { v.f(heard(K.self)) }); others = kids[1].leaves; let q = ProposedViewSize(frame.size); for k in others { k.forget(); k.place(fit(k.size(q), v.a), q) } }
    override var inOrder: [Node] { parts + others }
}

/* ---------- the edges of the screen ---------- */

@MainActor final class BleedNode<C: View>: KNode<C, Edge.Set> {
    private var over: EdgeInsets {
        let o = toWindow(.zero), z = root.size, s = root.safe; var e = EdgeInsets()
        if k.contains(.top), o.y <= s.top + 0.5 { e.top = o.y }
        if k.contains(.bottom), o.y + frame.height >= z.height - s.bottom - 0.5 { e.bottom = z.height - o.y - frame.height }
        if k.contains(.leading), o.x <= s.leading + 0.5 { e.leading = o.x }
        if k.contains(.trailing), o.x + frame.width >= z.width - s.trailing - 0.5 { e.trailing = z.width - o.x - frame.width }
        return e
    }
    override func arrange(_ p: ProposedViewSize) { find(); let e = over, r = CGRect(x: -e.leading, y: -e.top, width: frame.width + e.w, height: frame.height + e.h), q = ProposedViewSize(r.size), z = many(q); var b = fit(z, .center, in: r)
        // (something shorter than the room it's given goes to the edge it runs under)
        if e.top > 0, e.bottom <= 0 { b.origin.y = r.minY } else if e.bottom > 0, e.top <= 0 { b.origin.y = r.maxY - z.height }
        putInside(b, q)
    }
    override func inside(_ e: EnvironmentValues) -> EnvironmentValues { var x = e; if k.contains(.top) { x.insets.top = 0 }; if k.contains(.bottom) { x.insets.bottom = 0 }; return x }
}
struct SafeInset<C: View, I: View>: View, Primitive { typealias Body = Never; let content: C, inset: I, bottom: Bool, gap: CGFloat; func _node(_ c: Seat) -> Node { SafeInsetNode<C, I>(self, c) } }
@MainActor final class SafeInsetNode<C: View, I: View>: WrapNode {
    var v: SafeInset<C, I>, others: [Node] = []
    init(_ v: SafeInset<C, I>, _ c: Seat) { self.v = v; super.init(c, SafeInset<C, I>.self); child(0, v.content); child(1, v.inset) }
    override func apply(_ x: Any) { v = x as! SafeInset<C, I>; child(0, v.content); child(1, v.inset) }
    override func find() { parts = kids[0].leaves; others = kids[1].leaves }
    private func h(_ p: ProposedViewSize) -> CGFloat { others.map { $0.size(ProposedViewSize(width: p.width, height: nil)).height }.max().map { $0 + v.gap } ?? 0 }
    override func measure(_ p: ProposedViewSize) -> CGSize { find(); let x = h(p), s = many(ProposedViewSize(width: p.width, height: p.height.map { max(0, $0 - x) })); return CGSize(width: s.width, height: s.height + x) }
    override func arrange(_ p: ProposedViewSize) {
        find(); let q = ProposedViewSize(frame.size), x = h(q)
        putInside(CGRect(x: 0, y: v.bottom ? 0 : x, width: frame.width, height: frame.height - x), ProposedViewSize(width: frame.width, height: frame.height - x))
        for k in others { let s = k.size(ProposedViewSize(width: frame.width, height: nil)); k.place(CGRect(x: (frame.width - s.width) / 2, y: v.bottom ? frame.height - s.height : 0, width: s.width, height: s.height), ProposedViewSize(width: frame.width, height: nil)) }
    }
    override var inOrder: [Node] { parts + others }
}
@MainActor final class SpaceNode<C: View>: KNode<C, AnyHashable>, Spaced { var spaceName: AnyHashable { k } }
@MainActor final class SayNode<C: View>: KNode<C, (inout Spoken) -> Void> { override func setup() { var s = Spoken(); k(&s); spoken = s }; override func changed(_ o: @escaping (inout Spoken) -> Void) { setup() } }
