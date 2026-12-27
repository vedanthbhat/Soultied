import Foundation

/* ---------- fingers ---------- */

/// something under a finger that wants to know
struct Hit {
    enum Kind { case tap(Int, (CGPoint) -> Void), press(PressTarget), drag(DragTarget, simultaneous: Bool), scroll(Scroller), hold(Double, CGFloat, (Bool) -> Void, () -> Void), zone(ZoneTarget), block }
    let node: Node, kind: Kind
}
@MainActor protocol PressTarget: AnyObject { func pressed(_ on: Bool); func fire(); var live: Bool { get } }
@MainActor protocol DragTarget: AnyObject { var least: CGFloat { get }; func moved(_ v: DragGesture.Value); func ended(_ v: DragGesture.Value, _ cancelled: Bool) }
@MainActor protocol Scroller: AnyObject { var axes: Axis.Set { get }; func begin(); func drag(_ dx: CGFloat, _ dy: CGFloat) -> Bool; func release(_ vx: CGFloat, _ vy: CGFloat); var canMove: (Bool, Bool) { get }; var node: Node { get } }
@MainActor protocol ZoneTarget: AnyObject { func touches(_ down: [Int: CGPoint], began: Int?) }

@MainActor final class Pointer {
    unowned var root: Root!
    final class Finger {
        var start: CGPoint, at: CGPoint, t0: Double, hits: [Hit], owner: Hit?, pressed: PressTarget?, zone: Hit?, track: [(Double, CGPoint)] = [], held: Task<Void, Never>?, spent = false, last: CGPoint
        init(_ p: CGPoint, _ t: Double, _ h: [Hit]) { start = p; at = p; last = p; t0 = t; hits = h }
    }
    var fingers: [Int: Finger] = [:]
    private var coasting: [ObjectIdentifier: Scroller] = [:]
    private var taps: (ObjectIdentifier, Double, Int)?

    func find(_ p: CGPoint) -> [Hit] { var h: [Hit] = []; if let o = root.over.last { o.find(p, &h); return h }; for k in root.top.leaves.reversed() { if k.hit(k.fromParent(p), &h) { break } }; return h }

