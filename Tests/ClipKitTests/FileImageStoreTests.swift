import Foundation
import Testing
@testable import ClipKit

@Suite("FileImageStore")
struct FileImageStoreTests {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    /// The same screenshot is copied twice.
    /// Both times it must map to one file on disk, so history can find the duplicate.
    @Test("Same image data gives the same file")
    func sameDataSameFile() throws {
        let store = FileImageStore(folder: folder)
        let png = Data([1, 2, 3])

        let first = try store.store(png)
        let second = try store.store(png)

        #expect(first == second)
        #expect(try Data(contentsOf: first) == png)
    }

    /// The store sits in /tmp/..., but the database wrote the same file as /private/tmp/...
    /// (on macOS /tmp is a link to /private/tmp). Cleanup must see it is the same file and keep it.
    @Test("Cleanup keeps a used file written with another path")
    func cleanupKeepsSameFileOtherPath() throws {
        let linked = URL(fileURLWithPath: "/tmp").appendingPathComponent(UUID().uuidString)
        let store = FileImageStore(folder: linked)
        let file = try store.store(Data([9, 9]))
        let samePlace = URL(fileURLWithPath: "/private" + file.path)
        store.removeAll(except: [samePlace])
        #expect(FileManager.default.fileExists(atPath: file.path))

        let privateStore = FileImageStore(folder: URL(fileURLWithPath: "/private" + linked.path))
        privateStore.removeAll(except: [file])
        #expect(FileManager.default.fileExists(atPath: file.path))
    }
}
