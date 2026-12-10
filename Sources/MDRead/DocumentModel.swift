import Foundation
import Observation
import AppKit

/// Owns the open document: reads it, renders it, watches it on disk.
@Observable
final class DocumentModel {

    // MARK: - Published state

    /// The file the user asked for. `url` and the content follow together once it is parsed.
    private(set) var requestedURL: URL?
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

    /// One load at a time, so results arrive in order; opening another file cancels it.
    private var loading: Task<Void, Never>?
    /// The file may have changed after the current load read it.
    private var reloadAgain = false

    // MARK: - Loading

    func open(_ url: URL) {
        rescanWork?.cancel()
        if url != requestedURL {
            loading?.cancel()
            loading = nil
        }
        requestedURL = url
        startWatching(url)
        reload()
    }

    func reload() {
        guard let requestedURL else { return }
        guard loading == nil else {
            reloadAgain = true
            return
        }
        loading = Task { @MainActor [weak self] in
            repeat {
                self?.reloadAgain = false
                let result = await Self.load(requestedURL)
                guard let self, !Task.isCancelled else { return }
                self.show(result, of: requestedURL)
            } while self?.reloadAgain == true
            self?.loading = nil
        }
    }

    private func show(_ result: Result<Loaded, Error>, of url: URL) {
        let isNewFile = self.url != url
        self.url = url
        switch result {
        case .success(let loaded):
            bodyHTML = loaded.bodyHTML
            headings = loaded.rendered.headings
            wordCount = loaded.rendered.wordCount
            readingMinutes = loaded.rendered.readingMinutes
            lastError = nil
            lastModified = loaded.lastModified
            reloadToken &+= 1
        case .failure(let error):
            lastError = error.localizedDescription
            guard isNewFile else { return }
            // Never show the previous document under this file's name.
            bodyHTML = ""
            headings = []
            wordCount = 0
            readingMinutes = 0
            lastModified = nil
        }
    }

    private struct Loaded {
        var bodyHTML: String
        var rendered: MarkdownRenderer.Result
        var lastModified: Date?
    }

    /// Reads and parses off the main thread, so a large file cannot freeze the window.
    private static func load(_ url: URL) async -> Result<Loaded, Error> {
        await withCheckedContinuation { continuation in
            let thread = Thread {
                continuation.resume(returning: Result {
                    let rendered = MarkdownRenderer.render(markdown: try MarkdownFile.read(url))
                    if let dump = LaunchOptions.dumpHTMLPath {
                        try? rendered.html.write(toFile: dump, atomically: true, encoding: .utf8)
                        Log.write("html dumped to \(dump)")
                    }
                    return Loaded(
                        bodyHTML: rewriteRelativeImages(in: rendered.html, base: url.deletingLastPathComponent()),
                        rendered: rendered,
                        lastModified: (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
                            .contentModificationDate
                    )
                })
            }
            // Rendering recurses per nesting level; the 512 KB of a Task or queue
            // thread overflows on documents the main thread's 8 MB can take.
            thread.stackSize = 8 << 20
            thread.qualityOfService = .userInitiated
            thread.start()
        }
    }

    // MARK: - Watching

    private func startWatching(_ url: URL) {
        stopWatching()

        let descriptor = Darwin.open(url.path, O_EVTONLY)
        guard descriptor >= 0 else { return }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .extend, .rename, .delete, .attrib],
            queue: .main
        )

        source.setEventHandler { [weak self] in
            self?.scheduleRescan(after: 0.12)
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
    }

    /// Coalesce burst writes (editors flush several events per save).
    private var rescanWork: DispatchWorkItem?

    private func scheduleRescan(after delay: TimeInterval) {
        rescanWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let url = self.requestedURL else { return }
            // Atomic saves replace the file, so always re-attach to whatever is at
            // the path now, and before reading so that no later save is missed.
            self.startWatching(url)
            if self.liveReload { self.reload() }
            // Deleted or mid-replace: look again until the file is back.
            if self.watcher == nil { self.scheduleRescan(after: 1) }
        }
        rescanWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    deinit {
        watcher?.cancel()
    }

    // MARK: - Helpers

    /// Points `<img src="local.png">` at the asset scheme so the page can stay
    /// under a strict content-security policy.
    private static func rewriteRelativeImages(in html: String, base: URL) -> String {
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
