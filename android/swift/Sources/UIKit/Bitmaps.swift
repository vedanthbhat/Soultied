import Foundation

/* ---------- making pictures smaller ---------- */

public final class UIGraphicsImageRendererFormat { public init() {}; public var scale: CGFloat = 1, opaque = false; public static func `default`() -> UIGraphicsImageRendererFormat { UIGraphicsImageRendererFormat() } }
public struct UIGraphicsImageRendererContext { public let cgContext: CGContext }
public final class UIGraphicsImageRenderer {
    let size: CGSize, k: CGFloat
    nonisolated(unsafe) static var now: CGContext?
    public init(size: CGSize, format: UIGraphicsImageRendererFormat = .init()) { self.size = size; k = format.scale }
    public func image(_ f: (UIGraphicsImageRendererContext) -> Void) -> UIImage {
        let c = CGContext(Int(size.width * k), Int(size.height * k)); c.k = k
        let was = Self.now; Self.now = c; f(UIGraphicsImageRendererContext(cgContext: c)); Self.now = was
        return UIImage(cgImage: CGImage(rgba: c.px, width: c.width, height: c.height), scale: k)
    }
}
public extension UIImage { func draw(in r: CGRect) { if let c = UIGraphicsImageRenderer.now, let g = cgImage { c.draw(g, in: CGRect(x: r.minX * c.k, y: r.minY * c.k, width: r.width * c.k, height: r.height * c.k)) } } }
public final class CGContext {
    public let width: Int, height: Int; var px: [UInt8], k: CGFloat = 1; private let out: UnsafeMutableRawPointer?
    public enum Quality { case none, low, medium, high }; public var interpolationQuality = Quality.high
    init(_ w: Int, _ h: Int) { width = max(1, w); height = max(1, h); px = [UInt8](repeating: 0, count: width * height * 4); out = nil }
    public init?(data: UnsafeMutableRawPointer?, width: Int, height: Int, bitsPerComponent: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: UInt32) { self.width = width; self.height = height; px = [UInt8](repeating: 0, count: width * height * 4); out = data }
    /// (each pixel is the average of the ones it stands for)
    public func draw(_ g: CGImage, in r: CGRect) {
        guard r.width > 0, r.height > 0 else { return }
        let kx = Double(g.width) / r.width, ky = Double(g.height) / r.height, W = g.width, H = g.height
        g.data.withUnsafeBufferPointer { s in
            for y in max(0, Int(r.minY))..<max(max(0, Int(r.minY)), min(height, Int(r.maxY.rounded(.up)))) {
                let y0 = min(H - 1, max(0, Int((Double(y) - r.minY) * ky))), y1 = min(H, max(y0 + 1, Int((Double(y + 1) - r.minY) * ky)))
                for x in max(0, Int(r.minX))..<max(max(0, Int(r.minX)), min(width, Int(r.maxX.rounded(.up)))) {
                    let x0 = min(W - 1, max(0, Int((Double(x) - r.minX) * kx))), x1 = min(W, max(x0 + 1, Int((Double(x + 1) - r.minX) * kx)))
                    var a = 0, b = 0, c = 0, d = 0, n = 0
                    var j = y0; while j < y1 { var i = (j * W + x0) * 4; for _ in x0..<x1 { a += Int(s[i]); b += Int(s[i + 1]); c += Int(s[i + 2]); d += Int(s[i + 3]); i += 4; n += 1 }; j += 1 }
                    let o = (y * width + x) * 4; px[o] = UInt8(a / n); px[o + 1] = UInt8(b / n); px[o + 2] = UInt8(c / n); px[o + 3] = UInt8(d / n)
                }
            }
        }
        if let out { px.withUnsafeBytes { out.copyMemory(from: $0.baseAddress!, byteCount: $0.count) } }
    }
}
