import Foundation
import Darwin
import UIKit

/// Live, cheap diagnostics. Refreshed on a timer rather than on every frame.
struct DiagnosticsSnapshot {
    var thermalState: ProcessInfo.ThermalState
    var uptime: TimeInterval
    var residentMemory: Int64
    var appFootprint: Int64
    var batteryLevel: Float
    var batteryState: UIDevice.BatteryState
    var lowPowerMode: Bool
    var timestamp: Date

    var thermalLabel: String {
        switch thermalState {
        case .nominal: "Nominal"
        case .fair: "Fair"
        case .serious: "Serious"
        case .critical: "Critical"
        @unknown default: "Unknown"
        }
    }

    var thermalFraction: Double {
        switch thermalState {
        case .nominal: 0.25
        case .fair: 0.5
        case .serious: 0.8
        case .critical: 1.0
        @unknown default: 0
        }
    }

    var batteryLabel: String {
        "\(Int((batteryLevel * 100).rounded()))%"
    }

    var batteryStateLabel: String {
        switch batteryState {
        case .charging: "Charging"
        case .full: "Full"
        case .unplugged: "On battery"
        case .unknown: "Unknown"
        @unknown default: "Unknown"
        }
    }

    var uptimeLabel: String {
        let total = Int(uptime)
        let d = total / 86_400
        let h = (total % 86_400) / 3_600
        let m = (total % 3_600) / 60
        if d > 0 { return "\(d)d \(h)h \(m)m" }
        if h > 0 { return "\(h)h \(m)m" }
        return "\(m)m"
    }

    var memoryLabel: String {
        ByteCountFormatter.string(fromByteCount: residentMemory, countStyle: .memory)
    }

    var footprintLabel: String {
        ByteCountFormatter.string(fromByteCount: appFootprint, countStyle: .memory)
    }
}

enum Diagnostics {

    static func snapshot() -> DiagnosticsSnapshot {
        let info = ProcessInfo.processInfo
        let device = UIDevice.current
        if !device.isBatteryMonitoringEnabled {
            device.isBatteryMonitoringEnabled = true
        }

        return DiagnosticsSnapshot(
            thermalState: info.thermalState,
            uptime: info.systemUptime,
            residentMemory: residentMemory(),
            appFootprint: footprint(),
            batteryLevel: device.batteryLevel < 0 ? 0 : device.batteryLevel,
            batteryState: device.batteryState,
            lowPowerMode: info.isLowPowerModeEnabled,
            timestamp: .now
        )
    }

    /// `task_vm_info` for the current process. Public Mach API.
    private static func vmInfo() -> task_vm_info_data_t? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size
        )
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? info : nil
    }

    /// Resident set size: what the process actually has in RAM.
    static func residentMemory() -> Int64 {
        guard let info = vmInfo() else { return 0 }
        return Int64(info.resident_size)
    }

    /// Phys footprint: the number the OS charges the app for, which is the number
    /// that matters when the jetsam killer is deciding who dies.
    static func footprint() -> Int64 {
        guard let info = vmInfo() else { return 0 }
        return Int64(info.phys_footprint)
    }

    /// Plain-text report, used by the Diagnostics export and by the widget snapshot.
    static func report(device: DeviceSnapshot, snap: DiagnosticsSnapshot) -> String {
        let b = ByteCountFormatter.self
        return """
        ShosFruits diagnostics
        \(ISO8601DateFormatter().string(from: snap.timestamp))

        DEVICE
        model        \(device.marketingName)
        machine      \(device.machineIdentifier)
        os           \(device.systemName) \(device.systemVersion) (\(device.buildNumber))
        kernel       \(device.kernel)
        screen       \(device.screenSize) @\(Int(device.screenScale))x
        cpu          \(device.activeProcessorCount)/\(device.processorCount) cores
        memory       \(b.string(fromByteCount: device.physicalMemory, countStyle: .memory))

        STORAGE
        used         \(device.storageLabel)
        free         \(device.freeStorageLabel)

        RUNTIME
        thermal      \(snap.thermalLabel)
        uptime       \(snap.uptimeLabel)
        resident     \(snap.memoryLabel)
        footprint    \(snap.footprintLabel)
        battery      \(snap.batteryLabel) · \(snap.batteryStateLabel)
        low power    \(snap.lowPowerMode ? "on" : "off")

        CAPABILITY SUMMARY
        public       \(Capabilities.counts[.publicAPI] ?? 0) features
        entitlement  \(Capabilities.counts[.entitlement] ?? 0) features
        privileged   \(Capabilities.counts[.privileged] ?? 0) features

        Generated by ShosFruits · t.me/voodynn
        """
    }
}

/// Timer-driven refresher. One timer for the whole app, 2 s cadence, cancelled
/// when the scene is inactive.
@MainActor
final class DiagnosticsMonitor {
    var onUpdate: ((DiagnosticsSnapshot) -> Void)?

    private var task: Task<Void, Never>?

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                self.onUpdate?(Diagnostics.snapshot())
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }
}
