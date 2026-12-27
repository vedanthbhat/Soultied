import Foundation
import UIKit
import SoultiedCore

/// what came with the app (put in a folder of the phone's by Kotlin the first time)
public enum Files {
    nonisolated(unsafe) public static var folder = URL(fileURLWithPath: ".")
    static func came(_ n: String, _ x: String) -> URL? { let u = folder.appendingPathComponent("\(n).\(x)"); return FileManager.default.fileExists(atPath: u.path) ? u : nil }
}

/// the app itself: the iPhone's RootView on our stage
@MainActor public enum Start {
    public static func go(_ p: Phone, args: [String]) {
        Launch.args = args
        #if os(Android)
        CoreFiles.folder = Files.folder
        #endif
        Host.shared.phone = p
        keep = p
        Listening.start = { o, f in if let o = o as? any ObservableObject { hear(o, f) } }
        Remote.hear("web") { WKWebView.heard($0) }
        UIAccessibility.isReduceMotionEnabled = Host.fact("still", "") == "1"
        let app = AppModel(auth: FirebaseAuthService(), cloud: { FirestoreBackend() })
        if !Launch.demo { Push.shared.start() }
        // (the back button closes a card that's floated up, before a sheet or the app)
        Stage.shared.backs = [{ guard FloatingCard.shared.content != nil else { return false }; FloatingCard.shared.close(); return true }]
        Stage.shared.start(RootView(app: app).onOpenURL { url in if !WidgetLink.shared.handle(url) { app.handle(url: url) } })
    }
    private static var keep: Phone?
    private static func hear(_ o: any ObservableObject, _ f: @escaping () -> Void) { o.objectWillChange.add(f) }
}
