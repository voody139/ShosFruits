import SwiftUI
import UIKit
import CoreText
import UniformTypeIdentifiers

/// Font Lab: system font browser with native list, search and live preview.
///
/// Registration is the documented path — `CTFontManagerRegisterFontsForURL`
/// with `.process` scope — so an imported font becomes usable inside this app
/// only. It never writes to the system font directory.
struct FontLabView: View {
    @State private var families: [String] = UIFont.familyNames.sorted()
    @State private var query = ""
    @State private var selected: String?
    @State private var sampleSize: Double = 28
    @State private var sampleText = "ShosFruits 0123"
    @State private var isImporting = false
    @State private var importMessage: String?
    @State private var export: ImageExporter.Export?

    private var filtered: [String] {
        query.isEmpty ? families : families.filter {
            $0.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(sampleText.isEmpty ? "ShosFruits" : sampleText)
                        .font(font(for: selected, size: sampleSize))
                        .lineLimit(3)
                        .minimumScaleFactor(0.5)
                    if let selected {
                        Text(selected)
                            .font(.caption.monospaced())
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Controls") {
                slider
                TextField("Sample text", text: $sampleText)
                Button {
                    isImporting = true
                } label: {
                    Label("Import font…", systemImage: "square.and.arrow.down")
                }
                Button {
                    renderSpecimen()
                } label: {
                    Label("Export specimen", systemImage: "square.and.arrow.up")
                }
                if let importMessage {
                    Text(importMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                ForEach(filtered, id: \.self) { family in
                    Button { selected = family } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(family)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                Text("Aa Bb Cc 0123")
                                    .font(Font.custom(family, size: 15))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if selected == family {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                                    .font(.subheadline.weight(.semibold))
                            }
                        }
                    }
                }
            } header: {
                Text("Families")
            } footer: {
                Text("\(filtered.count) of \(families.count) families.")
            }

            Section {
                Disclaimer(
                    text: "Importing a font registers it for this app only via CoreText. Overwriting the system font files is not possible from a signed app."
                )
                .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("Font Lab")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "Filter families")
        .fileImporter(isPresented: $isImporting,
                      allowedContentTypes: [.font],
                      allowsMultipleSelection: false) { result in
            handleImport(result)
        }
        .sheet(item: $export) { item in
            ExportSheet(title: "Font specimen", data: item.data,
                        baseName: "shos-font-specimen")
        }
    }

    private var slider: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Size").foregroundStyle(.secondary)
                Spacer()
                Text("\(Int(sampleSize)) pt")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
            Slider(value: $sampleSize, in: 12...72)
        }
    }

    private func font(for family: String?, size: Double) -> Font {
        guard let family else { return .system(size: size, weight: .semibold) }
        return .custom(family, size: size)
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }

            // Copy into the workshop first, then register the local copy.
            let data = try Data(contentsOf: url)
            let name = url.lastPathComponent
            let local = try AppStorageBridge.shared.write(data, fileName: name)

            var error: Unmanaged<CFError>?
            let ok = CTFontManagerRegisterFontsForURL(local as CFURL, .process, &error)
            if ok {
                importMessage = "Registered \(name) for this app."
                families = UIFont.familyNames.sorted()
            } else {
                let detail = error.map { String(describing: $0.takeRetainedValue()) }
                    ?? "unknown error"
                importMessage = "Could not register: \(detail)"
            }
        } catch {
            importMessage = error.localizedDescription
        }
    }

    @MainActor
    private func renderSpecimen() {
        let family = selected
        let size = sampleSize
        let text = sampleText.isEmpty ? "ShosFruits" : sampleText

        let sheet = VStack(alignment: .leading, spacing: 18) {
            Text("Specimen")
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(.white.opacity(0.5))
            Text(text)
                .font(font(for: family, size: size * 1.6))
                .foregroundStyle(.white)
            Text(family ?? "System")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.white.opacity(0.6))
            Divider().overlay(.white.opacity(0.15))
            Text("ABCDEFGHIJKLM abcdefghijklm 0123456789 !?&@")
                .font(font(for: family, size: size * 0.7))
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(40)
        .frame(width: 1080, alignment: .leading)
        .background(Color.black)

        do {
            let data = try ImageExporter.png(sheet, pixelSize: CGSize(width: 1080, height: 640))
            export = ImageExporter.Export(data: data, fileName: "shos-font-specimen.png",
                                          pixelSize: CGSize(width: 1080, height: 640))
        } catch {
            importMessage = error.localizedDescription
        }
    }
}

/// Bridges the workshop storage into a plain value the file-importer closure can
/// use without reaching into the SwiftUI environment.
struct AppStorageBridge {
    static let shared = AppStorageBridge()
    private let storage = WorkshopStorage()

    func write(_ data: Data, fileName: String) throws -> URL {
        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        let name = storage.uniqueName(base: base, ext: ext, in: .fonts)
        return try storage.write(data, folder: .fonts, fileName: name)
    }
}
