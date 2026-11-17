import Foundation
import Observation
import AppKit

/// Owns the open document: reads it, renders it, watches it on disk.
@Observable
final class DocumentModel {

    // MARK: - Published state

    private(set) var url: URL?
    private(set) var bodyHTML: String = ""
    private(set) var headings: [MarkdownRenderer.Section] = []
    private(set) var wordCount: Int = 0
    private(set) var readingMinutes: Int = 0
    private(set) var lastError: String?
    private(set) var reloadToken: Int = 0
    private(set) var lastModified: Date?

    var title: String {
        guard let url else { return "MDRead" }
        return url.deletingPathExtension().lastPathComponent
    }

    var subtitle: String {
        guard url != nil else { return "" }
        return "\(wordCount) words · \(readingMinutes) min read"
    }

    /// Changes whenever the page must be re-rendered into the web view.
    var renderKey: String {
        "\(url?.path ?? "none")#\(reloadToken)"
    }

    // MARK: - Internals

    /// When false the file is read once; edits on disk are ignored until a manual reload.
    var liveReload = true

    private var watcher: DispatchSourceFileSystemObject?
    private var watchDescriptor: Int32 = -1

    // MARK: - Loading

    func open(_ url: URL) {
        self.url = url
        reload()
        startWatching(url)
    }

    func reload() {
        guard let url else { return }
        do {
            let text = try Self.readMarkdown(at: url)
            let result = MarkdownRenderer.render(markdown: text)
            bodyHTML = rewriteRelativeImages(in: result.html, base: url.deletingLastPathComponent())
            headings = result.headings
            wordCount = result.wordCount
            readingMinutes = result.readingMinutes
            if let dump = LaunchOptions.dumpHTMLPath {
                try? result.html.write(toFile: dump, atomically: true, encoding: .utf8)
                Log.write("html dumped to \(dump)")
            }
            lastError = nil
            lastModified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
                .contentModificationDate
            reloadToken &+= 1
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: - Watching

    private func startWatching(_ url: URL) {
        stopWatching()

        let descriptor = Darwin.open(url.path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        watchDescriptor = descriptor

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .extend, .rename, .delete, .attrib],
            queue: .main
        )

        source.setEventHandler { [weak self] in
            guard let self else { return }
            let flags = source.data
            if flags.contains(.rename) || flags.contains(.delete) {
                // Editors that save atomically replace the inode; re-arm.
                self.scheduleRescan()
            } else {
                self.scheduleRescan()
            }
        }

        source.setCancelHandler { [descriptor] in
            close(descriptor)
        }

        watcher = source
        source.resume()
    }

    private func stopWatching() {
        watcher?.cancel()
        watcher = nil
        watchDescriptor = -1
    }

    /// Coalesce burst writes (editors flush several events per save).
    private var rescanWork: DispatchWorkItem?

    private func scheduleRescan() {
        rescanWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let url = self.url else { return }
            guard self.liveReload else { return }
            self.reload()
            // Atomic saves replace the file; re-attach the watcher.
            if self.watcher == nil || self.watchDescriptor < 0 {
                self.startWatching(url)
            }
        }
        rescanWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    deinit {
        watcher?.cancel()
    }

    // MARK: - Helpers

    private static func readMarkdown(at url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        if let utf8 = String(data: data, encoding: .utf8) { return utf8 }
        if let latin = String(data: data, encoding: .isoLatin1) { return latin }
        throw CocoaError(.fileReadInapplicableStringEncoding)
    }

    /// Points `<img src="local.png">` at the asset scheme so the page can stay
    /// under a strict content-security policy.
    private func rewriteRelativeImages(in html: String, base: URL) -> String {
        let pattern = #"<img src="([^"]+)""#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return html }

        let ns = html as NSString
        let matches = regex.matches(in: html, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return html }

        var output = html
        for match in matches.reversed() {
            guard match.numberOfRanges > 1 else { continue }
            let raw = ns.substring(with: match.range(at: 1))

            if raw.hasPrefix("http://") || raw.hasPrefix("https://") ||
                raw.hasPrefix("data:") || raw.hasPrefix(WebAssets.scheme + ":") {
                continue
            }

            let decoded = raw.removingPercentEncoding ?? raw
            let resolved = URL(fileURLWithPath: decoded, relativeTo: base).standardizedFileURL
            let rewritten = "\(WebAssets.scheme)://file/\(AssetSchemeHandler.encodePath(resolved.path))"

            if let range = Range(match.range(at: 1), in: output) {
                output.replaceSubrange(range, with: rewritten)
            }
        }
        return output
    }
}
