@_exported import Foundation
@_spi(Reflection) import Swift
#if canImport(FoundationNetworking)
@_exported import FoundationNetworking
#endif
@_exported import Observation

/*
 * The pieces of SwiftUI that Soultied's screens use, for Android, so the iPhone app's own screens run on both phones.
 * It isn't all of SwiftUI: only what the app needs, drawn with Android's canvas (see android/README.md).
 *
 * How it works: every view that's on screen has a Node. When something a view read changes, that node works out its
 * body again and hands the new values down; then everything is measured and placed, and drawn as a list of commands.
 */

@MainActor @preconcurrency public protocol View {
    associatedtype Body: View
    @ViewBuilder @MainActor @preconcurrency var body: Body { get }
}

extension Never: View { public var body: Never { fatalError() } }

/// a view the framework draws or lays out itself
@MainActor protocol Primitive { func _node(_ c: Seat) -> Node }
public extension View where Body == Never { var body: Never { fatalError("no body") } }

/// where a new node goes
@MainActor struct Seat {
    unowned let root: Root
    let parent: Node?
    let env: EnvironmentValues
}

@MainActor final class Mem {
    static var tx = Transaction()
    static var now: Double { Date().timeIntervalSinceReferenceDate }
}

/* ---------- nodes ---------- */

@MainActor public class Node {
    unowned let root: Root
    weak var parent: Node?
    var env: EnvironmentValues
    let type: Any.Type
    var kids: [Node] = []
    /// where it is, in its layout parent's space
    var frame = CGRect.zero
    var placed = false
    var gone = false
    /// the last frame it was on the screen in
    var seen = 0
    let depth: Int
    var traits = Traits()
    // movement when the layout changes in an animation
    var slideX = Moving(0), slideY = Moving(0)
    var sizeCache: [(ProposedViewSize, CGSize)] = []
    var dirtyTx: Transaction?

    init(_ c: Seat, _ t: Any.Type) {
        root = c.root; parent = c.parent; env = c.env; type = t; depth = (c.parent?.depth ?? 0) + 1
    }

    /// the view changed (or what it's told did)
    func sync(_ v: Any, _ e: EnvironmentValues) { env = e; apply(v) }
    func apply(_ v: Any) {}
    /// something it read changed
    func refresh() {}

    /// what takes part in layout: itself, or whatever's inside it
    var leaves: [Node] { [self] }

    func child<V: View>(_ i: Int, _ v: V, _ e: EnvironmentValues? = nil) {
        let e = e ?? env
        if i < kids.count {
            if kids[i].type == V.self { kids[i].sync(v, e); return }
            let old = kids[i]
            kids[i] = make(v, e)
            old.leave()
        } else { kids.append(make(v, e)) }
    }
    func trim(_ n: Int) { while kids.count > n { kids.removeLast().leave() } }

    func make<V: View>(_ v: V, _ e: EnvironmentValues) -> Node { root.make(v, Seat(root: root, parent: self, env: e)) }

    /// taken off the screen
    func leave() {
        guard !gone else { return }
        if placed, let a = Mem.tx.animation, !Mem.tx.disablesAnimations, !root.quiet {
            // it goes with its transition, drawn where it was
            let ls = leaves.filter { $0.placed && !($0.trait(\.transition)?.isIdentity ?? false) && $0.trait(\.transition) != nil }
            for l in ls { root.ghost(l, a) }
        }
        vanish()
    }
    func vanish() {
        guard !gone else { return }
        gone = true
        onGone()
        for k in kids { k.vanish() }
        root.dirty.removeValue(forKey: ObjectIdentifier(self))
    }
    func onGone() {}

    func invalidate(_ tx: Transaction? = nil) {
        guard !gone else { return }
        root.markDirty(self, tx ?? Mem.tx)
    }

    /// works something out, and hears about it when anything it read changes
    func watching<T>(_ f: () -> T) -> T {
        withObservationTracking({ f() }, onChange: { [weak self] in
            if Thread.isMainThread { MainActor.assumeIsolated { self?.invalidate() } } else { DispatchQueue.main.async { MainActor.assumeIsolated { self?.invalidate() } } }
        })
    }

    /// a trait set on this node or on what it wraps
    func trait<T>(_ k: KeyPath<Traits, T?>) -> T? {
        var n: Node? = self
        while let x = n {
            if let t = x.traits[keyPath: k] { return t }
            // (looks down through the things that only wrap one view)
            n = x.kids.count == 1 ? x.kids[0] : nil
            if x is ContainerNode { return nil }
        }
        return nil
    }

    /* ---- layout ---- */
    final func size(_ p: ProposedViewSize) -> CGSize {
        for (q, s) in sizeCache where q == p { return s }
        let s = measure(p)
        if sizeCache.count > 6 { sizeCache.removeFirst() }
        sizeCache.append((p, s))
        return s
    }
    func measure(_ p: ProposedViewSize) -> CGSize { .zero }
    func forget() { sizeCache.removeAll(keepingCapacity: true); for k in kids { k.forget() } }

