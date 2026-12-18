import SwiftUI
import WidgetKit

/// Shared widget configuration.
///
/// The app and the widget extension read and write the same defaults suite, so
/// the composer screen genuinely drives the widget on the home screen.
enum SharedConfig {
    static let appGroup = "group.com.shosfruits.app"
    static let store: UserDefaults = UserDefaults(suiteName: appGroup) ?? .standard

    enum Key {
        static let widgetStyle = "shos.widget.style"
        static let widgetTitle = "shos.widget.title"
        static let widgetMetric = "shos.widget.metric"
        static let widgetAccent = "shos.widget.accent"
    }
}

enum WidgetStyle: String, CaseIterable, Identifiable {
    case ring, bars, minimal

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ring: "Ring"
        case .bars: "Bars"
        case .minimal: "Text"
        }
    }
}

enum WidgetMetric: String, CaseIterable, Identifiable {
    case storage, battery, memory

    var id: String { rawValue }

    var title: String {
        switch self {
        case .storage: "Storage"
        case .battery: "Battery"
        case .memory: "Memory"
        }
    }
}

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

            Section {
                step(1, "Long-press the home screen, tap the + button.")
                step(2, "Find ShosFruits in the widget gallery.")
                step(3, "Pick small or medium, then place it.")
                step(4, "Reopen this screen to change what it shows.")
            } header: {
                Text("Add it to the home screen")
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

// MARK: - Preview card

/// Mirrors what the widget extension draws, in-app. The real widget is in the
/// ShosFruitsWidget target and reads the same keys.
struct WidgetPreviewCard: View {
    var style: WidgetStyle
    var metric: WidgetMetric
    var accent: Color
    var title: String
    var size: WidgetPreviewSize

    enum WidgetPreviewSize { case small, medium }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                )

            content
                .padding(14)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch size {
        case .small:
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                visual(fraction: 0.62, value: sampleValue)
            }
        case .medium:
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(metric.title)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                    Spacer()
                    Text(sampleValue)
                        .font(.title2.weight(.bold).monospacedDigit())
                }
                visual(fraction: 0.62, value: sampleValue)
                    .frame(width: 70)
            }
        }
    }

    @ViewBuilder
    private func visual(fraction: Double, value: String) -> some View {
        switch style {
        case .ring:
            ZStack {
                Circle().stroke(Color.primary.opacity(0.08), lineWidth: 6)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if size == .small {
                    Text(value)
                        .font(.subheadline.weight(.bold).monospacedDigit())
                }
            }
            .frame(width: 60, height: 60)
        case .bars:
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(0..<5, id: \.self) { index in
                    Capsule()
                        .fill(accent.opacity(0.35 + Double(index) * 0.16))
                        .frame(width: 7, height: CGFloat(12 + index * 9) * fraction)
                }
            }
        case .minimal:
            VStack(alignment: .trailing, spacing: 2) {
                Text(value)
                    .font(.body.weight(.bold).monospacedDigit())
                    .foregroundStyle(accent)
                Text(metric.title.lowercased())
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private var sampleValue: String {
        switch metric {
        case .storage: "62%"
        case .battery: "74%"
        case .memory: "1.2G"
        }
    }
}
