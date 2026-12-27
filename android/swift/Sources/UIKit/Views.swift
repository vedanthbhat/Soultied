import Foundation

/* ---------- UIKit's plain views, for the few things the app does with them ---------- */

@MainActor @preconcurrency open class UIResponder { public init() {} }
public final class UITouch: Hashable { let id: Int; var at = CGPoint.zero; init(_ i: Int) { id = i }; @MainActor public func location(in v: UIView?) -> CGPoint { at }; public static func == (a: UITouch, b: UITouch) -> Bool { a === b }; public func hash(into h: inout Hasher) { h.combine(id) } }
public final class UIEvent {}
@MainActor @preconcurrency open class UIView: UIResponder {
    public var frame: CGRect; public var bounds: CGRect { CGRect(origin: .zero, size: frame.size) }
    public var backgroundColor: UIColor?; public var isMultipleTouchEnabled = false, isOpaque = true, isUserInteractionEnabled = true, isHidden = false, clipsToBounds = false, alpha: CGFloat = 1
    public internal(set) var subviews: [UIView] = []; public internal(set) weak var superview: UIView?
    public internal(set) var window: UIWindow?
    public struct AutoresizingMask: OptionSet { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let flexibleWidth = AutoresizingMask(rawValue: 1), flexibleHeight = AutoresizingMask(rawValue: 2) }
    public var autoresizingMask: AutoresizingMask = []
    public init(frame: CGRect) { self.frame = frame }
    public override init() { frame = .zero }
    open func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) {}
    open func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) {}
    open func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) {}
    open func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) {}
    open func willMove(toWindow w: UIWindow?) {}
    open func didMoveToWindow() {}
    open func layoutSubviews() {}
    public func setNeedsLayout() {}
    public func addSubview(_ v: UIView) { v.removeFromSuperview(); subviews.append(v); v.superview = self; SwiftUI.Host.shared.phone?.wake() }
    public func removeFromSuperview() { superview?.subviews.removeAll { $0 === self }; superview = nil }
    public func resignFirstResponder() -> Bool { SwiftUI.Host.shared.ask("keyboard", "0"); return true }
}
@MainActor @preconcurrency public final class UIWindow: UIView { static let one = UIWindow() }
@MainActor @preconcurrency open class UIViewController: UIResponder { public let view: UIView! = UIView(); public func dismiss(animated: Bool, completion: (() -> Void)? = nil) {} }

