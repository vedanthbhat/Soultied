import Foundation

/* ---------- small names from Apple's other frameworks ---------- */

public struct UIInterfaceOrientationMask: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }
    public static let portrait = Self(rawValue: 2), portraitUpsideDown = Self(rawValue: 4), landscapeRight = Self(rawValue: 8), landscapeLeft = Self(rawValue: 16), landscape: Self = [.landscapeLeft, .landscapeRight], allButUpsideDown: Self = [.portrait, .landscapeLeft, .landscapeRight], all: Self = [.portrait, .landscapeLeft, .landscapeRight, .portraitUpsideDown] }
public enum UIInterfaceOrientation { case portrait, portraitUpsideDown, landscapeLeft, landscapeRight, unknown; public var isLandscape: Bool { self == .landscapeLeft || self == .landscapeRight } }
public typealias CFTimeInterval = Double
public func CACurrentMediaTime() -> Double { ProcessInfo.processInfo.systemUptime }

/* fonts: a size and a weight of Pixelify Sans is all there is */
public typealias CTFont = UIFont
public let kCTFontVariationAttribute = "NSCTFontVariationAttribute", kLigaturesType = 1, kCommonLigaturesOffSelector = 3
public struct UIFontDescriptor { public struct AttributeName: Hashable { public let rawValue: String; public init(rawValue: String) { self.rawValue = rawValue }; public static let name = AttributeName(rawValue: "name"), featureSettings = AttributeName(rawValue: "features") }; public struct FeatureKey: Hashable { let n: Int; public static let type = FeatureKey(n: 0), selector = FeatureKey(n: 1) }; let a: [AttributeName: Any]; public init(fontAttributes: [AttributeName: Any]) { a = fontAttributes } }
public final class UIFont: @unchecked Sendable { public enum Weight: Sendable { case regular, medium, semibold, bold }; public let pointSize: CGFloat, weight: CGFloat, familyName: String
    public init(descriptor d: UIFontDescriptor, size: CGFloat) { pointSize = size; familyName = d.a[.name].map { "\($0)".hasPrefix("Pixelify") } == true ? "Pixelify Sans" : "System"; let v = d.a[.init(rawValue: kCTFontVariationAttribute)] as? [Int: Any]; let w = v?.values.first; weight = (w as? CGFloat) ?? (w as? Int).map { CGFloat($0) } ?? 400 }
    init(_ s: CGFloat, _ w: CGFloat) { pointSize = s; weight = w; familyName = "System" }
    public static func systemFont(ofSize s: CGFloat, weight: Weight = .regular) -> UIFont { UIFont(s, weight == .bold ? 700 : weight == .regular ? 400 : 600) } }
public extension Font { init(_ f: CTFont) { self.init(pixel: f.pointSize, f.weight) } }

/* pictures from bytes */
public typealias CFData = Data
public final class CGColorSpace: @unchecked Sendable {}
public func CGColorSpaceCreateDeviceRGB() -> CGColorSpace { CGColorSpace() }
public struct CGDataProvider { let d: Data; public init?(data: CFData) { d = data } }
public struct CGBitmapInfo: OptionSet { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue } }
public enum CGImageAlphaInfo: UInt32 { case none = 0, premultipliedLast = 1, last = 3, noneSkipLast = 5 }
public enum CGColorRenderingIntent { case defaultIntent }
public extension CGImage { convenience init?(width: Int, height: Int, bitsPerComponent: Int, bitsPerPixel: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: CGBitmapInfo, provider: CGDataProvider, decode: Int?, shouldInterpolate: Bool, intent: CGColorRenderingIntent) { self.init(rgba: Array(provider.d), width: width, height: height) } }

/* windows: one, the whole screen */
@MainActor @preconcurrency public class UIScene { public enum ActivationState { case foregroundActive, background }; public var activationState = ActivationState.foregroundActive }
@MainActor @preconcurrency public final class UIWindowScene: UIScene { static let one = UIWindowScene(); public var windows: [UIWindow] { [UIWindow.one] }
    public var interfaceOrientation: UIInterfaceOrientation { let s = PhoneFacts.shared.size; return s.width > s.height ? .landscapeRight : .portrait }
    public enum GeometryPreferences { case iOS(interfaceOrientations: UIInterfaceOrientationMask) }
    public func requestGeometryUpdate(_ p: GeometryPreferences, errorHandler: ((Error) -> Void)? = nil) { if case .iOS(let o) = p { turnScreen(o) } } }
