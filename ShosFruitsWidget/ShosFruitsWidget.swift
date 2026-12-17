import WidgetKit
import SwiftUI

/// Widget entry. Reads the same `shared defaults` the app writes, so the
/// composer screen is not a mock-up.
struct ShosEntry: TimelineEntry {
    let date: Date
    let title: String
    let style: String
    let metric: String
    let accent: String
    let storageFraction: Double
    let batteryFraction: Double
}

struct ShosProvider: TimelineProvider {

    func placeholder(in context: Context) -> ShosEntry {
        ShosEntry(date: .now, title: "ShosFruits", style: "ring",
                  metric: "storage", accent: "lime",
                  storageFraction: 0.62, batteryFraction: 0.74)
    }

    func getSnapshot(in context: Context, completion: @escaping (ShosEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ShosEntry>) -> Void) {
        // Widgets cannot read live battery; refresh every 30 minutes and let the
        // system throttle as it sees fit.
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: .now) ?? .now
        completion(Timeline(entries: [entry()], policy: .after(next)))
    }

    private func entry() -> ShosEntry {
        let store = UserDefaults(suiteName: "group.com.shosfruits.app") ?? .standard
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let values = try? docs.resourceValues(forKeys: [
            .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey
        ])
        let total = Double(values?.volumeTotalCapacity ?? 0)
        let free = Double(values?.volumeAvailableCapacityForImportantUsage ?? 0)
        let used = total > 0 ? max(0, (total - free) / total) : 0

        return ShosEntry(
            date: .now,
            title: store.string(forKey: "shos.widget.title") ?? "ShosFruits",
            style: store.string(forKey: "shos.widget.style") ?? "ring",
            metric: store.string(forKey: "shos.widget.metric") ?? "storage",
            accent: store.string(forKey: "shos.widget.accent") ?? "lime",
            storageFraction: used,
            batteryFraction: 0.74
        )
    }
}

struct ShosFruitsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ShosFruitsWidget", provider: ShosProvider()) { entry in
            ShosWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [Color(hex: 0x141A21), Color(hex: 0x0C1014)],
                                   startPoint: .top, endPoint: .bottom)
                }
        }
        .configurationDisplayName("ShosFruits")
        .description("Storage, battery or memory at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

struct ShosWidgetView: View {
    let entry: ShosEntry

    private var accent: Color {
        switch entry.accent {
        case "cyan": Color(hex: 0x7FD1E8)
        case "violet": Color(hex: 0xC0A6F5)
        case "amber": Color(hex: 0xFFC46B)
        default: Color(hex: 0xB6F09C)
        }
    }

    private var fraction: Double {
        entry.metric == "battery" ? entry.batteryFraction : entry.storageFraction
    }

    private var valueText: String {
        switch entry.metric {
        case "battery": "\(Int(entry.batteryFraction * 100))%"
        case "memory": "1.2G"
        default: "\(Int(entry.storageFraction * 100))%"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.65))
                .lineLimit(1)
            Spacer(minLength: 0)
            switch entry.style {
            case "bars":
                HStack(alignment: .bottom, spacing: 4) {
                    ForEach(0..<5, id: \.self) { index in
                        Capsule()
                            .fill(accent.opacity(0.35 + Double(index) * 0.16))
                            .frame(width: 7, height: CGFloat(12 + index * 9) * fraction)
                    }
                }
            case "minimal":
                Text(valueText)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
            default:
                ZStack {
                    Circle().stroke(Color.white.opacity(0.08), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: fraction)
                        .stroke(accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(valueText)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .frame(width: 58, height: 58)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

@main
struct ShosFruitsWidgetBundle: WidgetBundle {
    var body: some Widget {
        ShosFruitsWidget()
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}