    func down(_ id: Int, _ p: CGPoint) {
        let h = find(p), f = Finger(p, Mem.now, h); fingers[id] = f
        f.track = [(Mem.now, p)]
        for x in h { if case .scroll(let s) = x.kind { s.begin(); coasting[ObjectIdentifier(s)] = nil } }
        if let z = h.first(where: { if case .zone = $0.kind { return true }; return false }) { f.zone = z; f.owner = z; tellZone(z, id); return }
        if let b = h.first(where: { if case .press = $0.kind { return true }; if case .block = $0.kind { return true }; return false }), case .press(let t) = b.kind, t.live { f.pressed = t; t.pressed(true) }
        for x in h { if case .hold(let d, _, _, let done) = x.kind { f.held = Task { @MainActor [weak self, weak f] in try? await Task.sleep(nanoseconds: UInt64(d * 1e9)); guard !Task.isCancelled, let self, let f, self.fingers[id] === f, f.owner == nil else { return }; f.spent = true; f.pressed?.pressed(false); f.pressed = nil; done() }; break } }
        for x in h { if case .drag(let g, _) = x.kind, g.least <= 0 { f.owner = x; g.moved(value(f, x)); break } }
        root.wake()
    }
    func move(_ id: Int, _ p: CGPoint) {
        guard let f = fingers[id] else { return }
        f.at = p; let now = Mem.now; f.track.append((now, p)); while f.track.count > 2, now - f.track[0].0 > 0.1 { f.track.removeFirst() }
        defer { f.last = p; root.wake() }
        if let z = f.zone { tellZone(z, nil); return }
        let dx = p.x - f.start.x, dy = p.y - f.start.y, d = hypot(dx, dy)
        if f.owner == nil, !f.spent {
            if d > 8 {
                f.held?.cancel()
                // deepest first: whoever this movement is for
                for x in f.hits {
                    if case .drag(let g, _) = x.kind, d >= g.least { take(f, x); break }
                    if case .scroll(let s) = x.kind { let (h, v) = s.canMove; if (v && abs(dy) > abs(dx)) || (h && abs(dx) >= abs(dy)) { take(f, x); f.last = p; break } }
                }
            }
            if let b = f.pressed, f.owner == nil, d > 60 { b.pressed(false); f.pressed = nil }
        }
        switch f.owner?.kind {
        case .drag(let g, _)?: g.moved(value(f, f.owner!))
        case .scroll(let s)?: if !s.drag(p.x - f.last.x, p.y - f.last.y) { /* at its end: the one around it */ for x in f.hits { if case .scroll(let o) = x.kind, o !== s, o.drag(p.x - f.last.x, p.y - f.last.y) { break } } }
        default: break
        }
        for x in f.hits { if case .drag(let g, true) = x.kind, f.owner.map({ $0.node !== x.node }) ?? true, d >= g.least { g.moved(value(f, x)) } }
    }
    private func take(_ f: Finger, _ x: Hit) { f.owner = x; f.pressed?.pressed(false); f.pressed = nil }
    func up(_ id: Int, _ p: CGPoint, cancelled: Bool) {
        guard let f = fingers.removeValue(forKey: id) else { return }
        f.at = p; f.held?.cancel(); defer { root.wake() }
        if let z = f.zone { tellZone(z, nil); return }
        let v = speed(f)
        switch f.owner?.kind {
        case .drag(let g, _)?: g.ended(value(f, f.owner!), cancelled)
        case .scroll(let s)?: s.release(v.x, v.y); coasting[ObjectIdentifier(s)] = s
        default: break
        }
        for x in f.hits { if case .drag(let g, true) = x.kind, f.owner.map({ $0.node !== x.node }) ?? true { g.ended(value(f, x), cancelled) } }
        if let b = f.pressed { b.pressed(false); if !cancelled { b.fire() }; return }
        guard f.owner == nil || { if case .drag(let g, _)? = f.owner?.kind { return g.least <= 0 }; return false }(), !cancelled, !f.spent, hypot(p.x - f.start.x, p.y - f.start.y) < 12 else { return }
        for x in f.hits {
            if case .block = x.kind { return }
            if case .tap(let n, let go) = x.kind {
                let k = ObjectIdentifier(x.node), c = taps.map { $0.0 == k && Mem.now - $0.1 < 0.35 ? $0.2 + 1 : 1 } ?? 1
                if n > 1 { taps = (k, Mem.now, c); if c < n { continue }; taps = nil }
                go(local(x.node, p)); return
            }
        }
    }
    func local(_ n: Node, _ p: CGPoint) -> CGPoint { let o = n.toWindow(.zero); return CGPoint(x: p.x - o.x, y: p.y - o.y) }
    private func speed(_ f: Finger) -> CGPoint { guard let a = f.track.first, let b = f.track.last, b.0 - a.0 > 0.005 else { return .zero }; let d = b.0 - a.0; return CGPoint(x: (b.1.x - a.1.x) / d, y: (b.1.y - a.1.y) / d) }
    private func value(_ f: Finger, _ x: Hit) -> DragGesture.Value {
        let o = x.node.toWindow(.zero), v = speed(f)
        return DragGesture.Value(time: Date(), location: CGPoint(x: f.at.x - o.x, y: f.at.y - o.y), startLocation: CGPoint(x: f.start.x - o.x, y: f.start.y - o.y), velocity: CGSize(width: v.x, height: v.y))
    }
    private func tellZone(_ z: Hit, _ began: Int?) {
        guard case .zone(let t) = z.kind else { return }
        var d: [Int: CGPoint] = [:]; for (i, f) in fingers where f.zone?.node === z.node { d[i] = local(z.node, f.at) }
        t.touches(d, began: began)
    }
    func glide(_ now: Double) { if !coasting.isEmpty { root.full = true }; for (_, s) in coasting { if !(s as? Coaster)!.coast(now) { coasting[ObjectIdentifier(s)] = nil } else { root.moving = true } } }
    func coastNow(_ s: Scroller) { coasting[ObjectIdentifier(s)] = s; root.poke() }
}
@MainActor protocol Coaster { func coast(_ now: Double) -> Bool }

/* ---------- gestures ---------- */

public protocol Gesture { associatedtype Value; @MainActor @preconcurrency func _hits(_ n: Node, _ s: GestureSink<Value>) }
/// what's listening to a gesture
@MainActor public final class GestureSink<V> { var changed: [(V) -> Void] = [], ended: [(V) -> Void] = [], reset: [() -> Void] = [], out: [Hit] = [] }

