import Foundation

/// Launch-time hand-off slot.
///
/// AppKit can deliver a file before SwiftUI builds its first window, so the URL
/// is parked here as plain storage and drained by the view when it appears.
enum PendingFile {
    private(set) static var pendingURL: URL?

    static func park(_ url: URL) {
        Log.write("park enter")
        pendingURL = url
        Log.write("park exit")
    }

    static func drain() -> URL? {
        defer { pendingURL = nil }
        return pendingURL
    }
}