    final func place(_ r: CGRect, _ p: ProposedViewSize) {
        if placed, let a = root.layoutTx, !root.quiet, slides {
            let dx = frame.minX - r.minX, dy = frame.minY - r.minY
            if abs(dx) > 0.5 || abs(dy) > 0.5 {
                let now = root.now
                slideX = Moving(from: dx + slideX.value(now), to: 0, a, now)
                slideY = Moving(from: dy + slideY.value(now), to: 0, a, now)
                root.moving = true
            }
        }
        frame = r
        lastAsk = p
        let first = !placed
        placed = true
        arrange(p)
        if first { arrived() }
    }
    var slides: Bool { true }
    /// what it was offered the last time it was put somewhere
    final var lastAsk = ProposedViewSize.unspecified
    /// puts what's inside where it goes, in this node's own space
    func arrange(_ p: ProposedViewSize) {}
    func arrived() {}

    /* ---- drawing ---- */
    final func paint(_ d: Pen) {
        let now = root.now
        var dx = frame.minX, dy = frame.minY
        if slideX.on || slideY.on { dx += slideX.value(now); dy += slideY.value(now); if slideX.live(now) || slideY.live(now) { root.moving = true } }
        d.push(dx, dy)
        if let w = d.window { let o = d.origin; if o.x < w.maxX + 40, o.y < w.maxY + 40, o.x + frame.width > w.minX - 40, o.y + frame.height > w.minY - 40 { seen = root.count } } else { seen = root.count }
        draw(d)
        d.pop()
    }
    func draw(_ d: Pen) { for k in inOrder { k.paint(d) } }
    var inOrder: [Node] { [] }

    /* ---- touch ---- */
    /// what's under a finger, deepest first (p in this node's space)
    func hit(_ p: CGPoint, _ at: inout [Hit]) -> Bool {
        for k in inOrder.reversed() {
            let q = k.fromParent(p)
            if k.hit(q, &at) { return true }
        }
        return false
    }
    func fromParent(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x - frame.minX, y: p.y - frame.minY) }
    var bounds: CGRect { CGRect(origin: .zero, size: frame.size) }

    /// this node's space, in the window's
    func toWindow(_ p: CGPoint) -> CGPoint {
        var q = p
        var n: Node? = self, from: Node?
        while let x = n {
            // (a sheet's own window: what's behind it doesn't come into it)
            if let o = x as? any Overlaid, let f = from, o.holds(f) { return CGPoint(x: q.x, y: q.y + o.top) }
            if x.isLayout { q = x.toParent(q) }
            from = x; n = x.parent
        }
        return q
    }
    var isLayout: Bool { true }
    func toParent(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + frame.minX, y: p.y + frame.minY) }
    /// alignment guides something inside set for itself
    func guide(_ h: HorizontalAlignment, _ s: CGSize) -> CGFloat { h.at(s) }
    func guide(_ v: VerticalAlignment, _ s: CGSize) -> CGFloat { v.at(s) }

    /// what a screen reader says
    var spoken: Spoken?
}

/// nodes with more than one view inside (a trait inside one belongs to that view, not to this)
@MainActor class ContainerNode: Node {
    var parts: [Node] = []
    override func apply(_ v: Any) {}
    func collect() { parts = kids.flatMap(\.leaves) }
    override var inOrder: [Node] {
        if parts.contains(where: { $0.trait(\.z) != nil }) {
            return parts.enumerated().sorted { ($0.element.trait(\.z) ?? 0, $0.offset) < ($1.element.trait(\.z) ?? 0, $1.offset) }.map(\.element)
        }
        return parts
    }
}

/// nodes that only pass things down
@MainActor class ClearNode: Node {
    override var leaves: [Node] { kids.flatMap(\.leaves) }
    override var isLayout: Bool { false }
}

struct Traits {
    var z: Double?
    var priority: Double?
    var transition: AnyTransition?
    var tag: AnyHashable?
    var columns: Int?
}

public protocol DynamicProperty {}
@MainActor protocol DynamicField: DynamicProperty { func install(_ n: Node, _ slot: Int) }

/// a view of the app's own: works out its body, and does it again when something it read changes
/// What a view is made of: where its @State and the like are, and the rest, which says whether it's changed.
@MainActor struct Fields {
    let dynamic: [(slot: Int, at: Int, type: DynamicField.Type)], plain: [Range<Int>]
    private static var known: [ObjectIdentifier: Fields] = [:]
    /// (for checking: look at everything again, changed or not)
    static let always = ProcessInfo.processInfo.environment["SOULTIED_ALWAYS"] != nil
    static func of<V>(_ v: V.Type) -> Fields {
        if let f = known[ObjectIdentifier(v)] { return f }
        var d: [(slot: Int, at: Int, type: DynamicField.Type)] = [], i = 0, gaps: [(Int, Int)] = []
        _ = _forEachField(of: v) { _, at, t, _ in
            if let t = t as? DynamicField.Type { d.append((i, at, t)); func size<T>(_: T.Type) -> Int { MemoryLayout<T>.size }; gaps.append((at, at + _openExistential(t as Any.Type, do: size))) }
            i += 1; return true
        }
        var p: [Range<Int>] = [], from = 0; for (a, b) in gaps.sorted(by: { $0.0 < $1.0 }) { if a > from { p.append(from..<a) }; from = max(from, b) }
        if from < MemoryLayout<V>.size { p.append(from..<MemoryLayout<V>.size) }
        let f = Fields(dynamic: d, plain: p); known[ObjectIdentifier(v)] = f; return f
    }
    /// hook up @State, @Environment and the rest
    func install<V>(_ v: V, _ n: Node) {
        if dynamic.isEmpty { return }
        withUnsafeBytes(of: v) { b in for d in dynamic { func load<T>(_: T.Type) -> Any { b.baseAddress!.advanced(by: d.at).assumingMemoryBound(to: T.self).pointee }; (_openExistential(d.type as Any.Type, do: load) as! DynamicField).install(n, d.slot) } }
    }
    /// the very same as before (the same numbers, the same things pointed at), so there's nothing to look at again
    func same<V>(_ a: V, _ b: V) -> Bool {
        withUnsafeBytes(of: a) { x in withUnsafeBytes(of: b) { y in plain.allSatisfy { memcmp(x.baseAddress! + $0.lowerBound, y.baseAddress! + $0.lowerBound, $0.count) == 0 } } }
    }
}

