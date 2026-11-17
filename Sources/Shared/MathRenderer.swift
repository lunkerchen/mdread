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

/// Finds math spans in raw Markdown text and swaps them for MathML, escaping
/// everything in between.
enum MathSubstituter {

    private static let displayPattern = try! NSRegularExpression(
        pattern: #"\$\$([\s\S]+?)\$\$"#,
        options: []
    )

    private static let inlinePattern = try! NSRegularExpression(
        pattern: #"(?<![\\$])\$(?!\$)([^$\n]+?)\$(?!\$)"#,
        options: []
    )

    static func substitute(_ raw: String) -> String {
        // Display math first so `$$…$$` is not eaten by the inline rule.
        let afterDisplay = replace(in: raw, pattern: displayPattern, display: true)
        return replace(in: afterDisplay, pattern: inlinePattern, display: false)
    }

    private static func replace(
        in text: String,
        pattern: NSRegularExpression,
        display: Bool
    ) -> String {
        let ns = text as NSString
        let matches = pattern.matches(in: text, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return text }

        var output = ""
        var cursor = 0

        for match in matches {
            // Anything before the match is literal text and needs escaping.
            if match.range.location > cursor {
                let gap = ns.substring(with: NSRange(
                    location: cursor,
                    length: match.range.location - cursor
                ))
                output += escape(gap)
            }

            let latex = ns.substring(with: match.range(at: 1))
            if let mathml = MathRenderer.shared.mathML(for: latex, display: display) {
                output += mathml
            } else {
                // KaTeX refused it — keep the source visible rather than dropping it.
                output += escape(ns.substring(with: match.range))
            }
            cursor = match.range.location + match.range.length
        }

        if cursor < ns.length {
            output += escape(ns.substring(with: NSRange(
                location: cursor,
                length: ns.length - cursor
            )))
        }

        return output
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
