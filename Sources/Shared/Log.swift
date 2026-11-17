import Foundation

/// Tiny stderr logger. SwiftUI swallows print() in a GUI app; stderr still
/// reaches the terminal when the binary is launched from one.
enum Log {
    static func write(_ message: String) {
        FileHandle.standardError.write(Data("[mdread] \(message)\n".utf8))
    }
}
