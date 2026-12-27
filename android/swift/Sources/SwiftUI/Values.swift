import Foundation

/* ---------- colours ---------- */

public struct Color: Hashable, View, ShapeStyle, Sendable {
    public typealias Body = Never
    var r: Double, g: Double, b: Double, a: Double
    /// (accentColor, primary: worked out when it's drawn)
    var role = 0
    public enum RGBColorSpace: Sendable { case sRGB, sRGBLinear, displayP3 }
    nonisolated init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) { self.r = r; self.g = g; self.b = b; self.a = a }
    public nonisolated init(_ s: RGBColorSpace = .sRGB, red: Double, green: Double, blue: Double, opacity: Double = 1) { self.init(red, green, blue, opacity) }
    public nonisolated init(_ s: RGBColorSpace = .sRGB, white: Double, opacity: Double = 1) { self.init(white, white, white, opacity) }
    public nonisolated init(hue h: Double, saturation s: Double, brightness v: Double, opacity: Double = 1) {
        let i = floor(h * 6), f = h * 6 - i, p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s)
        switch Int(i) % 6 { case 0: self.init(v, t, p, opacity); case 1: self.init(q, v, p, opacity); case 2: self.init(p, v, t, opacity); case 3: self.init(p, q, v, opacity); case 4: self.init(t, p, v, opacity); default: self.init(v, p, q, opacity) }
    }
    public nonisolated func opacity(_ o: Double) -> Color { var c = self; c.a *= o; return c }
    public static let white = Color(1, 1, 1), black = Color(0, 0, 0), clear = Color(0, 0, 0, 0), red = Color(1, 0.23, 0.19), green = Color(0.2, 0.78, 0.35), blue = Color(0, 0.48, 1), orange = Color(1, 0.58, 0), yellow = Color(1, 0.8, 0), pink = Color(1, 0.18, 0.33), purple = Color(0.69, 0.32, 0.87), gray = Color(0.56, 0.56, 0.58), brown = Color(0.64, 0.52, 0.37)
    public static let primary = Color(0, 0, 0), secondary = Color(0.24, 0.24, 0.26, 0.6), accentColor = Color(0.72, 0.33, 0.26)
    var argb: UInt32 { func c(_ x: Double) -> UInt32 { UInt32(max(0, min(255, (x * 255).rounded()))) }; return c(a) << 24 | c(r) << 16 | c(g) << 8 | c(b) }
}

public protocol ShapeStyle {}
public struct AnyShapeStyle: ShapeStyle { let s: any ShapeStyle; public init<S: ShapeStyle>(_ s: S) { self.s = (s as? AnyShapeStyle)?.s ?? s } }
public struct Gradient: Hashable {
    public struct Stop: Hashable { var color: Color, location: CGFloat; public init(color: Color, location: CGFloat) { self.color = color; self.location = location } }
    var stops: [Stop]
    public init(colors: [Color]) { stops = colors.enumerated().map { Stop(color: $1, location: colors.count < 2 ? 0 : CGFloat($0) / CGFloat(colors.count - 1)) } }
    public init(stops: [Stop]) { self.stops = stops }
}
public struct LinearGradient: ShapeStyle, View {
    public typealias Body = Never
    let g: Gradient, a: UnitPoint, b: UnitPoint
    public init(gradient: Gradient, startPoint: UnitPoint, endPoint: UnitPoint) { g = gradient; a = startPoint; b = endPoint }
    public init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) { self.init(gradient: Gradient(colors: colors), startPoint: startPoint, endPoint: endPoint) }
    public init(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint) { self.init(gradient: Gradient(stops: stops), startPoint: startPoint, endPoint: endPoint) }
}
public struct RadialGradient: ShapeStyle, View {
    public typealias Body = Never
    let g: Gradient, c: UnitPoint, r0: CGFloat, r1: CGFloat
    public init(gradient: Gradient, center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) { g = gradient; c = center; r0 = startRadius; r1 = endRadius }
    public init(colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) { self.init(gradient: Gradient(colors: colors), center: center, startRadius: startRadius, endRadius: endRadius) }
}
public struct Material: ShapeStyle { public static let ultraThinMaterial = Material(), thinMaterial = Material(), regularMaterial = Material() }
public extension ShapeStyle where Self == Color {
    static var white: Color { .init(1, 1, 1) }; static var black: Color { .init(0, 0, 0) }; static var clear: Color { .init(0, 0, 0, 0) }
    static var red: Color { Color.red }; static var primary: Color { Color.primary }; static var secondary: Color { Color.secondary }; static var tint: Color { Color.accentColor }
}
public extension ShapeStyle where Self == Material { static var ultraThinMaterial: Material { Material() }; static var thinMaterial: Material { Material() }; static var regularMaterial: Material { Material() } }

