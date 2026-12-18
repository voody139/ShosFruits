import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// File Workshop: the app container as a List, with a section per workshop
/// folder. Import/export through the system document picker.
struct FileWorkshopView: View {
    @Environment(AppModel.self) private var app

    @State private var selectedFolder: WorkshopStorage.Folder = .wallpapers
    @State private var isImporting = false
    @State private var previewItem: WorkshopStorage.Entry?
    @State private var renaming: WorkshopStorage.Entry?
    @State private var renameText = ""
    @State private var message: String?

    var body: some View {
        List {
            Section {
                Picker("Folder", selection: $selectedFolder) {
                    ForEach(WorkshopStorage.Folder.allCases, id: \.rawValue) { folder in
                        Label(folder.rawValue, systemImage: folder.symbol).tag(folder)
                    }
                }
                .pickerStyle(.menu)

                StatRow(label: "Workshop size",
                        value: ByteCountFormatter.string(
                            fromByteCount: app.storage.totalWorkshopBytes,
                            countStyle: .file))
                StatRow(label: "Library items", value: "\(app.library.items.count)")
                if let message {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            filesSection

            Section {
                Button {
                    isImporting = true
                } label: {
                    Label("Import files…", systemImage: "square.and.arrow.down")
                }
                Button {
                    exportFolder()
                } label: {
                    Label("Archive this folder", systemImage: "archivebox")
                }
            } footer: {
                Text("Other apps' containers are outside this sandbox. The only legal door in is the system document picker, which you have to approve.")
            }
        }
        .navigationTitle("Files")
        .fileImporter(isPresented: $isImporting,
                      allowedContentTypes: [.item],
                      allowsMultipleSelection: true) { result in
            importFiles(result)
        }
        .sheet(item: $previewItem) { item in
            FilePreviewSheet(entry: item, folder: selectedFolder)
        }
        .alert("Rename", isPresented: .init(
            get: { renaming != nil }, set: { if !$0 { renaming = nil } }
        )) {
            TextField("New name", text: $renameText)
            Button("Cancel", role: .cancel) { renaming = nil }
            Button("Rename") { commitRename() }
        }
    }

    private var filesSection: some View {
        let entries = app.storage.entries(in: selectedFolder)
        return Section {
            if entries.isEmpty {
                Text("Empty. Renders and imports land here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(entries) { entry in
                HStack(spacing: 12) {
                    Image(systemName: selectedFolder.symbol)
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(entry.name)
                            .font(.body)
                            .lineLimit(1)
                        Text("\(ByteCountFormatter.string(fromByteCount: entry.byteCount, countStyle: .file)) · "
                             + entry.modified.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    Menu {
                        Button { previewItem = entry } label: {
                            Label("Preview", systemImage: "eye")
                        }
                        Button {
                            renameText = entry.name
                            renaming = entry
                        } label: {
                            Label("Rename", systemImage: "pencil")
                        }
                        ShareLink(item: entry.url) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                        Button(role: .destructive) { delete(entry) } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }
        } header: {
            Text(selectedFolder.rawValue)
        }
    }

    // MARK: Actions

    private func importFiles(_ result: Result<[URL], Error>) {
        do {
            let urls = try result.get()
            var count = 0
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                let name = app.storage.uniqueName(
                    base: (url.lastPathComponent as NSString).deletingPathExtension,
                    ext: url.pathExtension,
                    in: .imports
                )
                try app.storage.write(data, folder: .imports, fileName: name)
                app.addToLibrary(LibraryItem(name: name, kind: .imported,
                                             fileName: name, byteCount: Int64(data.count)))
                count += 1
            }
            message = "Imported \(count) file(s) into imports/."
            selectedFolder = .imports
        } catch {
            message = error.localizedDescription
        }
    }

    private func delete(_ entry: WorkshopStorage.Entry) {
        do {
            try app.storage.delete(folder: selectedFolder, fileName: entry.name)
            app.library.items.removeAll { $0.fileName == entry.name }
            try? app.storage.saveIndex(app.library)
            message = "Deleted \(entry.name)."
        } catch {
            message = error.localizedDescription
        }
    }

    private func commitRename() {
        guard let entry = renaming else { return }
        let trimmed = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != entry.name else { renaming = nil; return }
        do {
            try app.storage.rename(folder: selectedFolder, from: entry.name, to: trimmed)
            if let index = app.library.items.firstIndex(where: { $0.fileName == entry.name }) {
                app.library.items[index].fileName = trimmed
                app.library.items[index].name = trimmed
                try? app.storage.saveIndex(app.library)
            }
            message = "Renamed to \(trimmed)."
        } catch {
            message = error.localizedDescription
        }
        renaming = nil
    }

    private func exportFolder() {
        let entries = app.storage.entries(in: selectedFolder)
        guard !entries.isEmpty else {
            message = "Nothing to archive in \(selectedFolder.rawValue)."
            return
        }
        do {
            let bundle = try BundleArchiver.archive(
                entries: entries,
                folderName: selectedFolder.rawValue,
                into: app.storage
            )
            app.addToLibrary(LibraryItem(
                name: bundle.lastPathComponent, kind: .backup,
                fileName: bundle.lastPathComponent,
                byteCount: Int64((try? Data(contentsOf: bundle).count) ?? 0)
            ))
            message = "Archived \(entries.count) files."
        } catch {
            message = error.localizedDescription
        }
    }
}

/// Simple viewer: images inline, text monospaced, anything else a size summary.
private struct FilePreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let entry: WorkshopStorage.Entry
    let folder: WorkshopStorage.Folder

    @State private var image: UIImage?
    @State private var text: String?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                if let image {
                    Section {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                } else if let text {
                    Section("Text") {
                        Text(text)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                } else if let error {
                    Section {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(Theme.danger)
                    }
                } else {
                    Section { ProgressView() }
                }

                Section {
                    StatRow(label: "Name", value: entry.name)
                    StatRow(label: "Size",
                            value: ByteCountFormatter.string(fromByteCount: entry.byteCount,
                                                             countStyle: .file))
                    StatRow(label: "Folder", value: folder.rawValue)
                    StatRow(label: "Modified",
                            value: entry.modified.formatted(date: .abbreviated,
                                                            time: .shortened))
                }

                Section {
                    ShareLink(item: entry.url) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .navigationTitle(entry.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { load() }
        }
    }

    private func load() {
        do {
            let data = try Data(contentsOf: entry.url)
            if let ui = UIImage(data: data), entry.url.pathExtension.lowercased() != "json" {
                image = ui
            } else if let string = String(data: data, encoding: .utf8), data.count < 200_000 {
                text = string
            } else {
                error = "No inline preview for this type. Use Share to open it elsewhere."
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
