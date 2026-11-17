import SwiftUI

struct SettingsView: View {

    @Environment(AppSettings.self) private var settings

    var body: some View {
        TabView {
            general.tabItem { Label("General", systemImage: "gearshape") }
            reading.tabItem { Label("Reading", systemImage: "textformat.size") }
            about.tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 500, height: 440)
    }

    // MARK: General

    private var general: some View {
        @Bindable var settings = settings

        return Form {
            Section("Appearance") {
                Picker("Theme", selection: $settings.theme) {
                    ForEach(ThemeMode.allCases) { mode in
                        Label(mode.label, systemImage: mode.symbol).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Window") {
                Toggle("Show outline sidebar", isOn: $settings.showsSidebar)
                Toggle("Show status bar", isOn: $settings.showsStatusBar)
                Toggle("Reopen last document at launch", isOn: $settings.reopenLastDocument)
            }

            Section("Files") {
                Toggle("Reload automatically when the file changes", isOn: $settings.liveReload)
            }

            Section {
                HStack {
                    Spacer()
                    Button("Reset All Settings", role: .destructive) { settings.resetAll() }
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: Reading

    private var reading: some View {
        @Bindable var settings = settings

        return Form {
            Section("Typography") {
                Picker("Font", selection: $settings.fontFamily) {
                    ForEach(BodyFont.allCases) { Text($0.label).tag($0) }
                }

                LabeledContent("Text size") {
                    HStack {
                        Slider(value: $settings.fontSize, in: 12...24, step: 0.5)
                            .frame(width: 170)
                        Text("\(settings.fontSize, specifier: "%.1f") px")
                            .monospacedDigit()
                            .frame(width: 56, alignment: .trailing)
                    }
                }

                LabeledContent("Line height") {
                    HStack {
                        Slider(value: $settings.lineHeight, in: 1.3...2.4, step: 0.05)
                            .frame(width: 170)
                        Text("\(settings.lineHeight, specifier: "%.2f")")
                            .monospacedDigit()
                            .frame(width: 56, alignment: .trailing)
                    }
                }

                Picker("Line length", selection: $settings.contentWidth) {
                    ForEach(ContentWidth.allCases) { Text($0.label).tag($0) }
                }
            }

            Section("Zoom") {
                LabeledContent("Default zoom") {
                    Stepper(value: $settings.zoom, in: 0.5...3.0, step: 0.1) {
                        Text("\(Int((settings.zoom * 100).rounded()))%").monospacedDigit()
                    }
                }
            }

            Section {
                HStack {
                    Text("Changes apply to open documents immediately.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Reset Reading") { settings.resetReading() }
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: About

    private var about: some View {
        Form {
            Section("Rendering") {
                LabeledContent("Markdown") { Text("cmark-gfm via swift-markdown") }
                LabeledContent("Diagrams") { Text("Mermaid 12") }
                LabeledContent("Code") { Text("highlight.js 11") }
                LabeledContent("Math") { Text("KaTeX 0.19") }
            }
            Section {
                LabeledContent("Version") { Text(version) }
                Text("Everything renders locally. The reader makes no network requests.")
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
