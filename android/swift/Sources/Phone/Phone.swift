import Foundation
import Glue
import SwiftUI
import UIKit
import SoultiedApp

/* Swift's side of the bridge to Kotlin (Sources/Glue/glue.c is the C between them). All on the main thread but `synth`. */

@MainActor final class Droid: Phone {
    func width(_ s: String, _ w: Int) -> Double { g_width(s, Int32(w)) }
    func ask(_ a: String, _ b: String) { g_ask(a, b) }
    func wake() { g_wake() }
    func forget(picture i: Int32) { g_forget(i) }
    func picture(_ n: String) -> CGImage? { Droid.decode("asset:" + n, Data()) }
    /// bytes from Kotlin: width and height (16 bits each), then the colours
    nonisolated static func decode(_ what: String, _ d: Data) -> CGImage? {
        var n: Int32 = 0
        guard let p = d.withUnsafeBytes({ g_bytes(what, $0.baseAddress, Int32(d.count), 0, 0, 0, &n) }) else { return nil }
        defer { free(p) }
        guard n > 4 else { return nil }
        let w = Int(p[0]) | Int(p[1]) << 8, h = Int(p[2]) | Int(p[3]) << 8
        guard Int(n) >= 4 + w * h * 4 else { return nil }
        return CGImage(rgba: Array(UnsafeBufferPointer(start: p + 4, count: w * h * 4)), width: w, height: h)
    }
    static func send(_ d: Pen) {
        for (i, s) in d.texts { g_text(i, s) }
        for p in d.pictures { p.data.withUnsafeBytes { g_picture(p.number, Int32(p.width), Int32(p.height), $0.baseAddress) } }
    }
}
@inline(__always) private func main<T>(_ f: @MainActor () -> T) -> T { nonisolated(unsafe) var o: T?; MainActor.assumeIsolated { o = f() }; return o! }

