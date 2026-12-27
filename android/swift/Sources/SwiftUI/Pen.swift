import Foundation

/* What's drawn each frame: a list of commands the phone's canvas plays back (android/app/…/Stage.kt reads the same list). */

@MainActor public final class Pen {
    public var words: [UInt32] = []
    /// new words and pictures since last time
    public var texts: [(Int32, String)] = []
    public var pictures: [CGImage] = []
    private static var known: [String: Int32] = [:]
    static var sent: Set<Int32> = []
    /// what's on screen, for skipping what isn't
    var window: CGRect?
    private var at: [CGPoint] = [.zero]
    /// where each thing still open says how long it is (-1: it doesn't), so the phone can jump over it, or know it again
    private var long: [Int] = [-1]
    var origin: CGPoint { at.last ?? .zero }
    public init() { words.reserveCapacity(8000) }
    public func clear() { words.removeAll(keepingCapacity: true); texts = []; pictures = []; at = [.zero]; long = [-1] }
    private func open(_ n: Int = -1) { at.append(origin); long.append(n) }
    private func length() -> Int { w(0); return words.count - 1 }

    @inline(__always) private func w(_ v: UInt32) { words.append(v) }
    @inline(__always) private func f(_ v: CGFloat) { words.append(Float(v).bitPattern) }
    func push(_ x: CGFloat, _ y: CGFloat) { w(1); f(x); f(y); let o = origin; at.append(CGPoint(x: o.x + x, y: o.y + y)); long.append(-1) }
    func pop() { w(2); if at.count > 1 { at.removeLast(); let n = long.removeLast(); if n >= 0 { words[n] = UInt32(words.count - n) } } }
    func save() { w(3); open() }
    func scale(_ x: CGFloat, _ y: CGFloat, _ px: CGFloat, _ py: CGFloat) { w(4); f(x); f(y); f(px); f(py) }
    func rotate(_ a: Angle, _ px: CGFloat, _ py: CGFloat) { w(5); f(a.degrees); f(px); f(py) }
    func clip(_ r: CGRect) { w(6); rect(r) }
    func clip(_ p: Path) { w(7); path(p) }
    /// everything until pop(), see-through
    func fade(_ a: Double, _ r: CGRect) { w(8); let n = length(); f(a); rect(r.insetBy(dx: -40, dy: -40)); open(n) }
    func fill(rect r: CGRect, _ s: any ShapeStyle, _ b: CGRect) { if let c = s as? Color, c.a <= 0 { return }; w(9); rect(r); paint(s, b) }
    func fill(_ p: Path, _ s: any ShapeStyle, _ b: CGRect, _ eo: Bool = false) {
        if p.isEmpty { return }
        // (nearly everything here is little squares, and a phone draws those far quicker as squares than as a shape)
        if !eo, let c = s as? Color, let q = p.squares, c.a >= 1 || q.count == 1 || q.count <= 40 && Pen.apart(q) {
            if c.a <= 0 { return }
            if q.count == 1 { w(9); rect(q[0]); w(0); w(c.argb) } else { w(20); w(UInt32(q.count)); q.forEach(rect); w(c.argb) }
            return
        }
        w(10); w(eo ? 1 : 0); path(p); paint(s, b)
    }
    private static func apart(_ q: [CGRect]) -> Bool { for i in q.indices { for j in q.indices where j > i { let a = q[i], b = q[j]; if a.minX < b.maxX - 0.01, b.minX < a.maxX - 0.01, a.minY < b.maxY - 0.01, b.minY < a.maxY - 0.01 { return false } } }; return true }
    func stroke(_ p: Path, _ l: StrokeStyle, _ s: any ShapeStyle, _ b: CGRect) { if p.isEmpty { return }; w(11); f(l.lineWidth); w(UInt32(l.lineCap.rawValue)); w(UInt32(l.lineJoin.rawValue)); w(UInt32(l.dash.count)); l.dash.forEach { f($0) }; f(l.dashPhase); path(p); paint(s, b) }
    func image(_ g: CGImage, _ r: CGRect, _ smooth: Bool, _ tint: Color? = nil, _ a: Double = 1) {
        if !Pen.sent.contains(g.id) { Pen.sent.insert(g.id); pictures.append(g) }
        w(12); w(UInt32(bitPattern: g.id)); rect(r); w(smooth ? 1 : 0); w(tint?.argb ?? 0); f(a)
    }
    func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ weight: Int, _ c: Color, _ kern: CGFloat, _ slant: Bool) {
        if c.a <= 0 || s.isEmpty { return }
        let id: Int32; if let k = Pen.known[s] { id = k } else { id = Int32(Pen.known.count + 1); Pen.known[s] = id; texts.append((id, s)) }
        w(13); w(UInt32(bitPattern: id)); f(x); f(y); f(size); w(UInt32(weight)); w(c.argb); f(kern); w(slant ? 1 : 0)
    }
    /// blur, or a shadow under everything until pop()
    func blur(_ r: CGFloat, _ b: CGRect) { w(14); let n = length(); f(r); rect(b.insetBy(dx: -r * 3, dy: -r * 3)); open(n) }
    func shadow(_ r: CGFloat, _ x: CGFloat, _ y: CGFloat, _ c: Color, _ b: CGRect) { w(15); let n = length(); f(r); f(x); f(y); w(c.argb); rect(b.insetBy(dx: -r * 3 - abs(x), dy: -r * 3 - abs(y))); open(n) }
    /// colours changed until pop()
    func tone(_ m: [Double], _ b: CGRect) { w(16); m.forEach { f($0) }; rect(b.insetBy(dx: -40, dy: -40)); open() }
    func mask(_ b: CGRect) { w(17); rect(b.insetBy(dx: -40, dy: -40)); open() }
    /// …what was drawn since mask() shows only where this is
    func maskWith(_ b: CGRect) { w(18); rect(b.insetBy(dx: -40, dy: -40)) }
    /// a hole in the picture, for the web page behind it
    func hole(_ r: CGRect) { w(19); rect(r) }
    func maskDone() { w(2); w(2); if at.count > 1 { at.removeLast(); long.removeLast() } }

    private func rect(_ r: CGRect) { f(r.minX); f(r.minY); f(r.maxX); f(r.maxY) }
    private func path(_ p: Path) {
        w(UInt32(p.steps.count))
        for s in p.steps { switch s { case .move(let a): w(0); f(a.x); f(a.y); case .line(let a): w(1); f(a.x); f(a.y); case .quad(let a, let b): w(2); f(a.x); f(a.y); f(b.x); f(b.y); case .cubic(let a, let b, let c): w(3); f(a.x); f(a.y); f(b.x); f(b.y); f(c.x); f(c.y); case .close: w(4) } }
    }
    private func paint(_ s: any ShapeStyle, _ b: CGRect) {
        switch s {
        case let c as Color: w(0); w(c.argb)
        case let g as LinearGradient: w(1); f(b.minX + b.width * g.a.x); f(b.minY + b.height * g.a.y); f(b.minX + b.width * g.b.x); f(b.minY + b.height * g.b.y); stops(g.g, 0, 1)
        case let g as RadialGradient: w(2); f(b.minX + b.width * g.c.x); f(b.minY + b.height * g.c.y); f(max(0.1, g.r1)); stops(g.g, g.r0 / max(0.1, g.r1), 1)
        case let a as AnyShapeStyle: paint(a.s, b)
        // (a blur, on an iPhone: here a warm dark you can just see through)
        case is Material: w(0); w(Color(0.20, 0.15, 0.14, 0.62).argb)
        default: w(0); w(0xFF000000)
        }
    }
    private func stops(_ g: Gradient, _ a: CGFloat, _ z: CGFloat) { w(UInt32(g.stops.count)); for s in g.stops { w(s.color.argb); f(a + (z - a) * s.location) } }
}