public struct DragGesture: Gesture {
    public struct Value: Equatable { public var time: Date, location: CGPoint, startLocation: CGPoint, velocity: CGSize; public var translation: CGSize { CGSize(width: location.x - startLocation.x, height: location.y - startLocation.y) }; public var predictedEndTranslation: CGSize { CGSize(width: translation.width + velocity.width * 0.25, height: translation.height + velocity.height * 0.25) }; public var predictedEndLocation: CGPoint { CGPoint(x: location.x + velocity.width * 0.25, y: location.y + velocity.height * 0.25) } }
    let least: CGFloat, global: Bool
    public init(minimumDistance: CGFloat = 10, coordinateSpace: CoordinateSpace = .local) { least = minimumDistance; if case .global = coordinateSpace { global = true } else { global = false } }
    public init(minimumDistance: CGFloat = 10, coordinateSpace: some CoordinateSpaceProtocol) { self.init(minimumDistance: minimumDistance, coordinateSpace: coordinateSpace.space) }
    final class Target: DragTarget { let least: CGFloat, s: GestureSink<Value>, global: Bool, n: Node; init(_ l: CGFloat, _ s: GestureSink<Value>, _ g: Bool, _ n: Node) { least = l; self.s = s; global = g; self.n = n }
        private func fix(_ v: Value) -> Value { guard global else { return v }; let o = n.toWindow(.zero); var x = v; x.location.x += o.x; x.location.y += o.y; x.startLocation.x += o.x; x.startLocation.y += o.y; return x }
        func moved(_ v: Value) { let v = fix(v); s.changed.forEach { $0(v) } }
        func ended(_ v: Value, _ c: Bool) { let v = fix(v); if !c { s.ended.forEach { $0(v) } }; s.reset.forEach { $0() } } }
    public func _hits(_ n: Node, _ s: GestureSink<Value>) { s.out.append(Hit(node: n, kind: .drag(Target(least, s, global, n), simultaneous: false))) }
}
public struct TapGesture: Gesture { public typealias Value = Void; let n: Int; public init(count: Int = 1) { n = count }; public func _hits(_ x: Node, _ s: GestureSink<Void>) { s.out.append(Hit(node: x, kind: .tap(n) { _ in s.ended.forEach { $0(()) } })) } }
public struct SpatialTapGesture: Gesture { public struct Value { public let location: CGPoint }; let n: Int; public init(count: Int = 1, coordinateSpace: CoordinateSpace = .local) { n = count }; public func _hits(_ x: Node, _ s: GestureSink<Value>) { s.out.append(Hit(node: x, kind: .tap(n) { p in s.ended.forEach { $0(Value(location: p)) } })) } }
public struct LongPressGesture: Gesture { public typealias Value = Bool; let d: Double; public init(minimumDuration: Double = 0.5, maximumDistance: CGFloat = 10) { d = minimumDuration }; public func _hits(_ x: Node, _ s: GestureSink<Bool>) { s.out.append(Hit(node: x, kind: .hold(d, 10, { _ in }, { s.ended.forEach { $0(true) } }))) } }
public struct _Told<G: Gesture>: Gesture { let g: G, add: @MainActor (GestureSink<G.Value>) -> Void; public func _hits(_ n: Node, _ s: GestureSink<G.Value>) { add(s); g._hits(n, s) } }
public struct _Both<A: Gesture, B: Gesture>: Gesture { public typealias Value = Void; let a: A, b: B; public func _hits(_ n: Node, _ s: GestureSink<Void>) { let x = GestureSink<A.Value>(), y = GestureSink<B.Value>(); a._hits(n, x); b._hits(n, y); s.out += x.out + y.out } }
public extension Gesture {
    func onChanged(_ f: @escaping (Value) -> Void) -> _Told<Self> { _Told(g: self) { $0.changed.append(f) } }
    func onEnded(_ f: @escaping (Value) -> Void) -> _Told<Self> { _Told(g: self) { $0.ended.append(f) } }
    func updating<S>(_ st: GestureState<S>, body: @escaping (Value, inout S, inout Transaction) -> Void) -> _Told<Self> { _Told(g: self) { s in s.changed.append { v in var x = st.state.wrappedValue, t = Transaction(); body(v, &x, &t); st.state.wrappedValue = x }; s.reset.append { st.state.wrappedValue = st.start } } }
    func simultaneously<O: Gesture>(with o: O) -> _Both<Self, O> { _Both(a: self, b: o) }
    func exclusively<O: Gesture>(before o: O) -> _Both<Self, O> { _Both(a: self, b: o) }
}
public struct GestureMask: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let none = GestureMask([]), gesture = GestureMask(rawValue: 1), subviews = GestureMask(rawValue: 2), all: GestureMask = [.gesture, .subviews] }

