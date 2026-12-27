// swift-tools-version:5.9
import PackageDescription

// Soultied for Android: the iPhone app's own screens and engine, on the pieces of SwiftUI in Sources/SwiftUI.
let package = Package(
    name: "SoultiedAndroid",
    products: [.library(name: "soultied", type: .dynamic, targets: ["Phone"])],
    dependencies: [.package(path: "../../native/SoultiedCore")],
    targets: [
        .target(name: "SwiftUI"),
        .target(name: "UIKit", dependencies: ["SwiftUI"]),
        .target(name: "SoultiedApp", // (filled by prepare.sh)
                 dependencies: ["SwiftUI", "UIKit", .product(name: "SoultiedCore", package: "SoultiedCore")]),
        // between Kotlin and all that
        .target(name: "Glue"),
        .target(name: "Phone", dependencies: ["SoultiedApp", "Glue"]),
        // the app on a computer, for pictures of its screens (tools/look.py)
        .executableTarget(name: "Look", dependencies: ["SoultiedApp"]),
    ]
)
