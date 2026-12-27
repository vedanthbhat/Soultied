import Foundation

/// The questions and the escape rooms (Resources/). They come in the package's own bundle, except on Android, where the
/// app puts them in a folder of its own and says where (android/swift/Android/Start.swift).
public enum CoreFiles {
    nonisolated(unsafe) public static var folder: URL?

    static func url(_ name: String, _ ext: String) -> URL? {
        if let f = folder { return f.appendingPathComponent("\(name).\(ext)") }
        return Bundle.module.url(forResource: name, withExtension: ext)
    }
}