@MainActor final class BodyNode<V: View>: ClearNode {
    var view: V
    var store: [Int: AnyObject] = [:]
    private let fields = Fields.of(V.self)
    init(_ v: V, _ c: Seat) { view = v; super.init(c, V.self); evaluate() }
    override func sync(_ v: Any, _ e: EnvironmentValues) {
        let v = v as! V
        if !Fields.always, fields.same(view, v), env.same(e) { env = e; return }
        env = e; view = v; evaluate()
    }
    override func apply(_ v: Any) { view = v as! V; evaluate() }
    override func refresh() { evaluate() }

    private func evaluate() {
        fields.install(view, self)
        let b = withObservationTracking { view.body } onChange: { [weak self] in
            // (told just before it changes: look again once it has)
            if Thread.isMainThread { MainActor.assumeIsolated { self?.invalidate() } }
            else { DispatchQueue.main.async { MainActor.assumeIsolated { self?.invalidate() } } }
        }
        child(0, b)
    }
    override func onGone() { for (_, s) in store { (s as? Leaver)?.left() } }
}
@MainActor protocol Leaver { func left() }
@MainActor protocol Stored: AnyObject { var store: [Int: AnyObject] { get set } }
extension BodyNode: Stored {}

/* ---------- property wrappers ---------- */

@MainActor final class Box<T> {
    var value: T
    weak var node: Node?
    init(_ v: T) { value = v }
}

@propertyWrapper public struct State<Value>: DynamicField {
    final class Link { var box: Box<Value>?; let first: () -> Value; init(_ f: @escaping () -> Value) { first = f } }
    let link: Link
    public init(wrappedValue: @autoclosure @escaping () -> Value) { link = Link(wrappedValue) }
    public init(initialValue: @autoclosure @escaping () -> Value) { link = Link(initialValue) }
    @MainActor private var box: Box<Value> {
        if let b = link.box { return b }
        let b = Box(link.first()); link.box = b; return b
    }
    public var wrappedValue: Value {
        get { MainActor.assumeIsolated { box.value } }
        nonmutating set { MainActor.assumeIsolated { let b = box; if same(b.value, newValue) { return }; b.value = newValue; b.node?.invalidate() } }
    }
    public var projectedValue: Binding<Value> { Binding(get: { wrappedValue }, set: { wrappedValue = $0 }) }
    func install(_ n: Node, _ slot: Int) {
        guard let s = n as? Stored else { return }
        if let old = s.store[slot] as? Box<Value> { link.box = old } else { let b = link.box ?? Box(link.first()); s.store[slot] = b; link.box = b }
        link.box?.node = n
    }
}
public extension State where Value: ExpressibleByNilLiteral { init() { self.init(wrappedValue: nil) } }

func same<T>(_ a: T, _ b: T) -> Bool {
    guard let x = a as? any Equatable else { return false }
    func eq<E: Equatable>(_ x: E) -> Bool { (b as? E).map { $0 == x } ?? false }
    return eq(x)
}

@propertyWrapper @dynamicMemberLookup public struct Binding<Value> {
    let get: () -> Value
    let set: (Value) -> Void
    var tx: Transaction?
    public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) { self.get = get; self.set = set }
    public var wrappedValue: Value {
        get { get() }
        nonmutating set { if let tx { MainActor.assumeIsolated { withTransaction(tx) { set(newValue) } } } else { set(newValue) } }
    }
    public var projectedValue: Binding<Value> { self }
    public static func constant(_ v: Value) -> Binding<Value> { Binding(get: { v }, set: { _ in }) }
    public subscript<T>(dynamicMember k: WritableKeyPath<Value, T>) -> Binding<T> {
        Binding<T>(get: { get()[keyPath: k] }, set: { var v = get(); v[keyPath: k] = $0; set(v) })
    }
    public func animation(_ a: Animation? = .default) -> Binding<Value> { var b = self; b.tx = Transaction(animation: a); return b }
    public init?(_ b: Binding<Value?>) { guard let v = b.get() else { return nil }; self.init(get: { b.get() ?? v }, set: { b.set($0) }) }
}

@propertyWrapper public struct Environment<Value>: DynamicField {
    final class Link { var env: EnvironmentValues? }
    let link = Link()
    let key: KeyPath<EnvironmentValues, Value>
    public init(_ k: KeyPath<EnvironmentValues, Value>) { key = k }
    public var wrappedValue: Value { (link.env ?? EnvironmentValues())[keyPath: key] }
    func install(_ n: Node, _ slot: Int) { link.env = n.env }
}

