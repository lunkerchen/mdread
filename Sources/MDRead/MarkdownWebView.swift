import SwiftUI
import WebKit

/// The reading surface. Wraps a `WKWebView` that loads one private-scheme page
/// and reports back through message handlers.
struct MarkdownWebView: NSViewRepresentable {

    var model: DocumentModel
    var zoom: Double
    var theme: ThemeMode
    var typography: String
    var box: WebViewBox

    var onActiveHeading: (String) -> Void
    var onExternalLink: (URL) -> Void
    var onReady: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()

        // Nothing persists: this is a reader, not a browser.
        configuration.websiteDataStore = .nonPersistent()
        configuration.suppressesIncrementalRendering = false
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let handler = AssetSchemeHandler()
        configuration.setURLSchemeHandler(handler, forURLScheme: WebAssets.scheme)
        context.coordinator.handler = handler

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsMagnification = false
        webView.allowsBackForwardNavigationGestures = false
        webView.setValue(false, forKey: "drawsBackground")

        if #available(macOS 13.3, *) {
            webView.isInspectable = true
        }

        let controller = webView.configuration.userContentController
        controller.add(context.coordinator, name: "copyCode")
        controller.add(context.coordinator, name: "linkClick")
        controller.add(context.coordinator, name: "scrollSpy")
        controller.add(context.coordinator, name: "ready")

        context.coordinator.webView = webView
        box.webView = webView
        context.coordinator.load(model: model, zoom: zoom)

        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.parent = self

        if context.coordinator.loadedKey != model.renderKey {
            context.coordinator.load(model: model, zoom: zoom)
        }

        if abs(webView.pageZoom - zoom) > 0.001 {
            webView.pageZoom = zoom
        }

        if context.coordinator.appliedTypography != typography {
            context.coordinator.applyTypography(typography, to: webView)
        }
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: Coordinator) {
        let controller = webView.configuration.userContentController
        for name in ["copyCode", "linkClick", "scrollSpy", "ready"] {
            controller.removeScriptMessageHandler(forName: name)
        }
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {

        var parent: MarkdownWebView
        weak var webView: WKWebView?
        var handler: AssetSchemeHandler?
        var loadedKey: String = ""
        var appliedTypography = ""
        /// The file link being followed; its `#section` is applied once that file loads.
        private var followedLink: URL?
        private var loadedPath: String?
        private var committedPath: String?
        private var restoredScroll: Double = 0

        init(_ parent: MarkdownWebView) {
            self.parent = parent
        }

        // MARK: Loading

        func load(model: DocumentModel, zoom: Double) {
            guard let webView else { return }

            let key = model.renderKey
            let isSameDocument = loadedPath == model.url?.path
            loadedKey = key
            loadedPath = model.url?.path

            guard isSameDocument else {
                loadPage(model: model, zoom: zoom, scroll: 0)
                return
            }
            // The page on screen is still another document: nothing to ask it.
            guard committedPath == loadedPath else {
                loadPage(model: model, zoom: zoom, scroll: restoredScroll)
                return
            }
            webView.evaluateJavaScript("window.mdreadScrollY()") { [weak self] value, _ in
                guard let self, self.loadedKey == key else { return }
                // No answer means the page has not started; keep what it was given.
                let scroll = (value as? NSNumber)?.doubleValue ?? self.restoredScroll
                self.loadPage(model: model, zoom: zoom, scroll: scroll)
            }
        }

        private func loadPage(model: DocumentModel, zoom: Double, scroll: Double) {
            guard let webView, let handler else { return }

            restoredScroll = scroll
            Log.write("load key=\(model.renderKey) html=\(model.bodyHTML.utf8.count) bytes")
            let nonce = UUID().uuidString.replacingOccurrences(of: "-", with: "")

            handler.pageHTML = HTMLTemplate.document(
                body: model.bodyHTML,
                title: model.title,
                nonce: nonce,
                readingMinutes: model.readingMinutes,
                wordCount: model.wordCount
            )

            webView.pageZoom = zoom

            var request = URLRequest(url: URL(string: "\(WebAssets.scheme)://page/index.html?y=\(scroll)")!)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            webView.load(request)
        }

        /// Applies now, and re-applies at the start of every later page load so a
        /// reload does not flash the default typography.
        func applyTypography(_ script: String, to webView: WKWebView) {
            appliedTypography = script
            let controller = webView.configuration.userContentController
            controller.removeAllUserScripts()
            controller.addUserScript(WKUserScript(
                source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true
            ))
            webView.evaluateJavaScript(script)
        }

        // MARK: Navigation

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            Log.write("didFail: \(error.localizedDescription)")
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            Log.write("didFailProvisional: \(error.localizedDescription)")
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            committedPath = loadedPath
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            Log.write("didFinish; bounds=\(webView.bounds)")
            if !appliedTypography.isEmpty { webView.evaluateJavaScript(appliedTypography) }
            webView.evaluateJavaScript(
                "JSON.stringify({sheets: document.styleSheets.length," +
                " cssRules: (function(){try{return document.styleSheets[1] ? document.styleSheets[1].cssRules.length : -1}catch(e){return 'blocked'}})()," +
                " bodyLen: document.body.innerHTML.length," +
                " h1: document.querySelectorAll('h1').length," +
                " color: getComputedStyle(document.body).color," +
                " bg: getComputedStyle(document.body).backgroundColor," +
                " fs: getComputedStyle(document.body).fontSize," +
                " svg: document.querySelectorAll('svg').length," +
                " scripts: document.scripts.length," +
                " head: document.body.innerHTML.slice(0,160)})"
            ) { value, error in
                Log.write("dom: \(value ?? "nil") err=\(error?.localizedDescription ?? "-")")
            }
            if let section = followedLink.flatMap(sectionInLoadedFile) {
                scroll(to: section, in: webView)
                followedLink = nil
            }
            // Keep it while the linked file is still being parsed and this is the old page.
            if loadedPath == parent.model.requestedURL?.path { followedLink = nil }
            parent.onReady()

            if let pdfPath = LaunchOptions.exportPDFPath {
                exportPDF(to: pdfPath)
            } else {
                captureIfRequested(webView)
            }
        }

        /// Headless verification hook for the PDF path.
        private func exportPDF(to path: String) {
            let model = parent.model
            let theme = parent.theme
            Task { @MainActor in
                do {
                    try await PDFExporter.export(
                        model: model,
                        theme: theme,
                        to: URL(fileURLWithPath: path)
                    )
                    FileHandle.standardError.write(Data("pdf written: \(path)\n".utf8))
                } catch {
                    FileHandle.standardError.write(
                        Data("pdf failed: \(error.localizedDescription)\n".utf8)
                    )
                }
                try? await Task.sleep(nanoseconds: 300_000_000)
                NSApp.terminate(nil)
            }
        }

        /// Headless verification hook: `MDREAD_SNAPSHOT=/tmp/out.png` renders the
        /// page, writes a PNG and quits. Used by the smoke test.
        private func captureIfRequested(_ webView: WKWebView) {
            guard let path = LaunchOptions.snapshotPath, !path.isEmpty else { return }
            let delay = LaunchOptions.snapshotDelay
            FileHandle.standardError.write(Data("snapshot scheduled: \(path) in \(delay)s\n".utf8))

            let scroll = LaunchOptions.snapshotScroll

            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                if scroll > 0 {
                    webView.evaluateJavaScript("window.scrollTo(0, \(scroll));")
                }
                webView.evaluateJavaScript(
                    "Math.max(document.body.scrollHeight, document.documentElement.scrollHeight)"
                ) { value, _ in
                    let height = (value as? NSNumber).map { CGFloat(truncating: $0) } ?? 900
                    let target = CGSize(
                        width: Double(ProcessInfo.processInfo.environment["MDREAD_SNAPSHOT_WIDTH"] ?? "") ?? 1000,
                        height: min(max(height, 600), 3000)
                    )
                    // Window captures must not resize the window: the frame is
                    // autosaved and an oversized one breaks the next launch.
                    if !LaunchOptions.snapshotWindow, let window = webView.window {
                        var frame = window.frame
                        frame.size = CGSize(width: target.width, height: target.height + 60)
                        window.setFrame(frame, display: true)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                        if LaunchOptions.snapshotWindow, let window = webView.window {
                            self.captureWindow(window, path: path)
                        } else {
                            self.capture(webView, path: path)
                        }
                    }
                }
            }
        }

        /// Captures the whole window (sidebar, toolbar, web view) without
        /// needing screen-recording permission.
        private func captureWindow(_ window: NSWindow, path: String) {
            guard let view = window.contentView else { return }
            let bounds = view.bounds
            guard let rep = view.bitmapImageRepForCachingDisplay(in: bounds) else { return }
            view.cacheDisplay(in: bounds, to: rep)
            if let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: path))
                FileHandle.standardError.write(Data("window snapshot written: \(path)\n".utf8))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { NSApp.terminate(nil) }
        }

        private func capture(_ webView: WKWebView, path: String) {
            let configuration = WKSnapshotConfiguration()
            configuration.rect = webView.bounds
            configuration.snapshotWidth = NSNumber(value: Double(webView.bounds.width))

            webView.takeSnapshot(with: configuration) { image, error in
                defer {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                        NSApp.terminate(nil)
                    }
                }
                guard let image,
                      let tiff = image.tiffRepresentation,
                      let rep = NSBitmapImageRep(data: tiff),
                      let png = rep.representation(using: .png, properties: [:]) else {
                    FileHandle.standardError.write(
                        Data("snapshot failed: \(error?.localizedDescription ?? "no image")\n".utf8)
                    )
                    return
                }
                try? png.write(to: URL(fileURLWithPath: path))
                FileHandle.standardError.write(Data("snapshot written: \(path)\n".utf8))
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            // Only the page itself may load; everything else (meta refresh,
            // script navigation, frames, other mdread-res hosts) is cancelled.
            // Clicked links go to the system opener, which filters schemes.
            let url = navigationAction.request.url
            if url?.scheme == WebAssets.scheme, url?.host == "page" {
                decisionHandler(.allow)
                return
            }
            Log.write("navigation cancelled: \(url?.absoluteString ?? "nil")")
            if navigationAction.navigationType == .linkActivated, let url {
                parent.onExternalLink(url)
            }
            decisionHandler(.cancel)
        }

        // MARK: Bridge

        func userContentController(
            _ controller: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            // Hostile page content must not reach the bridge from a subframe.
            let origin = message.frameInfo.securityOrigin
            guard message.frameInfo.isMainFrame,
                  origin.protocol == WebAssets.scheme, origin.host == "page" else { return }
            switch message.name {
            case "copyCode":
                guard let text = message.body as? String else { return }
                let pasteboard = NSPasteboard.general
                pasteboard.clearContents()
                pasteboard.setString(text, forType: .string)

            case "scrollSpy":
                guard let id = message.body as? String else { return }
                parent.onActiveHeading(id)

            case "linkClick":
                guard let payload = message.body as? [String: Any],
                      let kind = payload["kind"] as? String,
                      let value = payload["value"] as? String else { return }
                // Relative links are relative to the document, not to the page URL.
                if kind == "external",
                   let url = URL(string: value, relativeTo: parent.model.url)?.absoluteURL {
                    if let section = sectionInLoadedFile(url), let webView {
                        scroll(to: section, in: webView)
                        return
                    }
                    followedLink = url
                    parent.onExternalLink(url)
                }

            case "ready":
                parent.onReady()

            default:
                break
            }
        }

        // MARK: Scrolling

        /// The `#section` of a link, if it points into the file on screen.
        private func sectionInLoadedFile(_ link: URL) -> String? {
            guard let loadedPath, let file = MarkdownFile.document(at: link),
                  file.path == URL(fileURLWithPath: loadedPath).resolvingSymlinksInPath().path
            else { return nil }
            return link.fragment(percentEncoded: false)
        }

        func scroll(to headingID: String, in webView: WKWebView) {
            let escaped = headingID
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "'", with: "\\'")
            webView.evaluateJavaScript(
                "window.mdreadScrollTo && window.mdreadScrollTo('\(escaped)');"
            )
        }
    }
}
