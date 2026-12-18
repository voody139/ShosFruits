import SwiftUI
import UIKit
import Photos

/// Turns a SwiftUI view into a PNG at an exact pixel size.
///
/// `ImageRenderer` is the documented way to rasterise SwiftUI content. Scale is
/// computed so the output is exactly the requested pixel dimensions regardless of
/// the device the app runs on.
@MainActor
enum ImageExporter {

    struct Export: Sendable, Identifiable {
        let data: Data
        let fileName: String
        let pixelSize: CGSize

        var id: String { fileName + "-" + String(data.count) }
    }

    enum ExportError: LocalizedError {
        case renderFailed
        case photoDenied

        var errorDescription: String? {
            switch self {
            case .renderFailed: "The renderer produced no image."
            case .photoDenied: "Photo library access was denied."
            }
        }
    }

    /// Wallpaper pixel sizes. Portrait only; these are the native resolutions of
    /// the common iPhone panels, quantised so a picker stays short.
    enum WallpaperSize: String, CaseIterable, Identifiable {
        case iPhoneSE, iPhone8, iPhone14, iPhone14ProMax, iPadPro

        var id: String { rawValue }

        var title: String {
            switch self {
            case .iPhoneSE: "iPhone SE · 750 × 1334"
            case .iPhone8: "iPhone 8 · 1080 × 1920"
            case .iPhone14: "iPhone 14 · 1170 × 2532"
            case .iPhone14ProMax: "14 Pro Max · 1290 × 2796"
            case .iPadPro: "iPad Pro 12.9 · 2048 × 2732"
            }
        }

        var pixelSize: CGSize {
            switch self {
            case .iPhoneSE: CGSize(width: 750, height: 1334)
            case .iPhone8: CGSize(width: 1080, height: 1920)
            case .iPhone14: CGSize(width: 1170, height: 2532)
            case .iPhone14ProMax: CGSize(width: 1290, height: 2796)
            case .iPadPro: CGSize(width: 2048, height: 2732)
            }
        }
    }

    /// Render any view at an exact pixel size.
    ///
    /// `scale = 1` means one SwiftUI point maps to one output pixel, so the
    /// canvas geometry the renderer sees is exactly the wallpaper's pixel size.
    /// That is what makes 1290 × 2796 come out as 1290 × 2796 and not 4× that.
    static func png<V: View>(_ view: V, pixelSize: CGSize) throws -> Data {
        let renderer = ImageRenderer(content: view.frame(
            width: pixelSize.width, height: pixelSize.height
        ))
        renderer.scale = 1
        renderer.isOpaque = true
        guard let image = renderer.uiImage, let data = image.pngData() else {
            throw ExportError.renderFailed
        }
        return data
    }

    /// Render at native device scale: nice thumbnails without huge files.
    static func preview<V: View>(_ view: V, size: CGSize) throws -> Data {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = 2
        guard let image = renderer.uiImage, let data = image.pngData() else {
            throw ExportError.renderFailed
        }
        return data
    }

    static func saveToPhotos(_ data: Data) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            throw ExportError.photoDenied
        }
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.addResource(with: .photo, data: data, options: nil)
        }
    }
}

/// Sheet for exporting a rendered image: save to Photos, or write into the
/// Workshop folder so it shows up in the Files tab and in Files.app.
struct ExportSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    let title: String
    let data: Data
    let baseName: String

    @State private var message: String?
    @State private var isError = false
    @State private var isSharing = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let ui = UIImage(data: data) {
                        Image(uiImage: ui)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }

                    StatRow(label: "Size",
                            value: ByteCountFormatter.string(fromByteCount: Int64(data.count),
                                                             countStyle: .file) + " PNG")
                }

                Section {
                    Button {
                        Task { await savePhotos() }
                    } label: {
                        Label("Save to Photos", systemImage: "photo.on.rectangle")
                    }
                    Button {
                        saveWorkshop()
                    } label: {
                        Label("Save into Workshop", systemImage: "folder.badge.plus")
                    }
                    Button {
                        isSharing = true
                    } label: {
                        Label("Share…", systemImage: "square.and.arrow.up")
                    }
                }

                if let message {
                    Section {
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(isError ? Theme.danger : Theme.success)
                    }
                }

                Section {
                    Disclaimer(
                        text: "iOS does not expose a wallpaper API. Saving to Photos is the supported path: the system performs the actual change from there."
                    )
                    .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("Export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $isSharing) {
                ShareSheet(items: [data, baseName])
            }
        }
    }

    @MainActor
    private func savePhotos() async {
        do {
            try await ImageExporter.saveToPhotos(data)
            message = "Saved to Photos."
            isError = false
        } catch {
            message = error.localizedDescription
            isError = true
        }
    }

    @MainActor
    private func saveWorkshop() {
        do {
            let name = app.storage.uniqueName(base: baseName, ext: "png", in: .wallpapers)
            try app.storage.write(data, folder: .wallpapers, fileName: name)
            app.addToLibrary(LibraryItem(name: name, kind: .wallpaper,
                                         fileName: name, byteCount: Int64(data.count)))
            message = "Saved as \(name)."
            isError = false
        } catch {
            message = error.localizedDescription
            isError = true
        }
    }
}

/// Minimal share sheet wrapper.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
