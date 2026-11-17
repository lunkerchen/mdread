import SwiftUI

struct SettingsView: View {

    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings

        TabView {
            Form {
                Section {
                    Picker("Appearance", selection: $settings.theme) {
                        ForEach(ThemeMode.allCases) { mode in
                            Label(mode.label, systemImage: mode.symbol).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Reading") {
                    HStack {
                        Text("Default size")
                        Spacer()
                        Stepper(
                            value: $settings.zoom,
                            in: 0.5...3.0,
                            step: 0.1
                        ) {
                            Text("\(Int(settings.zoom * 100))%")
                                .monospacedDigit()
                        }
                    }
                    Toggle("Show outline by default", isOn: $settings.showsSidebar)
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("Reading", systemImage: "book") }

            Form {
                Section {
                    LabeledContent("Rendering") {
                        Text("cmark-gfm via swift-markdown")
                    }
                    LabeledContent("Diagrams") {
                        Text("Mermaid 12")
                    }
                    LabeledContent("Code") {
                        Text("highlight.js 11")
                    }
                    LabeledContent("Math") {
                        Text("KaTeX 0.19")
                    }
                }
                Section {
                    Text("Everything renders locally. The reader makes no network requests.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 460, height: 340)
    }
}