@MainActor public func turnScreen(_ o: UIInterfaceOrientationMask) { SwiftUI.Host.shared.ask("turn", "\(o.rawValue)") }
public extension UIApplication { var connectedScenes: [UIScene] { [UIWindowScene.one] }; static let openNotificationSettingsURLString = "app-notifications:"; enum State { case active, inactive, background }; var supportsAlternateIcons: Bool { false }; var alternateIconName: String? { nil }; func setAlternateIconName(_ n: String?, completionHandler: ((Error?) -> Void)? = nil) { completionHandler?(nil) }; var applicationState: State { PhoneFacts.shared.away ? .background : .active } }
public struct UIEdgeInsets { public var top: CGFloat, left: CGFloat, bottom: CGFloat, right: CGFloat; public init(top: CGFloat = 0, left: CGFloat = 0, bottom: CGFloat = 0, right: CGFloat = 0) { self.top = top; self.left = left; self.bottom = bottom; self.right = right } }
public extension UIWindow { var isKeyWindow: Bool { true }; var safeAreaInsets: UIEdgeInsets { PhoneFacts.shared.insets }; var rootViewController: UIViewController? { nil } }
public extension UIViewController { func setNeedsUpdateOfSupportedInterfaceOrientations() {}; var presentedViewController: UIViewController? { nil } }
@MainActor public struct NSLayoutConstraint { public static func activate(_ c: [NSLayoutConstraint]) {} }
@MainActor public struct EdgeAnchor { public func constraint(equalTo: EdgeAnchor, constant: CGFloat = 0) -> NSLayoutConstraint { NSLayoutConstraint() } }
public extension UIView { var leadingAnchor: EdgeAnchor { EdgeAnchor() }; var trailingAnchor: EdgeAnchor { EdgeAnchor() }; var topAnchor: EdgeAnchor { EdgeAnchor() }; var bottomAnchor: EdgeAnchor { EdgeAnchor() }; var translatesAutoresizingMaskIntoConstraints: Bool { get { true } set { if !newValue { autoresizingMask = [.flexibleWidth, .flexibleHeight] } } } }
public extension UIColor { static let black = UIColor(.black), white = UIColor(.white), clear = UIColor(.clear) }

/* SHA-256 */
public enum SHA256 {
    private static let k: [UInt32] = { var r: [UInt32] = [], n = 2; while r.count < 64 { if !(2..<n).contains(where: { $0 * $0 <= n && n % $0 == 0 }) { let c = cbrt(Double(n)); r.append(UInt32(truncatingIfNeeded: exact(n, c))) }; n += 1 }; return r }()
    /// (the first 32 bits after the point of a prime's cube root, worked out in whole numbers so they're exact)
    private static func exact(_ n: Int, _ c: Double) -> UInt64 { let w = UInt64(c); var lo = UInt64(0), hi = UInt64(1) << 32; while hi - lo > 1 { let m = (lo + hi) / 2; if cube((w << 32) | m, UInt64(n)) { lo = m } else { hi = m } }; return lo }
    private static func cube(_ x: UInt64, _ n: UInt64) -> Bool { let (h1, l1) = x.multipliedFullWidth(by: x); let (a1, a0) = l1.multipliedFullWidth(by: x); let (b1, b0) = h1.multipliedFullWidth(by: x); let (s, o) = a1.addingReportingOverflow(b0); let top = b1 + (o ? 1 : 0); let lim = n << 32; return top == 0 && (s < lim || (s == lim && a0 == 0)) }
    public static func hash(data: Data) -> [UInt8] {
        var h: [UInt32] = [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19]
        var m = [UInt8](data); let bits = UInt64(m.count) * 8; m.append(0x80); while m.count % 64 != 56 { m.append(0) }; for i in (0..<8).reversed() { m.append(UInt8(truncatingIfNeeded: bits >> (UInt64(i) * 8))) }
        func rr(_ x: UInt32, _ n: UInt32) -> UInt32 { x >> n | x << (32 - n) }
        for o in stride(from: 0, to: m.count, by: 64) {
            var w = [UInt32](repeating: 0, count: 64); for i in 0..<16 { w[i] = UInt32(m[o + i * 4]) << 24 | UInt32(m[o + i * 4 + 1]) << 16 | UInt32(m[o + i * 4 + 2]) << 8 | UInt32(m[o + i * 4 + 3]) }
            for i in 16..<64 { let a = rr(w[i - 15], 7) ^ rr(w[i - 15], 18) ^ w[i - 15] >> 3, b = rr(w[i - 2], 17) ^ rr(w[i - 2], 19) ^ w[i - 2] >> 10; w[i] = w[i - 16] &+ a &+ w[i - 7] &+ b }
            var v = h
            for i in 0..<64 { let s1 = rr(v[4], 6) ^ rr(v[4], 11) ^ rr(v[4], 25), ch = (v[4] & v[5]) ^ (~v[4] & v[6]); let t1 = v[7] &+ s1 &+ ch &+ k[i] &+ w[i]; let s0 = rr(v[0], 2) ^ rr(v[0], 13) ^ rr(v[0], 22), mj = (v[0] & v[1]) ^ (v[0] & v[2]) ^ (v[1] & v[2]); v = [t1 &+ s0 &+ mj, v[0], v[1], v[2], v[3] &+ t1, v[4], v[5], v[6]] }
            for i in 0..<8 { h[i] = h[i] &+ v[i] }
        }
        return h.flatMap { x in [UInt8(x >> 24), UInt8(x >> 16 & 255), UInt8(x >> 8 & 255), UInt8(x & 255)] }
    }
}

/* ---------- the store: nothing's for sale on Android yet (Google Play's billing comes with the Play listing) ---------- */

