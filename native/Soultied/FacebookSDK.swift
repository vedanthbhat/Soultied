import UIKit
import FacebookCore

/// Meta's SDK, so Instagram ads can be App Installs ads (the "Install now" button that opens the App Store).
/// It only says that the app was installed and opened: no Facebook login, no tracking prompt. The app never
/// asks to track (so the SDK reads tracking as off), and Meta counts the installs its ads bring through Apple's SKAdNetwork and its
/// Aggregated Event Measurement (the ids are in project.yml).
enum FacebookSDK {
    static func start(_ application: UIApplication, _ options: [UIApplication.LaunchOptionsKey: Any]?) {
        // (the screenshots and reel recordings GitHub makes don't count as installs)
        if Launch.demo || Launch.reel { return }
        ApplicationDelegate.shared.application(application, didFinishLaunchingWithOptions: options)
    }
}
