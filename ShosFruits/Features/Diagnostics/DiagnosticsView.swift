import SwiftUI

/// Diagnostics tab: live gauges plus a report you can export and hand to support.
struct DiagnosticsView: View {
    @Environment(AppModel.self) private var app
    @State private var export: ImageExporter.Export?
    @State private var message: String?

    var body: some View {
        StudioScreen(title: "Diagnostics",
                     subtitle: "measured, not estimated") {
            gauges
            detailCard
            actions
            Disclaimer(text: "Values come from ProcessInfo, UIDevice and Mach task info. "
                       + "Nothing here is guessed or mocked.")
        }
        .sheet(item: $export) { item in
            ExportSheet(title: "Diagnostics report", data: item.data,
                        baseName: "shos-diagnostics")
        }
    }

    private var gauges: some View {
        VStack(spacing: Theme.space3) {
            HStack(spacing: Theme.space3) {
                gaugeCard(title: "Battery",
                          value: app.diagnostics.batteryLabel,
                          fraction: Double(app.diagnostics.batteryLevel),
                          tint: app.diagnostics.batteryLevel < 0.2 ? Theme.danger : Theme.accent,
                          caption: app.diagnostics.batteryStateLabel)
                gaugeCard(title: "Thermal",
                          value: app.diagnostics.thermalLabel,
                          fraction: app.diagnostics.thermalFraction,
                          tint: app.diagnostics.thermalState == .nominal ? Theme.success : Theme.warning,
                          caption: "system pressure")
            }
            HStack(spacing: Theme.space3) {
                gaugeCard(title: "Storage used",
                          value: "\(Int(app.device.usedFraction * 100))%",
                          fraction: app.device.usedFraction,
                          tint: app.device.usedFraction > 0.9 ? Theme.danger : Theme.cyan,
                          caption: app.device.freeStorageLabel + " free")
                gaugeCard(title: "Footprint",
                          value: app.diagnostics.footprintLabel,
                          fraction: min(1, Double(app.diagnostics.appFootprint) / 512_000_000),
                          tint: Theme.accent,
                          caption: "of 512 MB soft budget")
            }
        }
    }

    private func gaugeCard(title: String, value: String, fraction: Double,
                           tint: Color, caption: String) -> some View {
        Card(padding: Theme.space3) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(Theme.textTertiary)
            Text(value)
                .font(Theme.display(22))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            MetricBar(fraction: fraction, tint: tint)
            Text(caption)
                .font(.system(size: 9))
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(1)
        }
    }

    private var detailCard: some View {
        Card {
            SectionHeader(title: "Detail", subtitle: "live, 2 s cadence")
            StatRow(label: "Uptime", value: app.diagnostics.uptimeLabel)
            StatRow(label: "Resident", value: app.diagnostics.memoryLabel)
            StatRow(label: "Footprint", value: app.diagnostics.footprintLabel)
            StatRow(label: "Low power mode", value: app.diagnostics.lowPowerMode ? "on" : "off")
            StatRow(label: "Updated",
                    value: app.diagnostics.timestamp.formatted(date: .omitted, time: .standard))
            Divider().overlay(Theme.stroke)
            StatRow(label: "Chip", value: app.device.marketingName
                    + " · " + app.device.machineIdentifier)
            StatRow(label: "Machine", value: app.device.machineIdentifier)
            StatRow(label: "OS", value: "\(app.device.systemName) \(app.device.systemVersion)")
            StatRow(label: "Build", value: app.device.buildNumber)
        }
    }

    private var actions: some View {
        VStack(spacing: Theme.space2) {
            Button("Export report…") { makeReport() }
                .buttonStyle(PrimaryButtonStyle())
            Button("Refresh now") { app.refreshDevice() }
                .buttonStyle(SecondaryButtonStyle())
            if let message {
                Text(message).font(.system(size: 11)).foregroundStyle(Theme.textTertiary)
            }
        }
    }

    @MainActor
    private func makeReport() {
        let text = Diagnostics.report(device: app.device, snap: app.diagnostics)

        // The plain-text file is the real artifact: greppable, diffable, and it
        // can be attached to a bug report. The PNG is just a readable copy for
        // screenshots, so it is rendered at a height derived from the line count
        // instead of a guess.
        do {
            let textName = app.storage.uniqueName(base: "shos-diagnostics", ext: "txt",
                                                  in: .reports)
            try app.storage.writeText(text, folder: .reports, fileName: textName)
            app.addToLibrary(LibraryItem(name: textName, kind: .report, fileName: textName,
                                         byteCount: Int64(text.utf8.count)))

            let lines = text.split(separator: "\n", omittingEmptySubsequences: false).count
            let height = max(600, CGFloat(lines) * 26 + 120)
            let view = VStack(alignment: .leading, spacing: 0) {
                Text(text)
                    .font(.system(size: 15, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.92))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(40)
            .frame(width: 1240, height: height, alignment: .topLeading)
            .background(Color(hex: 0x0B0E12))

            let png = try ImageExporter.png(view,
                                            pixelSize: CGSize(width: 1240, height: height))
            message = "Saved \(textName)."
            export = ImageExporter.Export(data: png, fileName: textName + ".png",
                                          pixelSize: CGSize(width: 1240, height: height))
        } catch {
            message = error.localizedDescription
        }
    }
}

/// Capability matrix, grouped. The core educational screen of the build.
struct CapabilityExplorerView: View {
    @State private var filter: Privilege?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space4) {
                summary
                filterBar
                ForEach(CapabilityEntry.Category.allCases) { category in
                    let entries = Capabilities.entries(in: category)
                        .filter { filter == nil || $0.privilege == filter }
                    if !entries.isEmpty {
                        VStack(alignment: .leading, spacing: Theme.space2) {
                            SectionHeader(title: category.title)
                            ForEach(entries) { entry in
                                row(entry)
                            }
                        }
                    }
                }
                Disclaimer(text: "This table is the contract: anything marked privileged is not "
                           + "implemented anywhere in this app, and no button pretends otherwise.")
            }
            .padding(.horizontal, Theme.space4)
            .padding(.vertical, Theme.space4)
            .padding(.bottom, 40)
        }
        .background(Theme.backgroundGradient.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .navigationTitle("Capabilities")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var summary: some View {
        Card {
            HStack(spacing: Theme.space2) {
                ForEach(Privilege.allCases) { privilege in
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(Capabilities.counts[privilege] ?? 0)")
                            .font(Theme.display(22))
                            .foregroundStyle(privilege.tint)
                        Text(privilege.title)
                            .font(.system(size: 9))
                            .foregroundStyle(Theme.textTertiary)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var filterBar: some View {
        HStack(spacing: Theme.space2) {
            chip("All", active: filter == nil) { filter = nil }
            ForEach(Privilege.allCases) { privilege in
                chip(privilege.title, active: filter == privilege, tint: privilege.tint) {
                    filter = privilege
                }
            }
        }
    }

    private func chip(_ title: String, active: Bool, tint: Color = Theme.accent,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .foregroundStyle(active ? Color(hex: 0x0B0E12) : Theme.textSecondary)
                .background(active ? tint : Theme.panel, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func row(_ entry: CapabilityEntry) -> some View {
        Card(padding: Theme.space3) {
            HStack(alignment: .top, spacing: Theme.space3) {
                Image(systemName: entry.privilege.symbol)
                    .font(.system(size: 13))
                    .foregroundStyle(entry.privilege.tint)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(entry.note)
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        }
    }
}
