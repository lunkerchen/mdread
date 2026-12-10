import Foundation

/// Interface languages. `system` follows the first match in the user's
/// preferred-language list and falls back to English.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case en
    case zhHant = "zh-Hant"
    case zhHans = "zh-Hans"
    case ja, ko, es, fr, de
    case ptBR = "pt-BR"
    case it, ru, tr, nl, id, vi, ar

    var id: String { rawValue }

    /// Shown in the picker in the language's own script, so it stays readable
    /// whatever the current interface language is.
    var nativeName: String? {
        switch self {
        case .system: return nil
        case .en: return "English"
        case .zhHant: return "繁體中文"
        case .zhHans: return "简体中文"
        case .ja: return "日本語"
        case .ko: return "한국어"
        case .es: return "Español"
        case .fr: return "Français"
        case .de: return "Deutsch"
        case .ptBR: return "Português (Brasil)"
        case .it: return "Italiano"
        case .ru: return "Русский"
        case .tr: return "Türkçe"
        case .nl: return "Nederlands"
        case .id: return "Bahasa Indonesia"
        case .vi: return "Tiếng Việt"
        case .ar: return "العربية"
        }
    }

    var isRTL: Bool { resolved == .ar }

    /// The concrete language behind `.system`.
    var resolved: AppLanguage {
        guard self == .system else { return self }
        for tag in Locale.preferredLanguages {
            let lower = tag.lowercased()
            if lower.hasPrefix("zh") {
                let traditional = lower.contains("hant") || lower.contains("-tw")
                    || lower.contains("-hk") || lower.contains("-mo")
                return traditional ? .zhHant : .zhHans
            }
            if lower.hasPrefix("pt") { return .ptBR }
            let base = String(lower.prefix(2))
            if let match = AppLanguage.allCases.first(where: { $0 != .system && $0.rawValue == base }) {
                return match
            }
        }
        return .en
    }
}

/// Key → language → text, loaded from `Resources/i18n/strings.json`.
/// A missing key or language falls back to English, then to the key itself.
enum L10n {

    nonisolated(unsafe) static var current: AppLanguage = .en

    private static let table: [String: [String: String]] = {
        let url = WebAssets.file("i18n/strings.json")
        guard let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let strings = root["strings"] as? [String: [String: String]] else {
            Log.write("i18n table missing")
            return [:]
        }
        return strings
    }()

    static func tr(_ key: String, _ args: [String: String] = [:], language: AppLanguage? = nil) -> String {
        let code = (language ?? current).resolved.rawValue
        var text = table[key]?[code] ?? table[key]?["en"] ?? key
        for (name, value) in args {
            text = text.replacingOccurrences(of: "{\(name)}", with: value)
        }
        return text
    }

    /// Strings the web page needs, as a JSON object literal.
    static func webStrings(language: AppLanguage) -> String {
        let keys = ["w_copy", "w_copied", "w_fullscreen", "w_fit", "w_close", "zoom_in", "zoom_out"]
        var dict: [String: String] = [:]
        for key in keys { dict[key] = tr(key, language: language) }
        guard let data = try? JSONSerialization.data(withJSONObject: dict, options: .sortedKeys),
              let json = String(data: data, encoding: .utf8) else { return "{}" }
        return json
    }
}
