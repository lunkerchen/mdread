import SwiftUI
import Observation

enum ThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "Match System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }

    /// `nil` leaves the page to its own `prefers-color-scheme` media query.
    var cssValue: String? {
        switch self {
        case .system: return nil
        case .light: return "light"
        case .dark: return "dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

@Observable
final class AppSettings {

    var theme: ThemeMode {
        didSet { defaults.set(theme.rawValue, forKey: Keys.theme) }
    }

    var zoom: Double {
        didSet {
            zoom = min(3.0, max(0.5, zoom))
            defaults.set(zoom, forKey: Keys.zoom)
        }
    }

    var showsSidebar: Bool {
        didSet { defaults.set(showsSidebar, forKey: Keys.sidebar) }
    }

    var monospacedBody: Bool {
        didSet { defaults.set(monospacedBody, forKey: Keys.mono) }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let theme = "mdread.theme"
        static let zoom = "mdread.zoom"
        static let sidebar = "mdread.sidebar"
        static let mono = "mdread.mono"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        let storedTheme = defaults.string(forKey: Keys.theme) ?? ThemeMode.system.rawValue
        self.theme = ThemeMode(rawValue: storedTheme) ?? .system

        let storedZoom = defaults.object(forKey: Keys.zoom) as? Double ?? 1.0
        self.zoom = min(3.0, max(0.5, storedZoom))

        self.showsSidebar = defaults.object(forKey: Keys.sidebar) as? Bool ?? true
        self.monospacedBody = defaults.object(forKey: Keys.mono) as? Bool ?? false
    }

    // MARK: - Zoom commands

    static let zoomSteps: [Double] = [0.5, 0.67, 0.8, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0]

    func zoomIn() {
        zoom = Self.zoomSteps.first { $0 > zoom + 0.001 } ?? 3.0
    }

    func zoomOut() {
        zoom = Self.zoomSteps.last { $0 < zoom - 0.001 } ?? 0.5
    }

    func resetZoom() {
        zoom = 1.0
    }
}
