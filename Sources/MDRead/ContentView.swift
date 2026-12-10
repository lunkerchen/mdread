import SwiftUI
import WebKit
import UniformTypeIdentifiers

/// Holds the live web view so window-level commands (find, print) can reach it
/// without threading bindings through every view.
final class WebViewBox {
    weak var webView: WKWebView?
}

struct ContentView: View {

    @Environment(AppSettings.self) private var settings
    @Environment(\.openWindow) private var openWindow

    @State private var model = DocumentModel()
    @State private var box = WebViewBox()
    @State private var activeHeading: String?
    @State private var isDropTargeted = false
    @State private var showFind = false
    @State private var findText = ""
    @State private var exportError: String?
    @State private var isExporting = false

    var body: some View {
        @Bindable var settings = settings

        VStack(spacing: 0) {
            ReaderToolbar(
                title: model.url?.lastPathComponent ?? "MDRead",
                hasDocument: model.url != nil,
                isExporting: isExporting,
                onOpen: openDocument,
                onFind: { showFind.toggle() },
                onExport: exportPDF,
                onToggleSidebar: { settings.showsSidebar.toggle() },
                onReload: { model.reload() }
            )
            // The traffic lights always sit at the left, so the chrome stays LTR.
            .environment(\.layoutDirection, .leftToRight)
            Divider()

            HSplitView {
            if settings.showsSidebar && model.url != nil {
                SidebarView(
                    headings: model.headings,
                    activeID: activeHeading,
                    title: model.title,
                    subtitle: settings.t("words_min_read", ["words": "\(model.wordCount)", "min": "\(model.readingMinutes)"]),
                    onSelect: { id in
                        if let webView = box.webView {
                            scroll(webView, to: id)
                        }
                    }
                )
                .frame(minWidth: 200, idealWidth: 240, maxWidth: 360)
            }

            reader
                .frame(minWidth: 420)
            }
            .background(Color(nsColor: .textBackgroundColor))
        }
        .frame(minWidth: 720, minHeight: 480)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .top) { findOverlay.padding(.top, 46) }
        .overlay(alignment: .bottom) { if settings.showsStatusBar { statusBar } }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers)
        }
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
                    .padding(10)
                    .allowsHitTesting(false)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .mdreadOpenFile)) { note in
            if let url = note.object as? URL {
                model.open(url)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .mdreadRequestOpen)) { _ in
            openDocument()
        }
        .onReceive(NotificationCenter.default.publisher(for: .mdreadRequestExport)) { _ in
            exportPDF()
        }
        .onReceive(NotificationCenter.default.publisher(for: .mdreadRequestReload)) { _ in
            model.reload()
        }
        .onReceive(NotificationCenter.default.publisher(for: .mdreadRequestFind)) { _ in
            showFind.toggle()
        }
        .alert(settings.t("export_failed"), isPresented: .constant(exportError != nil)) {
            Button(settings.t("ok")) { exportError = nil }
        } message: {
            Text(exportError ?? "")
        }
        .preferredColorScheme(settings.theme.colorScheme)
        .environment(\.layoutDirection, settings.language.isRTL ? .rightToLeft : .leftToRight)
        .onChange(of: settings.language) { _, _ in model.reload() }
        .onChange(of: settings.liveReload, initial: true) { _, value in
            model.liveReload = value
        }
        .onChange(of: model.url) { _, url in
            if let url { settings.lastDocumentPath = url.path }
        }
        .onAppear {
            Log.write("ContentView appeared")
            if let path = LaunchOptions.settingsSnapshotPath {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    SettingsSnapshot.write(settings: settings, to: path)
                }
            }
            if let pending = PendingFile.drain() {
                model.open(pending)
            } else if settings.reopenLastDocument,
                      let path = settings.lastDocumentPath,
                      FileManager.default.fileExists(atPath: path) {
                model.open(URL(fileURLWithPath: path))
            }
            // Launch order is not guaranteed; re-check once the run loop settles.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                if model.requestedURL == nil, let late = PendingFile.drain() {
                    Log.write("late drain")
                    model.open(late)
                }
            }
        }
    }

    // MARK: - Reader

    @ViewBuilder
    private var reader: some View {
        if model.requestedURL == nil {
            EmptyStateView { url in
                model.open(url)
            }
        } else if model.url == nil {
            Color.clear // the first file is still being parsed
        } else {
            MarkdownWebView(
                model: model,
                zoom: settings.zoom,
                theme: settings.theme,
                typography: settings.typographyScript,
                box: box,
                onActiveHeading: { activeHeading = $0 },
                onExternalLink: { url in
                    if url.isFileURL {
                        if let file = MarkdownFile.document(at: url) { model.open(file) }
                        return
                    }
                    guard let scheme = url.scheme?.lowercased(),
                          ["http", "https", "mailto"].contains(scheme) else { return }
                    NSWorkspace.shared.open(url)
                },
                onReady: {}
            )
        }
    }

    // MARK: - Find

    @ViewBuilder
    private var findOverlay: some View {
        if showFind {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(settings.t("find_placeholder"), text: $findText)
                    .textFieldStyle(.plain)
                    .frame(width: 200)
                    .onSubmit { runFind(forward: true) }
                Button {
                    runFind(forward: false)
                } label: {
                    Image(systemName: "chevron.up")
                }
                .buttonStyle(.borderless)
                Button {
                    runFind(forward: true)
                } label: {
                    Image(systemName: "chevron.down")
                }
                .buttonStyle(.borderless)
                Button {
                    showFind = false
                    clearFind()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .shadow(radius: 8, y: 3)
            .padding(.top, 10)
        }
    }

    // MARK: - Status

    @ViewBuilder
    private var statusBar: some View {
        if model.url != nil {
            HStack(spacing: 10) {
                Text(model.url?.path ?? "")
                    .truncationMode(.middle)
                    .lineLimit(1)
                Spacer(minLength: 12)
                Text(settings.t("words_min", ["words": "\(model.wordCount)", "min": "\(model.readingMinutes)"]))
                if let error = model.lastError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                } else if let date = model.lastModified {
                    Text(settings.t("updated", ["time": date.formatted(date: .omitted, time: .shortened)]))
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(.bar)
            .overlay(alignment: .top) { Divider() }
        }
    }

    // MARK: - Actions

    private func openDocument() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText, .text]
        panel.allowsOtherFileTypes = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = settings.t("choose_md")

        if panel.runModal() == .OK, let url = panel.url {
            model.open(url)
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            DispatchQueue.main.async { model.open(url) }
        }
        return true
    }

    private func scroll(_ webView: WKWebView, to id: String) {
        let escaped = id
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
        webView.evaluateJavaScript("window.mdreadScrollTo && window.mdreadScrollTo('\(escaped)');")
        activeHeading = id
    }

    private func runFind(forward: Bool) {
        guard let webView = box.webView, !findText.isEmpty else { return }
        let configuration = WKFindConfiguration()
        configuration.backwards = !forward
        configuration.caseSensitive = false
        configuration.wraps = true
        webView.find(findText, configuration: configuration) { _ in }
    }

    private func clearFind() {
        guard let webView = box.webView else { return }
        webView.evaluateJavaScript("window.getSelection().removeAllRanges();")
    }

    private func exportPDF() {
        // While another file is being parsed, it could replace this one behind the panel.
        guard model.url != nil, model.url == model.requestedURL else { return }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = model.title + ".pdf"
        panel.message = settings.t("export_msg")

        guard panel.runModal() == .OK, let destination = panel.url else { return }

        isExporting = true
        let capturedModel = model
        let theme = settings.theme

        Task { @MainActor in
            defer { isExporting = false }
            do {
                try await PDFExporter.export(model: capturedModel, theme: theme, to: destination)
            } catch {
                exportError = error.localizedDescription
            }
        }
    }
}

extension Notification.Name {
    static let mdreadOpenFile = Notification.Name("mdread.openFile")
}
