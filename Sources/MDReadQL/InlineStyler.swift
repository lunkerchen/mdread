import Foundation

/// Writes the reading theme straight into each tag's `style` attribute.
///
/// Quick Look's preview web view does not apply `<style>` blocks, so the page
/// cannot rely on a stylesheet. Every element the renderer emits is covered
/// here; light and dark palettes mirror the tokens in `reader.css`.
enum InlineStyler {

    private struct Palette {
        let bg, bgRaised, text, soft, faint, rule, accent, codeBG, codeBorder, quoteBG, quoteRule, stripe: String
    }

    private static let light = Palette(
        bg: "#fbfbfd", bgRaised: "#ffffff", text: "#16161d", soft: "#5c5f6b", faint: "#8a8e9b",
        rule: "#e6e7ec", accent: "#5b4fe0", codeBG: "#f6f7fa", codeBorder: "#e8e9ef",
        quoteBG: "#f5f3ff", quoteRule: "#8b7cf0", stripe: "#f7f8fa"
    )

    private static let dark = Palette(
        bg: "#0f1015", bgRaised: "#16181f", text: "#e7e8ee", soft: "#a2a6b4", faint: "#767b8a",
        rule: "#262932", accent: "#a99bff", codeBG: "#14161d", codeBorder: "#23262f",
        quoteBG: "#191b24", quoteRule: "#7f6ef0", stripe: "#14161c"
    )

    private static let mono = "ui-monospace,'SF Mono',SFMono-Regular,Menlo,monospace"
    private static let sans = "-apple-system,BlinkMacSystemFont,'SF Pro Text','Helvetica Neue','PingFang TC','Hiragino Sans',sans-serif"

    static func bodyStyle(dark isDark: Bool) -> String {
        let p = isDark ? dark : light
        return "margin:0;padding:0;background:\(p.bg);color:\(p.text);font-family:\(sans);font-size:15.5px;line-height:1.7;"
    }

    static func articleStyle() -> String {
        "max-width:46rem;margin:0 auto;padding:1.8rem 2rem 3.5rem;"
    }

    /// Returns `html` with a `style` attribute added to every known tag.
    static func apply(to html: String, dark isDark: Bool) -> String {
        let p = isDark ? dark : light

        // Mark code that lives inside <pre> so it is not styled as inline code.
        var source = html
        source = source.replacingOccurrences(of: "<pre class=\"mermaid\">", with: "<pre data-k=\"m\">")
        source = source.replacingOccurrences(of: "<pre><code", with: "<pre data-k=\"p\"><code data-k=\"p\"")

        guard let regex = try? NSRegularExpression(pattern: "<([a-zA-Z][a-zA-Z0-9]*)((?:\\s[^>]*?)?)(/?)>") else {
            return html
        }

        let ns = source as NSString
        var out = ""
        var cursor = 0
        var rowIndex = 0

        for match in regex.matches(in: source, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            cursor = match.range.location + match.range.length

            let tag = ns.substring(with: match.range(at: 1)).lowercased()
            var attrs = ns.substring(with: match.range(at: 2))
            let selfClose = ns.substring(with: match.range(at: 3))

            if tag == "tbody" { rowIndex = 0 }

            let css = style(for: tag, attrs: attrs, palette: p, dark: isDark, rowIndex: &rowIndex)

            if let css, !attrs.contains("style=") {
                attrs = " style=\"\(css)\"" + attrs
            }
            out += "<\(tag)\(attrs)\(selfClose)>"
        }
        out += ns.substring(from: cursor)
        return out
    }

    // MARK: - Per-tag rules

    private static func style(
        for tag: String,
        attrs: String,
        palette p: Palette,
        dark: Bool,
        rowIndex: inout Int
    ) -> String? {
        let inPre = attrs.contains("data-k=\"p\"")

        switch tag {
        case "h1":
            return "margin:0 0 .7em;font-size:2em;font-weight:700;line-height:1.28;letter-spacing:-.026em;"
        case "h2":
            return "margin:2.2em 0 .7em;padding-bottom:.3em;font-size:1.5em;font-weight:660;line-height:1.28;border-bottom:1px solid \(p.rule);"
        case "h3":
            return "margin:2em 0 .6em;font-size:1.22em;font-weight:660;line-height:1.3;"
        case "h4":
            return "margin:1.8em 0 .6em;font-size:1.05em;font-weight:660;"
        case "h5", "h6":
            return "margin:1.6em 0 .5em;font-size:.95em;font-weight:660;color:\(p.soft);"
        case "p":
            return "margin:0 0 1.1em;"
        case "a":
            return "color:\(p.accent);text-decoration:none;"
        case "strong":
            return "font-weight:660;"
        case "del":
            return "color:\(p.faint);"
        case "hr":
            return "height:1px;margin:2.4em 0;border:0;background:\(p.rule);"
        case "ul", "ol":
            return "margin:0 0 1.1em;padding-left:1.5em;"
        case "li":
            if attrs.contains("task") {
                return "list-style:none;margin:.3em 0 .3em -1.5em;" + (attrs.contains("done") ? "color:\(p.faint);" : "")
            }
            return "margin:.3em 0;"
        case "blockquote":
            return "margin:1.4em 0;padding:.8em 1.1em;color:\(p.soft);background:\(p.quoteBG);border-left:3px solid \(p.quoteRule);border-radius:0 8px 8px 0;"
        case "pre":
            if attrs.contains("data-k=\"m\"") {
                return "margin:1.4em 0;padding:1em 1.2em;overflow-x:auto;background:\(p.bgRaised);border:1px solid \(p.rule);border-radius:10px;font-family:\(mono);font-size:.82em;white-space:pre;color:\(p.soft);"
            }
            return "margin:1.4em 0;padding:1em 1.2em;overflow-x:auto;background:\(p.codeBG);border:1px solid \(p.codeBorder);border-radius:10px;line-height:1.6;"
        case "code":
            if inPre {
                return "font-family:\(mono);font-size:.85em;white-space:pre;background:none;border:0;padding:0;"
            }
            return "font-family:\(mono);font-size:.88em;padding:.14em .36em;border-radius:6px;background:\(p.codeBG);border:1px solid \(p.codeBorder);"
        case "div":
            if attrs.contains("table-wrapper") {
                return "margin:1.5em 0;overflow-x:auto;border:1px solid \(p.rule);border-radius:10px;"
            }
            if attrs.contains("math-display") {
                return "margin:1.2em 0;text-align:center;overflow-x:auto;"
            }
            return nil
        case "table":
            return "width:100%;border-collapse:collapse;font-size:.94em;"
        case "th":
            return "padding:.6em .9em;text-align:left;vertical-align:top;font-weight:620;color:\(p.soft);background:\(p.stripe);border-bottom:1px solid \(p.rule);white-space:nowrap;"
        case "td":
            return "padding:.6em .9em;text-align:left;vertical-align:top;border-bottom:1px solid \(p.rule);"
        case "tr":
            rowIndex += 1
            return rowIndex % 2 == 0 ? "background:\(p.stripe);" : nil
        case "img":
            return "max-width:100%;height:auto;border-radius:6px;"
        case "input":
            return "margin:0 .55em 0 0;vertical-align:-.1em;"
        default:
            return nil
        }
    }
}