/* ---------- places and sizes ---------- */

public struct UnitPoint: Hashable, Sendable {
    public var x: CGFloat, y: CGFloat
    public init(x: CGFloat, y: CGFloat) { self.x = x; self.y = y }
    public init() { x = 0; y = 0 }
    public static let zero = UnitPoint(x: 0, y: 0), center = UnitPoint(x: 0.5, y: 0.5), leading = UnitPoint(x: 0, y: 0.5), trailing = UnitPoint(x: 1, y: 0.5), top = UnitPoint(x: 0.5, y: 0), bottom = UnitPoint(x: 0.5, y: 1), topLeading = UnitPoint(x: 0, y: 0), topTrailing = UnitPoint(x: 1, y: 0), bottomLeading = UnitPoint(x: 0, y: 1), bottomTrailing = UnitPoint(x: 1, y: 1)
}
public struct Angle: Hashable, Sendable {
    public var radians: Double
    public init(radians: Double) { self.radians = radians }
    public init(degrees: Double) { radians = degrees * .pi / 180 }
    public var degrees: Double { radians * 180 / .pi }
    public static func degrees(_ d: Double) -> Angle { Angle(degrees: d) }
    public static func radians(_ r: Double) -> Angle { Angle(radians: r) }
    public static let zero = Angle(radians: 0)
}
public enum Axis: Int8, CaseIterable, Sendable {
    case horizontal, vertical
    public struct Set: OptionSet, Sendable { public let rawValue: Int8; public init(rawValue: Int8) { self.rawValue = rawValue }; public static let horizontal = Set(rawValue: 1), vertical = Set(rawValue: 2) }
}
public enum Edge: Int8, CaseIterable, Sendable {
    case top, leading, bottom, trailing
    public struct Set: OptionSet, Sendable {
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public static let top = Set(rawValue: 1), leading = Set(rawValue: 2), bottom = Set(rawValue: 4), trailing = Set(rawValue: 8), horizontal: Set = [.leading, .trailing], vertical: Set = [.top, .bottom], all: Set = [.top, .leading, .bottom, .trailing]
    }
}
public enum HorizontalEdge: Sendable { case leading, trailing }
public enum VerticalEdge: Sendable { case top, bottom }
public struct EdgeInsets: Hashable, Sendable {
    public var top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat
    public init(top: CGFloat = 0, leading: CGFloat = 0, bottom: CGFloat = 0, trailing: CGFloat = 0) { self.top = top; self.leading = leading; self.bottom = bottom; self.trailing = trailing }
    public init() { self.init(top: 0) }
    var w: CGFloat { leading + trailing }
    var h: CGFloat { top + bottom }
}
public struct HorizontalAlignment: Hashable, Sendable {
    let k: Int
    public static let leading = HorizontalAlignment(k: 0), center = HorizontalAlignment(k: 1), trailing = HorizontalAlignment(k: 2)
    func at(_ s: CGSize) -> CGFloat { s.width * CGFloat(k) / 2 }
}
public struct VerticalAlignment: Hashable, Sendable {
    let k: Int
    public static let top = VerticalAlignment(k: 0), center = VerticalAlignment(k: 1), bottom = VerticalAlignment(k: 2), firstTextBaseline = VerticalAlignment(k: 3), lastTextBaseline = VerticalAlignment(k: 4)
    func at(_ s: CGSize) -> CGFloat { k >= 3 ? s.height : s.height * CGFloat(k) / 2 }
}
public struct Alignment: Hashable, Sendable {
    public var horizontal: HorizontalAlignment, vertical: VerticalAlignment
    public init(horizontal: HorizontalAlignment, vertical: VerticalAlignment) { self.horizontal = horizontal; self.vertical = vertical }
    public static let center = Alignment(horizontal: .center, vertical: .center), leading = Alignment(horizontal: .leading, vertical: .center), trailing = Alignment(horizontal: .trailing, vertical: .center), top = Alignment(horizontal: .center, vertical: .top), bottom = Alignment(horizontal: .center, vertical: .bottom), topLeading = Alignment(horizontal: .leading, vertical: .top), topTrailing = Alignment(horizontal: .trailing, vertical: .top), bottomLeading = Alignment(horizontal: .leading, vertical: .bottom), bottomTrailing = Alignment(horizontal: .trailing, vertical: .bottom), leadingFirstTextBaseline = Alignment(horizontal: .leading, vertical: .firstTextBaseline)
}
public enum TextAlignment: Sendable { case leading, center, trailing }
public enum ContentMode: Sendable { case fit, fill }