public enum StoreKit {
    public struct Transaction: Sendable { public var productID = "", revocationDate: Date?, expirationDate: Date?; public func finish() async {}; public static var updates: AsyncStream<VerificationResult<Transaction>> { AsyncStream { $0.finish() } }; public static var currentEntitlements: AsyncStream<VerificationResult<Transaction>> { AsyncStream { $0.finish() } } }
}
public enum VerificationResult<T: Sendable>: Sendable { case verified(T), unverified(T, Never); public var jwsRepresentation: String { "" } }
public struct Product: Identifiable, Sendable {
    public struct SubscriptionPeriod: Sendable { public enum Unit: Sendable { case day, week, month, year }; public let unit: Unit, value: Int }
    public struct Offer: Sendable { public enum PaymentMode: Sendable { case freeTrial, payAsYouGo }; public let paymentMode: PaymentMode, period: SubscriptionPeriod }
    public struct Subscription: Sendable { public var isEligibleForIntroOffer: Bool { get async { false } }; public let introductoryOffer: Offer? }
    public let id: String, displayPrice: String, price: Decimal, subscription: Subscription?
    public struct Format: Sendable { public func callAsFunction(_ d: Decimal) -> String { "\(d)" } }
    public var priceFormatStyle: Decimal.FormatStyle.Currency { .currency(code: "USD") }
    public static func products(for: [String]) async throws -> [Product] { [] }
    public enum PurchaseOption: Hashable, Sendable { case appAccountToken(UUID) }
    public enum PurchaseResult: Sendable { case success(VerificationResult<StoreKit.Transaction>), pending, userCancelled }
    public func purchase(options: Set<PurchaseOption> = []) async throws -> PurchaseResult { .userCancelled }
}
public enum AppStore { public static func sync() async throws {} }
public extension View { func manageSubscriptionsSheet(isPresented p: Binding<Bool>) -> some View { onChange(of: p.wrappedValue) { _, on in if on { p.wrappedValue = false; SwiftUI.Host.shared.ask("open", "https://play.google.com/store/account/subscriptions") } } } }

/* ---------- signing in with Apple (its web page, through Firebase) ---------- */

public final class ASAuthorizationAppleIDRequest {}
public final class ASAuthorization {}
public struct ASAuthorizationError: Error { public enum Code: Int { case canceled = 1001 } }
public struct SignInWithAppleButton: View { public enum Label { case `continue`, signIn, signUp }; public enum Style { case black, white }; let ask: (ASAuthorizationAppleIDRequest) -> Void, done: (Result<ASAuthorization, Error>) -> Void
    public init(_ l: Label, onRequest: @escaping (ASAuthorizationAppleIDRequest) -> Void, onCompletion: @escaping (Result<ASAuthorization, Error>) -> Void) { ask = onRequest; done = onCompletion }
    public var body: some View { Button { ask(ASAuthorizationAppleIDRequest()); done(.success(ASAuthorization())) } label: { Text("Continue with Apple").font(Font(UIFont(19, 600))).foregroundStyle(Color.white).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.black) }.buttonStyle(.plain) } }
public extension View { func signInWithAppleButtonStyle(_ s: SignInWithAppleButton.Style) -> some View { self } }
public struct PasteButton: View { let f: ([String]) -> Void; public init(payloadType: String.Type, onPaste: @escaping ([String]) -> Void) { f = onPaste }; public var body: some View { Button { if let s = UIPasteboard.general.string { f([s]) } } label: { Text("Paste").font(Font(UIFont(17, 600))).foregroundStyle(Color.white).padding(.horizontal, 14).padding(.vertical, 8).background(Color(.sRGB, red: 0.75, green: 0.42, blue: 0.35, opacity: 1)) }.buttonStyle(.plain) } }

/* ---------- a view as a picture, and sharing one ---------- */

@MainActor public final class ImageRenderer<C: View> { let c: C; public var scale: CGFloat = 1, proposedSize = ProposedViewSize.unspecified, isOpaque = false; public init(content: C) { c = content }
    public var uiImage: UIImage? { guard let f = Codecs.flatten else { return nil }; let (list, size) = Root.once(c, proposedSize); return f(list, size, scale).map { UIImage(cgImage: $0, scale: scale) } }
    public var cgImage: CGImage? { uiImage?.cgImage } }
public struct SharePreview { public init(_ t: String, image: Image? = nil) {} }
public extension ShareLink where L == Text { init(item: Image, preview: SharePreview) { self.init(item: item, preview: preview) { Text("Share") } } }
public extension ShareLink { init(item: String, preview: SharePreview, @ViewBuilder label: () -> L) { self.init(item: item, label: label) }; init(item: Image, preview: SharePreview, @ViewBuilder label: () -> L) { self.init(picture: item, label: label()) } }
@MainActor public final class WidgetCenter { public static let shared = WidgetCenter(); public func reloadAllTimelines() {}; public func reloadTimelines(ofKind: String) {} }
public extension UIImage { @MainActor convenience init?(named n: String) { guard let g = SwiftUI.Host.shared.phone?.picture(n) else { return nil }; self.init(cgImage: g) } }