struct Feel { var hits: @MainActor (Node) -> [Hit]; var first: Bool; var on: Bool }
@MainActor final class FeelNode<C: View>: KNode<C, Feel> {
    private var cached: [Hit]?
    override func changed(_ o: Feel) { cached = nil }
    override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool {
        var inside: [Hit] = []; let h = super.hit(p, &inside); guard h else { return false }
        // (a drag that's going on keeps the listeners it started with)
        let mine = k.on ? k.hits(self) : []
        at += k.first ? mine + inside : inside + mine; return true
    }
}
struct ShapeOfTouch { var shape: any Shape }
@MainActor final class ContentShapeNode<C: View>: KNode<C, ShapeOfTouch> { override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool { let a = super.hit(p, &at); return a || k.shape.path(in: bounds).contains(p) } }
@MainActor final class PassNode<C: View>: KNode<C, Bool> { override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool { k ? super.hit(p, &at) : false } }

/* ---------- buttons ---------- */

public struct ButtonRole: Equatable, Sendable { let n: Int; public static let destructive = ButtonRole(n: 0), cancel = ButtonRole(n: 1) }
@MainActor @preconcurrency public protocol ButtonStyle { associatedtype Body: View; typealias Configuration = ButtonStyleConfiguration; @ViewBuilder func makeBody(configuration: Configuration) -> Body }
public struct ButtonStyleConfiguration { public struct Label: View { let v: AnyView; public var body: some View { v } }; public let label: Label, isPressed: Bool, role: ButtonRole? }
public struct PlainButtonStyle: ButtonStyle { public init() {}; public func makeBody(configuration c: Configuration) -> some View { c.label.opacity(c.isPressed ? 0.7 : 1) } }
public extension ButtonStyle where Self == PlainButtonStyle { static var plain: PlainButtonStyle { PlainButtonStyle() }; static var borderless: PlainButtonStyle { PlainButtonStyle() }; static var automatic: PlainButtonStyle { PlainButtonStyle() } }
struct StyledButton<S: ButtonStyle>: View { let s: S, c: ButtonStyleConfiguration; var body: some View { _StyleHost(s: s, c: c) } }
/// (so the style's own @Environment works)
struct _StyleHost<S: ButtonStyle>: View, Primitive { typealias Body = Never; let s: S, c: ButtonStyleConfiguration; func _node(_ x: Seat) -> Node { StyleNode<S>(self, x) } }
@MainActor final class StyleNode<S: ButtonStyle>: ClearNode, Stored {
    var v: _StyleHost<S>, store: [Int: AnyObject] = [:]
    init(_ v: _StyleHost<S>, _ c: Seat) { self.v = v; super.init(c, _StyleHost<S>.self); again() }
    override func apply(_ x: Any) { v = x as! _StyleHost<S>; again() }
    override func refresh() { again() }
    private func again() { Fields.of(S.self).install(v.s, self); let b = withObservationTracking { v.s.makeBody(configuration: v.c) } onChange: { [weak self] in DispatchQueue.main.async { MainActor.assumeIsolated { self?.invalidate() } } }; child(0, b) }
}
public struct Button<Label: View>: View, Primitive {
    public typealias Body = Never
    let role: ButtonRole?, action: () -> Void, label: Label
    public init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) { role = nil; self.action = action; self.label = label() }
    public init(role: ButtonRole?, action: @escaping () -> Void, @ViewBuilder label: () -> Label) { self.role = role; self.action = action; self.label = label() }
    func _node(_ c: Seat) -> Node { ButtonNode<Label>(self, c) }
}
public extension Button where Label == Text {
    init(_ k: LocalizedStringKey, role: ButtonRole? = nil, action: @escaping () -> Void) { self.init(role: role, action: action) { Text(k) } }
    @_disfavoredOverload init<S: StringProtocol>(_ s: S, role: ButtonRole? = nil, action: @escaping () -> Void) { self.init(role: role, action: action) { Text(s) } }
}
@MainActor final class ButtonNode<L: View>: WrapNode, PressTarget {
    var v: Button<L>, down = false
    init(_ v: Button<L>, _ c: Seat) { self.v = v; super.init(c, Button<L>.self); show() }
    override func apply(_ x: Any) { v = x as! Button<L>; show() }
    override func refresh() { show() }
    private func show() { let c = ButtonStyleConfiguration(label: .init(v: AnyView(v.label)), isPressed: down, role: v.role), s = env.button ?? PlainButtonStyle(); func go<S: ButtonStyle>(_ s: S) { put(AnyView(_StyleHost(s: s, c: c))) }; var e = env; e.button = nil; env = env; go(s) }
    var live: Bool { env.isEnabled }
    func pressed(_ on: Bool) { guard on != down else { return }; down = on; invalidate(Transaction()) }
    func fire() { if env.isEnabled { v.action() } }
    override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool { var h: [Hit] = []; guard super.hit(p, &h) else { return false }; at += h; at.append(Hit(node: self, kind: .press(self))); return true }
    override var spoken: Spoken? { get { var s = super.spoken ?? Spoken(); s.button = true; return s } set { super.spoken = newValue } }
}
struct MenuButton: Identifiable { let id = UUID(); let title: String, role: ButtonRole?, on: Bool, action: () -> Void }

