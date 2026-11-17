import SwiftUI

/// Window chrome. Drawn in-window rather than through `.toolbar` so the layout
/// is identical whether the window came from SwiftUI's scene or the manual
/// fallback, and so the traffic-light inset is explicit.
struct ReaderToolbar: View {

    @Environment(AppSettings.self) private var settings

    let title: String
    let hasDocument: Bool
    let isExporting: Bool

    var onOpen: () -> Void
    var onFind: () -> Void
    var onExport: () -> Void
    var onToggleSidebar: () -> Void
    var onReload: () -> Void

    var body: some View {
        @Bindable var settings = settings

        HStack(spacing: 10) {
            // Traffic-light gutter.
            Spacer().frame(width: 68)

            Button(action: onToggleSidebar) {
                Image(systemName: "sidebar.left")
                    .font(.system(size: 12.5, weight: .medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(hasDocument ? .secondary : .tertiary)
            .disabled(!hasDocument)
            .help(settings.t("help_outline") + " (⌥⌘S)")

            Text(title)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer(minLength: 8)

            if hasDocument {
                Button(action: onReload) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(settings.t("help_reload") + " (⌘R)")

                Button(action: onFind) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12.5, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help(settings.t("help_find") + " (⌘F)")

                zoomControl
                themeMenu

                Button(action: onExport) {
                    Image(systemName: "arrow.down.doc")
                        .font(.system(size: 12.5, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(isExporting ? .tertiary : .secondary)
                .disabled(isExporting)
                .help(settings.t("help_export") + " (⇧⌘P)")
            }

            Button(action: onOpen) {
                Image(systemName: "folder")
                    .font(.system(size: 12.5, weight: .medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .help(settings.t("help_open") + " (⌘O)")
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(.bar)
    }

    private var zoomControl: some View {
        @Bindable var settings = settings

        return HStack(spacing: 1) {
            Button {
                settings.zoomOut()
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: 18, height: 20)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)

            Text("\(Int(settings.zoom * 100))%")
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 38)

            Button {
                settings.zoomIn()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: 18, height: 20)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 3)
        .background(
            RoundedRectangle(cornerRadius: 5)
                .fill(Color.primary.opacity(0.05))
        )
    }

    private var themeMenu: some View {
        @Bindable var settings = settings

        return Menu {
            ForEach(ThemeMode.allCases) { mode in
                Button {
                    settings.theme = mode
                } label: {
                    Label(settings.t(mode.labelKey), systemImage: mode.symbol)
                }
            }
        } label: {
            Image(systemName: settings.theme.symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: 22)
        .help(settings.t("sec_appearance"))
    }
}