@MainActor public struct UIViewRepresentableContext<R: UIViewRepresentable> { public let coordinator: R.Coordinator; public var environment = EnvironmentValues(); public var transaction = SwiftUI.Transaction() }
@MainActor @preconcurrency public protocol UIViewRepresentable: View, PhoneView where Body == Never {
    associatedtype UIViewType: UIView
    associatedtype Coordinator = Void
    typealias Context = UIViewRepresentableContext<Self>
    func makeUIView(context: Context) -> UIViewType
    func updateUIView(_ v: UIViewType, context: Context)
    func makeCoordinator() -> Coordinator
    static func dismantleUIView(_ v: UIViewType, coordinator: Coordinator)
}
public extension UIViewRepresentable {
    static func dismantleUIView(_ v: UIViewType, coordinator: Coordinator) {}
    func _hold() -> any PhoneViewHolder { Holding<Self>(self) }
}
public extension UIViewRepresentable where Coordinator == Void { func makeCoordinator() {} }
@MainActor final class Holding<R: UIViewRepresentable>: PhoneViewHolder {
    let c: R.Coordinator, v: R.UIViewType; private var touches: [Int: UITouch] = [:]
    init(_ r: R) { c = r.makeCoordinator(); let x = UIViewRepresentableContext<R>(coordinator: c); v = r.makeUIView(context: x); v.willMove(toWindow: UIWindow.one); v.window = UIWindow.one; v.didMoveToWindow(); r.updateUIView(v, context: x) }
    func update(_ r: any View, _ e: EnvironmentValues) { if let r = r as? R { var x = UIViewRepresentableContext<R>(coordinator: c); x.environment = e; r.updateUIView(v, context: x) } }
    func gone() { v.willMove(toWindow: nil); v.window = nil; R.dismantleUIView(v, coordinator: c) }
    func sized(_ s: CGSize) { if v.frame.size != s { v.frame.size = s; for k in v.subviews where k.autoresizingMask.contains(.flexibleWidth) || k is WKWebView { k.frame = v.bounds }; v.layoutSubviews() } }
    /// (a web page, or something that only feels touches)
    var page: (any PhonePage)? { func find(_ x: UIView) -> WKWebView? { x as? WKWebView ?? x.subviews.lazy.compactMap(find).first }; return find(v) }
    var feels: Bool { page == nil && v.isUserInteractionEnabled }
    func touch(_ down: [Int: CGPoint]) {
        var new: Set<UITouch> = [], moved: Set<UITouch> = [], up: Set<UITouch> = []
        for (i, p) in down { if let t = touches[i] { if t.at != p { t.at = p; moved.insert(t) } } else { let t = UITouch(i); t.at = p; touches[i] = t; new.insert(t) } }
        for (i, t) in touches where down[i] == nil { up.insert(t); touches[i] = nil }
        if !new.isEmpty { v.touchesBegan(new, with: nil) }; if !moved.isEmpty { v.touchesMoved(moved, with: nil) }; if !up.isEmpty { v.touchesEnded(up, with: nil) }
    }
}
/// the camera (Android's own opens; the photo comes back)
@MainActor @preconcurrency public final class UIImagePickerController: UIViewController { public enum SourceType { case camera, photoLibrary }; public struct InfoKey: Hashable { let n: Int; public static let originalImage = InfoKey(n: 0) }; public var sourceType = SourceType.camera; public weak var delegate: (any UIImagePickerControllerDelegate & UINavigationControllerDelegate)?; public static func isSourceTypeAvailable(_ s: SourceType) -> Bool { true } }
@MainActor @preconcurrency public protocol UINavigationControllerDelegate: AnyObject {}
@MainActor @preconcurrency public protocol UIImagePickerControllerDelegate: AnyObject { func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]); func imagePickerControllerDidCancel(_ p: UIImagePickerController) }
@MainActor public struct UIViewControllerRepresentableContext<R: UIViewControllerRepresentable> { public let coordinator: R.Coordinator }
@MainActor @preconcurrency public protocol UIViewControllerRepresentable: View { associatedtype UIViewControllerType: UIViewController; associatedtype Coordinator = Void; typealias Context = UIViewControllerRepresentableContext<Self>; func makeUIViewController(context: Context) -> UIViewControllerType; func updateUIViewController(_ v: UIViewControllerType, context: Context); func makeCoordinator() -> Coordinator }
public extension UIViewControllerRepresentable { var body: some View { _Presenter(r: self) } }
struct _Presenter<R: UIViewControllerRepresentable>: View { let r: R; @State private var kept: (R.Coordinator, R.UIViewControllerType)?
    var body: some View { Color.black.onAppear { let c = r.makeCoordinator(), v = r.makeUIViewController(context: .init(coordinator: c)); kept = (c, v); if let p = v as? UIImagePickerController { Remote.call("camera", [:]) { d in if let b = d["data"] as? String, let x = Data(base64Encoded: b), let i = UIImage(data: x) { p.delegate?.imagePickerController(p, didFinishPickingMediaWithInfo: [.originalImage: i]) } else { p.delegate?.imagePickerControllerDidCancel(p) } } } } } }

/* ---------- asking the phone for something, and hearing back ---------- */

