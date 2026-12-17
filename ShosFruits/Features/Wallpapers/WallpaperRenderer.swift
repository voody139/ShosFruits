import SwiftUI

/// Renders a `WallpaperDesign` into a `GraphicsContext`. Separated from the view
/// so the same code paints both the live preview and the exported image.
struct WallpaperRenderer {

    static func draw(design: WallpaperDesign, in context: inout GraphicsContext, size: CGSize) {
        var rng = WallpaperDesign.Rng(seed: design.seed)
        let palette = design.palette

        // Base wash.
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                Gradient(colors: [palette.colorBase, palette.colorBase.opacity(0.96)]),
                startPoint: .zero,
                endPoint: CGPoint(x: size.width, y: size.height)
            )
        )

        switch design.style {
        case .mesh: mesh(&context, size, palette, design, &rng)
        case .ribbons: ribbons(&context, size, palette, design, &rng)
        case .grid: grid(&context, size, palette, design)
        case .noise: noise(&context, size, palette, design, &rng)
        case .aurora: aurora(&context, size, palette, design, &rng)
        case .sunset: sunset(&context, size, palette, design, &rng)
        case .dots: dots(&context, size, palette, design, &rng)
        case .horizons: horizons(&context, size, palette, design, &rng)
        }

        if design.grain > 0.01 { grain(&context, size, design, &rng) }
        if design.vignette > 0.01 { vignette(&context, size, design) }
    }

    // MARK: - Styles

    private static func mesh(_ c: inout GraphicsContext, _ s: CGSize,
                             _ p: Palette, _ d: WallpaperDesign,
                             _ rng: inout WallpaperDesign.Rng) {
        let blobs = 5 + Int(d.intensity * 5)
        for i in 0..<blobs {
            let t = Double(i) / Double(max(blobs - 1, 1))
            let color = i % 2 == 0 ? p.colorA : p.colorB
            let radius = s.width * rng.range(0.28, 0.62) * d.intensity
            let center = CGPoint(
                x: s.width * rng.range(-0.1, 1.1),
                y: s.height * (0.12 + t * 0.82) + rng.range(-0.1, 0.1) * s.height
            )
            let rect = CGRect(x: center.x - radius, y: center.y - radius,
                              width: radius * 2, height: radius * 2)
            c.fill(
                Path(ellipseIn: rect),
                with: .radialGradient(
                    Gradient(colors: [color.opacity(0.5 * d.intensity), color.opacity(0)]),
                    center: center,
                    startRadius: 0,
                    endRadius: radius
                )
            )
        }
    }

    private static func ribbons(_ c: inout GraphicsContext, _ s: CGSize,
                                _ p: Palette, _ d: WallpaperDesign,
                                _ rng: inout WallpaperDesign.Rng) {
        let count = 3 + Int(d.intensity * 4)
        for i in 0..<count {
            var path = Path()
            let startY = s.height * rng.range(0.05, 0.95)
            path.move(to: CGPoint(x: -s.width * 0.1, y: startY))
            let segments = 4
            var previous = CGPoint(x: -s.width * 0.1, y: startY)
            for seg in 1...segments {
                let x = s.width * (Double(seg) / Double(segments))
                let y = startY + rng.range(-0.28, 0.28) * s.height
                let control = CGPoint(x: (previous.x + x) / 2,
                                      y: (previous.y + y) / 2 + rng.range(-0.2, 0.2) * s.height)
                path.addQuadCurve(to: CGPoint(x: x, y: y), control: control)
                previous = CGPoint(x: x, y: y)
            }
            let color = i % 2 == 0 ? p.colorA : p.colorB
            c.stroke(
                path,
                with: .color(color.opacity(0.25 + 0.4 * d.intensity)),
                style: StrokeStyle(lineWidth: s.width * rng.range(0.004, 0.02), lineCap: .round)
            )
        }
    }

    private static func grid(_ c: inout GraphicsContext, _ s: CGSize,
                             _ p: Palette, _ d: WallpaperDesign) {
        let step = s.width / 18
        var path = Path()
        var x = step
        while x < s.width {
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: s.height))
            x += step
        }
        var y = step
        while y < s.height {
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: s.width, y: y))
            y += step
        }
        c.stroke(path, with: .color(p.colorA.opacity(0.10 + 0.12 * d.intensity)),
                 lineWidth: max(0.5, s.width * 0.0012))

        // One accent bar for a focal point.
        let barHeight = s.height * 0.16 * d.intensity
        let rect = CGRect(x: s.width * 0.08, y: s.height * 0.62,
                          width: s.width * 0.84, height: barHeight)
        c.fill(Path(roundedRect: rect, cornerRadius: barHeight / 2),
               with: .linearGradient(
                Gradient(colors: [p.colorA.opacity(0.75), p.colorB.opacity(0.15)]),
                startPoint: CGPoint(x: rect.minX, y: rect.midY),
                endPoint: CGPoint(x: rect.maxX, y: rect.midY)))
    }

    private static func noise(_ c: inout GraphicsContext, _ s: CGSize,
                              _ p: Palette, _ d: WallpaperDesign,
                              _ rng: inout WallpaperDesign.Rng) {
        let dotsCount = 900 + Int(d.intensity * 2600)
        var path = Path()
        for _ in 0..<dotsCount {
            let x = rng.range(0, s.width)
            let y = rng.range(0, s.height)
            let r = rng.range(0.4, 2.2) * (s.width / 390)
            path.addEllipse(in: CGRect(x: x, y: y, width: r, height: r))
        }
        let color = rng.unit() > 0.5 ? p.colorA : p.colorB
        c.fill(path, with: .color(color.opacity(0.16 + 0.2 * d.intensity)))
    }

    private static func aurora(_ c: inout GraphicsContext, _ s: CGSize,
                               _ p: Palette, _ d: WallpaperDesign,
                               _ rng: inout WallpaperDesign.Rng) {
        let bands = 4
        for i in 0..<bands {
            var path = Path()
            // Use the seeded generator for the phase so the aurora is reproducible.
            let phase = rng.range(0, .pi * 2)
            let baseY = s.height * (0.18 + Double(i) * 0.18)
            path.move(to: CGPoint(x: 0, y: baseY))
            for step in stride(from: 0.0, through: 1.0, by: 0.1) {
                let x = s.width * step
                let y = baseY + sin(step * .pi * 2 + phase) * s.height * 0.08 * d.intensity
                path.addLine(to: CGPoint(x: x, y: y))
            }
            path.addLine(to: CGPoint(x: s.width, y: s.height))
            path.addLine(to: CGPoint(x: 0, y: s.height))
            path.closeSubpath()
            let color = i % 2 == 0 ? p.colorA : p.colorB
            c.fill(path, with: .linearGradient(
                Gradient(colors: [color.opacity(0.34 * d.intensity), .clear]),
                startPoint: CGPoint(x: 0, y: baseY),
                endPoint: CGPoint(x: 0, y: s.height)))
        }
    }

    private static func sunset(_ c: inout GraphicsContext, _ s: CGSize,
                               _ p: Palette, _ d: WallpaperDesign,
                               _ rng: inout WallpaperDesign.Rng) {
        let sun = CGPoint(x: s.width * 0.5, y: s.height * 0.55)
        let radius = s.width * 0.42
        c.fill(Path(ellipseIn: CGRect(x: sun.x - radius, y: sun.y - radius,
                                      width: radius * 2, height: radius * 2)),
               with: .radialGradient(
                Gradient(colors: [p.colorA.opacity(0.9 * d.intensity), p.colorA.opacity(0)]),
                center: sun, startRadius: 0, endRadius: radius))

        // Horizon bars, classic synthwave stack.
        let bars = 9
        for i in 0..<bars {
            let y = s.height * (0.58 + Double(i) * 0.045)
            let inset = s.width * rng.range(0.02, 0.1)
            let rect = CGRect(x: inset, y: y, width: s.width - inset * 2, height: 2)
            c.fill(Path(rect), with: .color(p.colorB.opacity(0.5 - Double(i) * 0.04)))
        }
        c.fill(Path(CGRect(x: 0, y: s.height * 0.62, width: s.width, height: s.height * 0.38)),
               with: .linearGradient(
                Gradient(colors: [p.colorBase.opacity(0.1), p.colorBase]),
                startPoint: CGPoint(x: 0, y: s.height * 0.62),
                endPoint: CGPoint(x: 0, y: s.height)))
    }

    private static func dots(_ c: inout GraphicsContext, _ s: CGSize,
                             _ p: Palette, _ d: WallpaperDesign,
                             _ rng: inout WallpaperDesign.Rng) {
        let step = s.width / (10 + d.intensity * 10)
        var y = step / 2
        var row = 0
        while y < s.height {
            var x = step / 2
            while x < s.width {
                let jitter = rng.range(-0.2, 0.2) * step
                let r = step * (row % 3 == 0 ? 0.16 : 0.08) * (0.6 + d.intensity)
                let color = rng.unit() > 0.6 ? p.colorA : p.colorB
                c.fill(Path(ellipseIn: CGRect(x: x + jitter - r,
                                              y: y + jitter - r,
                                              width: r * 2, height: r * 2)),
                       with: .color(color.opacity(0.35 + 0.35 * d.intensity)))
                x += step
            }
            y += step
            row += 1
        }
    }

    private static func horizons(_ c: inout GraphicsContext, _ s: CGSize,
                                 _ p: Palette, _ d: WallpaperDesign,
                                 _ rng: inout WallpaperDesign.Rng) {
        let bands = 12
        for i in 0..<bands {
            let y = s.height * Double(i) / Double(bands)
            let height = s.height / Double(bands) * rng.range(0.4, 0.92)
            let t = Double(i) / Double(bands - 1)
            let mix = i % 2 == 0 ? p.colorA : p.colorB
            c.fill(
                Path(CGRect(x: 0, y: y, width: s.width, height: height)),
                with: .linearGradient(
                    Gradient(colors: [mix.opacity(0.02 + 0.22 * d.intensity * (1 - t)),
                                      mix.opacity(0.0)]),
                    startPoint: CGPoint(x: 0, y: y),
                    endPoint: CGPoint(x: s.width, y: y + height))
            )
        }
    }

    // MARK: - Finishing

    private static func grain(_ c: inout GraphicsContext, _ s: CGSize,
                              _ d: WallpaperDesign,
                              _ rng: inout WallpaperDesign.Rng) {
        let count = Int(2600 * d.grain)
        var path = Path()
        for _ in 0..<count {
            let x = rng.range(0, s.width)
            let y = rng.range(0, s.height)
            let r = rng.range(0.3, 1.1)
            path.addEllipse(in: CGRect(x: x, y: y, width: r, height: r))
        }
        c.fill(path, with: .color(.white.opacity(0.045)))
    }

    private static func vignette(_ c: inout GraphicsContext, _ s: CGSize,
                                 _ d: WallpaperDesign) {
        let center = CGPoint(x: s.width / 2, y: s.height / 2)
        c.fill(
            Path(CGRect(origin: .zero, size: s)),
            with: .radialGradient(
                Gradient(colors: [.clear, .black.opacity(0.55 * d.vignette)]),
                center: center,
                startRadius: min(s.width, s.height) * 0.32,
                endRadius: max(s.width, s.height) * 0.78
            )
        )
    }
}

/// SwiftUI wrapper used by the gallery, the preview and the exporter.
struct WallpaperCanvas: View {
    let design: WallpaperDesign

    var body: some View {
        Canvas { context, size in
            WallpaperRenderer.draw(design: design, in: &context, size: size)
        }
    }
}
