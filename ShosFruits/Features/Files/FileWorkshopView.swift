import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// File Workshop: a real browser over the app container plus import/export.
///
/// This is the honest version of "file manager" on iOS. Anything the sandbox
/// does not own must come through the document picker, which is a user grant,
/// not a bypass.
struct FileWorkshopView: View {
    @Environment(AppModel.self) private var app

    @State private var openFolder: WorkshopStorage.Folder = .wallpapers
    @State private var isImporting = false
    @State private var previewItem: WorkshopStorage.Entry?
    @State private var renaming: WorkshopStorage.Entry?
    @State private var renameText = ""
    @State private var message: String?

    var body: some View {
        StudioScreen(title: "Files",
                     subtitle: "Workshop container · imports land in imports/") {
            folderBar
            storageCard
            entriesList
            actions
            Disclaimer(text: "Other apps' containers are outside this sandbox. The only legal door in "
                       + "is the system document picker, which you have to approve.")
        }
        .fileImporter(isPresented: $isImporting,
                      allowedContentTypes: [.item],
                      allowsMultipleSelection: true) { result in
            importFiles(result)
        }
        .sheet(item: $previewItem) { item in
            FilePreviewSheet(entry: item, folder: openFolder)
        }
        .alert("Rename", isPresented: .init(
            get: { renaming != nil }, set: { if !$0 { renaming = nil } }
        )) {
            TextField("New name", text: $renameText)
            Button("Cancel", role: .cancel) { renaming = nil }
            Button("Rename") { commitRename() }
        }
    }

    private var folderBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Theme.space2) {
                ForEach(WorkshopStorage.Folder.allCases, id: \.rawValue) { folder in
                    let active = openFolder == folder
                    Button { openFolder = folder } label: {
                        HStack(spacing: 6) {
                            Image(systemName: folder.symbol).font(.system(size: 11))
                            Text(folder.rawValue).font(.system(size: 11, weight: .medium))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .foregroundStyle(active ? Theme.accent : Theme.textSecondary)
                        .background(active ? Theme.accent.opacity(0.14) : Theme.panel,
                                    in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private var storageCard: some View {
        Card {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Workshop size").font(.system(size: 11))
                        .foregroundStyle(Theme.textTertiary)
                    Text(ByteCountFormatter.string(
                        fromByteCount: app.storage.totalWorkshopBytes, countStyle: .file))
                        .font(Theme.display(22))
                        .foregroundStyle(Theme.textPrimary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Library items").font(.system(size: 11))
                        .foregroundStyle(Theme.textTertiary)
                    Text("\(app.library.items.count)")
                        .font(Theme.display(22))
                        .foregroundStyle(Theme.accent)
                }
            }
            if let message {
                Text(message).font(.system(size: 11)).foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private var entriesList: some View {
        let entries = app.storage.entries(in: openFolder)
        return VStack(alignment: .leading, spacing: Theme.space2) {
            SectionHeader(title: openFolder.rawValue, subtitle: "\(entries.count) files")
            if entries.isEmpty {
                Card {
                    Text("Empty. Renders and imports land here.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            ForEach(entries) { entry in
                Card(padding: Theme.space3) {
                    HStack(spacing: Theme.space3) {
                        Image(systemName: openFolder.symbol)
                            .font(.system(size: 15))
                            .frame(width: 32, height: 32)
                            .background(Theme.panelRaised, in: RoundedRectangle(cornerRadius: 8))
                            .foregroundStyle(Theme.cyan)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(entry.name)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            Text("\(ByteCountFormatter.string(fromByteCount: entry.byteCount, countStyle: .file)) · "
                                 + entry.modified.formatted(date: .abbreviated, time: .shortened))
                                .font(.system(size: 10))
                                .foregroundStyle(Theme.textTertiary)
                        }
                        Spacer(minLength: 4)
                        Menu {
                            Button("Preview") { previewItem = entry }
                            Button("Rename") {
                                renameText = entry.name
                                renaming = entry
                            }
                            ShareLink(item: entry.url) { Label("Share", systemImage: "square.and.arrow.up") }
                            Button("Delete", role: .destructive) { delete(entry) }
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.textSecondary)
                                .frame(width: 28, height: 28)
                        }
                    }
                }
            }
        }
    }

    private var actions: some View {
        HStack(spacing: Theme.space2) {
            Button("Import files…") { isImporting = true }
                .buttonStyle(SecondaryButtonStyle())
            Button("Export folder") { exportFolder() }
                .buttonStyle(SecondaryButtonStyle())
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
            openFolder = .imports
        } catch {
            message = error.localizedDescription
        }
    }

    private func delete(_ entry: WorkshopStorage.Entry) {
        do {
            try app.storage.delete(folder: openFolder, fileName: entry.name)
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
            try app.storage.rename(folder: openFolder, from: entry.name, to: trimmed)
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
        let entries = app.storage.entries(in: openFolder)
        guard !entries.isEmpty else {
            message = "Nothing to export in \(openFolder.rawValue)."
            return
        }
        do {
            let bundle = try BundleArchiver.archive(
                entries: entries,
                folderName: openFolder.rawValue,
                into: app.storage
            )
            app.addToLibrary(LibraryItem(name: bundle.lastPathComponent, kind: .backup,
                                         fileName: bundle.lastPathComponent,
                                         byteCount: Int64((try? Data(contentsOf: bundle).count) ?? 0)))
            message = "Archived \(entries.count) files."
        } catch {
            message = error.localizedDescription
        }
    }
}

/// Simple viewer: shows images, text, or a size summary.
private struct FilePreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let entry: WorkshopStorage.Entry
    let folder: WorkshopStorage.Folder

    @State private var image: UIImage?
    @State private var text: String?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.space3) {
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: Theme.innerRadius))
                    } else if let text {
                        Text(text)
                            .font(Theme.mono(11))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else if let error {
                        Text(error).font(.system(size: 12)).foregroundStyle(Theme.danger)
                    } else {
                        ProgressView()
                    }

                    Card {
                        StatRow(label: "Name", value: entry.name)
                        StatRow(label: "Size",
                                value: ByteCountFormatter.string(fromByteCount: entry.byteCount,
                                                                 countStyle: .file))
                        StatRow(label: "Folder", value: folder.rawValue)
                        StatRow(label: "Modified",
                                value: entry.modified.formatted(date: .abbreviated,
                                                                time: .shortened))
                    }
                    ShareLink(item: entry.url) {
                        Text("Share")
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                .padding(Theme.space4)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(entry.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { load() }
        }
        .preferredColorScheme(.dark)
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