@MainActor public enum Remote {
    static var waiting: [Int: ([String: Any]) -> Void] = [:], next = 1, ears: [String: ([String: Any]) -> Void] = [:]
    public static func call(_ what: String, _ with: [String: Any], _ done: (([String: Any]) -> Void)? = nil) {
        let id = next; next += 1; if let done { waiting[id] = done }
        var d = with; d["_id"] = id
        if let j = try? JSONSerialization.data(withJSONObject: d), let s = String(data: j, encoding: .utf8) { SwiftUI.Host.shared.ask("call:" + what, s) } else { waiting[id] = nil; done?(["error": "couldn't ask"]) }
    }
    public static func ask(_ what: String, _ with: [String: Any]) async -> [String: Any] { await withCheckedContinuation { c in call(what, with) { d in nonisolated(unsafe) let d = d; c.resume(returning: d) } } }
    /// things the phone says by itself
    public static func hear(_ what: String, _ f: (([String: Any]) -> Void)?) { ears[what] = f }
    /// (from the phone)
    public static func answer(_ id: Int, _ json: String) { let d = read(json); waiting.removeValue(forKey: id)?(d) }
    public static func say(_ what: String, _ json: String) { ears[what]?(read(json)) }
    static func read(_ s: String) -> [String: Any] { (s.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]) ?? [:] }
}

/* ---------- web pages ---------- */