@propertyWrapper public struct Bindable<Value: AnyObject> {
    public var wrappedValue: Value
    public init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
    public init(_ v: Value) { wrappedValue = v }
    public var projectedValue: Dynamic { Dynamic(object: wrappedValue) }
    @dynamicMemberLookup public struct Dynamic {
        let object: Value
        public subscript<T>(dynamicMember k: ReferenceWritableKeyPath<Value, T>) -> Binding<T> { Binding(get: { object[keyPath: k] }, set: { object[keyPath: k] = $0 }) }
    }
}

@propertyWrapper public struct AppStorage<Value>: DynamicField {
    let key: String, read: (UserDefaults, String) -> Value, write: (UserDefaults, String, Value) -> Void
    final class Link { weak var node: Node? }
    let link = Link()
    @MainActor static var watchers: [String: [Link]] { get { _watch as? [String: [Link]] ?? [:] } set { _watch = newValue } }
    public var wrappedValue: Value {
        get { read(.standard, key) }
        nonmutating set { write(.standard, key, newValue); MainActor.assumeIsolated { StorageWatch.changed(key) } }
    }
    public var projectedValue: Binding<Value> { Binding(get: { wrappedValue }, set: { wrappedValue = $0 }) }
    func install(_ n: Node, _ slot: Int) { StorageWatch.add(key, n) }
}
@MainActor private var _watch: Any = 0
@MainActor enum StorageWatch {
    final class W { weak var n: Node?; init(_ n: Node) { self.n = n } }
    static var all: [String: [ObjectIdentifier: W]] = [:]
    static func add(_ k: String, _ n: Node) { all[k, default: [:]][ObjectIdentifier(n)] = W(n) }
    static func changed(_ k: String) { for (_, w) in all[k] ?? [:] { w.n?.invalidate() }; all[k] = all[k]?.filter { $0.value.n?.gone == false } }
}
public extension AppStorage where Value == Bool { init(wrappedValue d: Bool, _ k: String) { key = k; read = { $0.object(forKey: $1) as? Bool ?? d }; write = { $0.set($2, forKey: $1) } } }
public extension AppStorage where Value == String { init(wrappedValue d: String, _ k: String) { key = k; read = { $0.string(forKey: $1) ?? d }; write = { $0.set($2, forKey: $1) } } }
public extension AppStorage where Value == Int { init(wrappedValue d: Int, _ k: String) { key = k; read = { $0.object(forKey: $1) as? Int ?? d }; write = { $0.set($2, forKey: $1) } } }
public extension AppStorage where Value == Double { init(wrappedValue d: Double, _ k: String) { key = k; read = { $0.object(forKey: $1) as? Double ?? d }; write = { $0.set($2, forKey: $1) } } }

@propertyWrapper public struct FocusState<Value: Hashable>: DynamicField {
    let state: State<Value>
    public init() where Value == Bool { state = State(wrappedValue: false) }
    public init<T: Hashable>() where Value == T? { state = State(wrappedValue: nil) }
    public var wrappedValue: Value { get { state.wrappedValue } nonmutating set { state.wrappedValue = newValue } }
    public var projectedValue: Binding { Binding(b: state.projectedValue) }
    public struct Binding { let b: SwiftUI.Binding<Value>; public var wrappedValue: Value { get { b.wrappedValue } nonmutating set { b.wrappedValue = newValue } } }
    func install(_ n: Node, _ slot: Int) { state.install(n, slot) }
}

@propertyWrapper public struct GestureState<Value>: DynamicField {
    let state: State<Value>
    let start: Value
    public init(wrappedValue: Value) { start = wrappedValue; state = State(wrappedValue: wrappedValue) }
    public init(initialValue: Value) { self.init(wrappedValue: initialValue) }
    public var wrappedValue: Value { state.wrappedValue }
    public var projectedValue: GestureState<Value> { self }
    func install(_ n: Node, _ slot: Int) { state.install(n, slot) }
}

@propertyWrapper public struct Namespace: DynamicField {
    public struct ID: Hashable { let n: Int }
    let state = State<Int>(wrappedValue: Int.random(in: 1..<Int.max))
    public init() {}
    public var wrappedValue: ID { ID(n: state.wrappedValue) }
    func install(_ n: Node, _ slot: Int) { state.install(n, slot) }
}

/* ---------- the environment ---------- */

public protocol EnvironmentKey { associatedtype Value; static var defaultValue: Value { get } }

