import CryptoKit
import Foundation

/// A folder of small files named by the SHA-256 of their key. Survives app restarts.
public struct DiskCache: Sendable {
    private let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public func data(for key: String) -> Data? {
        try? Data(contentsOf: file(for: key))
    }

    public func store(_ data: Data, for key: String) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: file(for: key), options: .atomic)
    }

    public func thumbnail(for key: String) -> Thumbnail? {
        data(for: key).flatMap { try? PropertyListDecoder().decode(Thumbnail.self, from: $0) }
    }

    public func store(_ thumbnail: Thumbnail, for key: String) {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        if let data = try? encoder.encode(thumbnail) { store(data, for: key) }
    }

    /// Deletes the least recently written files until the folder fits in `bytes`.
    public func trim(toBytes bytes: Int) {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)) ?? []
        let entries = files.compactMap { file -> (URL, Date, Int)? in
            guard let values = try? file.resourceValues(forKeys: Set(keys)) else { return nil }
            return (file, values.contentModificationDate ?? .distantPast, values.fileSize ?? 0)
        }.sorted { $0.1 < $1.1 }
        var total = entries.reduce(0) { $0 + $1.2 }
        for (file, _, size) in entries where total > bytes {
            try? FileManager.default.removeItem(at: file)
            total -= size
        }
    }

    func fileURL(for key: String) -> URL {
        file(for: key)
    }

    private func file(for key: String) -> URL {
        let name = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return folder.appendingPathComponent(name)
    }
}