/* ---------- scrolling ---------- */

public struct ScrollView<Content: View>: View, Primitive { public typealias Body = Never; let axes: Axis.Set, content: Content; public init(_ a: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> Content) { axes = a; self.content = content() }; func _node(_ c: Seat) -> Node { ScrollNode<Content>(self, c) } }
@MainActor class AnyScroll: WrapNode {
    var at = CGPoint.zero, full = CGSize.zero, vx: CGFloat = 0, vy: CGFloat = 0, goal: (CGPoint, CGPoint, Double, Animation)?, t = 0.0
    func to(_ p: CGPoint) {}
}
@MainActor final class ScrollNode<C: View>: AnyScroll, Scroller, Coaster {
    var v: ScrollView<C>
    init(_ v: ScrollView<C>, _ c: Seat) { self.v = v; super.init(c, ScrollView<C>.self); put(v.content, inner(c.env)) }
    private func inner(_ e: EnvironmentValues) -> EnvironmentValues { var x = e; x.insets = EdgeInsets(); x.scrollAnchor = nil; return x }
    override func apply(_ x: Any) { v = x as! ScrollView<C>; put(v.content, inner(env)) }
    var axes: Axis.Set { v.axes }
    var node: Node { self }
    private var h: Bool { v.axes.contains(.horizontal) }
    private var w: Bool { v.axes.contains(.vertical) }
    private func ask(_ p: ProposedViewSize) -> ProposedViewSize { ProposedViewSize(width: h ? nil : p.width, height: w ? nil : p.height) }
    override func measure(_ p: ProposedViewSize) -> CGSize { find(); let s = many(ask(p)); return CGSize(width: h ? min(p.width ?? s.width, .infinity) : s.width, height: w ? (p.height ?? s.height) : s.height).finite(s) }
    /// (a scroll view that reaches the bottom of the screen lets its last things clear the bar)
    private var foot: CGFloat { guard w else { return 0 }; let o = toWindow(.zero); return o.y + frame.height > root.size.height - root.safe.bottom + 1 ? root.safe.bottom : 0 }
    override func arrange(_ p: ProposedViewSize) {
        find(); let q = ask(ProposedViewSize(frame.size)), s = many(q); full = CGSize(width: s.width, height: s.height + foot); var y: CGFloat = 0
        // (anchored to its end: it opens there, sits there while it's short, and stays there as things are added or the keyboard comes up)
        if w, let k = env.scrollAnchor?.y, k > 0 { if !fingerOn, last == nil || at.y >= last! - 1 { at.y = far.y * k; vy = 0 }; y = max(0, frame.height - full.height) * k; last = far.y }
        at = clamp(at); putInside(CGRect(x: h ? 0 : (frame.width - s.width) / 2, y: y, width: s.width, height: s.height), h ? ProposedViewSize(width: s.width, height: q.height) : q)
    }
    private var far: CGPoint { CGPoint(x: h ? max(0, full.width - frame.width) : 0, y: w ? max(0, full.height - frame.height) : 0) }
    private func clamp(_ p: CGPoint) -> CGPoint { if fingerOn { return p }; let m = far; return CGPoint(x: min(max(0, p.x), m.x), y: min(max(0, p.y), m.y)) }
    var canMove: (Bool, Bool) { env.scrollDisabled ? (false, false) : (h && far.x > 0, w && far.y > 0) }
    private var fingerOn = false, over = CGPoint.zero, last: CGFloat?
    func begin() { vx = 0; vy = 0; goal = nil }
    func drag(_ dx: CGFloat, _ dy: CGFloat) -> Bool {
        if env.scrollHides, dy > 0, w, !fingerOn { Host.shared.ask("keyboard", "0") }     // (pulled down: the keyboard goes)
        fingerOn = true; let m = far, was = at
        // (past the end it drags heavily, then springs back)
        func go(_ a: CGFloat, _ d: CGFloat, _ hi: CGFloat) -> CGFloat { let n = a - d; return n < 0 && d > 0 || n > hi && d < 0 ? a - d * 0.4 : n }
        if h, m.x > 0 { at.x = go(at.x, dx, m.x) }; if w, m.y > 0 { at.y = go(at.y, dy, m.y) }
        if at != was { root.full = true }
        return at != was
    }
    func release(_ x: CGFloat, _ y: CGFloat) { fingerOn = false; vx = h ? -x : 0; vy = w ? -y : 0; t = Mem.now; let m = far; over = CGPoint(x: at.x < 0 ? at.x : at.x > m.x ? at.x - m.x : 0, y: at.y < 0 ? at.y : at.y > m.y ? at.y - m.y : 0); if over != .zero { let g = CGPoint(x: min(max(0, at.x), m.x), y: min(max(0, at.y), m.y)); fingerOn = true; goal = (at, g, Mem.now, .spring(response: 0.4, dampingFraction: 1)); vx = 0; vy = 0 } }
    func coast(_ now: Double) -> Bool {
        let d = min(0.05, max(0, now - t)); t = now
        if let g = goal { let k = CGFloat(g.3.at(now - g.2)); at = CGPoint(x: g.0.x + (g.1.x - g.0.x) * k, y: g.0.y + (g.1.y - g.0.y) * k); if g.3.done(now - g.2) { goal = nil; fingerOn = false; at = g.1; return false }; return true }
        at.x += vx * d; at.y += vy * d; let k = CGFloat(pow(0.998, d * 1000)); vx *= k; vy *= k
        let c = clamp(at); if c.x != at.x { vx = 0 }; if c.y != at.y { vy = 0 }; at = c
        return abs(vx) > 8 || abs(vy) > 8
    }
    override func to(_ p: CGPoint) { let m = far, g = CGPoint(x: min(max(0, p.x), m.x), y: min(max(0, p.y), m.y)); if let a = Mem.tx.animation { goal = (at, g, Mem.now, a); fingerOn = true; root.pointer.coastNow(self) } else { at = g }; root.poke() }
    override func draw(_ d: Pen) {
        // (where it touches the edge of what's clear, it runs on under the bars)
        let e = toWindow(.zero), up = w && e.y > 0 && e.y <= root.safe.top + 1 ? e.y : 0, dn = w && e.y + frame.height < root.size.height && e.y + frame.height >= root.size.height - root.safe.bottom - 1 ? root.size.height - e.y - frame.height : 0
        let b = bounds.insetBy(dx: h ? 0 : -30, dy: w ? 0 : -30); d.save(); d.clip(CGRect(x: b.minX, y: b.minY - up, width: b.width, height: b.height + up + dn)); let was = d.window, o = d.origin; d.window = CGRect(x: o.x, y: o.y - up, width: frame.width, height: frame.height + up + dn); d.push(-at.x, -at.y); super.draw(d); d.pop(); d.window = was; d.pop()
    }
    override func hit(_ p: CGPoint, _ a: inout [Hit]) -> Bool { guard bounds.contains(p) else { return false }; _ = super.hit(CGPoint(x: p.x + at.x, y: p.y + at.y), &a); a.append(Hit(node: self, kind: .scroll(self))); return true }
    override func toParent(_ p: CGPoint) -> CGPoint { super.toParent(CGPoint(x: p.x - at.x, y: p.y - at.y)) }
}
extension CGSize { func finite(_ s: CGSize) -> CGSize { CGSize(width: width.isFinite ? width : s.width, height: height.isFinite ? height : s.height) } }

