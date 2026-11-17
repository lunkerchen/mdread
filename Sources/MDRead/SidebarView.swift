import SwiftUI

/// The outline. Headings are indented by level and the active one tracks the
/// scroll position reported by the page.
struct SidebarView: View {

    @Environment(AppSettings.self) private var settings

    let headings: [MarkdownRenderer.Section]
    let activeID: String?
    let title: String
    let subtitle: String
    let onSelect: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()

            if headings.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(settings.t("no_headings"))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Text(.init(settings.t("no_headings_hint")))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 1) {
                            ForEach(headings) { heading in
                                row(heading)
                                    .id(heading.id)
                            }
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, 8)
                    }
                    .onChange(of: activeID) { _, newValue in
                        guard let newValue else { return }
                        withAnimation(.easeOut(duration: 0.18)) {
                            proxy.scrollTo(newValue, anchor: .center)
                        }
                    }
                }
            }
        }
        .background(Color(nsColor: .underPageBackgroundColor))
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(width: 1)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.headline)
                .lineLimit(2)
                .truncationMode(.middle)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ heading: MarkdownRenderer.Section) -> some View {
        let isActive = heading.id == activeID
        let indent = CGFloat(max(0, min(heading.level, 4) - 1)) * 11

        return Button {
            onSelect(heading.id)
        } label: {
            HStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(isActive ? Color.accentColor : .clear)
                    .frame(width: 2.5, height: 15)

                Text(heading.text.isEmpty ? settings.t("untitled") : heading.text)
                    .font(font(for: heading.level))
                    .foregroundStyle(isActive ? Color.primary : Color.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .padding(.leading, 8)
                Spacer(minLength: 0)
            }
            .padding(.leading, indent)
            .padding(.vertical, 4)
            .padding(.trailing, 6)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isActive ? Color.accentColor.opacity(0.1) : .clear)
            )
        }
        .buttonStyle(.plain)
    }

    private func font(for level: Int) -> Font {
        switch level {
        case 1: return .system(size: 12.5, weight: .semibold)
        case 2: return .system(size: 12, weight: .medium)
        default: return .system(size: 11.5, weight: .regular)
        }
    }
}
