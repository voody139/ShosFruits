import SwiftUI

/// Aesthetic presets for the icon grid. Each one is a pure drawing function so
/// the sheet exports crisply at any size.
enum IconStyle: String, CaseIterable, Identifiable {
    case glass, flat, outline, neon, duotone

    var id: String { rawValue }

    var title: String {
        switch self {
        case .glass: "Glass"
        case .flat: "Flat"
        case .outline: "Outline"
        case .neon: "Neon"
        case .duotone: "Duotone"
        }
    }
}

/// One cell in the icon sheet.
struct IconCell: Identifiable, Hashable {
    let id = UUID()
    var symbol: String
    var label: String
    var tintHex: UInt32

    var tint: Color { Color(hex: tintHex) }
}

struct IconSheetDesign {
    var style: IconStyle = .glass
    var columns: Int = 4
    var cornerRadius: Double = 22
    var spacing: Double = 14
    var showLabels: Bool = true
    var background: UInt32 = 0x0B0E12
    var cells: [IconCell] = IconSheetDesign.defaultCells

    static let defaultCells: [IconCell] = [
        .init(symbol: "paintpalette.fill", label: "Studio", tintHex: 0xB6F09C),
        .init(symbol: "folder.fill", label: "Files", tintHex: 0x7FD1E8),
        .init(symbol: "waveform.path.ecg", label: "Diagnose", tintHex: 0xFFC46B),
        .init(symbol: "photo.on.rectangle.angled", label: "Walls", tintHex: 0xC0A6F5),
        .init(symbol: "square.grid.3x3.fill", label: "Icons", tintHex: 0xFF7A6B),
        .init(symbol: "textformat", label: "Fonts", tintHex: 0xE3E8ED),
        .init(symbol: "archivebox.fill", label: "Backup", tintHex: 0x66BB6A),
        .init(symbol: "checklist", label: "Caps", tintHex: 0xFFB300),
        .init(symbol: "iphone.gen3", label: "Device", tintHex: 0x9FB4C7),
        .init(symbol: "battery.75", label: "Power", tintHex: 0xB6F09C),
        .init(symbol: "thermometer.medium", label: "Thermal", tintHex: 0xEF5350),
        .init(symbol: "externaldrive.fill", label: "Storage", tintHex: 0x7FD1E8)
    ]

    /// Every SF Symbol that is safe to render in any context. Sampling the
    /// common ones keeps the picker usable without loading a huge list.
    static let symbolChoices: [String] = [
        "paintpalette.fill", "folder.fill", "waveform.path.ecg", "photo.on.rectangle.angled",
        "square.grid.3x3.fill", "textformat", "archivebox.fill", "checklist",
        "iphone.gen3", "battery.75", "thermometer.medium", "externaldrive.fill",
        "sparkles", "bolt.fill", "leaf.fill", "moon.stars.fill",
        "sun.max.fill", "drop.fill", "flame.fill", "snowflake",
        "shield.lefthalf.filled", "key.fill", "lock.fill", "envelope.fill",
        "camera.fill", "mic.fill", "play.fill", "shuffle",
        "star.fill", "heart.fill", "bell.fill", "map.fill"
    ]
}

/// Draws one icon tile in the selected style, using `GraphicsContext` symbols so
/// text and SF Symbols rasterise properly at export size.
struct IconTileView: View {
    let cell: IconCell
    let style: IconStyle
    let cornerRadius: Double
    let side: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(background)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(borderColor, lineWidth: borderWidth)
                )

            Image(systemName: cell.symbol)
                .font(.system(size: side * 0.42, weight: style == .outline ? .regular : .semibold))
                .foregroundStyle(iconColor)
                .shadow(color: glowColor, radius: style == .neon ? side * 0.12 : 0)
        }
        .frame(width: side, height: side)
    }

    private var background: some ShapeStyle {
        switch style {
        case .flat:
            return AnyShapeStyle(cell.tint.opacity(0.9))
        case .duotone:
            return AnyShapeStyle(
                LinearGradient(colors: [cell.tint.opacity(0.85), cell.tint.opacity(0.3)],
                               startPoint: .top, endPoint: .bottom)
            )
        case .glass:
            return AnyShapeStyle(
                LinearGradient(colors: [Color.white.opacity(0.10), Color.white.opacity(0.03)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
        case .outline:
            return AnyShapeStyle(Color.clear)
        case .neon:
            return AnyShapeStyle(Color(hex: 0x101418))
        }
    }

    private var iconColor: Color {
        switch style {
        case .flat: Color(hex: 0x0B0E12)
        case .glass, .outline, .neon: cell.tint
        case .duotone: .white
        }
    }

    private var borderColor: Color {
        switch style {
        case .glass: Color.white.opacity(0.16)
        case .outline: cell.tint.opacity(0.65)
        case .neon: cell.tint.opacity(0.85)
        case .flat, .duotone: .clear
        }
    }

    private var borderWidth: CGFloat {
        switch style {
        case .outline: 1.4
        case .neon: 1.2
        default: 1
        }
    }

    private var glowColor: Color {
        style == .neon ? cell.tint.opacity(0.55) : .clear
    }
}

/// The full sheet that gets exported: a grid of tiles on the chosen background.
///
/// Rows are built eagerly rather than with `LazyVGrid` on purpose: a lazy
/// container only realises visible cells, so `ImageRenderer` would export a
/// half-empty sheet.
struct IconSheetView: View {
    let design: IconSheetDesign
    let pixelWidth: CGFloat
    var labelColor: Color = .white.opacity(0.7)

    private var side: CGFloat {
        let usable = pixelWidth - CGFloat(design.spacing) * CGFloat(design.columns + 1)
        return usable / CGFloat(design.columns)
    }

    private var rows: [[IconCell]] {
        stride(from: 0, to: design.cells.count, by: design.columns).map { start in
            Array(design.cells[start..<min(start + design.columns, design.cells.count)])
        }
    }

    var body: some View {
        ZStack {
            Color(hex: design.background)
            VStack(spacing: design.spacing) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: design.spacing) {
                        ForEach(row) { cell in
                            VStack(spacing: design.spacing * 0.4) {
                                IconTileView(cell: cell, style: design.style,
                                             cornerRadius: design.cornerRadius, side: side)
                                if design.showLabels {
                                    Text(cell.label)
                                        .font(.system(size: side * 0.13, weight: .medium))
                                        .foregroundStyle(labelColor)
                                        .lineLimit(1)
                                }
                            }
                        }
                        // Pad the last row so tiles keep their left alignment.
                        if row.count < design.columns {
                            ForEach(0..<(design.columns - row.count), id: \.self) { _ in
                                Color.clear.frame(width: side, height: 1)
                            }
                        }
                    }
                }
            }
            .padding(CGFloat(design.spacing))
        }
        .frame(width: pixelWidth)
    }
}