/* ---------- the phone underneath ---------- */

@MainActor public protocol Phone: AnyObject {
    /// how wide this is at size 1 (letters the pixel font hasn't got)
    func width(_ s: String, _ weight: Int) -> Double
    /// ask the phone for something: open a page, buzz, copy, a rating
    func ask(_ what: String, _ with: String)
    /// draw again soon
    func wake()
    func forget(picture: Int32)
    /// a picture that came with the app
    func picture(_ name: String) -> CGImage?
}
@MainActor public final class Host {
    public static let shared = Host()
    public weak var phone: Phone?
    /// something the phone can say straight away (from any thread)
    nonisolated(unsafe) public static var facts: ((String, String) -> String?)?
    public nonisolated static func fact(_ a: String, _ b: String) -> String? { facts?(a, b) }
    func width(_ s: String, _ w: Int) -> CGFloat { CGFloat(phone?.width(s, w) ?? 0.6 * Double(max(1, s.count))) }
    public static var sharePicture: ((CGImage) -> Void)?
    public func ask(_ a: String, _ b: String) { phone?.ask(a, b) }
    func forget(_ i: Int32) { if Pen.sent.remove(i) != nil { phone?.forget(picture: i) } }
    func picture(_ n: String) -> CGImage? { phone?.picture(n) }
}

public struct Spoken: Equatable { var label: String?, value: String?, hint: String?, button = false, header = false, hidden = false, selected = false; init(label: String? = nil) { self.label = label } }
