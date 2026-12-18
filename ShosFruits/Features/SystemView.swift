import SwiftUI

/// System tab: plain list of inspection tools.
struct SystemView: View {
    var body: some View {
        List {
            Section {
                NavigateRow(destination: DiagnosticsView()) {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Diagnostics")
                            Text("Live battery, thermal, memory and a report")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        IconTile("waveform.path.ecg", .red)
                    }
                }

                NavigateRow(destination: CapabilityExplorerView()) {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Capability Explorer")
                            Text("The full public-vs-privileged matrix")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        IconTile("checklist", .orange)
                    }
                }

                NavigateRow(destination: PluginInspectorView()) {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Modules")
                            Text("Enable or disable a module, inspect its contract")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        IconTile("puzzlepiece.extension", .blue)
                    }
                }

                NavigateRow(destination: SelfInspectionView()) {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Self inspection")
                            Text("This process: bundle, memory, entitlements")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        IconTile("magnifyingglass", .purple)
                    }
                }
            }
        }
        .navigationTitle("System")
    }
}

/// Square rounded icon tile, the pattern Settings.app uses for every row icon.
private struct IconTile: View {
    let symbol: String
    let tint: Color

    init(_ symbol: String, _ tint: Color) {
        self.symbol = symbol
        self.tint = tint
    }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(tint, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}

/// Module inspector.
struct PluginInspectorView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        List {
            Section {
                ForEach(app.plugins.modules, id: \.id) { plugin in
                    HStack(spacing: 12) {
                        Image(systemName: plugin.symbol)
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(plugin.title)
                            Text(plugin.id)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.tertiary)
                        }
                        Spacer(minLength: 4)
                        Toggle("", isOn: Binding(
                            get: { app.plugins.isEnabled(plugin) },
                            set: { app.plugins.setEnabled($0, for: plugin) }
                        ))
                        .labelsHidden()
                    }
                    .padding(.vertical, 2)
                }
            } header: {
                Text("Registry")
            } footer: {
                Text("\(app.plugins.modules.count) modules loaded, \(app.plugins.enabledModules.count) enabled. A .shosplugin file in Documents/Plugins adds an entry — it is declarative JSON, no code loading.")
            }

            Section("Details") {
                ForEach(app.plugins.modules, id: \.id) { plugin in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(plugin.title).font(.subheadline.weight(.medium))
                            Spacer()
                            Pill(text: plugin.kind.rawValue, tint: Theme.cyan)
                            Pill(text: app.plugins.availability(of: plugin).title,
                                 tint: app.plugins.availability(of: plugin).tint)
                        }
                        Text(plugin.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if !plugin.featureIDs.isEmpty {
                            Text(plugin.featureIDs.joined(separator: " · "))
                                .font(.caption2.monospaced())
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle("Modules")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Introspection of the running process.
struct SelfInspectionView: View {
    @Environment(AppModel.self) private var app

    private var bundle: Bundle { .main }

    var body: some View {
        List {
            Section {
                StatRow(label: "Name", value: bundle.displayName)
                StatRow(label: "Bundle", value: bundle.bundleIdentifier ?? "—")
                StatRow(label: "Version",
                        value: bundle.shortVersion + " (" + bundle.buildVersion + ")")
                StatRow(label: "Min iOS", value: minSystem)
            } header: {
                Text("Identity")
            }

            Section {
                StatRow(label: "PID",
                        value: "\(ProcessInfo.processInfo.processIdentifier)")
                StatRow(label: "Footprint", value: app.diagnostics.footprintLabel)
                StatRow(label: "Cores",
                        value: "\(ProcessInfo.processInfo.activeProcessorCount)")
                StatRow(label: "Uptime", value: app.diagnostics.uptimeLabel)
            } header: {
                Text("Process")
            }

            Section {
                path("Documents")
                path("Caches")
                path("Temporary")
            } header: {
                Text("Container paths")
            } footer: {
                Text("Inspectable from inside the process only. Another app's bundle and signature are outside this sandbox by design.")
            }
        }
        .navigationTitle("Self inspection")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var minSystem: String {
        bundle.infoDictionary?["MinimumOSVersion"] as? String ?? "—"
    }

    private func path(_ name: String) -> some View {
        let url: URL = switch name {
        case "Documents": FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        case "Caches": FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        default: FileManager.default.temporaryDirectory
        }
        let shown = url.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
        return StatRow(label: name, value: shown)
    }
}

private extension Bundle {
    var displayName: String {
        infoDictionary?["CFBundleDisplayName"] as? String
            ?? infoDictionary?["CFBundleName"] as? String ?? "—"
    }
    var shortVersion: String { infoDictionary?["CFBundleShortVersionString"] as? String ?? "—" }
    var buildVersion: String { infoDictionary?["CFBundleVersion"] as? String ?? "—" }
}
