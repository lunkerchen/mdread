import SwiftUI
import AppKit

/// Headless capture of the Settings tabs for documentation screenshots.
enum SettingsSnapshot {
    @MainActor
    static func write(settings: AppSettings, to path: String) {
        let hosting = NSHostingView(
            rootView: SettingsView().environment(settings)
                .preferredColorScheme(settings.theme.colorScheme)
        )
        hosting.frame = NSRect(x: 0, y: 0, width: 500, height: 520)
        let window = NSWindow(contentRect: hosting.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = hosting
        window.appearance = settings.theme.colorScheme == nil ? nil
            : NSAppearance(named: settings.theme.colorScheme == .dark ? .darkAqua : .aqua)
        window.setFrameOrigin(NSPoint(x: 40, y: 40))
        window.orderFront(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            guard let view = window.contentView?.superview ?? window.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { NSApp.terminate(nil); return }
            view.cacheDisplay(in: view.bounds, to: rep)
            if let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: path))
                Log.write("settings snapshot written: \(path)")
            }
            NSApp.terminate(nil)
        }
    }
}
