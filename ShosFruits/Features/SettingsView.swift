import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app

        return StudioScreen(title: "Settings",
                            subtitle: "appearance, modules, about") {
            Card {
                SectionHeader(title: "Appearance")
                Picker("Theme", selection: $app.settings.appearance) {
                    ForEach(Settings.Appearance.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                SectionHeader(title: "Accent", subtitle: app.settings.accent.title)
                HStack(spacing: Theme.space2) {
                    ForEach(Settings.AccentColor.allCases) { item in
                        Button { app.settings.accent = item } label: {
                            Circle()
                                .fill(item.color)
                                .frame(height: 32)
                                .overlay(Circle().strokeBorder(
                                    app.settings.accent == item ? .white : .clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Card {
                SectionHeader(title: "Behaviour")
                Toggle(isOn: $app.settings.hapticsEnabled) {
                    rowText("Haptics", "Feedback on button presses")
                }
                .tint(Theme.accent)

                Toggle(isOn: $app.settings.showCapabilityFooters) {
                    rowText("Capability footers", "Show what each screen cannot do")
                }
                .tint(Theme.accent)

                Toggle(isOn: $app.settings.useMonospacedNumbers) {
                    rowText("Monospaced numbers", "Stable digits in readouts")
                }
                .tint(Theme.accent)
            }

            Card {
                SectionHeader(title: "Storage")
                StatRow(label: "Workshop",
                        value: ByteCountFormatter.string(
                            fromByteCount: app.storage.totalWorkshopBytes, countStyle: .file))
                StatRow(label: "Library items", value: "\(app.library.items.count)")
                NavigationLink { FileWorkshopView() } label: {
                    Text("Open Files")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
            }

            Card {
                SectionHeader(title: "About")
                StatRow(label: "App", value: "ShosFruits")
                StatRow(label: "Build", value: "2.0 escalation · iOS 17+")
                StatRow(label: "Author", value: "t.me/voodynn")
                Text("Built as a course reference: every feature is either implemented with "
                     + "documented APIs or clearly marked as unavailable.")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: app.settings) { _, _ in
            app.persistSettings()
        }
    }

    private func rowText(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.system(size: 13)).foregroundStyle(Theme.textPrimary)
            Text(subtitle).font(.system(size: 10)).foregroundStyle(Theme.textTertiary)
        }
    }
}