@MainActor @preconcurrency public final class WKWebView: UIView, PhonePage {
    static var all: [Int: Weak] = [:]; final class Weak { weak var w: WKWebView?; init(_ w: WKWebView) { self.w = w } }; static var next = 1
    public let pageId: Int, configuration: WKWebViewConfiguration
    public weak var navigationDelegate: (any WKNavigationDelegate)?, uiDelegate: (any WKUIDelegate)?
    public var customUserAgent: String? { didSet { tell("agent", ["agent": customUserAgent ?? ""]) } }
    public private(set) var url: URL?, title: String?, isLoading = false, canGoBack = false, canGoForward = false, estimatedProgress = 0.0
    public var allowsBackForwardNavigationGestures = false, allowsLinkPreview = false, isInspectable = false
    public let scrollView = UIScrollView()
    var watchers: [ObjectIdentifier: (AnyKeyPath, () -> Void)] = [:]
    public init(frame: CGRect, configuration c: WKWebViewConfiguration) {
        pageId = WKWebView.next; WKWebView.next += 1; configuration = c; super.init(frame: frame); WKWebView.all[pageId] = Weak(self)
        tell("make", ["scripts": c.userContentController.scripts.map { ["src": $0.source, "end": $0.injectionTime == .atDocumentEnd, "main": $0.isForMainFrameOnly] as [String: Any] }, "handlers": c.userContentController.names, "agent": c.applicationNameForUserAgent ?? "", "inline": c.allowsInlineMediaPlayback, "auto": c.mediaTypesRequiringUserActionForPlayback.isEmpty])
        c.userContentController.page = self
    }
    deinit { let i = pageId; DispatchQueue.main.async { MainActor.assumeIsolated { WKWebView.all[i] = nil; Remote.call("web", ["page": i, "do": "drop"]) } } }
    private func tell(_ what: String, _ d: [String: Any], _ done: (([String: Any]) -> Void)? = nil) { var x = d; x["page"] = pageId; x["do"] = what; Remote.call("web", x, done) }
    @discardableResult public func load(_ r: URLRequest) -> WKNavigation? { url = r.url; tell("load", ["url": r.url?.absoluteString ?? "", "headers": r.allHTTPHeaderFields ?? [:]]); return WKNavigation() }
    @discardableResult public func loadHTMLString(_ s: String, baseURL: URL?) -> WKNavigation? { tell("html", ["html": s, "base": baseURL?.absoluteString ?? ""]); return WKNavigation() }
    public func reload() { tell("reload", [:]) }; public func goBack() { tell("back", [:]) }; public func goForward() { tell("forward", [:]) }; public func stopLoading() { tell("stop", [:]) }
    public func evaluateJavaScript(_ s: String, completionHandler f: ((Any?, Error?) -> Void)? = nil) { tell("js", ["js": s], f.map { f in { d in f(d["value"], nil) } }) }
    public func evaluateJavaScript(_ s: String, in f: WKFrameInfo?, in w: WKContentWorld, completionHandler h: ((Result<Any, Error>) -> Void)? = nil) { tell("js", ["js": s], h.map { h in { d in h(.success(d["value"] ?? NSNull())) } }) }
    public func pauseAllMediaPlayback(completionHandler: (() -> Void)? = nil) { evaluateJavaScript("document.querySelectorAll('video,audio').forEach(v => v.pause())"); completionHandler?() }
    public func observe<V>(_ k: KeyPath<WKWebView, V>, options: NSKeyValueObservingOptions = [], changeHandler f: @escaping (WKWebView, NSKeyValueObservedChange<V>) -> Void) -> NSKeyValueObservation { let o = NSKeyValueObservation(); let id = ObjectIdentifier(o); watchers[id] = (k, { [weak self] in if let self { f(self, NSKeyValueObservedChange(newValue: self[keyPath: k])) } }); o.stop = { [weak self] in self?.watchers[id] = nil }; if options.contains(.initial) { f(self, NSKeyValueObservedChange(newValue: self[keyPath: k])) }; return o }
    private func changed() { for (_, w) in watchers { w.1() } }
    public static func heard(_ d: [String: Any]) {
        guard let i = d["page"] as? Int, let w = all[i]?.w else { return }
        switch d["what"] as? String {
        case "message": if let n = d["name"] as? String { w.configuration.userContentController.told(n, d["body"] ?? NSNull(), d["origin"] as? String ?? "") }
        case "state": w.url = (d["url"] as? String).flatMap { URL(string: $0) } ?? w.url; w.title = d["title"] as? String; w.isLoading = d["loading"] as? Bool ?? false; w.canGoBack = d["back"] as? Bool ?? false; w.estimatedProgress = d["progress"] as? Double ?? 1; w.changed()
        case "commit": w.navigationDelegate?.webView(w, didCommit: nil)
        case "finish": w.navigationDelegate?.webView(w, didFinish: nil)
        case "fail": w.navigationDelegate?.webView(w, didFailProvisionalNavigation: nil, withError: NSError(domain: "web", code: d["code"] as? Int ?? 0, userInfo: [NSLocalizedDescriptionKey: d["text"] as? String ?? "It didn't load"]))
        case "decide": guard let u = (d["url"] as? String).flatMap({ URL(string: $0) }), let k = d["id"] as? Int else { return }
            let a = WKNavigationAction(request: URLRequest(url: u), targetFrame: d["new"] as? Bool == true ? nil : WKFrameInfo(isMainFrame: true, request: URLRequest(url: u)))
            if let n = w.navigationDelegate { n.webView(w, decidePolicyFor: a) { p in Remote.call("web", ["page": i, "do": "decided", "id": k, "yes": p == .allow, "url": u.absoluteString]) } }
        default: break
        }
    }
}
public final class NSKeyValueObservation { var stop: (() -> Void)?; public func invalidate() { stop?(); stop = nil }; deinit { let s = stop; if s != nil { DispatchQueue.main.async { s?() } } } }
public struct NSKeyValueObservedChange<V> { public let newValue: V? }
public struct NSKeyValueObservingOptions: OptionSet { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let new = NSKeyValueObservingOptions(rawValue: 1), old = NSKeyValueObservingOptions(rawValue: 2), initial = NSKeyValueObservingOptions(rawValue: 4) }
@MainActor @preconcurrency public final class UIScrollView: UIView { public var isScrollEnabled = true, bounces = true, contentInsetAdjustmentBehavior = ContentInsetAdjustmentBehavior.automatic; public enum ContentInsetAdjustmentBehavior { case automatic, never, always }; public var showsVerticalScrollIndicator = true, contentOffset = CGPoint.zero }
public final class WKNavigation {}
public struct WKFrameInfo { public let isMainFrame: Bool; public let request: URLRequest }
public struct WKNavigationAction { public let request: URLRequest; public let targetFrame: WKFrameInfo?; public enum Kind { case linkActivated, other }; public var navigationType: Kind { .linkActivated } }
public enum WKNavigationActionPolicy { case allow, cancel }
public final class WKWindowFeatures {}
@MainActor public final class WKContentWorld { public static let page = WKContentWorld(), defaultClient = WKContentWorld(); public static func world(name: String) -> WKContentWorld { WKContentWorld() } }
@MainActor public final class WKUserScript { public enum When { case atDocumentStart, atDocumentEnd }; let source: String, injectionTime: When, isForMainFrameOnly: Bool; public init(source: String, injectionTime: When, forMainFrameOnly: Bool, in: WKContentWorld = .page) { self.source = source; self.injectionTime = injectionTime; isForMainFrameOnly = forMainFrameOnly } }
public struct WKSecurityOrigin { public let host: String }
public struct WKScriptMessage { public let name: String; public let body: Any; public let frameInfo: Frame; public struct Frame { public let securityOrigin: WKSecurityOrigin; public let isMainFrame: Bool } }
@MainActor @preconcurrency public protocol WKScriptMessageHandler: AnyObject { func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) }
@MainActor @preconcurrency public final class WKUserContentController { public init() {}; var scripts: [WKUserScript] = [], handlers: [String: any WKScriptMessageHandler] = [:]; weak var page: WKWebView?; var names: [String] { Array(handlers.keys) }
    public func addUserScript(_ s: WKUserScript) { scripts.append(s) }; public func add(_ h: any WKScriptMessageHandler, name: String) { handlers[name] = h }; public func add(_ h: any WKScriptMessageHandler, contentWorld: WKContentWorld, name: String) { handlers[name] = h }; public func removeAllScriptMessageHandlers() { handlers = [:] }; public func removeScriptMessageHandler(forName n: String) { handlers[n] = nil }; public func removeScriptMessageHandler(forName n: String, contentWorld: WKContentWorld) { handlers[n] = nil }; public func removeAllUserScripts() { scripts = [] }
    func told(_ n: String, _ b: Any, _ host: String) { handlers[n]?.userContentController(self, didReceive: WKScriptMessage(name: n, body: b, frameInfo: .init(securityOrigin: WKSecurityOrigin(host: host), isMainFrame: true))) } }