@MainActor @preconcurrency public struct ScrollViewProxy {
    let n: Node
    public func scrollTo<ID: Hashable>(_ id: ID, anchor: UnitPoint? = nil) {
        let tx = Mem.tx, n = n
        n.root.after.append {
            var target: Node?; @MainActor func walk(_ x: Node) { if target != nil { return }; if x.traits.tag == AnyHashable(id) { target = x; return }; x.kids.forEach(walk) }; walk(n)
            guard let l = target?.leaves.first else { return }
            var p: Node? = l; while let x = p, !(x is AnyScroll) { p = x.parent }; guard let s = p as? AnyScroll else { return }
            let a = l.toWindow(.zero), b = s.toWindow(.zero), y = a.y - b.y, x = a.x - b.x   // (already moved by where it's scrolled to)
            let r = CGRect(x: x + 2 * 0, y: y, width: l.frame.width, height: l.frame.height); var g = s.at
            if let k = anchor { g.y += r.minY - (s.frame.height - r.height) * k.y; g.x += r.minX - (s.frame.width - r.width) * k.x } else { if r.minY < 0 { g.y += r.minY } else if r.maxY > s.frame.height { g.y += r.maxY - s.frame.height }; if r.minX < 0 { g.x += r.minX } else if r.maxX > s.frame.width { g.x += r.maxX - s.frame.width } }
            withTransaction(tx) { s.to(g) }
        }
        n.root.poke()
    }
}
public struct ScrollViewReader<Content: View>: View, Primitive { public typealias Body = Never; let content: (ScrollViewProxy) -> Content; public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> Content) { self.content = content }; func _node(_ c: Seat) -> Node { ReaderNode<Content>(self, c) } }
@MainActor final class ReaderNode<C: View>: ClearNode {
    private var v: ScrollViewReader<C>
    init(_ v: ScrollViewReader<C>, _ c: Seat) { self.v = v; super.init(c, ScrollViewReader<C>.self); refresh() }
    override func apply(_ x: Any) { v = x as! ScrollViewReader<C>; refresh() }
    override func refresh() { child(0, watching { v.content(ScrollViewProxy(n: self)) }) }
}

