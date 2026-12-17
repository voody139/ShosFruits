import SwiftUI
import WidgetKit

/// Widget Composer. Configures the shared widget without leaving the app: the
/// user picks what the widget shows, then the widget extension reads the same
/// shared defaults.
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
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space4) {
                preview
                options
                instructions
                Disclaimer(text: "WidgetKit refreshes on the system's schedule, not on demand. "
                           + "The preview above mirrors exactly what the extension draws.")
            }
            .padding(.horizontal, Theme.space4)
            .padding(.vertical, Theme.space4)
            .padding(.bottom, 40)
        }
        .background(Theme.backgroundGradient.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .navigationTitle("Widget Composer")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: styleRaw) { _, _ in reload() }
        .onChange(of: metricRaw) { _, _ in reload() }
        .onChange(of: accentRaw) { _, _ in reload() }
        .onChange(of: title) { _, _ in reload() }
    }

    private var preview: some View {
        HStack(spacing: Theme.space3) {
            WidgetPreviewCard(style: style, metric: metric,
                              accent: accent, title: title, size: .small)
                .frame(width: 150, height: 150)

            WidgetPreviewCard(style: style, metric: metric,
                              accent: accent, title: title, size: .medium)
                .frame(height: 150)
        }
    }

    private var options: some View {
        Card {
            SectionHeader(title: "Appearance")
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

            HStack {
                Text("Title").font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
                Spacer()
            }
            TextField("Title", text: $title)
                .textFieldStyle(.plain)
                .padding(Theme.space3)
                .background(Theme.panelRaised, in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private var instructions: some View {
        Card {
            SectionHeader(title: "Add it to the home screen")
            VStack(alignment: .leading, spacing: 6) {
                step(1, "Long-press the home screen, tap the + button.")
                step(2, "Find ShosFruits in the widget gallery.")
                step(3, "Pick small or medium, then place it.")
                step(4, "Reopen this screen to change what it shows.")
            }
        }
    }

    private func step(_ index: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: Theme.space2) {
            Text("\(index)")
                .font(.system(size: 10, weight: .bold))
                .frame(width: 18, height: 18)
                .background(accent.opacity(0.2), in: Circle())
                .foregroundStyle(accent)
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func reload() {
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: - Shared widget model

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

// MARK: - Preview card (also used by the widget extension)

struct WidgetPreviewCard: View {
    var style: WidgetStyle
    var metric: WidgetMetric
    var accent: Color
    var title: String
    var size: PreviewSize

    enum PreviewSize { case small, medium }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x141A21), Color(hex: 0x0C1014)],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.09), lineWidth: 1)
                )

            content
                .padding(16)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch size {
        case .small:
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
                Spacer()
                visual(fraction: 0.62, value: sampleValue)
            }
        case .medium:
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.65))
                    Text(metric.title)
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.35))
                    Spacer()
                    Text(sampleValue)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                visual(fraction: 0.62, value: sampleValue)
                    .frame(width: 72)
            }
        }
    }

    @ViewBuilder
    private func visual(fraction: Double, value: String) -> some View {
        switch style {
        case .ring:
            ZStack {
                Circle().stroke(Color.white.opacity(0.08), lineWidth: 6)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if size == .small {
                    Text(value)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: size == .small ? 62 : 60, height: size == .small ? 62 : 60)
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
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
                Text(metric.title.lowercased())
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.4))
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
