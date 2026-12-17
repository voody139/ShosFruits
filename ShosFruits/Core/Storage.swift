import Foundation

/// The app's own workshop folder. Everything ShosFruits creates lands here, so
/// the "Files" tab is a real file browser and not a mocked list.
///
/// Layout:
///   Documents/
///     Workshop/
///       wallpapers/  iconsheets/  fonts/  backups/  reports/  imports/
///       index.json
struct WorkshopStorage {

    enum StorageError: LocalizedError {
        case cannotCreateDirectory(String)
        case missing(URL)

        var errorDescription: String? {
            switch self {
            case .cannotCreateDirectory(let p): "Could not create \(p)."
            case .missing(let url): "Missing file at \(url.lastPathComponent)."
            }
        }
    }

    let root: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        root = docs.appendingPathComponent("Workshop", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        for folder in Folder.allCases {
            try? FileManager.default.createDirectory(
                at: url(for: folder), withIntermediateDirectories: true
            )
        }
    }

    enum Folder: String, CaseIterable {
        case wallpapers, iconsheets, fonts, backups, reports, imports

        var symbol: String {
            switch self {
            case .wallpapers: "photo.on.rectangle.angled"
            case .iconsheets: "square.grid.3x3.fill"
            case .fonts: "textformat"
            case .backups: "archivebox"
            case .reports: "doc.text.magnifyingglass"
            case .imports: "tray.and.arrow.down"
            }
        }
    }

    func url(for folder: Folder) -> URL {
        root.appendingPathComponent(folder.rawValue, isDirectory: true)
    }

    func url(for folder: Folder, fileName: String) -> URL {
        url(for: folder).appendingPathComponent(fileName)
    }

    // MARK: Index

    func loadIndex() throws -> LibraryIndex {
        let indexURL = root.appendingPathComponent("index.json")
        guard FileManager.default.fileExists(atPath: indexURL.path) else {
            return LibraryIndex()
        }
        let data = try Data(contentsOf: indexURL)
        return try JSONDecoder.shos.decode(LibraryIndex.self, from: data)
    }

    func saveIndex(_ index: LibraryIndex) throws {
        let indexURL = root.appendingPathComponent("index.json")
        let data = try JSONEncoder.shos.encode(index)
        try data.write(to: indexURL, options: .atomic)
    }

    // MARK: Write / read

    @discardableResult
    func write(_ data: Data, folder: Folder, fileName: String) throws -> URL {
        let target = url(for: folder, fileName: fileName)
        try data.write(to: target, options: .atomic)
        return target
    }

    @discardableResult
    func writeText(_ text: String, folder: Folder, fileName: String) throws -> URL {
        try write(Data(text.utf8), folder: folder, fileName: fileName)
    }

    func read(folder: Folder, fileName: String) throws -> Data {
        let target = url(for: folder, fileName: fileName)
        guard FileManager.default.fileExists(atPath: target.path) else {
            throw StorageError.missing(target)
        }
        return try Data(contentsOf: target)
    }

    func delete(_ item: LibraryItem) throws {
        let folder = WorkshopStorage.folder(for: item.kind)
        let target = url(for: folder, fileName: item.fileName)
        if FileManager.default.fileExists(atPath: target.path) {
            try FileManager.default.removeItem(at: target)
        }
    }

    func delete(folder: Folder, fileName: String) throws {
        let target = url(for: folder, fileName: fileName)
        if FileManager.default.fileExists(atPath: target.path) {
            try FileManager.default.removeItem(at: target)
        }
    }

    func rename(folder: Folder, from: String, to: String) throws {
        let source = url(for: folder, fileName: from)
        let destination = url(for: folder, fileName: to)
        guard FileManager.default.fileExists(atPath: source.path) else {
            throw StorageError.missing(source)
        }
        try FileManager.default.moveItem(at: source, to: destination)
    }

    // MARK: Listing

    struct Entry: Identifiable, Hashable {
        let id: String
        let name: String
        let url: URL
        let byteCount: Int64
        let modified: Date
        let isDirectory: Bool
    }

    func entries(in folder: Folder) -> [Entry] {
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: url(for: folder),
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        return contents.compactMap { url in
            let values = try? url.resourceValues(
                forKeys: [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey]
            )
            return Entry(
                id: url.lastPathComponent,
                name: url.lastPathComponent,
                url: url,
                byteCount: Int64(values?.fileSize ?? 0),
                modified: values?.contentModificationDate ?? .distantPast,
                isDirectory: values?.isDirectory ?? false
            )
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Unique file name, so the second export of the day does not overwrite the first.
    func uniqueName(base: String, ext: String, in folder: Folder) -> String {
        let existing = Set(entries(in: folder).map(\.name))
        var candidate = "\(base).\(ext)"
        var index = 2
        while existing.contains(candidate) {
            candidate = "\(base)-\(index).\(ext)"
            index += 1
        }
        return candidate
    }

    static func folder(for kind: LibraryItem.Kind) -> Folder {
        switch kind {
        case .wallpaper: .wallpapers
        case .iconSheet: .iconsheets
        case .fontSample: .fonts
        case .backup: .backups
        case .report: .reports
        case .imported: .imports
        }
    }

    var totalWorkshopBytes: Int64 {
        Folder.allCases.reduce(0) { sum, folder in
            sum + entries(in: folder).reduce(0) { $0 + $1.byteCount }
        }
    }
}

extension JSONEncoder {
    static var shos: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }
}

extension JSONDecoder {
    static var shos: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}
