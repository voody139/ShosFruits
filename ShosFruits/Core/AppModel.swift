import Foundation
import Observation
import SwiftUI

/// Root observable model. Holds settings, the persisted workshop library and
/// the running job queue. Everything is main-actor bound because the UI reads it.
@MainActor
@Observable
final class AppModel {
    /// Process-wide reference so `Theme.accent` can resolve the tint without
    /// SwiftUI environment access (toolbar items, context menus, alerts).
    /// Set in the app's init; never read before that.
    static private(set) var shared: AppModel?

    var settings: Settings
    var library: LibraryIndex
    var device: DeviceSnapshot
    var diagnostics: DiagnosticsSnapshot
    var plugins: PluginRegistry

    /// Every filesystem write in the app goes through this.
    let storage: WorkshopStorage
    private let monitor: DiagnosticsMonitor

    init() {
        let storage = WorkshopStorage()
        self.storage = storage
        self.settings = Settings.load()
        self.library = (try? storage.loadIndex()) ?? LibraryIndex()
        self.device = DeviceInfo.snapshot()
        self.diagnostics = Diagnostics.snapshot()
        self.plugins = PluginRegistry.builtIn()
        self.monitor = DiagnosticsMonitor()

        // All stored properties are initialised above, so publishing the shared
        // reference here is safe.
        Self.shared = self

        monitor.onUpdate = { [weak self] snap in
            self?.diagnostics = snap
        }
        monitor.start()
    }

    // MARK: Settings

    func persistSettings() {
        settings.save()
    }

    func refreshDevice() {
        device = DeviceInfo.snapshot()
        diagnostics = Diagnostics.snapshot()
    }

    // MARK: Library

    func refreshLibrary() {
        library = (try? storage.loadIndex()) ?? library
    }

    func addToLibrary(_ item: LibraryItem) {
        library.items.insert(item, at: 0)
        library.modified = .now
        try? storage.saveIndex(library)
    }

    func removeFromLibrary(_ item: LibraryItem) {
        library.items.removeAll { $0.id == item.id }
        try? storage.delete(item)
        try? storage.saveIndex(library)
    }
}

// MARK: - Settings

struct Settings: Codable, Equatable {
    var appearance: Appearance = .dark
    var accent: AccentColor = .lime
    var hapticsEnabled: Bool = true
    var showCapabilityFooters: Bool = true
    var useMonospacedNumbers: Bool = true

    enum Appearance: String, Codable, CaseIterable, Identifiable {
        case system, dark, light
        var id: String { rawValue }
        var title: String {
            switch self {
            case .system: "System"
            case .dark: "Dark"
            case .light: "Light"
            }
        }
        var colorScheme: ColorScheme? {
            switch self {
            case .system: nil
            case .dark: .dark
            case .light: .light
            }
        }
    }

    enum AccentColor: String, Codable, CaseIterable, Identifiable {
        case lime, cyan, violet, amber
        var id: String { rawValue }
        var title: String {
            switch self {
            case .lime: "Lime"
            case .cyan: "Cyan"
            case .violet: "Violet"
            case .amber: "Amber"
            }
        }
        var color: Color {
            // System colours, not custom hex: the tint then matches the
            // brightness and contrast of every other app on the device.
            switch self {
            case .lime: Color(uiColor: .systemGreen)
            case .cyan: Color(uiColor: .systemTeal)
            case .violet: Color(uiColor: .systemPurple)
            case .amber: Color(uiColor: .systemOrange)
            }
        }
    }

    private static let key = "shos.settings.v1"

    static func load() -> Settings {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode(Settings.self, from: data)
        else { return Settings() }
        return decoded
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}

// MARK: - Library

struct LibraryIndex: Codable {
    var items: [LibraryItem] = []
    var modified: Date = .now

    var totalBytes: Int64 { items.reduce(0) { $0 + $1.byteCount } }

    func items(of kind: LibraryItem.Kind) -> [LibraryItem] {
        items.filter { $0.kind == kind }
    }
}

struct LibraryItem: Codable, Identifiable, Hashable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case wallpaper, iconSheet, fontSample, backup, report, imported

        var id: String { rawValue }

        var title: String {
            switch self {
            case .wallpaper: "Wallpaper"
            case .iconSheet: "Icon sheet"
            case .fontSample: "Font sample"
            case .backup: "Backup"
            case .report: "Report"
            case .imported: "Imported"
            }
        }

        var symbol: String {
            switch self {
            case .wallpaper: "photo.on.rectangle.angled"
            case .iconSheet: "square.grid.3x3.fill"
            case .fontSample: "textformat"
            case .backup: "archivebox"
            case .report: "doc.text.magnifyingglass"
            case .imported: "tray.and.arrow.down"
            }
        }
    }

    let id: UUID
    var name: String
    var kind: Kind
    var fileName: String
    var byteCount: Int64
    var createdAt: Date

    init(id: UUID = UUID(), name: String, kind: Kind,
         fileName: String, byteCount: Int64, createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.kind = kind
        self.fileName = fileName
        self.byteCount = byteCount
        self.createdAt = createdAt
    }

    var sizeLabel: String {
        ByteCountFormatter.string(fromByteCount: byteCount, countStyle: .file)
    }
}

/// Hex colour init used by persisted settings and the wallpaper palettes.
/// Kept beside the model that stores those values, not in Theme, so the
/// Canvas-based artwork keeps its fixed palette while the UI goes native.
extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
