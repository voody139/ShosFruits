import SwiftUI

/// Diagnostics as a grouped List, matching the system's own detail screens.
struct DiagnosticsView: View {
    @Environment(AppModel.self) private var app
    @State private var message: String?
    @State private var showShare = false
    @State private var shareText: String?

    var body: some View {
        List {
            gauges
            detailSection
            exportSection
        }
        .navigationTitle("Diagnostics")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Export") { export() }
            }
        }
        .sheet(isPresented: $showShare) {
            if let shareText {
                ShareSheet(items: [shareText])
            }
        }
        .alert("Report", isPresented: .init(
            get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private var gauges: some View {
        Section {
            gauge("Battery", value: app.diagnostics.batteryLabel,
                  fraction: Double(app.diagnostics.batteryLevel),
                  tint: app.diagnostics.batteryLevel < 0.2 ? Theme.danger : Theme.success,
                  caption: app.diagnostics.batteryStateLabel)
            gauge("Thermal", value: app.diagnostics.thermalLabel,
                  fraction: app.diagnostics.thermalFraction,
                  tint: app.diagnostics.thermalState == .nominal ? Theme.success : Theme.warning,
                  caption: "system pressure")
            gauge("Storage used",
                  value: "\(Int(app.device.usedFraction * 100))%",
                  fraction: app.device.usedFraction,
                  tint: app.device.usedFraction > 0.9 ? Theme.danger : Theme.cyan,
                  caption: app.device.freeStorageLabel + " free")
            gauge("Footprint", value: app.diagnostics.footprintLabel,
                  fraction: min(1, Double(app.diagnostics.appFootprint) / 512_000_000),
                  tint: .orange,
                  caption: "of 512 MB soft budget")
        } header: {
            Text("Gauges")
        } footer: {
            Text("Measured with ProcessInfo, UIDevice and Mach task info. Nothing is estimated.")
        }
    }

    private func gauge(_ title: String, value: String, fraction: Double,
                       tint: Color, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).foregroundStyle(.secondary)
                Spacer()
                Text(value).font(.body.monospacedDigit())
            }
            MetricBar(fraction: fraction, tint: tint)
            Text(caption)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }

    private var detailSection: some View {
        Section {
            StatRow(label: "Uptime", value: app.diagnostics.uptimeLabel)
            StatRow(label: "Resident", value: app.diagnostics.memoryLabel)
            StatRow(label: "Low power mode", value: app.diagnostics.lowPowerMode ? "on" : "off")
            StatRow(label: "Machine", value: app.device.machineIdentifier)
            StatRow(label: "OS", value: "\(app.device.systemName) \(app.device.systemVersion)")
            StatRow(label: "Build", value: app.device.buildNumber)
            StatRow(label: "Kernel", value: app.device.kernel)
        } header: {
            Text("Detail")
        }
    }

    private var exportSection: some View {
        Section {
            Button {
                export()
            } label: {
                Label("Export as text report", systemImage: "square.and.arrow.up")
            }
            if let message {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } footer: {
            Text("The report is also saved into Workshop/reports, so it shows up in the Files tab and in Files.app.")
        }
    }

    private func export() {
        let text = Diagnostics.report(device: app.device, snap: app.diagnostics)
        do {
            let name = app.storage.uniqueName(base: "shos-diagnostics", ext: "txt",
                                              in: .reports)
            try app.storage.writeText(text, folder: .reports, fileName: name)
            app.addToLibrary(LibraryItem(name: name, kind: .report, fileName: name,
                                         byteCount: Int64(text.utf8.count)))
            shareText = text
            showShare = true
            message = "Saved \(name)."
        } catch {
            message = error.localizedDescription
        }
    }
}

/// The capability matrix. Grouped sections with a system-style segmented filter.
struct CapabilityExplorerView: View {
    @State private var filter: Privilege?

    var body: some View {
        List {
            Section {
                Picker("Show", selection: $filter) {
                    Text("All").tag(Privilege?.none)
                    ForEach(Privilege.allCases) { privilege in
                        Text(privilege.title).tag(Privilege?.some(privilege))
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .listRowBackground(Color.clear)
                .padding(.vertical, 2)
            }

            ForEach(CapabilityEntry.Category.allCases) { category in
                let entries = Capabilities.entries(in: category)
                    .filter { filter == nil || $0.privilege == filter }
                if !entries.isEmpty {
                    Section(category.title) {
                        ForEach(entries) { entry in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: entry.privilege.symbol)
                                    .font(.caption)
                                    .foregroundStyle(entry.privilege.tint)
                                    .frame(width: 18, alignment: .top)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.title)
                                        .font(.subheadline)
                                    Text(entry.note)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Capabilities")
        .navigationBarTitleDisplayMode(.inline)
    }
}