@_cdecl("s_start") public func s_start(_ a: UnsafePointer<CChar>, _ f: UnsafePointer<CChar>) {
    let args = String(cString: a).split(separator: "\n").map(String.init)
    Files.folder = URL(fileURLWithPath: String(cString: f)); main { looking = args.contains("-demo") }
    Host.facts = { a, b in guard let p = g_fact(a, b) else { return nil }; defer { free(p) }; return String(cString: p) }
    Codecs.decode = { Droid.decode("decode", $0) }
    Codecs.encode = { g, q, png in var n: Int32 = 0; guard let p = g.data.withUnsafeBytes({ g_bytes(png ? "png" : "jpeg", $0.baseAddress, Int32(g.data.count), Int32(g.width), Int32(g.height), q, &n) }) else { return nil }; defer { free(p) }; return Data(bytes: p, count: Int(n)) }
    Codecs.flatten = { d, z, k in main { Droid.send(d) }; var n: Int32 = 0; let words = main { d.words }
        guard let p = words.withUnsafeBytes({ g_bytes("flatten", $0.baseAddress, Int32($0.count), Int32(z.width.rounded(.up)), Int32(z.height.rounded(.up)), Double(k), &n) }) else { return nil }
        defer { free(p) }; guard n > 4 else { return nil }; let w = Int(p[0]) | Int(p[1]) << 8, h = Int(p[2]) | Int(p[3]) << 8; return CGImage(rgba: Array(UnsafeBufferPointer(start: p + 4, count: w * h * 4)), width: w, height: h) }
    main { UIPasteboard.read = { SwiftUI.Host.fact("clipboard", "") }; Host.sharePicture = { g in if let d = Codecs.encode?(g, 1, true) { Remote.call("share-picture", ["png": d.base64EncodedString()]) } }; Stage.shared.wake = { g_wake() }; Start.go(Droid(), args: args) }
}
@MainActor private var kept: [UInt32] = [], buffer = UnsafeMutablePointer<UInt32>.allocate(capacity: 65536), room = 65536
@MainActor private var counted = 0, handing = 0.0, looking = false
@_cdecl("s_frame") public func s_frame(_ n: UnsafeMutablePointer<Int32>) -> UnsafeRawPointer? {
    main { let s = Stage.shared; guard s.frame() else { return nil }; let t = Pace.now; Droid.send(s.pen); handing += Pace.now - t; counted += 1
        if counted == 90, looking { g_ask("pace", "\(Pace.said(90)), handing over \(Int(handing * 1e6 / 90)) µs"); counted = 0; handing = 0 }
        let c = s.pen.words.count
        if c > room { buffer.deallocate(); room = c * 2; buffer = .allocate(capacity: room) }
        s.pen.words.withUnsafeBufferPointer { buffer.update(from: $0.baseAddress!, count: c) }; n.pointee = Int32(c); return UnsafeRawPointer(buffer) } as UnsafeRawPointer?
}
@_cdecl("s_controls") public func s_controls() -> UnsafeMutablePointer<CChar>? { main { Stage.shared.controls.flatMap { strdup($0) } } as UnsafeMutablePointer<CChar>? }
@_cdecl("s_resize") public func s_resize(_ w: Double, _ h: Double, _ t: Double, _ l: Double, _ b: Double, _ r: Double, _ k: Double) { main { PhoneFacts.shared.size = CGSize(width: w, height: h); PhoneFacts.shared.insets = UIEdgeInsets(top: t, left: l, bottom: b, right: r); Stage.shared.resize(w, h, top: t, leading: l, bottom: b, trailing: r, keyboard: k) } }
@_cdecl("s_down") public func s_down(_ i: Int32, _ x: Double, _ y: Double) -> Int32 { main { Stage.shared.down(Int(i), x, y) } ? 1 : 0 }
@_cdecl("s_move") public func s_move(_ i: Int32, _ x: Double, _ y: Double) { main { Stage.shared.move(Int(i), x, y) } }
@_cdecl("s_up") public func s_up(_ i: Int32, _ x: Double, _ y: Double, _ c: Int32) { main { Stage.shared.up(Int(i), x, y, cancelled: c != 0) } }
@_cdecl("s_back") public func s_back() -> Int32 { main { Stage.shared.back() } ? 1 : 0 }
@_cdecl("s_told") public func s_told(_ i: Int32, _ a: UnsafePointer<CChar>, _ b: UnsafePointer<CChar>) { let a = String(cString: a), b = String(cString: b); main { Stage.shared.told(Int(i), a, b) } }
@_cdecl("s_chosen") public func s_chosen(_ i: Int32, _ k: Int32) { main { Stage.shared.chosen(Int(i), Int(k)) } }
@_cdecl("s_dated") public func s_dated(_ i: Int32, _ ms: Double) { main { Stage.shared.dated(Int(i), ms) } }
@_cdecl("s_answer") public func s_answer(_ i: Int32, _ j: UnsafePointer<CChar>) { let j = String(cString: j); main { Remote.answer(Int(i), j) } }
@_cdecl("s_say") public func s_say(_ w: UnsafePointer<CChar>, _ j: UnsafePointer<CChar>) { let w = String(cString: w), j = String(cString: j); main { Remote.say(w, j) } }
@_cdecl("s_phase") public func s_phase(_ p: Int32) { main {
    let n = NotificationCenter.default; PhoneFacts.shared.away = p == 0
    if p == 2 { n.post(name: UIApplication.willEnterForegroundNotification, object: nil) }
    Stage.shared.phase(p == 2 ? .active : p == 1 ? .inactive : .background)
    n.post(name: p == 2 ? UIApplication.didBecomeActiveNotification : p == 1 ? UIApplication.willResignActiveNotification : UIApplication.didEnterBackgroundNotification, object: nil)
} }
@_cdecl("s_link") public func s_link(_ u: UnsafePointer<CChar>) { let u = String(cString: u); main { if let u = URL(string: u) { Stage.shared.opened(u) } } }
/// everything waiting on Swift's main queue, and its timers
@_cdecl("s_pump") public func s_pump() { _ = RunLoop.main.run(mode: .default, before: Date()) }
@_cdecl("s_busy") public func s_busy() -> Int32 { main { Stage.shared.busy } ? 1 : 0 }
@_cdecl("s_synth") public func s_synth(_ o: UnsafeMutablePointer<Float>, _ n: Int32) { AVAudioEngine.fill(o, Int(n)) }
