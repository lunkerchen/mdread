import Foundation
import QuickLookUI
import WebKit
import UniformTypeIdentifiers
import AppKit

/// Quick Look preview provider.
///
/// Returns one self-contained HTML document: styles are inlined because the
/// preview host cannot resolve sibling files, and the page must stay under the
/// extension's memory budget. Diagrams and math are shown as their source
/// fences here; the full render lives in the app.
final class PreviewProvider: NSViewController, QLPreviewingController {

    private var webView: WKWebView?
    private let assets = AssetSchemeHandler()

    override func loadView() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.setURLSchemeHandler(assets, forURLScheme: WebAssets.scheme)
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false

        let view = WKWebView(
            frame: NSRect(x: 0, y: 0, width: 820, height: 1000),
            configuration: configuration
        )
        view.setValue(false, forKey: "drawsBackground")
        self.view = view
        self.webView = view
    }

    private static func trace(_ message: String) {
        // The unified log redacts extension strings; a file in the container is
        // the only reliable channel while bringing the provider up.
        #if DEBUG
        let path = NSHomeDirectory() + "/ql-trace.log"
        let line = "\(Date()) \(message)\n"
        if let handle = FileHandle(forWritingAtPath: path) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? line.write(toFile: path, atomically: true, encoding: .utf8)
        }
        #endif
    }

    /// Legacy (view-based) entry point — this is what Finder's preview panel
    /// uses. Rendering happens in our own web view so the output matches the app
    /// exactly instead of relying on the host to paint an HTML reply.
    func preparePreviewOfFile(at url: URL, completionHandler handler: @escaping (Error?) -> Void) {
        Self.trace("preparePreviewOfFile: \(url.lastPathComponent)")

        let markdown = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        let rendered = MarkdownRenderer.render(markdown: markdown, preRenderMath: true)

        if webView == nil { loadView() }

        // Serve the page and its libraries through the same private scheme the
        // app uses, so Mermaid, KaTeX and highlight.js all work here too.
        // Everything is inlined. Inside the extension sandbox neither a
        // baseURL nor a custom scheme handler grants the WebContent process
        // read access to the bundle, so the page must be self-contained.
        let html = selfContainedDocument(
            body: rendered.html,
            title: url.deletingPathExtension().lastPathComponent
        )
        webView?.loadHTMLString(html, baseURL: nil)
        handler(nil)
    }

    func providePreview(for request: QLFilePreviewRequest) async throws -> QLPreviewReply {
        let url = request.fileURL
        Self.trace("providePreview: \(url.lastPathComponent)")
        let markdown = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        let rendered = MarkdownRenderer.render(markdown: markdown, preRenderMath: true)

        // QLIsDataBasedPreview is true, so Finder renders THIS reply and never
        // touches the web view above. It must carry its own styling.
        let html = selfContainedDocument(
            body: rendered.html,
            title: url.deletingPathExtension().lastPathComponent
        )

        let reply = QLPreviewReply(
            dataOfContentType: .html,
            contentSize: CGSize(width: 820, height: 1000)
        ) { _ in
            Data(html.utf8)
        }
        reply.stringEncoding = .utf8
        return reply
    }

    private static func escape(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    /// Builds the page with every style written inline. The preview web view
    /// ignores `<style>` blocks and cannot run scripts, so the document carries
    /// no stylesheet and no JavaScript.
    private static func prefersDark() -> Bool {
        let appearance = NSApp?.effectiveAppearance ?? NSAppearance.currentDrawing()
        return appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    private func selfContainedDocument(body: String, title: String) -> String {
        let isDark = Self.prefersDark()
        let styled = InlineStyler.apply(to: body, dark: isDark)

        return """
        <!DOCTYPE html>
        <html lang="en" style="\(InlineStyler.bodyStyle(dark: isDark))">
        <head>
        <meta charset="utf-8">
        <title>\(Self.escape(title))</title>
        </head>
        <body style="\(InlineStyler.bodyStyle(dark: isDark))">
        <article style="\(InlineStyler.articleStyle())">
        \(styled)
        </article>
        </body>
        </html>
        """
    }

    /// Thumbnail for Finder icon view and `qlmanage -t`. Drawn from the text
    /// rather than the web view: the extension runs under a small memory budget
    /// and a bitmap of the first screenful is all a thumbnail needs.
    func provideThumbnail(for request: QLFilePreviewRequest) async throws -> QLPreviewReply {
        let url = request.fileURL
        Self.trace("provideThumbnail: \(url.lastPathComponent)")
        let markdown = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        let title = url.deletingPathExtension().lastPathComponent
        let excerpt = Self.excerpt(from: markdown)

        let size = CGSize(width: 800, height: 1000)
        return QLPreviewReply(contextSize: size, isBitmap: false) { context, _ in
            let dark = NSAppearance.currentDrawing().bestMatch(
                from: [.aqua, .darkAqua]
            ) == .darkAqua

            let background = dark
                ? NSColor(calibratedRed: 0.06, green: 0.063, blue: 0.082, alpha: 1)
                : NSColor(calibratedRed: 0.984, green: 0.984, blue: 0.992, alpha: 1)
            let primary = dark
                ? NSColor(calibratedRed: 0.906, green: 0.91, blue: 0.933, alpha: 1)
                : NSColor(calibratedRed: 0.086, green: 0.086, blue: 0.114, alpha: 1)
            let secondary = dark
                ? NSColor(calibratedRed: 0.635, green: 0.651, blue: 0.706, alpha: 1)
                : NSColor(calibratedRed: 0.361, green: 0.373, blue: 0.42, alpha: 1)

            context.setFillColor(background.cgColor)
            context.fill(CGRect(origin: .zero, size: size))

            let graphics = NSGraphicsContext(cgContext: context, flipped: false)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = graphics

            let inset: CGFloat = 64
            var cursorY = size.height - inset

            let titleStyle = NSMutableParagraphStyle()
            titleStyle.lineBreakMode = .byTruncatingTail
            let titleString = NSAttributedString(
                string: title,
                attributes: [
                    .font: NSFont.systemFont(ofSize: 42, weight: .bold),
                    .foregroundColor: primary,
                    .paragraphStyle: titleStyle
                ]
            )
            titleString.draw(in: CGRect(
                x: inset, y: cursorY - 52,
                width: size.width - inset * 2, height: 56
            ))
            cursorY -= 78

            let bodyStyle = NSMutableParagraphStyle()
            bodyStyle.lineSpacing = 6
            bodyStyle.lineBreakMode = .byTruncatingTail
            let bodyString = NSAttributedString(
                string: excerpt,
                attributes: [
                    .font: NSFont.monospacedSystemFont(ofSize: 19, weight: .regular),
                    .foregroundColor: secondary,
                    .paragraphStyle: bodyStyle
                ]
            )
            let bodyRect = CGRect(
                x: inset, y: inset,
                width: size.width - inset * 2,
                height: cursorY - inset
            )
            bodyString.draw(in: bodyRect)

            NSGraphicsContext.restoreGraphicsState()
        }
    }

    /// First meaningful lines, stripped of Markdown punctuation so the
    /// thumbnail reads as prose rather than markup.
    private static func excerpt(from markdown: String, limit: Int = 900) -> String {
        var lines: [String] = []
        for raw in markdown.split(separator: "\n", omittingEmptySubsequences: false) {
            var line = String(raw)
            if line.hasPrefix("#") {
                line = line.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces)
            }
            if line.hasPrefix("```") || line.hasPrefix("|") || line.hasPrefix(">") { continue }
            if line.trimmingCharacters(in: .whitespaces).isEmpty { continue }
            line = line.replacingOccurrences(of: "**", with: "")
            line = line.replacingOccurrences(of: "__", with: "")
            lines.append(line)
            if lines.joined(separator: " ").count > limit { break }
        }
        let joined = lines.joined(separator: "\n")
        return String(joined.prefix(limit))
    }

}
