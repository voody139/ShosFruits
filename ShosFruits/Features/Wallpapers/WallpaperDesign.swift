import SwiftUI

/// Collection of procedural wallpaper styles. Pure drawing code, no assets, so
/// every style scales from iPhone SE to iPad without a single bitmap.
enum WallpaperStyle: String, Codable, CaseIterable, Identifiable {
    case mesh, ribbons, grid, noise, aurora, sunset, dots, horizons

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mesh: "Mesh"
        case .ribbons: "Ribbons"
        case .grid: "Grid"
        case .noise: "Grain"
        case .aurora: "Aurora"
        case .sunset: "Sunset"
        case .dots: "Dots"
        case .horizons: "Horizons"
        }
    }

    var symbol: String {
        switch self {
        case .mesh: "circle.hexagongrid"
        case .ribbons: "scribble.variable"
        case .grid: "square.grid.3x3"
        case .noise: "aqi.medium"
        case .aurora: "wind"
        case .sunset: "sun.horizon"
        case .dots: "circle.grid.3x3"
        case .horizons: "rectangle.split.3x1"
        }
    }
}

/// A resolvable colour set for one wallpaper render. Kept as hex so presets can
/// be persisted and shared as JSON.
struct Palette: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var name: String
    var base: UInt32
    var accentA: UInt32
    var accentB: UInt32

    var colorBase: Color { Color(hex: base) }
    var colorA: Color { Color(hex: accentA) }
    var colorB: Color { Color(hex: accentB) }

    static let presets: [Palette] = [
        .init(id: "lime", name: "Lime Hour", base: 0x0B0E12, accentA: 0xB6F09C, accentB: 0x2F6B5A),
        .init(id: "cyan", name: "Cold Front", base: 0x08131A, accentA: 0x7FD1E8, accentB: 0x1F4E63),
        .init(id: "violet", name: "Ultraviolet", base: 0x0D0A16, accentA: 0xC0A6F5, accentB: 0x4B3A75),
        .init(id: "amber", name: "Dust", base: 0x140F0A, accentA: 0xFFC46B, accentB: 0x7A4E22),
        .init(id: "ember", name: "Ember", base: 0x120A0A, accentA: 0xFF7A6B, accentB: 0x6E2A2A),
        .init(id: "mono", name: "Graphite", base: 0x101214, accentA: 0xE3E8ED, accentB: 0x3A4249)
    ]
}

/// One wallpaper configuration. `seed` makes every render deterministic, so the
/// gallery thumbnail and the exported 1290×2796 file are the same image.
struct WallpaperDesign: Codable, Equatable, Hashable {
    var style: WallpaperStyle
    var paletteID: String
    var seed: UInt64
    var intensity: Double
    var grain: Double
    var vignette: Double

    static let starter = WallpaperDesign(
        style: .mesh,
        paletteID: "lime",
        seed: 42,
        intensity: 0.7,
        grain: 0.25,
        vignette: 0.5
    )

    var palette: Palette {
        Palette.presets.first { $0.id == paletteID } ?? Palette.presets[0]
    }

    /// Deterministic generator: same seed, same image, forever.
    struct Rng: RandomNumberGenerator {
        private var state: UInt64
        init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
        mutating func next() -> UInt64 {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return state
        }
        mutating func unit() -> Double {
            Double(next() % 10_000) / 10_000
        }
        mutating func range(_ lo: Double, _ hi: Double) -> Double {
            lo + unit() * (hi - lo)
        }
    }
}
