import Foundation
import WebKit
import UniformTypeIdentifiers

/// Serves everything the reader needs under one private scheme:
///
/// - `mdread-res://page`            the current HTML document (kept in memory)
/// - `mdread-res://vendor/…`        bundled libraries
/// - `mdread-res://web/…`           reader stylesheet and behaviour
/// - `mdread-res://file/<b64url>`   an image next to the open document
///
/// Keeping local images behind this scheme (rather than `file://`) is what lets
/// the page run under a strict CSP while still showing pictures that live in
/// the same folder as the Markdown file.
final class AssetSchemeHandler: NSObject, WKURLSchemeHandler {

    /// Set before a load; consumed by the `page` route.
    var pageHTML: String = ""

    /// The `file` route serves only these (images/media), never scripts or HTML.
    private static let servedFileExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "heic", "avif", "svg", "mp4"
    ]

    private let mimeTypes: [String: String] = [
        "html": "text/html",
        "js": "text/javascript",
        "mjs": "text/javascript",
        "css": "text/css",
        "svg": "image/svg+xml",
        "png": "image/png",
        "jpg": "image/jpeg",
        "jpeg": "image/jpeg",
        "gif": "image/gif",
        "webp": "image/webp",
        "heic": "image/heic",
        "avif": "image/avif",
        "woff2": "font/woff2",
        "woff": "font/woff",
        "ttf": "font/ttf",
        "json": "application/json",
        "pdf": "application/pdf",
        "mp4": "video/mp4"
    ]

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else {
            task.didFailWithError(URLError(.badURL))
            return
        }

        let route = url.host ?? ""
        let relative = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        switch route {
        case "page":
            respond(task, data: Data(pageHTML.utf8), mime: "text/html")
        case "file":
            serveLocalFile(task, encoded: relative)
        case "vendor", "web":
            serveBundled(task, relative: route + "/" + relative)
        default:
            task.didFailWithError(URLError(.unsupportedURL))
        }
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {
        // Nothing to cancel: every response is synchronous.
    }

    // MARK: - Routes

    private func serveBundled(_ task: WKURLSchemeTask, relative: String) {
        let url = WebAssets.file(relative)
        guard let data = try? Data(contentsOf: url) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        respond(task, data: data, mime: mime(for: url))
    }

    private func serveLocalFile(_ task: WKURLSchemeTask, encoded: String) {
        guard let path = Self.decodePath(encoded) else {
            task.didFailWithError(URLError(.badURL))
            return
        }
        let url = URL(fileURLWithPath: path).standardizedFileURL
        guard Self.servedFileExtensions.contains(url.pathExtension.lowercased()) else {
            task.didFailWithError(URLError(.noPermissionsToReadFile))
            return
        }
        guard let data = try? Data(contentsOf: url) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        respond(task, data: data, mime: mime(for: url))
    }

    private func respond(_ task: WKURLSchemeTask, data: Data, mime: String) {
        let textual = mime.hasPrefix("text/") ||
            mime.contains("javascript") ||
            mime.contains("json") ||
            mime.contains("svg")

        let response = URLResponse(
            url: task.request.url!,
            mimeType: mime,
            expectedContentLength: data.count,
            textEncodingName: textual ? "utf-8" : nil
        )
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    private func mime(for url: URL) -> String {
        let ext = url.pathExtension.lowercased()
        return mimeTypes[ext] ?? "application/octet-stream"
    }

    // MARK: - Path codec

    /// base64url of the absolute path — keeps spaces, `#`, `?` and CJK out of
    /// the URL grammar entirely.
    static func encodePath(_ path: String) -> String {
        Data(path.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func decodePath(_ encoded: String) -> String? {
        var value = encoded
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let pad = value.count % 4
        if pad > 0 { value += String(repeating: "=", count: 4 - pad) }
        guard let data = Data(base64Encoded: value) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