public struct EnvironmentValues {
    var custom: [ObjectIdentifier: Any] = [:]
    var font: Font?
    var color: Color?
    var style: AnyShapeStyle?
    public var isEnabled = true
    var lines: Int?
    var minLines: Int?
    var align: TextAlignment = .leading
    var minScale: CGFloat = 1
    var kern: CGFloat = 0
    var lineGap: CGFloat = 0
    var underlined = false
    var truncate: Text.TruncationMode = .tail
    var tint: Color?
    var button: (any ButtonStyle)?
    var toggle: (any ToggleStyle)?
    var submit: SubmitLabel = .done
    var onSubmit: (() -> Void)?
    var keyboard = 0
    var caps = 1
    var autocorrect = true
    var labelsHidden = false
    var insets = EdgeInsets()
    var scrollDisabled = false
    var scrollAnchor: UnitPoint?
    var scrollHides = false
    var dismissAction: (() -> Void)?
    public var openURL = OpenURLAction { _ in .systemAction }
    public var scenePhase: ScenePhase = .active
    public var accessibilityReduceMotion = false
    public var displayScale: CGFloat = 3
    public var colorScheme: ColorScheme = .light
    public var horizontalSizeClass: UserInterfaceSizeClass? = .compact
    public var verticalSizeClass: UserInterfaceSizeClass? = .regular
    public var requestReview = RequestReviewAction()
    public var calendar = Calendar.current
    public var locale = Locale.current
    public init() {}
    /// nothing in here has changed (as far as can be told: if in doubt, it has)
    func same(_ o: EnvironmentValues) -> Bool {
        guard font == o.font, color == o.color, style == nil, o.style == nil, isEnabled == o.isEnabled, lines == o.lines, minLines == o.minLines, align == o.align, minScale == o.minScale, kern == o.kern, lineGap == o.lineGap, underlined == o.underlined, truncate == o.truncate, tint == o.tint else { return false }
        guard button.map({ type(of: $0) }) == o.button.map({ type(of: $0) }), toggle.map({ type(of: $0) }) == o.toggle.map({ type(of: $0) }), submit == o.submit, (onSubmit == nil) == (o.onSubmit == nil), (dismissAction == nil) == (o.dismissAction == nil) else { return false }
        guard keyboard == o.keyboard, caps == o.caps, autocorrect == o.autocorrect, labelsHidden == o.labelsHidden, insets == o.insets, scrollDisabled == o.scrollDisabled, scrollAnchor == o.scrollAnchor, scrollHides == o.scrollHides, scenePhase == o.scenePhase, accessibilityReduceMotion == o.accessibilityReduceMotion, horizontalSizeClass == o.horizontalSizeClass, verticalSizeClass == o.verticalSizeClass, custom.count == o.custom.count else { return false }
        return custom.allSatisfy { k, v in guard let w = o.custom[k] else { return false }; if let a = v as? AnyHashable, let b = w as? AnyHashable { return a == b }; return (v as AnyObject) === (w as AnyObject) }
    }
    public var dismiss: DismissAction { DismissAction(run: dismissAction) }
    public subscript<K: EnvironmentKey>(k: K.Type) -> K.Value {
        get { custom[ObjectIdentifier(k)] as? K.Value ?? K.defaultValue }
        set { custom[ObjectIdentifier(k)] = newValue }
    }
}

public enum ScenePhase: Comparable, Sendable { case background, inactive, active }
public enum ColorScheme: Sendable { case light, dark }
public enum UserInterfaceSizeClass: Sendable { case compact, regular }
@MainActor @preconcurrency public struct DismissAction { let run: (() -> Void)?; public func callAsFunction() { run?() } }
@MainActor @preconcurrency public struct RequestReviewAction { nonisolated init() {}; public func callAsFunction() { Host.shared.ask("review", "") } }
@MainActor @preconcurrency public struct OpenURLAction {
    public enum Result { case handled, discarded, systemAction; public static func systemAction(_ u: URL) -> Result { .systemAction } }
    let f: (URL) -> Result
    nonisolated public init(handler: @escaping (URL) -> Result) { f = handler }
    public func callAsFunction(_ u: URL) { if case .systemAction = f(u) { Host.shared.ask("open", u.absoluteString) } }
    public func callAsFunction(_ u: URL, completion: @escaping (Bool) -> Void) { callAsFunction(u); completion(true) }
}

/* ---------- builders and the views that only group ---------- */

@resultBuilder public enum ViewBuilder {
    public static func buildExpression<V: View>(_ v: V) -> V { v }
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<V: View>(_ v: V) -> V { v }
    public static func buildBlock<each V: View>(_ v: repeat each V) -> TupleView<(repeat each V)> { TupleView((repeat each v)) }
    public static func buildIf<V: View>(_ v: V?) -> V? { v }
    public static func buildEither<A: View, B: View>(first: A) -> _ConditionalContent<A, B> { .a(first) }
    public static func buildEither<A: View, B: View>(second: B) -> _ConditionalContent<A, B> { .b(second) }
    public static func buildLimitedAvailability<V: View>(_ v: V) -> AnyView { AnyView(v) }
}

public struct EmptyView: View, Primitive { public typealias Body = Never; public nonisolated init() {}; func _node(_ c: Seat) -> Node { ClearNode(c, EmptyView.self) } }

public struct TupleView<T>: View, Primitive {
    public typealias Body = Never
    let each: @MainActor (Node) -> Void
    nonisolated init<each V: View>(_ v: (repeat each V)) where T == (repeat each V) {
        each = { n in var i = 0; repeat (n.child(i, each v), i += 1) }
    }
    func _node(_ c: Seat) -> Node { TupleNode(self, c) }
}
@MainActor final class TupleNode<T>: ClearNode {
    init(_ v: TupleView<T>, _ c: Seat) { super.init(c, TupleView<T>.self); v.each(self) }
    override func apply(_ v: Any) { (v as! TupleView<T>).each(self) }
}

extension Optional: View where Wrapped: View { public typealias Body = Never }
extension Optional: Primitive where Wrapped: View { func _node(_ c: Seat) -> Node { MaybeNode<Wrapped>(self, c) } }
@MainActor final class MaybeNode<V: View>: ClearNode {
    init(_ v: V?, _ c: Seat) { super.init(c, V?.self); if let v { child(0, v) } }
    override func apply(_ v: Any) { if let x = v as! V? { child(0, x) } else { trim(0) } }
}

