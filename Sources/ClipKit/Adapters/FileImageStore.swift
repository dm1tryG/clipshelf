import CryptoKit
import Foundation

/// Saves images as PNG files named by their SHA-256 hash.
public struct FileImageStore: ImageStoring {
    private let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public func store(_ png: Data) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = SHA256.hash(data: png).map { String(format: "%02x", $0) }.joined()
        let url = folder.appendingPathComponent("\(name).png")
        if !FileManager.default.fileExists(atPath: url.path) {
            try png.write(to: url, options: .atomic)
        }
        return url
    }

    public func removeAll(except keep: Set<URL>) {
        let kept = Set(keep.map(\.standardizedFileURL.path))
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where !kept.contains(file.standardizedFileURL.path) {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