/* ---------- real Android things on top: text boxes, web pages ---------- */

/// something the phone puts on the screen itself, where this node is
public struct Control { public let id: Int, kind: String, frame: CGRect, props: [String: String]; let node: Node }
@MainActor public protocol ControlTarget: AnyObject { func told(_ what: String, _ with: String) }
@MainActor class ControlNode: Node, ControlTarget {
    static var next = 1, all: [Int: ControlNode] = [:]
    let cid: Int
    override init(_ c: Seat, _ t: Any.Type) { cid = ControlNode.next; ControlNode.next += 1; super.init(c, t); ControlNode.all[cid] = self }
    override func onGone() { ControlNode.all[cid] = nil }
    var kind: String { "" }
    var props: [String: String] { [:] }
    override func draw(_ d: Pen) { let o = d.origin; root.controls.append(Control(id: cid, kind: kind, frame: CGRect(origin: o, size: frame.size), props: props, node: self)) }
    func told(_ what: String, _ with: String) {}
}
public enum SubmitLabel: Sendable { case done, go, send, search, next, `return`, join, route, `continue` }
public struct TextField<Label: View>: View, Primitive {
    public typealias Body = Never
    let text: Binding<String>, prompt: Text?, axis: Axis, secure: Bool
    func _node(_ c: Seat) -> Node { FieldNode<Label>(self, c) }
}
public extension TextField where Label == Text {
    init(_ t: LocalizedStringKey, text: Binding<String>, prompt: Text? = nil) { self.init(text: text, prompt: prompt ?? Text(t), axis: .horizontal, secure: false) }
    @_disfavoredOverload init<S: StringProtocol>(_ t: S, text: Binding<String>, prompt: Text? = nil) { self.init(text: text, prompt: prompt ?? Text(t), axis: .horizontal, secure: false) }
    init(_ t: LocalizedStringKey, text: Binding<String>, axis: Axis) { self.init(text: text, prompt: Text(t), axis: axis, secure: false) }
    init(_ t: LocalizedStringKey, text: Binding<String>, prompt: Text?, axis: Axis) { self.init(text: text, prompt: prompt ?? Text(t), axis: axis, secure: false) }
}
@MainActor final class FieldNode<L: View>: ControlNode {
    var v: TextField<L>
    init(_ v: TextField<L>, _ c: Seat) { self.v = v; super.init(c, TextField<L>.self) }
    override func apply(_ x: Any) { v = x as! TextField<L> }
    override var kind: String { "field" }
    private var f: Font { env.font ?? .body }
    override func measure(_ p: ProposedViewSize) -> CGSize {
        let line = (f.size * (Type.up + Type.down)).rounded(.up); guard v.axis == .vertical else { return CGSize(width: p.width ?? 200, height: line).finite(CGSize(width: 200, height: line)) }
        var e = env; e.lines = nil; let w = Type.set([Text.Run(s: v.text.wrappedValue.isEmpty ? " " : v.text.wrappedValue + (v.text.wrappedValue.hasSuffix("\n") ? " " : ""))], e, p.width.map { $0 - 4 }, 1, nil), lo = CGFloat(env.minLines ?? 1) * line, hi = CGFloat(env.lines ?? 100) * line
        return CGSize(width: p.width ?? 200, height: min(max(w.size.height, lo), max(lo, hi)))
    }
    override var props: [String: String] {
        let r = v.prompt?.runs.first
        return ["text": v.text.wrappedValue, "hint": v.prompt?.runs.map(\.s).joined() ?? "", "hintColor": "\((r?.color ?? Color(0.6, 0.55, 0.5)).argb)", "color": "\((env.color ?? .primary).argb)", "size": "\(f.size)", "weight": "\(f.weight)", "tint": "\((env.tint ?? .accentColor).argb)", "lines": v.axis == .vertical ? "\(env.lines ?? 100)" : "1", "submit": "\(env.submit)", "keyboard": "\(env.keyboard)", "caps": "\(env.caps)", "fix": env.autocorrect ? "1" : "0", "align": "\(env.align)", "focus": focusWanted.map { $0 ? "1" : "0" } ?? "", "on": env.isEnabled ? "1" : "0"]
    }
    private var focusWanted: Bool? { env.focus?.wants() }
    override func told(_ what: String, _ with: String) {
        switch what { case "text": if with != v.text.wrappedValue { v.text.wrappedValue = with; root.wake() }; case "submit": env.onSubmit?(); case "focus": env.focus?.got(with == "1"); default: break }
    }
    override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool { bounds.contains(p) }
}
struct FocusWish { let wants: () -> Bool, got: (Bool) -> Void }
extension EnvironmentValues { var focus: FocusWish? { get { custom[ObjectIdentifier(FocusWish.self)] as? FocusWish } set { custom[ObjectIdentifier(FocusWish.self)] = newValue } } }

