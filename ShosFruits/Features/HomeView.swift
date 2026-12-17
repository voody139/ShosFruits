import SwiftUI

/// Dashboard. The point of this screen in a course build: every number is real,
/// and the capability strip underneath says plainly that this app cannot take
/// over the device.
struct HomeView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        StudioScreen(title: "ShosFruits",
                     subtitle: "Customization studio · device inspector") {
            deviceCard
            runtimeCard
            quickActions
            capabilityStrip
            ModuleGrid()
            Disclaimer(text: "Every screen here uses public iOS APIs. "
                       + "Privileged features are listed as unavailable instead of faked.")
        }
        .refreshable { app.refreshDevice() }
    }

    private var deviceCard: some View {
        Card {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(app.device.marketingName)
                        .font(Theme.display(24))
                        .foregroundStyle(Theme.textPrimary)
                    Text(app.device.systemName + " " + app.device.systemVersion
                         + " · " + app.device.machineIdentifier)
                        .font(Theme.mono(11))
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                Image(systemName: "iphone.gen3")
                    .font(.system(size: 26))
                    .foregroundStyle(Theme.accent)
            }

            Divider().overlay(Theme.stroke)

            StatRow(label: "Kernel", value: app.device.kernel)
            StatRow(label: "Cores", value: "\(app.device.activeProcessorCount) active / "
                    + "\(app.device.processorCount) total")
            StatRow(label: "Memory", value: app.device.memoryLabel)
            StatRow(label: "Screen", value: "\(app.device.screenSize) @\(Int(app.device.screenScale))x")

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Storage").font(.system(size: 13)).foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Text(app.device.storageLabel)
                        .font(Theme.mono(12)).foregroundStyle(Theme.textPrimary)
                }
                MetricBar(fraction: app.device.usedFraction,
                          tint: app.device.usedFraction > 0.9 ? Theme.danger : Theme.accent)
                Text("free \(app.device.freeStorageLabel)")
                    .font(.system(size: 11)).foregroundStyle(Theme.textTertiary)
            }
        }
    }

    private var runtimeCard: some View {
        Card {
            HStack {
                SectionHeader(title: "Runtime", subtitle: "changes with the device")
                Spacer()
                Pill(text: app.diagnostics.thermalLabel.uppercased(),
                     tint: app.diagnostics.thermalState == .nominal ? Theme.success : Theme.warning)
            }

            StatRow(label: "Battery", value: "\(app.diagnostics.batteryLabel) · \(app.diagnostics.batteryStateLabel)")
            StatRow(label: "Thermal", value: app.diagnostics.thermalLabel)
            StatRow(label: "Uptime", value: app.diagnostics.uptimeLabel)
            StatRow(label: "App footprint", value: app.diagnostics.footprintLabel)
            StatRow(label: "Low power", value: app.diagnostics.lowPowerMode ? "on" : "off")
        }
    }

    private var quickActions: some View {
        HStack(spacing: Theme.space3) {
            NavigationLink { WallpaperStudioView() } label: {
                quickTile("New wallpaper", "sparkles", Theme.accent)
            }
            NavigationLink { DiagnosticsView() } label: {
                quickTile("Diagnose", "waveform.path.ecg", Theme.cyan)
            }
            NavigationLink { FileWorkshopView() } label: {
                quickTile("Workshop files", "folder", Theme.warning)
            }
        }
        .buttonStyle(.plain)
    }

    private func quickTile(_ title: String, _ symbol: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 18))
                .foregroundStyle(tint)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(Theme.space3)
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
    }

    private var capabilityStrip: some View {
        Card {
            SectionHeader(title: "Capability budget",
                          subtitle: "what this build can and cannot do")
            HStack(spacing: Theme.space2) {
                ForEach(Privilege.allCases) { privilege in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(Capabilities.counts[privilege] ?? 0)")
                            .font(Theme.display(20))
                            .foregroundStyle(privilege.tint)
                        Text(privilege.title)
                            .font(.system(size: 9))
                            .foregroundStyle(Theme.textTertiary)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            NavigationLink { CapabilityExplorerView() } label: {
                Text("Open the full matrix")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.accent)
            }
            .buttonStyle(.plain)
        }
    }
}

/// Registry-driven module list. Disabled plugins really disappear.
private struct ModuleGrid: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            SectionHeader(title: "Modules",
                          subtitle: "\(app.plugins.enabledModules.count) of \(app.plugins.modules.count) enabled")
            ForEach(app.plugins.enabledModules, id: \.id) { plugin in
                Card(padding: Theme.space3) {
                    HStack(spacing: Theme.space3) {
                        Image(systemName: plugin.symbol)
                            .font(.system(size: 16))
                            .frame(width: 30, height: 30)
                            .background(Theme.panelRaised, in: RoundedRectangle(cornerRadius: 8))
                            .foregroundStyle(Theme.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(plugin.title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Text(plugin.summary)
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.textTertiary)
                                .lineLimit(2)
                        }
                        Spacer(minLength: 8)
                        Pill(text: app.plugins.availability(of: plugin).title,
                             tint: app.plugins.availability(of: plugin).tint)
                    }
                }
            }
        }
    }
}