public enum _ConditionalContent<A: View, B: View>: View, Primitive {
    case a(A), b(B)
    public typealias Body = Never
    func _node(_ c: Seat) -> Node { EitherNode<A, B>(self, c) }
}
@MainActor final class EitherNode<A: View, B: View>: ClearNode {
    var first: Bool
    init(_ v: _ConditionalContent<A, B>, _ c: Seat) { if case .a = v { first = true } else { first = false }; super.init(c, _ConditionalContent<A, B>.self); put(v) }
    private func put(_ v: _ConditionalContent<A, B>) { switch v { case .a(let x): child(0, x); case .b(let x): child(0, x) } }
    override func apply(_ v: Any) {
        let v = v as! _ConditionalContent<A, B>
        var f = false; if case .a = v { f = true }
        if f != first { first = f; if A.self == B.self { trim(0) } }
        put(v)
    }
}

public struct Group<Content: View>: View { let content: Content; public init(@ViewBuilder content: () -> Content) { self.content = content() }; public var body: some View { content } }

public struct AnyView: View, Primitive {
    public typealias Body = Never
    let inner: any View
    public init<V: View>(_ v: V) { inner = v }
    public init(erasing v: any View) { inner = v }
    func _node(_ c: Seat) -> Node { AnyNode(self, c) }
}
@MainActor final class AnyNode: ClearNode {
    init(_ v: AnyView, _ c: Seat) { super.init(c, AnyView.self); put(v.inner) }
    private func put(_ v: any View) { func go<V: View>(_ x: V) { child(0, x) }; go(v) }
    override func apply(_ v: Any) { put((v as! AnyView).inner) }
}

public protocol DynamicViewContent: View {}
public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content: View>: View, Primitive {
    public typealias Body = Never
    let data: Data, id: (Data.Element) -> ID, content: (Data.Element) -> Content
    public init(_ d: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content) { data = d; self.id = { $0[keyPath: id] }; self.content = content }
    func _node(_ c: Seat) -> Node { EachNode<Data, ID, Content>(self, c) }
}
public extension ForEach where Data.Element: Identifiable, ID == Data.Element.ID { init(_ d: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) { data = d; id = { $0.id }; self.content = content } }
public extension ForEach where Data == Range<Int>, ID == Int { init(_ d: Range<Int>, @ViewBuilder content: @escaping (Int) -> Content) { data = d; id = { $0 }; self.content = content } }
@MainActor final class EachNode<Data: RandomAccessCollection, ID: Hashable, Content: View>: ClearNode {
    var ids: [ID] = [], v: ForEach<Data, ID, Content>
    init(_ v: ForEach<Data, ID, Content>, _ c: Seat) { self.v = v; super.init(c, ForEach<Data, ID, Content>.self); put(v) }
    override func apply(_ x: Any) { v = x as! ForEach<Data, ID, Content>; put(v) }
    override func refresh() { put(v) }
    private func put(_ v: ForEach<Data, ID, Content>) {
        var old: [ID: Node] = [:]
        for (i, k) in ids.enumerated() { if old[k] == nil { old[k] = kids[i] } else { kids[i].leave() } }
        var ks: [Node] = [], new: [ID] = []
        for (k, c) in watching({ v.data.map { (v.id($0), v.content($0)) } }) {
            if let n = old.removeValue(forKey: k) { n.sync(c, env); ks.append(n) } else { ks.append(make(c, env)) }
            new.append(k)
        }
        for (_, n) in old { n.leave() }
        kids = ks; ids = new
        for (n, k) in zip(ks, new) { n.traits.tag = n.traits.tag ?? AnyHashable(k) }
    }
}

/* ---------- view modifiers ---------- */

@MainActor @preconcurrency public protocol ViewModifier { associatedtype Body: View; typealias Content = _ViewModifier_Content<Self>; @ViewBuilder @MainActor @preconcurrency func body(content: Content) -> Body }
public struct _ViewModifier_Content<M: ViewModifier>: View, Primitive { public typealias Body = Never; let inner: AnyView, turn: Int; func _node(_ c: Seat) -> Node { InnerNode<M>(self, c) } }
/// (what a modifier was given to put things round: when only the modifier's own things change, it hasn't)
@MainActor final class InnerNode<M: ViewModifier>: ClearNode {
    private var turn: Int
    init(_ v: _ViewModifier_Content<M>, _ c: Seat) { turn = v.turn; super.init(c, _ViewModifier_Content<M>.self); child(0, v.inner) }
    override func sync(_ x: Any, _ e: EnvironmentValues) {
        let v = x as! _ViewModifier_Content<M>, was = env; env = e; if !Fields.always, v.turn == turn, was.same(e) { return }
        turn = v.turn; child(0, v.inner)
    }
}
public struct ModifiedContent<C: View, M: ViewModifier>: View {
    let content: C, modifier: M
    public var body: some View { _Modified(modifier: modifier, inner: AnyView(content)) }
}
/// (the modifier's own @State and @Environment live here)
struct _Modified<M: ViewModifier>: View, Primitive {
    typealias Body = Never
    let modifier: M, inner: AnyView
    func _node(_ c: Seat) -> Node { ModNode<M>(self, c) }
}
@MainActor final class ModNode<M: ViewModifier>: ClearNode, Stored {
    var v: _Modified<M>
    var store: [Int: AnyObject] = [:]
    init(_ v: _Modified<M>, _ c: Seat) { self.v = v; super.init(c, _Modified<M>.self); evaluate() }
    private var turn = 0
    override func apply(_ x: Any) { v = x as! _Modified<M>; turn += 1; evaluate() }
    override func refresh() { evaluate() }
    private func evaluate() {
        Fields.of(M.self).install(v.modifier, self)
        let b = withObservationTracking { v.modifier.body(content: _ViewModifier_Content(inner: v.inner, turn: turn)) } onChange: { [weak self] in
            if Thread.isMainThread { MainActor.assumeIsolated { self?.invalidate() } } else { DispatchQueue.main.async { MainActor.assumeIsolated { self?.invalidate() } } }
        }
        child(0, b)
    }
}
public extension View { func modifier<M: ViewModifier>(_ m: M) -> ModifiedContent<Self, M> { ModifiedContent(content: self, modifier: m) } }

