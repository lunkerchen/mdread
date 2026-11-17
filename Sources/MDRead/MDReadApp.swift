import SwiftUI
import AppKit

@main
struct MDReadApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var settings = AppSettings()

    init() {
        LaunchOptions.parse(CommandLine.arguments)
        if let url = LaunchOptions.fileToOpen {
            PendingFile.park(url)
        }
    }

    var body: some Scene {
        // A single `Window` (not a WindowGroup) always materialises on launch,
        // which a WindowGroup does not reliably do when the app is started from
        // a terminal or handed a file before its first scene exists.
        Window("MDRead", id: "main") {
            ContentView()
                .environment(settings)
                .frame(minWidth: 720, minHeight: 480)
        }
        .defaultSize(width: 1080, height: 760)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open…") {
                    NotificationCenter.default.post(name: .mdreadRequestOpen, object: nil)
                }
                .keyboardShortcut("o", modifiers: .command)
            }

            CommandGroup(after: .saveItem) {
                Button("Export as PDF…") {
                    NotificationCenter.default.post(name: .mdreadRequestExport, object: nil)
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])

                Button("Reload Document") {
                    NotificationCenter.default.post(name: .mdreadRequestReload, object: nil)
                }
                .keyboardShortcut("r", modifiers: .command)

                Button("Find in Document…") {
                    NotificationCenter.default.post(name: .mdreadRequestFind, object: nil)
                }
                .keyboardShortcut("f", modifiers: .command)
            }

            CommandMenu("View") {
                Button("Zoom In") { settings.zoomIn() }
                    .keyboardShortcut("+", modifiers: .command)
                Button("Zoom Out") { settings.zoomOut() }
                    .keyboardShortcut("-", modifiers: .command)
                Button("Actual Size") { settings.resetZoom() }
                    .keyboardShortcut("0", modifiers: .command)
                Divider()
                Button("Toggle Outline") { settings.showsSidebar.toggle() }
                    .keyboardShortcut("s", modifiers: [.command, .option])
                Divider()
                ForEach(ThemeMode.allCases) { mode in
                    Button(mode.label) { settings.theme = mode }
                }
            }
        }

        Settings {
            SettingsView()
                .environment(settings)
        }
    }
}

// MARK: - App delegate

final class AppDelegate: NSObject, NSApplicationDelegate {

    private var fallbackWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Log.write("applicationDidFinishLaunching; windows=\(NSApp.windows.count)")

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            guard NSApp.windows.filter({ $0.isVisible }).isEmpty else { return }
            Log.write("no visible window; opening a fallback one")
            self.openFallbackWindow()
        }
    }

    private func openFallbackWindow() {
        guard fallbackWindow == nil else {
            fallbackWindow?.makeKeyAndOrderFront(nil)
            return
        }
        let settings = AppSettings()
        let hosting = NSHostingView(rootView: ContentView().environment(settings))
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 1080, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "MDRead"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = false
        window.contentView = hosting
        window.center()
        window.makeKeyAndOrderFront(nil)
        fallbackWindow = window
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }

        if url.scheme == "mdread" {
            // mdread:///absolute/path.md  or  mdread://open?path=…
            if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
               let path = components.queryItems?.first(where: { $0.name == "path" })?.value
                ?? (url.path.isEmpty ? nil : url.path) {
                let fileURL = URL(fileURLWithPath: path)
                PendingFile.park(fileURL)
                NotificationCenter.default.post(name: .mdreadOpenFile, object: fileURL)
            }
            return
        }

        PendingFile.park(url)
        NotificationCenter.default.post(name: .mdreadOpenFile, object: url)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// Keep a window alive when a file arrives before the first scene exists.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        true
    }
}

// MARK: - Notifications

extension Notification.Name {
    static let mdreadRequestOpen = Notification.Name("mdread.requestOpen")
    static let mdreadRequestExport = Notification.Name("mdread.requestExport")
    static let mdreadRequestReload = Notification.Name("mdread.requestReload")
    static let mdreadRequestFind = Notification.Name("mdread.requestFind")
}
