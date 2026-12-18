import AppKit
import Testing
@testable import ClipKit

@Suite("NSPasteboardAdapter")
@MainActor
struct NSPasteboardAdapterTests {
    let pasteboard = NSPasteboard(name: .init("clipshelf-test-\(UUID().uuidString)"))
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    private func pngFile(_ name: String) throws -> URL {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 2, pixelsHigh: 2, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(name)
        try rep.representation(using: .png, properties: [:])!.write(to: url)
        return url
    }

    /// Two images are copied together with Cmd+C.
    /// The pasteboard must hold two items, and each must carry its file and its PNG,
    /// so apps that take files get both and apps that take images still get one.
    @Test("Several images go to the pasteboard as files with PNG data")
    func severalImagesAsFiles() throws {
        let first = try pngFile("a.png")
        let second = try pngFile("b.png")

        NSPasteboardAdapter(pasteboard: pasteboard).write([.image(first), .image(second)])

        let items = pasteboard.pasteboardItems ?? []
        #expect(items.count == 2)
        #expect(items.compactMap { $0.string(forType: .fileURL).flatMap(URL.init(string:)) } == [first, second])
        #expect(items.allSatisfy { $0.data(forType: .png) != nil })
    }

    /// After our own Cmd+C of images, the watcher reads the pasteboard back.
    /// Our image files must read as images, not as new "File" cards.
    @Test("Our own image files read back as images")
    func ownImagesReadAsImages() throws {
        let first = try pngFile("a.png")
        let adapter = NSPasteboardAdapter(pasteboard: pasteboard, imagesFolder: folder)
        adapter.write([.image(first), .image(try pngFile("b.png"))])

        #expect(adapter.read()?.content == .image(try Data(contentsOf: first)))
    }

    /// ClipShelf joins two texts and writes them with Cmd+C.
    /// Reading back must say "this is ours", so history does not get a new card.
    @Test("Our own writes are marked as ours")
    func ownWritesMarked() {
        let adapter = NSPasteboardAdapter(pasteboard: pasteboard)

        adapter.write([.text("a\nb")])

        #expect(adapter.read()?.isOwn == true)
    }

    /// Another app copies text.
    /// It must not be marked as ours.
    @Test("Copies from other apps are not marked as ours")
    func othersNotMarked() {
        pasteboard.clearContents()
        pasteboard.setString("hi", forType: .string)

        #expect(NSPasteboardAdapter(pasteboard: pasteboard).read()?.isOwn == false)
    }

    /// Universal Clipboard marks copies from the iPhone with com.apple.is-remote-clipboard.
    /// Reading such a copy must say it came from another device.
    @Test("Universal Clipboard copies read as remote")
    func remoteMarked() {
        pasteboard.clearContents()
        let item = NSPasteboardItem()
        item.setString("hi", forType: .string)
        item.setString("", forType: .init("com.apple.is-remote-clipboard"))
        pasteboard.writeObjects([item])

        #expect(NSPasteboardAdapter(pasteboard: pasteboard).read()?.isRemote == true)
    }
}
