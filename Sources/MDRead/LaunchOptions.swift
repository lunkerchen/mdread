import Foundation

/// Command-line options, parsed before SwiftUI builds its scenes.
///
/// A bare path argument is deliberately not accepted: AppKit treats a stray
/// path as an open-document request, and with no `NSDocument` behind it the app
/// quits before a window appears. `--open <path>` keeps the file out of that
/// path entirely.
enum LaunchOptions {

    private(set) static var fileToOpen: URL?
    private(set) static var snapshotPath: String?
    private(set) static var snapshotDelay: Double = 2.4
    private(set) static var dumpHTMLPath: String?
    private(set) static var snapshotScroll: Double = 0
    private(set) static var snapshotWindow = false
    private(set) static var settingsSnapshotPath: String?
    private(set) static var settingsTab = 0
    private(set) static var exportPDFPath: String?

    static func parse(_ arguments: [String]) {
        var index = 1
        while index < arguments.count {
            let argument = arguments[index]

            switch argument {
            case "--open", "-o":
                if index + 1 < arguments.count {
                    let path = arguments[index + 1]
                    if FileManager.default.fileExists(atPath: path) {
                        fileToOpen = URL(fileURLWithPath: path)
                    } else {
                        Log.write("open path missing: \(path)")
                    }
                    index += 2
                    continue
                }

            case "--snapshot":
                if index + 1 < arguments.count {
                    snapshotPath = arguments[index + 1]
                    index += 2
                    continue
                }

            case "--snapshot-settings":
                if index + 2 < arguments.count, let tab = Int(arguments[index + 2]) {
                    settingsSnapshotPath = arguments[index + 1]
                    settingsTab = tab
                    index += 3
                    continue
                }

            case "--export-pdf":
                if index + 1 < arguments.count {
                    exportPDFPath = arguments[index + 1]
                    index += 2
                    continue
                }

            case "--snapshot-window":
                snapshotWindow = true
                index += 1
                continue

            case "--snapshot-scroll":
                if index + 1 < arguments.count, let value = Double(arguments[index + 1]) {
                    snapshotScroll = value
                    index += 2
                    continue
                }

            case "--dump-html":
                if index + 1 < arguments.count {
                    dumpHTMLPath = arguments[index + 1]
                    index += 2
                    continue
                }

            case "--snapshot-delay":
                if index + 1 < arguments.count, let value = Double(arguments[index + 1]) {
                    snapshotDelay = max(0.2, value)
                    index += 2
                    continue
                }

            default:
                break
            }

            index += 1
        }

        Log.write("options: file=\(fileToOpen?.lastPathComponent ?? "none") snapshot=\(snapshotPath ?? "none")")
    }
}
