import Foundation
@_exported import SwiftUI

/* The little of UIKit the screens touch. */

@MainActor @preconcurrency public class UIImpactFeedbackGenerator { public enum FeedbackStyle: String { case light, medium, heavy, soft, rigid }; let s: FeedbackStyle; public init(style: FeedbackStyle = .medium) { s = style }; public func prepare() {}; public func impactOccurred(intensity i: CGFloat = 1) { Host.shared.ask("buzz", i < 0.6 ? "light" : s.rawValue) } }
@MainActor @preconcurrency public class UISelectionFeedbackGenerator { public init() {}; public func selectionChanged() { Host.shared.ask("buzz", "tick") } }
@MainActor @preconcurrency public class UINotificationFeedbackGenerator { public enum FeedbackType { case success, warning, error }; public init() {}; public func notificationOccurred(_ t: FeedbackType) { Host.shared.ask("buzz", t == .success ? "success" : "error") } }
@MainActor @preconcurrency public class UIPasteboard { public static let general = UIPasteboard(); public static var read: (() -> String?)?; public var string: String? { get { UIPasteboard.read?() } set { Host.shared.ask("copy", newValue ?? "") } }; public var hasStrings: Bool { string != nil }; public var hasURLs: Bool { string?.contains("://") ?? false } }
@MainActor public final class PhoneFacts { public static let shared = PhoneFacts(); public var size = CGSize(width: 393, height: 852), insets = UIEdgeInsets(), away = false }
@MainActor @preconcurrency public class UIScreen { public static let main = UIScreen(); public var scale: CGFloat = 3; public var bounds: CGRect { CGRect(origin: .zero, size: PhoneFacts.shared.size) } }
public enum UIAccessibility { @MainActor public static var isReduceMotionEnabled = false; @MainActor public static var isVoiceOverRunning = false; public enum Notification { case announcement, screenChanged }; @MainActor public static func post(notification: Notification, argument: Any?) { if let s = argument as? String { Host.shared.ask("say", s) } } }
/// a picture made of pixels, or one that arrived as a JPEG
public final class UIImage: @unchecked Sendable {
    public let cgImage: CGImage?; public let scale: CGFloat; let raw: Data?
    public var size: CGSize { cgImage.map { CGSize(width: CGFloat($0.width) / scale, height: CGFloat($0.height) / scale) } ?? .zero }
    public init(cgImage: CGImage, scale: CGFloat = 1, orientation: Orientation = .up) { self.cgImage = cgImage; self.scale = scale; raw = nil }
    public enum Orientation { case up }
    public init?(data: Data) { guard let g = Codecs.decode?(data) else { return nil }; cgImage = g; scale = 1; raw = data }
    public func jpegData(compressionQuality q: CGFloat) -> Data? { cgImage.flatMap { Codecs.encode?($0, Double(q), false) } }
    public func pngData() -> Data? { cgImage.flatMap { Codecs.encode?($0, 1, true) } }
}
/// (the phone reads and writes JPEG and PNG)
public enum Codecs { nonisolated(unsafe) public static var flatten: ((Pen, CGSize, CGFloat) -> CGImage?)?; nonisolated(unsafe) public static var decode: ((Data) -> CGImage?)?; nonisolated(unsafe) public static var encode: ((CGImage, Double, Bool) -> Data?)? }
public extension Image { init(uiImage u: UIImage) { if let g = u.cgImage { self.init(decorative: g, scale: u.scale) } else { self.init("") } } }
public struct UIColor { public let c: Color; public init(_ c: Color) { self.c = c }; public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { c = Color(.sRGB, red: Double(red), green: Double(green), blue: Double(blue), opacity: Double(alpha)) } }
@MainActor @preconcurrency public class UIApplication { public static let shared = UIApplication(); public var isIdleTimerDisabled = false { didSet { Host.shared.ask("awake", isIdleTimerDisabled ? "1" : "0") } }; public static let openSettingsURLString = "app-settings:"; public func open(_ u: URL, options: [String: Any] = [:], completionHandler: ((Bool) -> Void)? = nil) { Host.shared.ask("open", u.absoluteString); completionHandler?(true) }
    public static let didBecomeActiveNotification = Notification.Name("active"), willResignActiveNotification = Notification.Name("resign"), didEnterBackgroundNotification = Notification.Name("background"), willEnterForegroundNotification = Notification.Name("foreground"), willTerminateNotification = Notification.Name("terminate"), didReceiveMemoryWarningNotification = Notification.Name("memory") }