public struct WKAudiovisualMediaTypes: OptionSet { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let audio = WKAudiovisualMediaTypes(rawValue: 1), video = WKAudiovisualMediaTypes(rawValue: 2), all: WKAudiovisualMediaTypes = [.audio, .video] }
@MainActor public final class WKWebsiteDataStore { static let one = WKWebsiteDataStore(); public static func `default`() -> WKWebsiteDataStore { one }; public static func nonPersistent() -> WKWebsiteDataStore { WKWebsiteDataStore() } }
@MainActor public final class WKPreferences { public var isElementFullscreenEnabled = false, javaScriptCanOpenWindowsAutomatically = false }
@MainActor public final class WKWebpagePreferences { public enum Mode { case mobile, desktop, recommended }; public var preferredContentMode = Mode.recommended, allowsContentJavaScript = true }
@MainActor @preconcurrency public final class WKWebViewConfiguration { public init() {}; public var userContentController = WKUserContentController(), allowsInlineMediaPlayback = false, mediaTypesRequiringUserActionForPlayback: WKAudiovisualMediaTypes = .all, applicationNameForUserAgent: String?, websiteDataStore = WKWebsiteDataStore.one, preferences = WKPreferences(), defaultWebpagePreferences: WKWebpagePreferences! = WKWebpagePreferences(), allowsPictureInPictureMediaPlayback = true, allowsAirPlayForMediaPlayback = true }
@MainActor @preconcurrency public protocol WKNavigationDelegate: AnyObject { func webView(_ w: WKWebView, didCommit n: WKNavigation!); func webView(_ w: WKWebView, didFinish n: WKNavigation!); func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error); func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error); func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) }
public extension WKNavigationDelegate { func webView(_ w: WKWebView, didCommit n: WKNavigation!) {}; func webView(_ w: WKWebView, didFinish n: WKNavigation!) {}; func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) {}; func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) {}; func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) { decisionHandler(.allow) } }
@MainActor @preconcurrency public protocol WKUIDelegate: AnyObject { func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? }
