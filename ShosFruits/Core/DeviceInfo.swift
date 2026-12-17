import Foundation
import UIKit

/// Public-API hardware probes.
enum DeviceInfo {

    static func snapshot() -> DeviceSnapshot {
        let device = UIDevice.current
        let screen = UIScreen.main

        return DeviceSnapshot(
            marketingName: device.model,
            machineIdentifier: machine(),
            systemName: device.systemName,
            systemVersion: device.systemVersion,
            buildNumber: sysctlString("kern.osversion"),
            kernel: sysctlString("kern.version").split(separator: ":").first.map(String.init) ?? "—",
            physicalMemory: Int64(ProcessInfo.processInfo.physicalMemory),
            processorCount: ProcessInfo.processInfo.processorCount,
            activeProcessorCount: ProcessInfo.processInfo.activeProcessorCount,
            totalStorage: volume(total: true),
            freeStorage: volume(total: false),
            screenSize: String(
                format: "%.0f × %.0f pt",
                screen.bounds.width, screen.bounds.height
            ),
            screenScale: screen.scale
        )
    }

    /// `hw.machine`, e.g. iPhone15,3. Public and stable.
    static func machine() -> String {
        sysctlString("hw.machine")
    }

    /// Read a string from sysctl. Returns "—" when unavailable instead of crashing.
    static func sysctlString(_ name: String) -> String {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return "—" }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return "—" }
        // Trim trailing NULs.
        while let last = buffer.last, last == 0 { buffer.removeLast() }
        return String(decoding: buffer, as: UTF8.self)
    }

    private static func volume(total: Bool) -> Int64 {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        let keys: Set<URLResourceKey> = total
            ? [.volumeTotalCapacityKey]
            : [.volumeAvailableCapacityForImportantUsageKey]
        guard let values = try? url.resourceValues(forKeys: keys) else { return 0 }
        if total {
            return Int64(values.volumeTotalCapacity ?? 0)
        }
        return values.volumeAvailableCapacityForImportantUsage ?? 0
    }
}