/* ---------- the root: what's on screen, and what needs working out again ---------- */

@MainActor public final class Root {
    var top: Node!
    var dirty: [ObjectIdentifier: Node] = [:]
    var now = Mem.now
    var layoutTx: Animation?
    var moving = false
    /// the first time through nothing animates
    var quiet = true
    var size = CGSize.zero
    var safe = EdgeInsets()
    var env = EnvironmentValues()
    var ghosts: [Ghost] = []
    var after: [() -> Void] = []
    /// sheets and covers, the newest last
    var over: [any Overlaid] = []
    var tickers: [ObjectIdentifier: Ticker] = [:]
    var count = 0
    /// something that's on the screen is due to change
    var due: Bool { let n = Mem.now; return tickers.values.contains { $0.due(n) } }
    var controls: [Control] = []
    let pointer = Pointer()
    var laidOut = false
    var wake: () -> Void = {}
    /// everything has to be measured and put in its place again (when only a drawing or a word changed, just that is: see `settle`)
    var full = true, resizing = false
    private var here: [(Node, CGSize)] = []
    private var lastBottom = -1
    func poke() { full = true; wake() }

    struct Ghost { let node: Node; let origin: CGPoint; let start: Double; let anim: Animation; let how: AnyTransition }

    init() { pointer.root = self }

    func make<V: View>(_ v: V, _ c: Seat) -> Node {
        if let p = v as? Primitive { return p._node(c) }
        if let p = v as? any PhoneView { return PhoneNode(p, c, V.self) }
        return BodyNode(v, c)
    }

    func start<V: View>(_ v: V) { top = make(RootStack(content: v), Seat(root: self, parent: nil, env: env)) }

    func markDirty(_ n: Node, _ tx: Transaction) {
        n.dirtyTx = tx.animation != nil || tx.disablesAnimations ? tx : (n.dirtyTx ?? tx)
        dirty[ObjectIdentifier(n)] = n
        wake()
    }

    func ghost(_ n: Node, _ a: Animation) {
        guard let t = n.trait(\.transition) else { return }
        ghosts.append(Ghost(node: n, origin: n.toWindow(.zero), start: now, anim: t.animation ?? a, how: t.removal ?? t))
        moving = true
    }

    /// works out everything that changed; true if there was anything
    @discardableResult func settle() -> Bool {
        now = Mem.now
        var any = false, rounds = 0
        while !dirty.isEmpty || !after.isEmpty, rounds < 40 {
            rounds += 1
            let batch = dirty.values.sorted { $0.depth < $1.depth }
            for n in batch where !n.gone {
                guard dirty.removeValue(forKey: ObjectIdentifier(n)) != nil else { continue }
                any = true
                let was = Mem.tx
                Mem.tx = n.dirtyTx ?? Transaction()
                n.dirtyTx = nil
                if let a = Mem.tx.animation, !Mem.tx.disablesAnimations { layoutTx = a; full = true }
                if full { n.refresh() } else {
                    let ls = n.leaves, z = ls.map { $0.placed ? $0.size($0.lastAsk) : nil }
                    n.refresh()
                    let now = n.leaves
                    if now.count == ls.count, zip(ls, now).allSatisfy({ $0 === $1 }), !z.contains(where: { $0 == nil }) { for (l, s) in zip(now, z) { here.append((l, s!)) } } else { full = true }
                }
                Mem.tx = was
            }
            dirty = dirty.filter { !$0.value.gone }
            if dirty.isEmpty, !after.isEmpty { let a = after; after = []; a.forEach { $0() }; any = true; full = true }
        }
        return any
    }

    /// just what changed, if it's come out the same size (false: everything needs doing)
    private func patch() -> Bool {
        let h = here; here = []
        for (l, was) in h where !l.gone { l.forget(); guard l.size(l.lastAsk) == was else { return false }; l.place(l.frame, l.lastAsk) }
        return true
    }
    /// how far down there's anything to see: nothing behind a whole-screen cover that's all the way up is laid out or drawn
    private var bottom: Int { over.lastIndex { $0.full && $0.settled } ?? -1 }

    func layout() {
        now = Mem.now
        if !full, laidOut, patch() { return }
        full = false; here = []
        controls = []
        let b = bottom
        if b < 0 { top.forget() }
        if b < 0 { for l in top.leaves { l.place(CGRect(origin: .zero, size: size), ProposedViewSize(size)) } }
        for (i, o) in over.enumerated() where i >= b { o.set(size) }
        layoutTx = nil
        quiet = false
        laidOut = true
    }

