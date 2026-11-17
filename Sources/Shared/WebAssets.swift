import Foundation

/// Locates bundled web assets. Works both from the built app bundle and from a
/// development build directory, so `swift run` and an archived .app behave the
/// same.
enum WebAssets {

    static let scheme = "mdread-res"

    /// Root that contains `web/` and `vendor/`.
    static var root: URL {
        if let url = Bundle.main.resourceURL?.appendingPathComponent("Resources"),
           FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        if let url = Bundle.main.resourceURL,
           FileManager.default.fileExists(atPath: url.appendingPathComponent("web").path) {
            return url
        }
        // Source-tree fallback: <repo>/Resources next to the executable.
        var probe = Bundle.main.bundleURL
        for _ in 0..<6 {
            let candidate = probe.appendingPathComponent("Resources")
            if FileManager.default.fileExists(atPath: candidate.appendingPathComponent("web").path) {
                return candidate
            }
            probe.deleteLastPathComponent()
        }
        return Bundle.main.resourceURL ?? URL(fileURLWithPath: "/")
    }

    static func file(_ relative: String) -> URL {
        root.appendingPathComponent(relative)
    }

    static func exists(_ relative: String) -> Bool {
        FileManager.default.fileExists(atPath: file(relative).path)
    }
}
