import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app

        return List {
            Section {
                Picker("Theme", selection: $app.settings.appearance) {
                    ForEach(Settings.Appearance.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }

                Picker("Accent", selection: $app.settings.accent) {
                    ForEach(Settings.AccentColor.allCases) { item in
                        Label(item.title, systemImage: "circle.fill")
                            .foregroundStyle(item.color)
                            .tag(item)
                    }
                }
            } header: {
                Text("Appearance")
            }

            Section {
                Toggle("Haptics", isOn: $app.settings.hapticsEnabled)
                Toggle("Capability footers", isOn: $app.settings.showCapabilityFooters)
                Toggle("Monospaced numbers", isOn: $app.settings.useMonospacedNumbers)
            } header: {
                Text("Behaviour")
            } footer: {
                Text("Capability footers show, on every screen, what iOS does not let the app do. Off once you have read it.")
            }

            Section {
                StatRow(label: "Workshop",
                        value: ByteCountFormatter.string(
                            fromByteCount: app.storage.totalWorkshopBytes,
                            countStyle: .file))
                StatRow(label: "Library items", value: "\(app.library.items.count)")
            } header: {
                Text("Storage")
            }

            Section {
                StatRow(label: "App", value: "ShosFruits")
                StatRow(label: "Build", value: "2.0 · iOS 17+")
                Link(destination: URL(string: "https://t.me/voodynn")!) {
                    Label("Author", systemImage: "paperplane")
                        .foregroundStyle(Color.accentColor)
                }
            } header: {
                Text("About")
            } footer: {
                Text("Every feature is either implemented with documented APIs or clearly marked as unavailable.")
            }
        }
        .navigationTitle("Settings")
        .onChange(of: app.settings) { _, _ in
            app.persistSettings()
        }
    }
}