    /// one frame. Gives back whether there'll be more to draw soon
    func frame(_ d: Pen) -> Bool {
        now = Mem.now; count += 1
        moving = false
        if resizing { resizing = false; full = true }
        if bottom != lastBottom { lastBottom = bottom; full = true }
        let c0 = Pace.now; for t in tickers.values { t.tick(now) }
        pointer.glide(now)
        var n = 0; Pace.tick += Pace.now - c0
        repeat { let a = Pace.now; settle(); let b = Pace.now; layout(); Pace.settle += b - a; Pace.layout += Pace.now - b; n += 1 } while (!after.isEmpty || !dirty.isEmpty) && n < 4
        controls = []; let c1 = Pace.now; defer { Pace.draw += Pace.now - c1 }
        // (nothing behind a cover that's all the way up needs drawing)
        let b = bottom
        if b < 0 { for l in top.leaves { l.paint(d) } }
        // (a sheet covers what's under it: its text boxes go, and under a whole-screen one so do the web pages)
        for (i, o) in over.enumerated() where i >= b { controls.removeAll { $0.kind != "web" || o.full }; o.paintOver(d) }
        paintGhosts(d)
        return moving || !dirty.isEmpty || !ghosts.isEmpty
    }

    private func paintGhosts(_ d: Pen) {
        ghosts.removeAll { $0.anim.done(now - $0.start) }
        for g in ghosts {
            let k = 1 - g.anim.at(now - g.start)
            d.push(g.origin.x, g.origin.y)
            g.how.apply(d, k, g.node.frame.size) { g.node.draw(d) }
            d.pop()
        }
    }
}

/// where a frame's time goes (this thread's own, in seconds)
@MainActor public enum Pace {
    static var tick = 0.0, settle = 0.0, layout = 0.0, draw = 0.0
    public static var now: Double { var t = timespec(); clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t); return Double(t.tv_sec) + Double(t.tv_nsec) / 1e9 }
    public static func said(_ frames: Int) -> String { let k = 1e6 / Double(max(1, frames)); defer { tick = 0; settle = 0; layout = 0; draw = 0 }; return "ticking \(Int(tick * k)), thinking \(Int(settle * k)), placing \(Int(layout * k)), listing \(Int(draw * k))" }
}
/// something that wants to be told the time
@MainActor protocol Ticker: AnyObject { func tick(_ now: Double); func due(_ now: Double) -> Bool }

struct RootStack<C: View>: View { let content: C; var body: some View { _SafeRoot { content } } }
/// keeps things clear of the bars and the camera
struct _SafeRoot<C: View>: View, Primitive { typealias Body = Never; let content: C; init(@ViewBuilder _ c: () -> C) { content = c() }; func _node(_ c: Seat) -> Node { SafeRootNode<C>(self, c) } }
@MainActor final class SafeRootNode<C: View>: WrapNode {
    private var safeEnv: EnvironmentValues { var e = env; e.insets = root.safe; return e }
    init(_ v: _SafeRoot<C>, _ c: Seat) { super.init(c, _SafeRoot<C>.self); put(v.content, safeEnv) }
    override func apply(_ x: Any) { put((x as! _SafeRoot<C>).content, safeEnv) }
    override func measure(_ p: ProposedViewSize) -> CGSize { p.replacingUnspecifiedDimensions() }
    override func arrange(_ p: ProposedViewSize) { find(); let s = root.safe, r = CGRect(x: s.leading, y: s.top, width: frame.width - s.w, height: frame.height - s.h), q = ProposedViewSize(r.size), z = many(q); putInside(CGRect(x: r.midX - z.width / 2, y: r.midY - z.height / 2, width: z.width, height: z.height), q) }
}

/// an object of the view's own that says when it's changed (ObservableObject is in our UIKit: it only needs to be told how to listen)
@propertyWrapper public struct StateObject<O: AnyObject>: DynamicField {
    final class Link { var box: Box<O>?; let first: () -> O; init(_ f: @escaping () -> O) { first = f } }
    let link: Link
    public init(wrappedValue: @autoclosure @escaping () -> O) { link = Link(wrappedValue) }
    @MainActor private var box: Box<O> { if let b = link.box { return b }; let b = Box(link.first()); link.box = b; return b }
    public var wrappedValue: O { MainActor.assumeIsolated { box.value } }
    func install(_ n: Node, _ slot: Int) {
        guard let s = n as? Stored else { return }
        if let old = s.store[slot] as? Box<O> { link.box = old } else { let b = link.box ?? Box(link.first()); s.store[slot] = b; link.box = b; Listening.start?(b.value) { [weak b] in b?.node?.invalidate() } }
        link.box?.node = n
    }
}
@MainActor public enum Listening { public static var start: ((AnyObject, @escaping () -> Void) -> Void)? }
public extension Root {
    /// a view drawn once, for a picture of it
    static func once<V: View>(_ v: V, _ p: ProposedViewSize) -> (Pen, CGSize) {
        let r = Root(); r.top = r.make(v, Seat(root: r, parent: nil, env: r.env)); r.size = CGSize(width: 400, height: 800); r.settle()
        for l in r.top.leaves { l.forget() }
        let z = r.top.leaves.first?.size(p) ?? r.size; r.size = z
        let d = Pen(); _ = r.frame(d); d.clear(); _ = r.frame(d); return (d, z)
    }
}
