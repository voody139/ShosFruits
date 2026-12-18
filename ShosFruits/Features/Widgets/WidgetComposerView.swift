import SwiftUI
import WidgetKit

/// Widget Composer. Form-style list; every change reloads the live timelines so
/// the widget on the home screen actually updates.
struct WidgetComposerView: View {
    @AppStorage(SharedConfig.Key.widgetStyle, store: SharedConfig.store)
    private var styleRaw: String = WidgetStyle.ring.rawValue

    @AppStorage(SharedConfig.Key.widgetTitle, store: SharedConfig.store)
    private var title: String = "ShosFruits"

    @AppStorage(SharedConfig.Key.widgetMetric, store: SharedConfig.store)
    private var metricRaw: String = WidgetMetric.storage.rawValue

    @AppStorage(SharedConfig.Key.widgetAccent, store: SharedConfig.store)
    private var accentRaw: String = Settings.AccentColor.lime.rawValue

    private var style: WidgetStyle {
        WidgetStyle(rawValue: styleRaw) ?? .ring
    }

    private var metric: WidgetMetric {
        WidgetMetric(rawValue: metricRaw) ?? .storage
    }

    private var accent: Color {
        (Settings.AccentColor(rawValue: accentRaw) ?? .lime).color
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    WidgetPreviewCard(style: style, metric: metric,
                                      accent: accent, title: title, size: .small)
                        .frame(width: 148, height: 148)

                    WidgetPreviewCard(style: style, metric: metric,
                                      accent: accent, title: title, size: .medium)
                        .frame(height: 148)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section("Appearance") {
                Picker("Style", selection: $styleRaw) {
                    ForEach(WidgetStyle.allCases) { item in
                        Text(item.title).tag(item.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Metric", selection: $metricRaw) {
                    ForEach(WidgetMetric.allCases) { item in
                        Text(item.title).tag(item.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Accent", selection: $accentRaw) {
                    ForEach(Settings.AccentColor.allCases) { item in
                        Text(item.title).tag(item.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                TextField("Title", text: $title)
            }

            Section("Add it to the home screen") {
                step(1, "Long-press the home screen, tap the + button.")
                step(2, "Find ShosFruits in the widget gallery.")
                step(3, "Pick small or medium, then place it.")
                step(4, "Reopen this screen to change what it shows.")
            } footer: {
                Text("WidgetKit refreshes on the system's schedule, not on demand.")
            }
        }
        .navigationTitle("Widget Composer")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: styleRaw) { _, _ in reload() }
        .onChange(of: metricRaw) { _, _ in reload() }
        .onChange(of: accentRaw) { _, _ in reload() }
        .onChange(of: title) { _, _ in reload() }
    }

    private func step(_ index: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(index)")
                .font(.caption.weight(.bold))
                .frame(width: 20, height: 20)
                .background(Color.accentColor.opacity(0.15), in: Circle())
                .foregroundStyle(Color.accentColor)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }

    private func reload() {
        WidgetCenter.shared.reloadAllTimelines()
    }
}
