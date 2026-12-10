import SwiftUI
import Observation

enum ThemeMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var labelKey: String {
        switch self {
        case .system: return "theme_system"
        case .light: return "theme_light"
        case .dark: return "theme_dark"
        }
    }

    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    /// For views outside the window; `nil` follows the system.
    var appearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

enum BodyFont: String, CaseIterable, Identifiable {
    case sans, serif, mono
    var id: String { rawValue }

    var labelKey: String {
        switch self {
        case .sans: return "font_sans"
        case .serif: return "font_serif"
        case .mono: return "font_mono"
        }
    }

    var css: String {
        switch self {
        case .sans:
            return "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Helvetica Neue', 'PingFang TC', 'Hiragino Sans', sans-serif"
        case .serif:
            return "'New York', 'Iowan Old Style', 'Songti TC', Georgia, serif"
        case .mono:
            return "ui-monospace, 'SF Mono', SFMono-Regular, Menlo, monospace"
        }
    }
}

enum ContentWidth: String, CaseIterable, Identifiable {
    case narrow, standard, wide, full
    var id: String { rawValue }

    var labelKey: String {
        switch self {
        case .narrow: return "width_narrow"
        case .standard: return "width_standard"
        case .wide: return "width_wide"
        case .full: return "width_full"
        }
    }

    var css: String {
        switch self {
        case .narrow: return "38rem"
        case .standard: return "46rem"
        case .wide: return "60rem"
        case .full: return "none"
        }
    }
}

@Observable
final class AppSettings {

    // MARK: Appearance

    var theme: ThemeMode { didSet { save(theme.rawValue, Keys.theme) } }

    // MARK: Reading

    var zoom: Double {
        didSet {
            let clamped = min(3.0, max(0.5, zoom))
            if clamped != zoom { zoom = clamped; return }
            save(zoom, Keys.zoom)
        }
    }
    var fontFamily: BodyFont { didSet { save(fontFamily.rawValue, Keys.font) } }
    var fontSize: Double {
        didSet {
            let clamped = min(24, max(12, fontSize))
            if clamped != fontSize { fontSize = clamped; return }
            save(fontSize, Keys.fontSize)
        }
    }
    var lineHeight: Double {
        didSet {
            let clamped = min(2.4, max(1.3, lineHeight))
            if clamped != lineHeight { lineHeight = clamped; return }
            save(lineHeight, Keys.lineHeight)
        }
    }
    var contentWidth: ContentWidth { didSet { save(contentWidth.rawValue, Keys.width) } }

    // MARK: Language

    var language: AppLanguage {
        didSet {
            save(language.rawValue, Keys.language)
            L10n.current = language
        }
    }

    /// Reading `language` here makes every caller re-render when it changes.
    func t(_ key: String, _ args: [String: String] = [:]) -> String {
        L10n.tr(key, args, language: language)
    }

    // MARK: Behaviour

    var showsSidebar: Bool { didSet { save(showsSidebar, Keys.sidebar) } }
    var showsStatusBar: Bool { didSet { save(showsStatusBar, Keys.statusBar) } }
    var liveReload: Bool { didSet { save(liveReload, Keys.liveReload) } }
    var reopenLastDocument: Bool { didSet { save(reopenLastDocument, Keys.reopen) } }

    /// Path of the last document opened; used when `reopenLastDocument` is on.
    var lastDocumentPath: String? { didSet { save(lastDocumentPath as Any, Keys.lastPath) } }

    private let defaults: UserDefaults

    private enum Keys {
        static let theme = "mdread.theme"
        static let zoom = "mdread.zoom"
        static let font = "mdread.fontFamily"
        static let fontSize = "mdread.fontSize"
        static let lineHeight = "mdread.lineHeight"
        static let width = "mdread.contentWidth"
        static let sidebar = "mdread.sidebar"
        static let statusBar = "mdread.statusBar"
        static let liveReload = "mdread.liveReload"
        static let reopen = "mdread.reopenLast"
        static let lastPath = "mdread.lastPath"
        static let language = "mdread.language"
    }

    enum Default {
        static let zoom = 1.0
        static let fontSize = 16.5
        static let lineHeight = 1.72
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        theme = ThemeMode(rawValue: defaults.string(forKey: Keys.theme) ?? "") ?? .system
        language = AppLanguage(rawValue: defaults.string(forKey: Keys.language) ?? "") ?? .system
        zoom = min(3.0, max(0.5, defaults.object(forKey: Keys.zoom) as? Double ?? Default.zoom))
        fontFamily = BodyFont(rawValue: defaults.string(forKey: Keys.font) ?? "") ?? .sans
        fontSize = min(24, max(12, defaults.object(forKey: Keys.fontSize) as? Double ?? Default.fontSize))
        lineHeight = min(2.4, max(1.3, defaults.object(forKey: Keys.lineHeight) as? Double ?? Default.lineHeight))
        contentWidth = ContentWidth(rawValue: defaults.string(forKey: Keys.width) ?? "") ?? .standard
        showsSidebar = defaults.object(forKey: Keys.sidebar) as? Bool ?? true
        showsStatusBar = defaults.object(forKey: Keys.statusBar) as? Bool ?? true
        liveReload = defaults.object(forKey: Keys.liveReload) as? Bool ?? true
        reopenLastDocument = defaults.object(forKey: Keys.reopen) as? Bool ?? false
        lastDocumentPath = defaults.string(forKey: Keys.lastPath)
        L10n.current = language
    }

    private func save(_ value: Any, _ key: String) {
        if let optional = value as? String? , optional == nil {
            defaults.removeObject(forKey: key)
        } else {
            defaults.set(value, forKey: key)
        }
    }

    // MARK: Typography → page

    /// JavaScript that applies the reading preferences as CSS custom properties.
    var typographyScript: String {
        """
        (function(s){
          s.setProperty('--font-size','\(fontSize)px');
          s.setProperty('--line','\(lineHeight)');
          s.setProperty('--measure','\(contentWidth.css)');
          s.setProperty('--font-body',"\(fontFamily.css)");
        })(document.documentElement.style);
        window.MDREAD_I18N = \(L10n.webStrings(language: language));
        """
    }

    // MARK: Commands

    static let zoomSteps: [Double] = [0.5, 0.67, 0.8, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0]

    func zoomIn() { zoom = Self.zoomSteps.first { $0 > zoom + 0.001 } ?? 3.0 }
    func zoomOut() { zoom = Self.zoomSteps.last { $0 < zoom - 0.001 } ?? 0.5 }
    func resetZoom() { zoom = Default.zoom }

    func resetReading() {
        zoom = Default.zoom
        fontFamily = .sans
        fontSize = Default.fontSize
        lineHeight = Default.lineHeight
        contentWidth = .standard
    }

    func resetAll() {
        resetReading()
        theme = .system
        language = .system
        showsSidebar = true
        showsStatusBar = true
        liveReload = true
        reopenLastDocument = false
    }
}
