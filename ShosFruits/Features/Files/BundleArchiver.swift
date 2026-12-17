import Foundation

/// Self-contained `.shosbundle` container: a JSON manifest plus base64 payloads.
///
/// Why not a ZIP? Foundation has no public zip API, and adding a third-party
/// archiver for a course project would hide the interesting part. This format is
/// explicit, versioned, and can be read by any language in five lines.
struct BundleArchiver {

    struct Manifest: Codable {
        var version: Int
        var createdAt: Date
        var sourceFolder: String
        var files: [File]
        var appVendor: String
    }

    struct File: Codable {
        var name: String
        var bytes: Int
        var payload: Data
    }

    enum ArchiveError: LocalizedError {
        case empty
        case badVersion(Int)

        var errorDescription: String? {
            switch self {
            case .empty: "Nothing to archive."
            case .badVersion(let v): "Bundle version \(v) is not supported."
            }
        }
    }

    static let currentVersion = 1
    static let vendor = "ShosFruits · t.me/voodynn"

    @discardableResult
    static func archive(entries: [WorkshopStorage.Entry],
                        folderName: String,
                        into storage: WorkshopStorage) throws -> URL {
        guard !entries.isEmpty else { throw ArchiveError.empty }

        let files = try entries.compactMap { entry -> File? in
            guard !entry.isDirectory else { return nil }
            let data = try Data(contentsOf: entry.url)
            return File(name: entry.name, bytes: data.count, payload: data)
        }

        let manifest = Manifest(
            version: currentVersion,
            createdAt: .now,
            sourceFolder: folderName,
            files: files,
            appVendor: vendor
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(manifest)

        let stamp = ISO8601DateFormatter().string(from: .now)
            .replacingOccurrences(of: ":", with: "-")
        let name = storage.uniqueName(base: "shos-\(folderName)-\(stamp)",
                                      ext: "shosbundle", in: .backups)
        return try storage.write(data, folder: .backups, fileName: name)
    }

    /// Read a bundle back. Used by the preview sheet and by the restore path.
    static func read(_ url: URL) throws -> Manifest {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let manifest = try decoder.decode(Manifest.self, from: data)
        guard manifest.version <= currentVersion else {
            throw ArchiveError.badVersion(manifest.version)
        }
        return manifest
    }

    /// Extract a bundle into the imports folder, returning what was written.
    @discardableResult
    static func extract(_ url: URL, into storage: WorkshopStorage) throws -> [String] {
        let manifest = try read(url)
        return try manifest.files.map { file in
            let name = storage.uniqueName(
                base: (file.name as NSString).deletingPathExtension,
                ext: (file.name as NSString).pathExtension,
                in: .imports
            )
            try storage.write(file.payload, folder: .imports, fileName: name)
            return name
        }
    }
}
