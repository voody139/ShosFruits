import Foundation
import CoreGraphics

/// Static device facts. All public API: sysctl for hardware strings, UIDevice for
/// the name, FileManager for volumes.
struct DeviceSnapshot {
    var marketingName: String
    var machineIdentifier: String
    var systemName: String
    var systemVersion: String
    var buildNumber: String
    var kernel: String
    var physicalMemory: Int64
    var processorCount: Int
    var activeProcessorCount: Int
    var totalStorage: Int64
    var freeStorage: Int64
    var screenSize: String
    var screenScale: CGFloat

    var memoryLabel: String {
        ByteCountFormatter.string(fromByteCount: physicalMemory, countStyle: .memory)
    }

    var storageLabel: String {
        let used = max(0, totalStorage - freeStorage)
        return "\(ByteCountFormatter.string(fromByteCount: used, countStyle: .file)) of "
             + ByteCountFormatter.string(fromByteCount: totalStorage, countStyle: .file)
    }

    var freeStorageLabel: String {
        ByteCountFormatter.string(fromByteCount: freeStorage, countStyle: .file)
    }

    var usedFraction: Double {
        guard totalStorage > 0 else { return 0 }
        return Double(totalStorage - freeStorage) / Double(totalStorage)
    }
}
