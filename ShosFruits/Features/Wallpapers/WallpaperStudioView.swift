import SwiftUI

/// Wallpaper Studio: pick a style, tune it, see it live, export it at the exact
/// panel resolution.
struct WallpaperStudioView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var design = WallpaperDesign.starter
    @State private var size: ImageExporter.WallpaperSize = .iPhone14ProMax
    @State private var export: ImageExporter.Export?
    @State private var error: String?
    @State private var isWorking = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space4) {
                preview
                stylePicker
                palettePicker
                sliders
                actions
                Disclaimer(text: "Wallpapers are drawn procedurally and exported at the exact "
                           + "pixel size you pick. Setting the wallpaper itself is a system action.")
            }
            .padding(.horizontal, Theme.space4)
            .padding(.vertical, Theme.space4)
            .padding(.bottom, 40)
        }
        .background(Theme.backgroundGradient.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .navigationTitle("Wallpaper Studio")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $export) { item in
            ExportSheet(title: "Wallpaper · \(design.style.title)",
                        data: item.data,
                        baseName: "shos-\(design.style.rawValue)-\(design.seed)")
        }
        .overlay {
            if isWorking {
                ProgressView().controlSize(.large)
                    .padding(28)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .alert("Export failed", isPresented: .init(
            get: { error != nil },
            set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { error = nil }
        } message: {
            Text(error ?? "")
        }
    }

    // MARK: Sections

    private var preview: some View {
        ZStack {
            WallpaperCanvas(design: design)
                .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                        .strokeBorder(Theme.strokeStrong, lineWidth: 1)
                )

            // Fake status bar + clock so the preview reads as a real wallpaper.
            VStack {
                HStack {
                    Text("9:41").font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Image(systemName: "wifi").font(.system(size: 9))
                    Image(systemName: "battery.75").font(.system(size: 9))
                }
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 14)
                .padding(.top, 10)
                Spacer()
                VStack(spacing: 2) {
                    Text("Monday 12").font(.system(size: 9))
                    Text("9:41").font(.system(size: 34, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(.white.opacity(0.9))
                Spacer()
            }
            .padding(.vertical, 8)
        }
        .aspectRatio(9.0 / 19.5, contentMode: .fit)
        .frame(maxHeight: 380)
        .frame(maxWidth: .infinity)
    }

    private var stylePicker: some View {
        VStack(alignment: .leading, spacing: Theme.space2) {
            SectionHeader(title: "Style")
            ScrollView(.horizontal) {
                HStack(spacing: Theme.space2) {
                    ForEach(WallpaperStyle.allCases) { item in
                        let active = design.style == item
                        Button {
                            withAnimation(.snappy(duration: 0.2)) { design.style = item }
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: item.symbol)
                                    .font(.system(size: 16))
                                Text(item.title).font(.system(size: 10, weight: .medium))
                            }
                            .frame(width: 74, height: 62)
                            .foregroundStyle(active ? Theme.accent : Theme.textSecondary)
                            .background(active ? Theme.accent.opacity(0.14) : Theme.panel,
                                        in: RoundedRectangle(cornerRadius: Theme.innerRadius,
                                                             style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                                    .strokeBorder(active ? Theme.accent.opacity(0.5) : Theme.stroke,
                                                  lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private var palettePicker: some View {
        VStack(alignment: .leading, spacing: Theme.space2) {
            SectionHeader(title: "Palette", subtitle: design.palette.name)
            HStack(spacing: Theme.space2) {
                ForEach(Palette.presets) { palette in
                    let active = design.paletteID == palette.id
                    Button { design.paletteID = palette.id } label: {
                        Circle()
                            .fill(LinearGradient(colors: [palette.colorA, palette.colorB],
                                                 startPoint: .topLeading,
                                                 endPoint: .bottomTrailing))
                            .frame(height: 34)
                            .overlay(
                                Circle().strokeBorder(active ? Color.white : .clear, lineWidth: 2)
                            )
                            .overlay(
                                Circle().strokeBorder(Theme.stroke, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var sliders: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            SectionHeader(title: "Tuning")
            slider("Intensity", value: $design.intensity)
            slider("Grain", value: $design.grain)
            slider("Vignette", value: $design.vignette)

            HStack {
                Text("Seed").font(.system(size: 13)).foregroundStyle(Theme.textSecondary)
                Spacer()
                Text("\(design.seed)").font(Theme.mono(12)).foregroundStyle(Theme.textPrimary)
                Button {
                    design.seed = UInt64.random(in: 1...9_999_999)
                } label: {
                    Image(systemName: "dice").font(.system(size: 14))
                        .foregroundStyle(Theme.accent)
                        .padding(.leading, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(Theme.space4)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .strokeBorder(Theme.stroke, lineWidth: 1)
        )
    }

    private func slider(_ title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
                Spacer()
                Text(String(format: "%.2f", value.wrappedValue))
                    .font(Theme.mono(11)).foregroundStyle(Theme.textTertiary)
            }
            Slider(value: value, in: 0...1).tint(Theme.accent)
        }
    }

    private var actions: some View {
        VStack(spacing: Theme.space2) {
            Picker("Resolution", selection: $size) {
                ForEach(ImageExporter.WallpaperSize.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.menu)
            .tint(Theme.cyan)

            Button("Render and export…") { render() }
                .buttonStyle(PrimaryButtonStyle())
        }
    }

    // MARK: Actions

    private func render() {
        isWorking = true
        let design = self.design
        let size = self.size

        Task { @MainActor in
            // Give the run loop one turn so the spinner appears before the render.
            try? await Task.sleep(for: .milliseconds(60))
            do {
                let data = try ImageExporter.png(
                    WallpaperCanvas(design: design),
                    pixelSize: size.pixelSize
                )
                export = ImageExporter.Export(
                    data: data,
                    fileName: "shos-\(design.style.rawValue)-\(design.seed).png",
                    pixelSize: size.pixelSize
                )
            } catch {
                self.error = error.localizedDescription
            }
            isWorking = false
        }
    }
}
