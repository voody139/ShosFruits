import SwiftUI

/// Every feature in the app declares the privilege it would need on a stock
/// device. The app is honest about this: nothing pretends to be available when
/// the platform says no.
enum Privilege: String, CaseIterable, Identifiable {
    case publicAPI
    case entitlement
    case privileged

    var id: String { rawValue }

    var title: String {
        switch self {
        case .publicAPI: "Works here"
        case .entitlement: "Needs entitlement"
        case .privileged: "Needs privileged access"
        }
    }

    var detail: String {
        switch self {
        case .publicAPI:
            "Uses documented, App Store safe APIs."
        case .entitlement:
            "Requires a special Apple entitlement and a matching provisioning profile."
        case .privileged:
            "Requires a kernel-level or sandbox-escape primitive. ShosFruits ships none of these."
        }
    }

    var tint: Color {
        switch self {
        case .publicAPI: Theme.success
        case .entitlement: Theme.warning
        case .privileged: Theme.danger
        }
    }

    var symbol: String {
        switch self {
        case .publicAPI: "checkmark.seal"
        case .entitlement: "key.horizontal"
        case .privileged: "exclamationmark.octagon"
        }
    }
}

/// One line of the capability matrix.
struct CapabilityEntry: Identifiable {
    let id: String
    let title: String
    let note: String
    let privilege: Privilege
    let category: Category

    enum Category: String, CaseIterable, Identifiable {
        case device, files, appearance, apps, system

        var id: String { rawValue }

        var title: String {
            switch self {
            case .device: "Device"
            case .files: "Files"
            case .appearance: "Appearance"
            case .apps: "Apps"
            case .system: "System"
            }
        }
    }
}

enum Capabilities {
    /// The single source of truth for "what can this app actually do".
    static let all: [CapabilityEntry] = [
        // Device
        .init(id: "device.info", title: "Device model, chip, RAM",
              note: "sysctl + ProcessInfo. Public and reliable.",
              privilege: .publicAPI, category: .device),
        .init(id: "device.battery", title: "Battery level and state",
              note: "UIDevice with battery monitoring enabled.",
              privilege: .publicAPI, category: .device),
        .init(id: "device.storage", title: "Free / total storage",
              note: "FileManager volume resource keys.",
              privilege: .publicAPI, category: .device),
        .init(id: "device.thermal", title: "Thermal state and uptime",
              note: "ProcessInfo counters.",
              privilege: .publicAPI, category: .device),

        // Files
        .init(id: "files.sandbox", title: "Own container browser",
              note: "Read/write inside the app sandbox.",
              privilege: .publicAPI, category: .files),
        .init(id: "files.picker", title: "Import and export user files",
              note: "Document picker plus security-scoped bookmarks.",
              privilege: .publicAPI, category: .files),
        .init(id: "files.otherapps", title: "Browse other apps' containers",
              note: "Sandbox boundary. Only an escape primitive reaches across it.",
              privilege: .privileged, category: .files),
        .init(id: "files.bulk", title: "Batch rename and archive",
              note: "Acting on folders the user actually picked.",
              privilege: .publicAPI, category: .files),

        // Appearance
        .init(id: "look.wallpaper.render", title: "Render wallpapers at device resolution",
              note: "ImageRenderer, export to Photos or Files.",
              privilege: .publicAPI, category: .appearance),
        .init(id: "look.wallpaper.set", title: "Set the wallpaper from the app",
              note: "iOS has no public wallpaper API. The system only accepts it from Photos or Settings.",
              privilege: .privileged, category: .appearance),
        .init(id: "look.wallpaper.layered", title: "Install layered PosterBoard packages",
              note: "Needs a PosterBoard database write channel.",
              privilege: .privileged, category: .appearance),
        .init(id: "look.icons.preview", title: "Icon sheet renderer",
              note: "Draws and exports icon grids as one PNG.",
              privilege: .publicAPI, category: .appearance),
        .init(id: "look.icons.apply", title: "Replace SpringBoard icons",
              note: "Third-party apps cannot change other apps' icons on the home screen.",
              privilege: .privileged, category: .appearance),
        .init(id: "look.fonts.browse", title: "Browse and preview every system font",
              note: "UIFont family enumeration plus CoreText registration for imported files.",
              privilege: .publicAPI, category: .appearance),
        .init(id: "look.fonts.system", title: "Overwrite system font files",
              note: "Writes to /System/Library/Fonts.",
              privilege: .privileged, category: .appearance),
        .init(id: "look.widgets", title: "Custom home and lock screen widgets",
              note: "WidgetKit extension, fully supported.",
              privilege: .publicAPI, category: .appearance),
        .init(id: "look.animation", title: "Live wallpaper / animated home screen",
              note: "The home screen is composited by the system.",
              privilege: .privileged, category: .appearance),

        // Apps
        .init(id: "apps.own", title: "Inspect this app itself",
              note: "Bundle, entitlements, signatures of the current process.",
              privilege: .publicAPI, category: .apps),
        .init(id: "apps.list", title: "List all installed apps with icons",
              note: "The public way is URL-scheme probing only; a full list is a private API.",
              privilege: .entitlement, category: .apps),
        .init(id: "apps.data", title: "Delete another app's data",
              note: "Cross-container write.",
              privilege: .privileged, category: .apps),

        // System
        .init(id: "system.diag", title: "Diagnostics report",
              note: "Collects and exports a text report locally.",
              privilege: .publicAPI, category: .system),
        .init(id: "system.backup", title: "Archive picked files into one bundle",
              note: "Self-contained .shosbundle format.",
              privilege: .publicAPI, category: .system),
        .init(id: "system.fullbackup", title: "Full device backup like Finder",
              note: "Host-side job, not an on-device app capability.",
              privilege: .privileged, category: .system),
        .init(id: "system.network", title: "System-wide DNS or proxy",
              note: "Only an app-local configuration, or a Network Extension with an entitlement.",
              privilege: .entitlement, category: .system),
        .init(id: "system.overlay", title: "Draw above other apps",
              note: "No overlay window API for third-party apps on iOS.",
              privilege: .privileged, category: .system)
    ]

    static func entries(in category: CapabilityEntry.Category) -> [CapabilityEntry] {
        all.filter { $0.category == category }
    }

    static func entry(_ id: String) -> CapabilityEntry? {
        all.first { $0.id == id }
    }

    static var counts: [Privilege: Int] {
        Dictionary(grouping: all, by: { $0.privilege }).mapValues { $0.count }
    }
}
