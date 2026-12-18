import AppKit
import Testing
@testable import ClipKit

@Suite("DiskCache and Thumbnailer")
struct CacheTests {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    private func png(width: Int, height: Int) -> Data {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        return rep.representation(using: .png, properties: [:])!
    }

    /// A link preview is saved, then the app starts again with a new cache object.
    /// The data must come back from disk, and an unknown key must give nothing.
    @Test("Cached data survives a restart")
    func roundTrip() {
        DiskCache(folder: folder).store(Data([1, 2, 3]), for: "https://youtu.be/abc")

        let again = DiskCache(folder: folder)
        #expect(again.data(for: "https://youtu.be/abc") == Data([1, 2, 3]))
        #expect(again.data(for: "https://other.com") == nil)
    }

    /// A 3000 × 1000 screenshot is turned into a thumbnail.
    /// The thumbnail must be at most 600 px on its long side and keep the original size info.
    @Test("Thumbnails are small and remember the original size")
    func thumbnailIsSmall() throws {
        let thumbnail = try #require(Thumbnailer.make(from: png(width: 3000, height: 1000), maxPixel: 600))
        let image = try #require(NSBitmapImageRep(data: thumbnail.png))

        #expect(max(image.pixelsWide, image.pixelsHigh) <= 600)
        #expect(thumbnail.originalWidth == 3000)
        #expect(thumbnail.originalHeight == 1000)
    }

    /// A thumbnail is saved to the cache and read back.
    /// It must be equal to the one saved.
    @Test("Thumbnails round-trip through the cache")
    func thumbnailRoundTrip() throws {
        let thumbnail = try #require(Thumbnailer.make(from: png(width: 50, height: 40), maxPixel: 600))
        let cache = DiskCache(folder: folder)

        cache.store(thumbnail, for: "thumb")

        #expect(cache.thumbnail(for: "thumb") == thumbnail)
    }

    /// Three 100-byte files are cached, the oldest first. The cache is trimmed to 250 bytes.
    /// The oldest file must go, the two newest must stay.
    @Test("Trimming removes the oldest files first")
    func trimRemovesOldest() throws {
        let cache = DiskCache(folder: folder)
        for (index, key) in ["old", "middle", "new"].enumerated() {
            cache.store(Data(repeating: 1, count: 100), for: key)
            try FileManager.default.setAttributes(
                [.modificationDate: Date(timeIntervalSince1970: Double(index + 1) * 1000)],
                ofItemAtPath: cache.fileURL(for: key).path
            )
        }

        cache.trim(toBytes: 250)

        #expect(cache.data(for: "old") == nil)
        #expect(cache.data(for: "middle") != nil)
        #expect(cache.data(for: "new") != nil)
    }

    /// A real PNG file is on disk, like the ones the image store writes.
    /// A thumbnail must be made from the file, with the original size kept.
    @Test("Thumbnails are made from image files")
    func thumbnailFromFile() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("photo.png")
        try png(width: 1200, height: 800).write(to: file)

        let thumbnail = try #require(Thumbnailer.make(fromFile: file))

        #expect(thumbnail.originalWidth == 1200)
    }
}
