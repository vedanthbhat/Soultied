import Foundation

/* The whole app on one screen, as the phone's side sees it (SoultiedApp's Android/Start.swift puts it on). Everything here is the main thread's. */

@MainActor public final class Stage {
    public static let shared = Stage()
    let root = Root()
    public let pen = Pen()
    private var asked = true
    private var lastControls = ""
    /// the text boxes and web pages to put over the picture, as JSON (nil when nothing about them changed)
    public private(set) var controls: String?
    public var wake: () -> Void = {}

    public func start<V: View>(_ v: V) { root.wake = { [weak self] in self?.nudge() }; root.start(v); again = { [root] in root.top.sync(RootStack(content: v), root.env) } }
    private var again: () -> Void = {}
    public func nudge() { if !asked { asked = true; wake() } }

    /// the screen's size, and the bars and the camera round it
    public func resize(_ w: CGFloat, _ h: CGFloat, top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat, keyboard: CGFloat) {
        let s = CGSize(width: w, height: h), e = EdgeInsets(top: top, leading: leading, bottom: max(bottom, keyboard), trailing: trailing)
        guard s != root.size || e != root.safe else { return }
        root.size = s; root.safe = e
        var v = root.env; v.insets = e; v.verticalSizeClass = h < 480 ? .compact : .regular; v.horizontalSizeClass = w > 700 ? .regular : .compact
        root.env = v; root.full = true; again()
        nudge()
    }
    public func phase(_ p: ScenePhase) { var v = root.env; guard v.scenePhase != p else { return }; v.scenePhase = p; root.env = v; root.full = true; again(); root.settle(); nudge() }
    public func opened(_ u: URL) { OpenedLinks.shared.f.forEach { $0(u) }; nudge() }

    /// draws a frame if there's anything new; false when nothing has moved since the last
    public func frame() -> Bool {
        controls = nil
        guard asked || root.moving || !root.dirty.isEmpty || !root.after.isEmpty || root.due else { return false }
        asked = false
        pen.clear(); root.controls = []
        if root.frame(pen) { asked = true }
        let c = root.controls.map { c -> [String: Any] in
            var d: [String: Any] = ["id": c.id, "kind": c.kind, "x": round2(c.frame.minX), "y": round2(c.frame.minY), "w": round2(c.frame.width), "h": round2(c.frame.height)]
            c.props.forEach { d[$0] = $1 }; return d
        }
        let j = (try? JSONSerialization.data(withJSONObject: c, options: [.sortedKeys])).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
        if j != lastControls { lastControls = j; controls = j }
        return true
    }
    private func round2(_ v: CGFloat) -> Double { (Double(v) * 100).rounded() / 100 }
    public var busy: Bool { asked }

    /// false if it landed on a web page, which gets it instead
    public func down(_ id: Int, _ x: CGFloat, _ y: CGFloat) -> Bool {
        PhoneNode.pageHit = 0; let h = root.pointer.find(CGPoint(x: x, y: y))
        if PhoneNode.pageHit != 0, !h.contains(where: { switch $0.kind { case .press, .tap, .zone, .block: true; default: false } }) { return false }
        root.pointer.down(id, CGPoint(x: x, y: y)); nudge(); return true
    }
    public func move(_ id: Int, _ x: CGFloat, _ y: CGFloat) { root.pointer.move(id, CGPoint(x: x, y: y)) }
    public func up(_ id: Int, _ x: CGFloat, _ y: CGFloat, cancelled: Bool = false) { root.pointer.up(id, CGPoint(x: x, y: y), cancelled: cancelled); nudge() }
    /// the back button: closes the sheet on top; false if there's nothing to close
    public var backs: [() -> Bool] = []
    public func back() -> Bool { for b in backs where b() { nudge(); return true }; if let o = root.over.last { o.back(); nudge(); return true }; return false }

    /// something happened in a text box
    public func told(_ control: Int, _ what: String, _ with: String) { ControlNode.all[control]?.told(what, with); nudge() }
    public func chosen(_ id: Int, _ i: Int) { Choices.chosen(id, i); nudge() }
    public func dated(_ id: Int, _ ms: Double) { DateAsks.got(id, ms); nudge() }

    /// every word on the screen and where it is, for the checks (and for finding a button to press)
    public func words() -> [(String, CGRect)] {
        var o: [(String, CGRect)] = []
        func walk(_ n: Node) { if n.gone { return }; if let t = n as? TextNode { o.append((t.t.runs.map(\.s).joined(), CGRect(origin: n.toWindow(.zero), size: n.frame.size))) } else if let l = n.spoken?.label { o.append((l, CGRect(origin: n.toWindow(.zero), size: n.frame.size))) }; n.kids.forEach(walk) }
        if let s = root.over.last as? Node { walk(s) } else { walk(root.top) }
        return o
    }
}
