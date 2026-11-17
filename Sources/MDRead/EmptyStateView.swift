import SwiftUI
import UniformTypeIdentifiers

/// Shown before a document is open. Doubles as the drop target.
struct EmptyStateView: View {

    let onPick: (URL) -> Void

    @State private var isHovering = false
    @State private var recent: [URL] = []

    var body: some View {
        VStack(spacing: 22) {
            Spacer()

            Image(systemName: "doc.richtext")
                .font(.system(size: 44, weight: .ultraLight))
                .foregroundStyle(.tertiary)

            VStack(spacing: 7) {
                Text("Drop a Markdown file")
                    .font(.system(size: 19, weight: .semibold))
                Text("or press ⌘O — headings, tables, diagrams and math render as you read.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)
            }

            Button {
                pick()
            } label: {
                Text("Choose File…")
                    .padding(.horizontal, 6)
            }
            .controlSize(.large)
            .keyboardShortcut("o", modifiers: .command)

            if !recent.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Recent")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .padding(.bottom, 2)

                    ForEach(recent, id: \.self) { url in
                        Button {
                            onPick(url)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "doc.text")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                Text(url.lastPathComponent)
                                    .font(.callout)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                            .padding(.vertical, 3)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(width: 300, alignment: .leading)
                .padding(.top, 4)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
        .onAppear(perform: loadRecent)
    }

    private func pick() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText, .text]
        panel.allowsOtherFileTypes = true
        panel.canChooseDirectories = false
        panel.message = "Choose a Markdown file"
        if panel.runModal() == .OK, let url = panel.url {
            onPick(url)
        }
    }

    private func loadRecent() {
        recent = NSDocumentController.shared.recentDocumentURLs
            .filter { ["md", "markdown", "mdown", "txt"].contains($0.pathExtension.lowercased()) }
            .prefix(5)
            .map { $0 }
    }
}
