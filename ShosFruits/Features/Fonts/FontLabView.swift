import SwiftUI
import UIKit
import CoreText
import UniformTypeIdentifiers

/// Font Lab. Enumerates every family the system exposes, previews it live at the
/// scale of your choice, and can register a font file the user imports.
///
/// Registration path is the documented one: `CTFontManagerRegisterFontsForURL`
/// with `.process` scope, so the font becomes usable inside this app only. It
/// never writes to the system font directory.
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
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space4) {
                livePreview
                controls
                familyList
                Disclaimer(text: "Importing a font registers it for this app only via CoreText. "
                           + "Overwriting the system font files is not possible from a signed app.")
            }
            .padding(.horizontal, Theme.space4)
            .padding(.vertical, Theme.space4)
            .padding(.bottom, 40)
        }
        .background(Theme.backgroundGradient.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .searchable(text: $query, prompt: "Filter \(families.count) families")
        .navigationTitle("Font Lab")
        .navigationBarTitleDisplayMode(.inline)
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

    private var livePreview: some View {
        Card {
            Text(sampleText.isEmpty ? "ShosFruits" : sampleText)
                .font(font(for: selected, size: sampleSize))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(3)
                .minimumScaleFactor(0.5)
            if let selected {
                Text(selected)
                    .font(Theme.mono(11))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }

    private var controls: some View {
        Card {
            HStack {
                Text("Size").font(.system(size: 12)).foregroundStyle(Theme.textSecondary)
                Slider(value: $sampleSize, in: 12...72).tint(Theme.accent)
                Text("\(Int(sampleSize))pt").font(Theme.mono(11)).frame(width: 46)
            }
            TextField("Sample text", text: $sampleText)
                .textFieldStyle(.plain)
                .padding(Theme.space3)
                .background(Theme.panelRaised, in: RoundedRectangle(cornerRadius: 10))

            HStack(spacing: Theme.space2) {
                Button("Import font…") { isImporting = true }
                    .buttonStyle(SecondaryButtonStyle())
                Button("Export specimen") { renderSpecimen() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            if let importMessage {
                Text(importMessage)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }

    private var familyList: some View {
        VStack(alignment: .leading, spacing: Theme.space2) {
            SectionHeader(title: "Families", subtitle: "\(filtered.count) shown")
            ForEach(filtered, id: \.self) { family in
                Button { selected = family } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(family)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Spacer()
                            if selected == family {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        Text("Aa Bb Cc 0123")
                            .font(Font.custom(family, size: 15))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }
                    .padding(Theme.space3)
                    .background(Theme.panel, in: RoundedRectangle(cornerRadius: Theme.innerRadius,
                                                                  style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                            .strokeBorder(selected == family ? Theme.accent.opacity(0.5) : Theme.stroke,
                                          lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Actions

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
            Text("Specimen").font(.system(size: 11, weight: .semibold)).tracking(1.4)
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
        .background(Color(hex: 0x0B0E12))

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
