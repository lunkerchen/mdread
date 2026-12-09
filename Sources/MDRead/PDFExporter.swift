import Foundation
import WebKit
import AppKit

/// Renders the current document to a single continuous PDF, keeping the theme
/// the reader is looking at.
enum PDFExporter {

    enum ExportError: LocalizedError {
        case noDocument
        case emptyContent
        case writeFailed(String)

        var errorDescription: String? {
            switch self {
            case .noDocument: return L10n.tr("err_nodoc")
            case .emptyContent: return L10n.tr("err_empty")
            case .writeFailed(let reason): return L10n.tr("err_write", ["reason": reason])
            }
        }
    }

    /// Builds a dedicated off-screen web view so the export is unaffected by
    /// window size, scroll position or the reader's zoom.
    @MainActor
    static func export(model: DocumentModel, theme: ThemeMode, to destination: URL) async throws {
        guard model.url != nil else { throw ExportError.noDocument }
        guard !model.bodyHTML.isEmpty else { throw ExportError.emptyContent }

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()

        let handler = AssetSchemeHandler()
        configuration.setURLSchemeHandler(handler, forURLScheme: WebAssets.scheme)

        let nonce = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        handler.pageHTML = HTMLTemplate.document(
            body: model.bodyHTML,
            title: model.title,
            nonce: nonce,
            readingMinutes: model.readingMinutes,
            wordCount: model.wordCount
        )

        let frame = CGRect(x: 0, y: 0, width: 794, height: 1123) // A4 at 96dpi
        let webView = WKWebView(frame: frame, configuration: configuration)
        webView.setValue(false, forKey: "drawsBackground")

        let delegate = LoadWaiter()
        webView.navigationDelegate = delegate

        webView.load(URLRequest(url: URL(string: "\(WebAssets.scheme)://page/index.html")!))
        try await delegate.waitForLoad()

        // Give Mermaid, KaTeX and highlight.js a beat to finish painting, then
        // pin the export styling.
        try await Task.sleep(nanoseconds: 700_000_000)

        if let value = theme.cssValue {
            _ = try? await webView.evaluateJavaScript(
                "document.documentElement.style.colorScheme = '\(value)';"
            )
        }
        _ = try? await webView.evaluateJavaScript("document.documentElement.classList.add('md-export');")

        let height = try await measuredHeight(of: webView)
        webView.frame = CGRect(x: 0, y: 0, width: 794, height: max(height, 1123))

        let configuration2 = WKPDFConfiguration()
        configuration2.rect = CGRect(x: 0, y: 0, width: 794, height: max(height, 1123))

        let data: Data = try await withCheckedThrowingContinuation { continuation in
            webView.createPDF(configuration: configuration2) { result in
                switch result {
                case .success(let data): continuation.resume(returning: data)
                case .failure(let error): continuation.resume(throwing: error)
                }
            }
        }

        do {
            try data.write(to: destination, options: .atomic)
        } catch {
            throw ExportError.writeFailed(error.localizedDescription)
        }
    }

    @MainActor
    private static func measuredHeight(of webView: WKWebView) async throws -> CGFloat {
        let script = "Math.max(document.body.scrollHeight, document.documentElement.scrollHeight);"
        let value = try await webView.evaluateJavaScript(script)
        if let number = value as? NSNumber { return CGFloat(truncating: number) }
        return 1123
    }

    // MARK: - Load waiter

    private final class LoadWaiter: NSObject, WKNavigationDelegate {
        private var continuation: CheckedContinuation<Void, Error>?

        func waitForLoad() async throws {
            try await withCheckedThrowingContinuation { continuation in
                self.continuation = continuation
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            let url = navigationAction.request.url
            decisionHandler(url?.scheme == WebAssets.scheme && url?.host == "page" ? .allow : .cancel)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            continuation?.resume()
            continuation = nil
        }

        func webView(
            _ webView: WKWebView,
            didFail navigation: WKNavigation!,
            withError error: Error
        ) {
            continuation?.resume(throwing: error)
            continuation = nil
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            continuation?.resume(throwing: error)
            continuation = nil
        }
    }
}
