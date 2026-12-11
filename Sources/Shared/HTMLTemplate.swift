import Foundation

/// Builds the single HTML document the reader displays.
///
/// Everything is served from the `mdread-res://` scheme handler, so the page
/// needs no network access and no temporary files. A per-load nonce gates the
/// inline style/script that carry the document body.
enum HTMLTemplate {

    /// - Parameters:
    ///   - assetBase: prefix for stylesheet/script URLs. The app passes its
    ///     private scheme; the Quick Look extension passes `""` and relies on a
    ///     `baseURL` so the host reads straight out of the bundle.
    ///   - includeCSP: off for the extension, which has no message bridge and
    ///     loads only its own resources.
    static func document(
        body: String,
        title: String,
        nonce: String,
        readingMinutes: Int,
        wordCount: Int,
        assetBase: String? = nil,
        includeCSP: Bool = true
    ) -> String {
        let scheme = WebAssets.scheme
        let base = assetBase ?? "\(scheme)://"
        let cspTag = includeCSP
            ? "<meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'none'; script-src 'nonce-\(nonce)'; style-src \(scheme): 'unsafe-inline'; img-src \(scheme): data:; font-src \(scheme): data:; media-src \(scheme):; object-src 'none'; base-uri 'none'; form-action 'none'; frame-src 'none';\">"
            : ""

        // 5.5 MB, so only for pages that may hold a diagram. Raw HTML can write the tag many ways.
        // shortcut: misses a class name spelled with character entities, match the parsed DOM if that matters.
        // Searched as bytes: String.contains takes 25 times longer, on the main thread.
        let hasDiagram = Data(body.utf8).range(of: Data("mermaid".utf8)) != nil

        let script = { (path: String) in #"<script nonce="\#(nonce)" src="\#(base)\#(path)"></script>"# }
        let scripts = [
            "vendor/katex.min.js",
            "vendor/auto-render.min.js",
            "vendor/highlight.min.js",
            "vendor/mermaid.min.js"
        ]
        .filter { $0 != "vendor/mermaid.min.js" || hasDiagram }
        .filter { WebAssets.exists($0) }
        .map(script)
        .joined(separator: "\n")

        let styles = [
            "vendor/katex.min.css",
            "web/reader.css"
        ]
        .filter { WebAssets.exists($0) }
        .map { #"<link rel="stylesheet" href="\#(base)\#($0)">"# }
        .joined(separator: "\n")

        return """
        <!DOCTYPE html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        \(cspTag)
        <title>\(escape(title))</title>
        \(styles)
        <!-- First, so a link clicked while the libraries load is already handled. -->
        \(script("web/reader.js"))
        </head>
        <body>
        <article class="markdown-body" data-words="\(wordCount)" data-minutes="\(readingMinutes)">
        \(body)
        </article>
        <script nonce="\(nonce)">
        document.addEventListener('DOMContentLoaded', function () {
          if (window.hljs) {
            // Only fences that name a language: a guess colours plain text at random.
            try {
              window.hljs.configure({ cssSelector: 'pre code[class*="language-"]' });
              window.hljs.highlightAll();
            } catch (e) { console.warn(e); }
          }
        });
        </script>
        \(scripts)
        </body>
        </html>
        """
    }

    /// Wraps an arbitrary file for the QuickLook preview pane, which has no
    /// message bridge.
    static func standalone(body: String, title: String) -> String {
        let scheme = WebAssets.scheme
        let base = "\(scheme)://"
        let styles = ["vendor/katex.min.css", "web/reader.css"]
            .filter { WebAssets.exists($0) }
            .map { #"<link rel="stylesheet" href="\#(base)\#($0)">"# }
            .joined(separator: "\n")

        return """
        <!DOCTYPE html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <title>\(escape(title))</title>
        \(styles)
        </head>
        <body>
        <article class="markdown-body">
        \(body)
        </article>
        </body>
        </html>
        """
    }

    static func escape(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
