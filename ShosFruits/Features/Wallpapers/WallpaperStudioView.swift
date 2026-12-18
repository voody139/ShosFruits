import SwiftUI

/// Wallpaper Studio: form sections in a List, live preview at the top.
/// Everything native: pickers, sliders, segmented controls.
struct WallpaperStudioView: View {
    @State private var design = WallpaperDesign.starter
    @State private var size: ImageExporter.WallpaperSize = .iPhone14ProMax
    @State private var export: ImageExporter.Export?
    @State private var error: String?
    @State private var isWorking = false

    var body: some View {
        List {
            Section {
                preview
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section("Style") {
                Picker("Style", selection: $design.style) {
                    ForEach(WallpaperStyle.allCases) { item in
                        Label(item.title, systemImage: item.symbol).tag(item)
                    }
                }
                .pickerStyle(.menu)

                Picker("Palette", selection: $design.paletteID) {
                    ForEach(Palette.presets) { palette in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(LinearGradient(colors: [palette.colorA, palette.colorB],
                                                     startPoint: .top,
                                                     endPoint: .bottom))
                                .frame(width: 18, height: 18)
                            Text(palette.name)
                        }.tag(palette.id)
                    }
                }
                .pickerStyle(.menu)
            }

            Section("Tuning") {
                slider("Intensity", value: $design.intensity)
                slider("Grain", value: $design.grain)
                slider("Vignette", value: $design.vignette)

                HStack {
                    Text("Seed").foregroundStyle(.secondary)
                    Spacer()
                    Text("\(design.seed)").font(.body.monospacedDigit())
                    Button {
                        design.seed = UInt64.random(in: 1...9_999_999)
                    } label: {
                        Image(systemName: "dice")
                    }
                    .buttonStyle(.borderless)
                }
            }

            Section("Export") {
                Picker("Resolution", selection: $size) {
                    ForEach(ImageExporter.WallpaperSize.allCases) { item in
                        Text(item.title).tag(item)
                    }
                }

                Button {
                    render()
                } label: {
                    HStack {
                        Spacer()
                        if isWorking {
                            ProgressView()
                        } else {
                            Text("Render and export…").fontWeight(.semibold)
                        }
                        Spacer()
                    }
                }
            }

            Section {
                Disclaimer(
                    text: "Wallpapers are drawn procedurally and exported at the exact pixel size you pick. Setting the wallpaper itself is a system action."
                )
                .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("Wallpaper Studio")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $export) { item in
            ExportSheet(title: "Wallpaper · \(design.style.title)",
                        data: item.data,
                        baseName: "shos-\(design.style.rawValue)-\(design.seed)")
        }
        .alert("Export failed", isPresented: .init(
            get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("OK", role: .cancel) { error = nil }
        } message: {
            Text(error ?? "")
        }
    }

    private var preview: some View {
        ZStack {
            WallpaperCanvas(design: design)
                .aspectRatio(9.0 / 19.5, contentMode: .fit)

            VStack {
                HStack {
                    Text("9:41").font(.caption.weight(.semibold))
                    Spacer()
                    Image(systemName: "wifi").font(.caption2)
                    Image(systemName: "battery.75").font(.caption2)
                }
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 14)
                .padding(.top, 10)
                Spacer()
                VStack(spacing: 2) {
                    Text("Monday 12").font(.caption2)
                    Text("9:41").font(.system(size: 34, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(.white.opacity(0.9))
                Spacer()
            }
            .padding(.vertical, 8)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
    }

    private func slider(_ title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).foregroundStyle(.secondary)
                Spacer()
                Text(String(format: "%.2f", value.wrappedValue))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
            Slider(value: value, in: 0...1)
        }
        .padding(.vertical, 2)
    }

    @MainActor
    private func render() {
        isWorking = true
        let design = self.design
        let size = self.size
        Task { @MainActor in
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
