import SwiftUI

struct SettingsView: View {

    @Environment(AppSettings.self) private var settings
    @State private var tab = LaunchOptions.settingsTab

    var body: some View {
        TabView(selection: $tab) {
            general.tabItem { Label(settings.t("tab_general"), systemImage: "gearshape") }.tag(0)
            reading.tabItem { Label(settings.t("tab_reading"), systemImage: "textformat.size") }.tag(1)
            about.tabItem { Label(settings.t("tab_about"), systemImage: "info.circle") }.tag(2)
        }
        .frame(width: 500, height: 520)
        .environment(\.layoutDirection, settings.language.isRTL ? .rightToLeft : .leftToRight)
    }

    // MARK: General

    private var general: some View {
        @Bindable var settings = settings

        return Form {
            Section(settings.t("sec_language")) {
                Picker(settings.t("sec_language"), selection: $settings.language) {
                    Text(settings.t("theme_system")).tag(AppLanguage.system)
                    Divider()
                    ForEach(AppLanguage.allCases.filter { $0 != .system }) { lang in
                        Text(lang.nativeName ?? "").tag(lang)
                    }
                }
                Text(settings.t("language_note"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Section(settings.t("sec_appearance")) {
                Picker(settings.t("theme"), selection: $settings.theme) {
                    ForEach(ThemeMode.allCases) { mode in
                        Label(settings.t(mode.labelKey), systemImage: mode.symbol).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section(settings.t("sec_window")) {
                Toggle(settings.t("show_sidebar"), isOn: $settings.showsSidebar)
                Toggle(settings.t("show_statusbar"), isOn: $settings.showsStatusBar)
                Toggle(settings.t("reopen_last"), isOn: $settings.reopenLastDocument)
            }

            Section(settings.t("sec_files")) {
                Toggle(settings.t("live_reload"), isOn: $settings.liveReload)
            }

            Section {
                HStack {
                    Spacer()
                    Button(settings.t("reset_all"), role: .destructive) { settings.resetAll() }
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: Reading

    private var reading: some View {
        @Bindable var settings = settings

        return Form {
            Section(settings.t("sec_typography")) {
                Picker(settings.t("font"), selection: $settings.fontFamily) {
                    ForEach(BodyFont.allCases) { Text(settings.t($0.labelKey)).tag($0) }
                }

                LabeledContent(settings.t("text_size")) {
                    HStack {
                        Slider(value: $settings.fontSize, in: 12...24, step: 0.5)
                            .frame(width: 170)
                        Text("\(settings.fontSize, specifier: "%.1f") px")
                            .monospacedDigit()
                            .frame(width: 56, alignment: .trailing)
                    }
                }

                LabeledContent(settings.t("line_height")) {
                    HStack {
                        Slider(value: $settings.lineHeight, in: 1.3...2.4, step: 0.05)
                            .frame(width: 170)
                        Text("\(settings.lineHeight, specifier: "%.2f")")
                            .monospacedDigit()
                            .frame(width: 56, alignment: .trailing)
                    }
                }

                Picker(settings.t("line_length"), selection: $settings.contentWidth) {
                    ForEach(ContentWidth.allCases) { Text(settings.t($0.labelKey)).tag($0) }
                }
            }

            Section(settings.t("sec_zoom")) {
                LabeledContent(settings.t("default_zoom")) {
                    Stepper(value: $settings.zoom, in: 0.5...3.0, step: 0.1) {
                        Text("\(Int((settings.zoom * 100).rounded()))%").monospacedDigit()
                    }
                }
            }

            Section {
                HStack {
                    Text(settings.t("reading_note"))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(settings.t("reset_reading")) { settings.resetReading() }
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: About

    private var about: some View {
        Form {
            Section(settings.t("sec_rendering")) {
                LabeledContent("Markdown") { Text("cmark-gfm via swift-markdown") }
                LabeledContent(settings.t("diagrams")) { Text("Mermaid 12") }
                LabeledContent(settings.t("code")) { Text("highlight.js 11") }
                LabeledContent(settings.t("math")) { Text("KaTeX 0.19") }
            }
            Section {
                LabeledContent(settings.t("version")) { Text(version) }
                Text(settings.t("local_note"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}
