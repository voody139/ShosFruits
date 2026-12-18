import SwiftUI

/// Dashboard. Everything is a grouped List row, exactly like Settings.app: the
/// layout is familiar, rows are tappable targets of the right height, and the
/// structure survives a large dynamic-type setting.
struct HomeView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        List {
            deviceSection
            runtimeSection
            capabilitySection
            modulesSection
        }
        .navigationTitle("ShosFruits")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    app.refreshDevice()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .refreshable { app.refreshDevice() }
        .safeAreaInset(edge: .bottom) {
            if app.settings.showCapabilityFooters {
                Disclaimer(
                    text: "Every row here uses public iOS APIs. Privileged features are listed as unavailable instead of faked."
                )
                .padding(.horizontal)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.bar)
            }
        }
    }

    // MARK: Device

    private var deviceSection: some View {
        Section {
            // A hero row rather than a card: reads as the headline device fact.
            HStack(spacing: 14) {
                Image(systemName: "iphone.gen3")
                    .font(.system(size: 30))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 48)

                VStack(alignment: .leading, spacing: 3) {
                    Text(app.device.marketingName)
                        .font(.title3.weight(.semibold))
                    Text(app.device.systemName + " " + app.device.systemVersion
                         + " · " + app.device.machineIdentifier)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)

            NavigationLink(destination: DiagnosticsView()) {
                HStack {
                    Label("Battery", systemImage: "battery.75")
                    Spacer()
                    Text("\(app.diagnostics.batteryLabel) · \(app.diagnostics.batteryStateLabel)")
                        .foregroundStyle(.secondary)
                }
            }
            .tint(.primary)

            LabeledRow(label: "Storage", value: app.device.storageLabel) {
                MetricBar(
                    fraction: app.device.usedFraction,
                    tint: app.device.usedFraction > 0.9 ? Theme.danger : Theme.success
                )
            }
        } header: {
            Text("Device")
        }
    }

    // MARK: Runtime

    private var runtimeSection: some View {
        Section {
            StatRow(label: "Thermal", value: app.diagnostics.thermalLabel)
            StatRow(label: "Uptime", value: app.diagnostics.uptimeLabel)
            StatRow(label: "App footprint", value: app.diagnostics.footprintLabel)
            StatRow(label: "Low power", value: app.diagnostics.lowPowerMode ? "on" : "off")
        } header: {
            Text("Runtime")
        } footer: {
            Text("Refreshes every two seconds while the screen is on.")
        }
    }

    // MARK: Capability

    private var capabilitySection: some View {
        Section {
            ForEach(Privilege.allCases) { privilege in
                HStack {
                    Label {
                        Text(privilege.title)
                    } icon: {
                        Image(systemName: privilege.symbol)
                            .foregroundStyle(privilege.tint)
                    }
                    Spacer()
                    Text("\(Capabilities.counts[privilege] ?? 0)")
                        .font(.body.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            NavigationLink(destination: CapabilityExplorerView()) {
                Label("Full capability matrix", systemImage: "list.bullet.rectangle")
            }
        } header: {
            Text("Capability budget")
        } footer: {
            Text("What iOS allows a signed app to do, itemised.")
        }
    }

    // MARK: Modules

    private var modulesSection: some View {
        Section {
            ForEach(app.plugins.enabledModules, id: \.id) { plugin in
                HStack(spacing: 12) {
                    Image(systemName: plugin.symbol)
                        .font(.body)
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 26)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(plugin.title)
                            .font(.body)
                        Text(plugin.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 8)
                    Pill(text: app.plugins.availability(of: plugin).title,
                         tint: app.plugins.availability(of: plugin).tint)
                }
                .padding(.vertical, 2)
            }
        } header: {
            Text("Modules")
        } footer: {
            Text("\(app.plugins.enabledModules.count) of \(app.plugins.modules.count) modules enabled — change them in Settings.")
        }
    }
}

/// Row with a value plus an inline meter, used for storage and battery.
private struct LabeledRow<Value: View>: View {
    var label: String
    var value: String
    @ViewBuilder var value: () -> Value

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label).foregroundStyle(.secondary)
                Spacer()
                Text(value).font(.body.monospacedDigit())
            }
            self.value()
        }
    }
}
