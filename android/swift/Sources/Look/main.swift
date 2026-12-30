import Foundation
import SwiftUI
import UIKit
import SoultiedApp

/*
 * The app on a computer: runs it, presses things, and writes what it draws to files that tools/look.py turns into pictures.
 *   Look <out folder> <width>x<height> <steps…> -- <launch options>
 *   steps: wait:1.5   tap:Play   tapat:200,400   drag:200,700,200,200   type:hello   shot:home   words   back   time:60 (frames, and how long they take)
 */
@MainActor final class Desk: Phone {
    let out: URL, from: URL; var fonts: [String: Double] = [:]
    init(_ o: URL, _ f: URL) { out = o; from = f }
    func width(_ s: String, _ w: Int) -> Double { 0.62 * Double(max(1, s.count)) }
    func ask(_ a: String, _ b: String) { if a.hasPrefix("call:") { if let d = b.data(using: .utf8), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let i = j["_id"] as? Int { calls.append(a + " " + b.prefix(160)); if a == "call:push.status" { DispatchQueue.main.async { MainActor.assumeIsolated { Remote.answer(i, "{\"status\":\"ask\"}") } } } } } else { calls.append("\(a) \(b.prefix(300))") } }
    var calls: [String] = []
    func wake() {}
    func forget(picture: Int32) {}
    func picture(_ n: String) -> CGImage? { guard let d = try? Data(contentsOf: from.appendingPathComponent(n + ".rgba")), d.count > 8 else { return nil }; let w = Int(d[0]) | Int(d[1]) << 8, h = Int(d[2]) | Int(d[3]) << 8; return CGImage(rgba: Array(d[4...]), width: w, height: h) }
}
setvbuf(stdout, nil, _IOLBF, 0)
MainActor.assumeIsolated {
    let a = CommandLine.arguments, out = URL(fileURLWithPath: a[1]); let z = a[2].split(separator: "x").map { Double($0)! }
    let cut = a.firstIndex(of: "--") ?? a.count, steps = a[3..<cut], opts = cut < a.count ? Array(a[(cut + 1)...]) : ["-demo"]
    let here = URL(fileURLWithPath: ProcessInfo.processInfo.environment["LOOK_FILES"] ?? "."); Files.folder = here
    let d = Desk(out, here); PhoneFacts.shared.size = CGSize(width: z[0], height: z[1])
    try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    Start.go(d, args: ["Soultied"] + opts)
    // LOOK_EDGES=62,34 is an iPhone with a Dynamic Island: what its screen keeps clear at the top and the bottom
    let e = ProcessInfo.processInfo.environment["LOOK_EDGES"]?.split(separator: ",").compactMap { Double($0) } ?? [], edges = e.count == 2 ? e : [32, 20]
    if e.count == 2 { PhoneFacts.shared.insets = UIEdgeInsets(top: e[0], left: 0, bottom: e[1], right: 0) }
    let s = Stage.shared; s.resize(z[0], z[1], top: edges[0], leading: 0, bottom: edges[1], trailing: 0, keyboard: 0)
    var texts = Data(), n = 0
    @MainActor func keep() {   // new words and pictures, kept as they come
        for (i, t) in s.pen.texts { var x = i, u = Array(t.utf8), c = Int32(u.count); texts.append(Data(bytes: &x, count: 4)); texts.append(Data(bytes: &c, count: 4)); texts.append(Data(u)); u = [] }
        for p in s.pen.pictures { var h = [Int32(p.width), Int32(p.height)]; var f = Data(bytes: &h, count: 8); f.append(contentsOf: p.data); try? f.write(to: out.appendingPathComponent("p\(p.number).bin")) }
    }
    @MainActor func run(_ secs: Double) { let end = Date().addingTimeInterval(secs); repeat { RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.004)); if s.frame() { keep(); n += 1 } } while Date() < end }
    run(0.2)
    for st in steps {
        let q = st.split(separator: ":", maxSplits: 1).map(String.init), v = q.count > 1 ? q[1] : ""
        switch q[0] {
        case "wait": run(Double(v) ?? 1)
        case "tap", "tapat":
            var at: CGPoint?
            if q[0] == "tapat" { let c = v.split(separator: ",").map { Double($0)! }; at = CGPoint(x: c[0], y: c[1]) }
            else { let w = s.words(); if let h = w.last(where: { $0.0 == v && $0.1.midY > 0 && $0.1.midY < z[1] }) ?? w.last(where: { $0.0.contains(v) && $0.1.midY > 0 && $0.1.midY < z[1] }) { at = CGPoint(x: h.1.midX, y: h.1.midY) } }
            guard let at else { print("!! no “\(v)” to tap"); continue }
            _ = s.down(1, at.x, at.y); run(0.06); s.up(1, at.x, at.y); run(0.5)
        case "drag": let c = v.split(separator: ",").map { Double($0)! }; _ = s.down(1, c[0], c[1]); for i in 1...12 { let k = Double(i) / 12; s.move(1, c[0] + (c[2] - c[0]) * k, c[1] + (c[3] - c[1]) * k); run(0.016) }; s.up(1, c[2], c[3]); run(0.8)
        // a thumb that stays down: down:x,y  to:x,y  up:x,y
        case "down": let c = v.split(separator: ",").map { Double($0)! }; _ = s.down(1, c[0], c[1]); run(0.1)
        case "to": let c = v.split(separator: ",").map { Double($0)! }; s.move(1, c[0], c[1]); run(0.1)
        case "up": let c = v.split(separator: ",").map { Double($0)! }; s.up(1, c[0], c[1]); run(0.1)
        case "back": print("back", s.back()); run(0.6)
        case "words": s.words().forEach { print(String(format: "%.0f,%.0f %.0fx%.0f", $0.1.minX, $0.1.minY, $0.1.width, $0.1.height), $0.0) }
        case "calls": d.calls.forEach { print($0) }; d.calls = []
        case "mash":     // mash:seed,times  taps, drags and Back anywhere, to see that nothing falls over
            let c = v.split(separator: ",").map { UInt64($0)! }; var r = c[0] &* 6364136223846793005 &+ 1442695040888963407
            func roll(_ n: Double) -> Double { r ^= r << 13; r ^= r >> 7; r ^= r << 17; return Double(r % 100_000) / 100_000 * n }
            for i in 0..<Int(c[1]) {
                let x = roll(z[0]), y = roll(z[1]), k = roll(1); print("mash", i, Int(x), Int(y), String(format: "%.2f", k)); fflush(stdout)
                if k < 0.06 { _ = s.back(); run(0.15) }
                else if k < 0.75 { _ = s.down(1, x, y); run(0.03); s.up(1, x, y); run(roll(0.25)) }
                else { let a = roll(z[0]), b = roll(z[1]); _ = s.down(1, x, y); for j in 1...6 { let q = Double(j) / 6; s.move(1, x + (a - x) * q, y + (b - y) * q); run(0.012) }; if k > 0.93 { _ = s.down(2, b, a); run(0.02); s.up(2, b, a) }; s.up(1, a, b); run(roll(0.3)) }
            }
        case "slow": _ = Pace.said(1); var f = 0; for _ in 0..<(Int(v) ?? 40) { usleep(100_000); RunLoop.main.run(mode: .default, before: Date()); if s.frame() { keep(); f += 1 } }; print("at ten a second: \(Pace.said(f)) (µs)")
        case "time": _ = Pace.said(1); let k = Int(v) ?? 60, t0 = Date(); var f = 0; for _ in 0..<k { RunLoop.main.run(mode: .default, before: Date()); s.nudge(); if s.frame() { keep(); f += 1 } }; print("frames \(f), \(String(format: "%.1f", Date().timeIntervalSince(t0) * 1000 / Double(k))) ms each, \(s.pen.words.count) words, \(Pace.said(f))")
        case "shot": s.nudge(); _ = s.frame(); keep(); s.pen.words.withUnsafeBytes { try? Data($0).write(to: out.appendingPathComponent(v + ".list")) }; try? (s.controls ?? "").write(to: out.appendingPathComponent(v + ".controls"), atomically: true, encoding: .utf8)
        default: print("?", st)
        }
    }
    try? texts.write(to: out.appendingPathComponent("texts.bin")); print("frames", n)
}