public struct ProposedViewSize: Hashable, Sendable {
    public var width: CGFloat?, height: CGFloat?
    public init(width: CGFloat?, height: CGFloat?) { self.width = width; self.height = height }
    public init(_ s: CGSize) { width = s.width; height = s.height }
    public static let zero = ProposedViewSize(width: 0, height: 0), unspecified = ProposedViewSize(width: nil, height: nil), infinity = ProposedViewSize(width: .infinity, height: .infinity)
    public func replacingUnspecifiedDimensions(by s: CGSize = CGSize(width: 10, height: 10)) -> CGSize { CGSize(width: width ?? s.width, height: height ?? s.height) }
}

/* ---------- animation ---------- */

public struct Animation: Hashable, Sendable {
    enum Curve: Hashable, Sendable { case bezier(Double, Double, Double, Double), spring(Double, Double) }
    var curve: Curve, time: Double, wait = 0.0, rate = 1.0, count = 1.0, back = false
    init(_ c: Curve, _ t: Double) { curve = c; time = t }
    public static let `default` = Animation(.spring(0.55, 1), 0.8)
    public static func linear(duration d: Double) -> Animation { Animation(.bezier(0, 0, 1, 1), d) }
    public static func easeIn(duration d: Double) -> Animation { Animation(.bezier(0.42, 0, 1, 1), d) }
    public static func easeOut(duration d: Double) -> Animation { Animation(.bezier(0, 0, 0.58, 1), d) }
    public static func easeInOut(duration d: Double) -> Animation { Animation(.bezier(0.42, 0, 0.58, 1), d) }
    public static func timingCurve(_ a: Double, _ b: Double, _ c: Double, _ d: Double, duration: Double = 0.35) -> Animation { Animation(.bezier(a, b, c, d), duration) }
    public static let linear = linear(duration: 0.35), easeIn = easeIn(duration: 0.35), easeOut = easeOut(duration: 0.35), easeInOut = easeInOut(duration: 0.35)
    public static func spring(response r: Double = 0.55, dampingFraction z: Double = 0.825, blendDuration: Double = 0) -> Animation { Animation(.spring(r, z), settle(r, z)) }
    public static func spring(duration d: Double = 0.5, bounce b: Double = 0, blendDuration: Double = 0) -> Animation { spring(response: d, dampingFraction: 1 - b) }
    public static var spring: Animation { spring(response: 0.5, dampingFraction: 1) }
    public static func interactiveSpring(response r: Double = 0.15, dampingFraction z: Double = 0.86, blendDuration: Double = 0) -> Animation { spring(response: r, dampingFraction: z) }
    public static var snappy: Animation { spring(duration: 0.5, bounce: 0.15) }
    public static var bouncy: Animation { spring(duration: 0.5, bounce: 0.3) }
    public static var smooth: Animation { spring(duration: 0.5) }
    public static func snappy(duration d: Double = 0.5, extraBounce e: Double = 0) -> Animation { spring(duration: d, bounce: 0.15 + e) }
    public static func bouncy(duration d: Double = 0.5, extraBounce e: Double = 0) -> Animation { spring(duration: d, bounce: 0.3 + e) }
    public static func smooth(duration d: Double = 0.5, extraBounce e: Double = 0) -> Animation { spring(duration: d, bounce: e) }
    private static func settle(_ r: Double, _ z: Double) -> Double { let w = 2 * Double.pi / max(r, 0.01); return min(3, 6.2 / (max(z, 0.08) * w) + (z >= 1 ? r * 0.3 : 0)) }
    public func delay(_ d: Double) -> Animation { var a = self; a.wait += d; return a }
    public func speed(_ s: Double) -> Animation { var a = self; a.rate *= s; return a }
    public func repeatCount(_ n: Int, autoreverses: Bool = true) -> Animation { var a = self; a.count = Double(n); a.back = autoreverses; return a }
    public func repeatForever(autoreverses: Bool = true) -> Animation { var a = self; a.count = .infinity; a.back = autoreverses; return a }

