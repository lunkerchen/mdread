import Foundation
import JavaScriptCore

/// Pre-renders `$…$` and `$$…$$` into MathML using KaTeX inside JavaScriptCore.
///
/// The Quick Look extension cannot run JavaScript inside its `WKWebView`, so the
/// math has to be turned into static markup before the page is handed over.
/// JavaScriptCore has no such restriction and ships with the system.
final class MathRenderer {

    static let shared = MathRenderer()

    private let queue = DispatchQueue(label: "com.lunker.mdread.math")
    private var context: JSContext?
    private var isReady = false

    private init() {}

    // MARK: - Public

    /// Renders one TeX fragment. Returns `nil` when KaTeX rejects the input.
    func mathML(for latex: String, display: Bool) -> String? {
        queue.sync {
            guard prepare() else { return nil }
            guard let function = context?.objectForKeyedSubscript("mdreadRenderMath") else {
                return nil
            }
            let result = function.call(withArguments: [latex, display])
            guard let value = result?.toString(), value != "null", !value.isEmpty else {
                return nil
            }
            return value
        }
    }

    // MARK: - Setup

    private func prepare() -> Bool {
        if isReady { return true }

        guard let source = try? String(
            contentsOf: WebAssets.file("vendor/katex.min.js"),
            encoding: .utf8
        ), !source.isEmpty else {
            return false
        }

        let context = JSContext()
        context?.exceptionHandler = { _, exception in
            Log.write("katex js error: \(exception?.toString() ?? "unknown")")
        }
        context?.evaluateScript(source)
        context?.evaluateScript("""
        function mdreadRenderMath(tex, display) {
          try {
            return katex.renderToString(tex, {
              displayMode: display,
              output: 'mathml',
              throwOnError: false,
              strict: 'ignore'
            });
          } catch (e) {
            return null;
          }
        }
        """)

        guard context?.objectForKeyedSubscript("mdreadRenderMath") != nil else {
            return false
        }

        self.context = context
        self.isReady = true
        return true
    }
}

/// Finds math spans in Markdown text and keeps the TeX in them as written.
///
/// cmark removes the backslash of an escape such as `\,` or `\{` before the
/// renderer sees the text, so `markEscapes` puts `escapeMark` in front of every
/// backslash escape first. Inside a formula the mark becomes a backslash again;
/// everywhere else it is dropped, which leaves the usual Markdown escapes.
enum MathSubstituter {

    /// OGHAM REVERSED FEATHER MARK: punctuation to cmark, like the backslash it
    /// precedes, so emphasis rules see the same characters as without it.
    static let escapeMark = "\u{169C}"

    private static let backslashEscape = #"\\[!-/:-@\[-`{-~]"#

    // The same pairing as KaTeX auto-render in reader.js, within one run of text.
    // shortcut: no brace counting, so `$\text{$x$}$` keeps only part; count if it shows up.
    private static let inBody = try! NSRegularExpression(pattern:
        #"(?<!\#u{169C})\$\$(?:[^$<>\#u{169C}]++|\#u{169C}[^<>]|\$(?!\$))++\$\$"# + "|" +
        #"(?<!\#u{169C})\$(?:[^$<>\#u{169C}]++|\#u{169C}[^<>])++\$"#)

    private static let inText = try! NSRegularExpression(pattern:
        #"(?<!\#u{169C})\$\$((?:[^$\#u{169C}]|\#u{169C}[\s\S]|\$(?!\$))+?)\$\$"# + "|" +
        #"(?<![\#u{169C}$])\$(?!\$)((?:[^$\n\#u{169C}]|\#u{169C}.)+?)\$(?!\$)"#)

    /// Nil when nothing is marked; then the mark is ordinary text and must stay.
    static func markEscapes(_ markdown: String) -> String? {
        // shortcut: a file that already holds the mark loses its formulas' backslashes as before.
        guard markdown.utf8.contains(UInt8(ascii: "$")),
              !markdown.unicodeScalars.contains("\u{169C}") else { return nil }
        return markdown.replacingOccurrences(
            of: backslashEscape, with: escapeMark + "$0", options: .regularExpression)
    }

    static func unmark(_ string: String, keepingBackslashes: Bool = false) -> String {
        string.replacingOccurrences(of: escapeMark, with: keepingBackslashes ? "\\" : "")
    }

    /// Runs on the finished body, where `<` and `>` come only from tags.
    static func restoreEscapes(in html: String) -> String {
        mapSpans(html, inBody, span: { match, ns in
            unmark(ns.substring(with: match.range), keepingBackslashes: true)
        }, gap: { gap in
            // A span of its own, so auto-render does not pair an escaped dollar.
            unmark(gap.replacingOccurrences(of: escapeMark + "$", with: "<span>$</span>"))
        })
    }

    /// Quick Look: replaces the formulas of one text node with MathML and escapes the rest.
    static func substitute(_ raw: String, marked: Bool) -> String {
        mapSpans(raw, inText, span: { match, ns in
            let group = match.range(at: 1).location != NSNotFound ? 1 : 2
            let tex = ns.substring(with: match.range(at: group))
            let latex = marked ? unmark(tex, keepingBackslashes: true) : tex
            // KaTeX refused it: keep the source visible rather than dropping it.
            return MathRenderer.shared.mathML(for: latex, display: group == 1)
                ?? escape(ns.substring(with: match.range))
        }, gap: escape)
    }

    private static func mapSpans(
        _ text: String,
        _ pattern: NSRegularExpression,
        span: (NSTextCheckingResult, NSString) -> String,
        gap: (String) -> String
    ) -> String {
        let ns = text as NSString
        var output = ""
        var cursor = 0
        for match in pattern.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            output += gap(ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor)))
            output += span(match, ns)
            cursor = match.range.location + match.range.length
        }
        return output + gap(ns.substring(from: cursor))
    }

    static func escape(_ string: String) -> String {
        var out = string
        out = out.replacingOccurrences(of: "&", with: "&amp;")
        out = out.replacingOccurrences(of: "<", with: "&lt;")
        out = out.replacingOccurrences(of: ">", with: "&gt;")
        out = out.replacingOccurrences(of: "\"", with: "&quot;")
        return out
    }
}