/* ---------- the phone's own views inside ours ---------- */

@MainActor @preconcurrency public protocol PhonePage: AnyObject { var pageId: Int { get } }
@MainActor public protocol PhoneViewHolder: AnyObject { func update(_ v: any View, _ e: EnvironmentValues); func gone(); func sized(_ s: CGSize); var page: (any PhonePage)? { get }; var feels: Bool { get }; func touch(_ down: [Int: CGPoint]) }
/// a view the phone makes (UIViewRepresentable, in our UIKit)
@MainActor @preconcurrency public protocol PhoneView: View { func _hold() -> any PhoneViewHolder }
@MainActor final class PhoneNode: ControlNode, ZoneTarget {
    var h: any PhoneViewHolder
    private var v: any View
    init(_ v: any PhoneView, _ c: Seat, _ t: Any.Type) { h = v._hold(); self.v = v; super.init(c, t) }
    override func apply(_ x: Any) { v = x as! any View; refresh() }
    override func refresh() { watching { h.update(v, env) } }
    override func onGone() { h.gone(); super.onGone() }
    override var kind: String { h.page == nil ? "" : "web" }
    override var props: [String: String] { ["page": "\(h.page?.pageId ?? 0)"] }
    override func measure(_ p: ProposedViewSize) -> CGSize { p.replacingUnspecifiedDimensions() }
    override func arrange(_ p: ProposedViewSize) { h.sized(frame.size) }
    override func draw(_ d: Pen) { if h.page != nil { super.draw(d); d.hole(bounds) } }
    /// (a finger that lands on a web page is the page's)
    static var pageHit = 0
    override func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool { guard bounds.contains(p) else { return false }; if h.feels { at.append(Hit(node: self, kind: .zone(self))) }; if let g = h.page { PhoneNode.pageHit = g.pageId }; return true }
    func touches(_ down: [Int: CGPoint], began: Int?) { h.touch(down); root.wake() }
}