    func done(_ t: Double) -> Bool { (t - wait) * rate >= time * count }
    /// how far along it is: 0 to 1 (a spring goes past)
    func at(_ t: Double) -> Double {
        let u = (t - wait) * rate
        if u <= 0 { return 0 }
        if u >= time * count { return back && Int(count) % 2 == 0 ? 0 : 1 }
        var p = u / time
        if count > 1 { let n = floor(p); p -= n; if back, Int(n) % 2 == 1 { p = 1 - p } }
        switch curve {
        case .bezier(let x1, let y1, let x2, let y2):
            if x1 == 0, y1 == 0, x2 == 1, y2 == 1 { return p }
            var lo = 0.0, hi = 1.0, s = p
            for _ in 0..<18 { let x = 3 * (1 - s) * (1 - s) * s * x1 + 3 * (1 - s) * s * s * x2 + s * s * s; if x < p { lo = s } else { hi = s }; s = (lo + hi) / 2 }
            return 3 * (1 - s) * (1 - s) * s * y1 + 3 * (1 - s) * s * s * y2 + s * s * s
        case .spring(let r, let z):
            let w = 2 * Double.pi / max(r, 0.01), x = p * time
            if z < 1 { let d = w * sqrt(1 - z * z); return 1 - exp(-z * w * x) * (cos(d * x) + z * w / d * sin(d * x)) }
            return 1 - exp(-w * x) * (1 + w * x)
        }
    }
}

public struct Transaction { public var animation: Animation?; public var disablesAnimations = false; public init() {}; public init(animation: Animation?) { self.animation = animation } }
@MainActor @preconcurrency @discardableResult public func withAnimation<R>(_ a: Animation? = .default, _ f: () throws -> R) rethrows -> R { try withTransaction(Transaction(animation: a), f) }
@MainActor @preconcurrency @discardableResult public func withAnimation<R>(_ a: Animation? = .default, _ f: () throws -> R, completion: @escaping () -> Void) rethrows -> R {
    defer { DispatchQueue.main.asyncAfter(deadline: .now() + (a.map { $0.wait + $0.time / $0.rate } ?? 0)) { completion() } }
    return try withTransaction(Transaction(animation: a), f)
}
@MainActor @preconcurrency @discardableResult public func withTransaction<R>(_ t: Transaction, _ f: () throws -> R) rethrows -> R { let was = Mem.tx; Mem.tx = t; defer { Mem.tx = was }; return try f() }

/// a number on its way somewhere
struct Moving {
    var from: Double, to: Double, anim: Animation?, start = 0.0
    init(_ v: Double) { from = v; to = v }
    init(from: Double, to: Double, _ a: Animation?, _ now: Double) { self.from = from; self.to = to; anim = a; start = now }
    var on: Bool { anim != nil }
    func live(_ now: Double) -> Bool { anim.map { !$0.done(now - start) } ?? false }
    func value(_ now: Double) -> Double { guard let a = anim else { return to }; return from + (to - from) * a.at(now - start) }
    @MainActor mutating func go(_ v: Double, _ now: Double) {
        guard v != to else { return }
        if let a = Mem.tx.animation, !Mem.tx.disablesAnimations { self = Moving(from: value(now), to: v, a, now) } else { self = Moving(v) }
    }
}

public protocol VectorArithmetic: AdditiveArithmetic { mutating func scale(by r: Double); var magnitudeSquared: Double { get } }
extension Double: VectorArithmetic { public mutating func scale(by r: Double) { self *= r }; public var magnitudeSquared: Double { self * self } }
extension CGFloat: VectorArithmetic { public mutating func scale(by r: Double) { self *= CGFloat(r) }; public var magnitudeSquared: Double { Double(self * self) } }
public struct EmptyAnimatableData: VectorArithmetic { public init() {}; public static let zero = EmptyAnimatableData(); public static func + (a: Self, b: Self) -> Self { a }; public static func - (a: Self, b: Self) -> Self { a }; public mutating func scale(by r: Double) {}; public var magnitudeSquared: Double { 0 } }
public protocol Animatable { associatedtype AnimatableData: VectorArithmetic = EmptyAnimatableData; var animatableData: AnimatableData { get set } }
public extension Animatable where AnimatableData == EmptyAnimatableData { var animatableData: EmptyAnimatableData { get { EmptyAnimatableData() } set {} } }

