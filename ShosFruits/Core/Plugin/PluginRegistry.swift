import Foundation
import Observation

/// Module contract. Each screen group registers through this, which is what makes
/// the "plugin system" real rather than a menu of hardcoded tabs: the registry
/// decides what appears, in what order, and whether it is usable on this device.
protocol ShosPlugin {
    /// Stable reverse-DNS identifier, never reused across versions.
    var id: String { get }
    var title: String { get }
    var summary: String { get }
    /// SF Symbol name.
    var symbol: String { get }
    /// Lowest privilege any single feature in this module needs.
    var privilege: Privilege { get }
    /// Feature ids from `Capabilities` that this module relies on.
    var featureIDs: [String] { get }
    var kind: ModuleKind { get }
    var origin: ModuleOrigin { get }
}

enum ModuleKind: String {
    case dashboard, appearance, files, diagnostics, utility
}

enum ModuleOrigin: String {
    case builtin, declarative
}

/// A registered module. Concrete on purpose: the registry stores these, not
/// existentials, so list rendering and diffing stay cheap and predictable.
struct Module: Identifiable, ShosPlugin {
    let id: String
    let title: String
    let summary: String
    let symbol: String
    let privilege: Privilege
    let featureIDs: [String]
    let kind: ModuleKind
    var origin: ModuleOrigin = .builtin
}

/// Declarative plugin file. A JSON bundle in `Documents/Plugins/*.shosplugin`
/// adds a module entry, but cannot execute code: the app only reads the
/// declaration and maps it into the same `Module` value type.
struct DeclarativePlugin: Codable {
    var id: String
    var title: String
    var summary: String
    var symbol: String
    var privilege: String
    var features: [String]
    var kind: String

    func asModule() -> Module {
        Module(
            id: id,
            title: title,
            summary: summary,
            symbol: symbol,
            privilege: Privilege(rawValue: privilege) ?? .privileged,
            featureIDs: features,
            kind: ModuleKind(rawValue: kind) ?? .utility,
            origin: .declarative
        )
    }
}

/// Holds enabled modules. Disabled modules disappear from Home, which is a
/// genuinely useful feature and cheap to honour.
@MainActor
@Observable
final class PluginRegistry {
    var modules: [Module]
    var disabled: Set<String>

    private static let key = "shos.plugins.disabled.v1"

    init(modules: [Module]) {
        self.modules = modules
        let raw = UserDefaults.standard.stringArray(forKey: Self.key) ?? []
        self.disabled = Set(raw)
    }

    func isEnabled(_ plugin: Module) -> Bool {
        !disabled.contains(plugin.id)
    }

    func setEnabled(_ enabled: Bool, for plugin: Module) {
        if enabled { disabled.remove(plugin.id) } else { disabled.insert(plugin.id) }
        UserDefaults.standard.set(Array(disabled), forKey: Self.key)
    }

    var enabledModules: [Module] {
        modules.filter { isEnabled($0) }
    }

    func modules(of kind: ModuleKind) -> [Module] {
        enabledModules.filter { $0.kind == kind }
    }

    var declarativeCount: Int {
        modules.filter { $0.origin == .declarative }.count
    }

    /// Honest availability: a module is fully usable only when every feature it
    /// needs is a public-API feature. Otherwise it is shown as limited, not hidden.
    func availability(of plugin: ShosPlugin) -> Privilege {
        let needs = plugin.featureIDs.compactMap { Capabilities.entry($0) }
        if needs.contains(where: { $0.privilege == .privileged }) { return .privileged }
        if needs.contains(where: { $0.privilege == .entitlement }) { return .entitlement }
        return .publicAPI
    }

    static func builtIn() -> PluginRegistry {
        PluginRegistry(modules: builtInModules + loadDeclarative())
    }

    private static var builtInModules: [Module] {
        [
            Module(id: "shos.module.overview",
                   title: "Overview",
                   summary: "Device identity, storage and runtime at a glance.",
                   symbol: "square.grid.2x2",
                   privilege: .publicAPI,
                   featureIDs: ["device.info", "device.battery", "device.storage", "device.thermal"],
                   kind: .dashboard),

            Module(id: "shos.module.wallpapers",
                   title: "Wallpaper Studio",
                   summary: "Procedural wallpapers, rendered at the exact device resolution.",
                   symbol: "photo.on.rectangle.angled",
                   privilege: .publicAPI,
                   featureIDs: ["look.wallpaper.render"],
                   kind: .appearance),

            Module(id: "shos.module.icons",
                   title: "Icon Sheets",
                   summary: "Compose an icon grid and export it as one PNG.",
                   symbol: "square.grid.3x3.fill",
                   privilege: .publicAPI,
                   featureIDs: ["look.icons.preview"],
                   kind: .appearance),

            Module(id: "shos.module.fonts",
                   title: "Font Lab",
                   summary: "Browse every system family, preview live, export a specimen.",
                   symbol: "textformat",
                   privilege: .publicAPI,
                   featureIDs: ["look.fonts.browse"],
                   kind: .appearance),

            Module(id: "shos.module.widgets",
                   title: "Widget Composer",
                   summary: "Configure the ShosFruits home and lock screen widgets.",
                   symbol: "rectangle.3.group",
                   privilege: .publicAPI,
                   featureIDs: ["look.widgets"],
                   kind: .appearance),

            Module(id: "shos.module.files",
                   title: "File Workshop",
                   summary: "Browse the app container, import and export real files.",
                   symbol: "folder",
                   privilege: .publicAPI,
                   featureIDs: ["files.sandbox", "files.picker", "files.bulk"],
                   kind: .files),

            Module(id: "shos.module.backup",
                   title: "Bundle Backup",
                   summary: "Pack picked files into a portable .shosbundle archive.",
                   symbol: "archivebox",
                   privilege: .publicAPI,
                   featureIDs: ["system.backup"],
                   kind: .files),

            Module(id: "shos.module.diagnostics",
                   title: "Diagnostics",
                   summary: "Thermals, memory, uptime and a shareable report.",
                   symbol: "waveform.path.ecg",
                   privilege: .publicAPI,
                   featureIDs: ["system.diag"],
                   kind: .diagnostics),

            Module(id: "shos.module.capabilities",
                   title: "Capability Explorer",
                   summary: "What iOS allows an app to do, and what it does not.",
                   symbol: "checklist",
                   privilege: .publicAPI,
                   featureIDs: Capabilities.all.map(\.id),
                   kind: .diagnostics)
        ]
    }

    private static func loadDeclarative() -> [Module] {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Plugins", isDirectory: true)
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: nil
        ) else { return [] }

        return files
            .filter { $0.pathExtension == "shosplugin" }
            .compactMap { url -> Module? in
                guard let data = try? Data(contentsOf: url) else { return nil }
                return try? JSONDecoder().decode(DeclarativePlugin.self, from: data).asModule()
            }
    }
}
