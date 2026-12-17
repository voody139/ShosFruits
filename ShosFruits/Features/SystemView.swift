import SwiftUI

/// System tab: diagnostics entry, capability matrix, plugin state and the
/// app's own self-inspection.
struct SystemView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        StudioScreen(title: "System",
                     subtitle: "what this build is allowed to touch") {
            NavigationLink { DiagnosticsView() } label: {
                tile("Diagnostics", "Live battery, thermal, memory and a report",
                     "waveform.path.ecg", Theme.cyan)
            }
            .buttonStyle(.plain)

            NavigationLink { CapabilityExplorerView() } label: {
                tile("Capability Explorer", "The full public-vs-privileged matrix",
                     "checklist", Theme.warning)
            }
            .buttonStyle(.plain)

            NavigationLink { PluginInspectorView() } label: {
                tile("Modules", "Enable or disable a module, inspect its contract",
                     "puzzlepiece.extension", Theme.accent)
            }
            .buttonStyle(.plain)

            NavigationLink { SelfInspectionView() } label: {
                tile("Self inspection", "This process: bundle, memory, entitlements",
                     "magnifyingglass", Theme.danger)
            }
            .buttonStyle(.plain)
        }
    }

    private func tile(_ title: String, _ subtitle: String,
                      _ symbol: String, _ tint: Color) -> some View {
        Card(padding: Theme.space3) {
            HStack(spacing: Theme.space3) {
                Image(systemName: symbol)
                    .font(.system(size: 18))
                    .frame(width: 40, height: 40)
                    .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 11))
                    .foregroundStyle(tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(2)
                }
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }
}

/// Module inspector: proves the registry is live, not decorative.
struct PluginInspectorView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space3) {
                SectionHeader(title: "Registry",
                              subtitle: "\(app.plugins.modules.count) modules loaded")
                ForEach(app.plugins.modules, id: \.id) { plugin in
                    Card(padding: Theme.space3) {
                        HStack(spacing: Theme.space3) {
                            Image(systemName: plugin.symbol)
                                .font(.system(size: 15))
                                .frame(width: 34, height: 34)
                                .background(Theme.panelRaised,
                                            in: RoundedRectangle(cornerRadius: 9))
                                .foregroundStyle(Theme.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(plugin.title)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Theme.textPrimary)
                                Text(plugin.id)
                                    .font(Theme.mono(9))
                                    .foregroundStyle(Theme.textTertiary)
                            }
                            Spacer(minLength: 4)
                            Toggle("", isOn: Binding(
                                get: { app.plugins.isEnabled(plugin) },
                                set: { app.plugins.setEnabled($0, for: plugin) }
                            ))
                            .labelsHidden()
                            .tint(Theme.accent)
                        }

                        Text(plugin.summary)
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 6) {
                            Pill(text: plugin.kind.rawValue,
                                 tint: Theme.cyan)
                            Pill(text: app.plugins.availability(of: plugin).title,
                                 tint: app.plugins.availability(of: plugin).tint)
                        }

                        if !plugin.featureIDs.isEmpty {
                            Text(plugin.featureIDs.joined(separator: " · "))
                                .font(Theme.mono(9))
                                .foregroundStyle(Theme.textTertiary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                Disclaimer(text: "A .shosplugin file in Documents/Plugins adds an entry here. "
                           + "It is declarative JSON: no code, no loading of binary bundles.")
            }
            .padding(.horizontal, Theme.space4)
            .padding(.vertical, Theme.space4)
            .padding(.bottom, 40)
        }
        .background(Theme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("Modules")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Introspection of the running process itself.
struct SelfInspectionView: View {
    @Environment(AppModel.self) private var app

    private var bundle: Bundle { .main }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space3) {
                Card {
                    SectionHeader(title: "Identity")
                    StatRow(label: "Name", value: bundle.displayName)
                    StatRow(label: "Bundle", value: bundle.bundleIdentifier ?? "—")
                    StatRow(label: "Version",
                            value: (bundle.shortVersion) + " (" + (bundle.buildVersion) + ")")
                    StatRow(label: "Min iOS", value: minSystem)
                }
                Card {
                    SectionHeader(title: "Process")
                    StatRow(label: "PID", value: "\(ProcessInfo.processInfo.processIdentifier)")
                    StatRow(label: "Footprint", value: app.diagnostics.footprintLabel)
                    StatRow(label: "Threads", value: "\(Thread.current.isMainThread ? "main" : "bg") · "
                            + "\(ProcessInfo.processInfo.activeProcessorCount) cores")
                    StatRow(label: "Uptime", value: app.diagnostics.uptimeLabel)
                }
                Card {
                    SectionHeader(title: "Container paths")
                    path("Documents")
                    path("Caches")
                    path("Temporary")
                }
                Card {
                    SectionHeader(title: "Modules")
                    StatRow(label: "Loaded",
                            value: "\(app.plugins.modules.count) total · "
                                 + "\(app.plugins.enabledModules.count) enabled")
                    StatRow(label: "Declarative", value: "\(app.plugins.declarativeCount)")
                }
                Disclaimer(text: "Inspectable from inside the process only. Another app's bundle and "
                           + "signature are outside this sandbox by design.")
            }
            .padding(.horizontal, Theme.space4)
            .padding(.vertical, Theme.space4)
            .padding(.bottom, 40)
        }
        .background(Theme.backgroundGradient.ignoresSafeArea())
        .navigationTitle("Self inspection")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var minSystem: String {
        if let raw = bundle.infoDictionary?["MinimumOSVersion"] as? String { return raw }
        return "—"
    }

    private func path(_ name: String) -> some View {
        let url: URL = switch name {
        case "Documents": FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        case "Caches": FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        default: FileManager.default.temporaryDirectory
        }
        // Collapse the simulator/device home prefix so the row stays short.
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