/* ---------- transitions ---------- */

public struct AnyTransition {
    enum Kind { case opacity, scale(CGFloat, UnitPoint), move(Edge), offset(CGSize) }
    var kinds: [Kind] = []
    var animation: Animation?
    var removalBox: [AnyTransition] = []
    var removal: AnyTransition? { removalBox.first }
    var isIdentity: Bool { kinds.isEmpty && removalBox.isEmpty }
    public static let identity = AnyTransition(), opacity = AnyTransition(kinds: [.opacity]), scale = AnyTransition(kinds: [.scale(0, .center)]), slide = AnyTransition(kinds: [.move(.leading)])
    public static func scale(scale: CGFloat = 0, anchor: UnitPoint = .center) -> AnyTransition { AnyTransition(kinds: [.scale(scale, anchor)]) }
    public static func move(edge: Edge) -> AnyTransition { AnyTransition(kinds: [.move(edge)]) }
    public static func offset(x: CGFloat = 0, y: CGFloat = 0) -> AnyTransition { AnyTransition(kinds: [.offset(CGSize(width: x, height: y))]) }
    public static func offset(_ s: CGSize) -> AnyTransition { AnyTransition(kinds: [.offset(s)]) }
    public static func asymmetric(insertion: AnyTransition, removal: AnyTransition) -> AnyTransition { var t = insertion; t.removalBox = [removal]; return t }
    public func combined(with o: AnyTransition) -> AnyTransition { var t = self; t.kinds += o.kinds; return t }
    public func animation(_ a: Animation?) -> AnyTransition { var t = self; t.animation = a; return t }
    /// draws something `k` of the way in (0 gone, 1 there)
    @MainActor func apply(_ d: Pen, _ k: Double, _ s: CGSize, _ body: () -> Void) {
        var fade = 1.0, n = 0
        for x in kinds {
            switch x {
            case .opacity: fade = max(0, min(1, k))
            case .scale(let z, let a): d.save(); n += 1; d.scale(z + (1 - z) * k, z + (1 - z) * k, s.width * a.x, s.height * a.y)
            case .move(let e): d.push(e == .leading ? -s.width * (1 - k) : e == .trailing ? s.width * (1 - k) : 0, e == .top ? -s.height * (1 - k) : e == .bottom ? s.height * (1 - k) : 0); n += 1
            case .offset(let o): d.push(o.width * (1 - k), o.height * (1 - k)); n += 1
            }
        }
        if fade < 1 { d.fade(fade, CGRect(origin: .zero, size: s)); body(); d.pop() } else { body() }
        for _ in 0..<n { d.pop() }
    }
}

/* ---------- fonts ---------- */

public struct Font: Hashable, Sendable {
    public enum Weight: Hashable, Sendable { case ultraLight, thin, light, regular, medium, semibold, bold, heavy, black; var n: Int { switch self { case .ultraLight: 200; case .thin: 200; case .light: 300; case .regular: 400; case .medium: 500; case .semibold: 600; case .bold: 700; case .heavy, .black: 700 } } }
    public enum Design: Hashable, Sendable { case `default`, rounded, monospaced, serif }
    public enum TextStyle: Sendable { case largeTitle, title, title2, title3, headline, subheadline, body, callout, footnote, caption, caption2 }
    var size: CGFloat, weight: Int, slant = false
    public init(size: CGFloat, weight: Int) { self.size = size; self.weight = weight }
    public init(pixel s: CGFloat, _ w: CGFloat) { self.init(size: s, weight: Int(w)) }
    public static func system(size: CGFloat, weight: Weight = .regular, design: Design = .default) -> Font { Font(size: size, weight: weight.n) }
    public static func system(_ s: TextStyle, design: Design = .default) -> Font { body }
    public static func custom(_ n: String, size: CGFloat) -> Font { Font(size: size, weight: 400) }
    public static let body = Font(size: 17, weight: 400), caption = Font(size: 12, weight: 400), title = Font(size: 28, weight: 400), headline = Font(size: 17, weight: 600), footnote = Font(size: 13, weight: 400), largeTitle = Font(size: 34, weight: 400)
    public func weight(_ w: Weight) -> Font { var f = self; f.weight = w.n; return f }
    public func bold() -> Font { weight(.bold) }
    public func italic() -> Font { var f = self; f.slant = true; return f }
    public func monospacedDigit() -> Font { self }
}
