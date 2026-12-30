// swift-tools-version:5.9
import PackageDescription

// the glitch finder (Sources/Glitch/main.swift)
let package = Package(name: "Glitches", platforms: [.macOS(.v14)],
                      dependencies: [.package(path: "../SoultiedCore")],
                      targets: [.executableTarget(name: "Glitch", dependencies: ["SoultiedCore"])])
