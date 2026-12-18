import AppKit

public final class NSPasteboardAdapter: PasteboardReading, PasteboardWriting {
    private let pasteboard: NSPasteboard
    private static let concealedTypes: [NSPasteboard.PasteboardType] = [
        .init("org.nspasteboard.ConcealedType"),
        .init("org.nspasteboard.TransientType"),
        .init("com.agilebits.onepassword"),
    ]

    private let imagesFolder: URL?

    /// imagesFolder: where our own image files live; they read back as images, not files.
    public init(pasteboard: NSPasteboard = .general, imagesFolder: URL? = nil) {
        self.pasteboard = pasteboard
        self.imagesFolder = imagesFolder?.standardizedFileURL
    }

    public var changeCount: Int { pasteboard.changeCount }

    public func read() -> PasteboardSnapshot? {
        let types = pasteboard.types ?? []
        let concealed = types.contains { Self.concealedTypes.contains($0) }
        let own = types.contains(Self.ownType)
        let remote = types.contains(Self.remoteType)
        func snapshot(_ content: PasteboardContent) -> PasteboardSnapshot {
            PasteboardSnapshot(content: content, isConcealed: concealed, isOwn: own, isRemote: remote)
        }

        if let url = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])?.first as? URL {
            if let imagesFolder,
               url.standardizedFileURL.deletingLastPathComponent().path == imagesFolder.path,
               let png = try? Data(contentsOf: url) {
                return snapshot(.image(png))
            }
            return snapshot(.file(url))
        }
        if let text = pasteboard.string(forType: .string) {
            return snapshot(.text(text))
        }
        if let png = pngData() {
            return snapshot(.image(png))
        }
        return nil
    }

    /// Marks what ClipShelf writes, so the watcher does not save it again.
    static let ownType = NSPasteboard.PasteboardType("app.clipshelf.own")
    /// Set by macOS on copies that arrive through Universal Clipboard.
    static let remoteType = NSPasteboard.PasteboardType("com.apple.is-remote-clipboard")

    public func write(_ kinds: [ClipKind]) {
        pasteboard.clearContents()
        let several = kinds.count > 1
        pasteboard.writeObjects(kinds.map { Self.item(for: $0, withFile: several) })
    }

    /// One pasteboard item per clip. When several images go together, each also carries
    /// its file: apps that take files get every image, apps that take images get one.
    private static func item(for kind: ClipKind, withFile: Bool) -> NSPasteboardItem {
        let item = NSPasteboardItem()
        item.setString("1", forType: ownType)
        switch kind {
        case .text(let text):
            item.setString(text, forType: .string)
        case .link(let url):
            item.setString(url.absoluteString, forType: .URL)
            item.setString(url.absoluteString, forType: .string)
        case .file(let url):
            item.setString(url.absoluteString, forType: .fileURL)
        case .image(let file):
            if withFile { item.setString(file.absoluteString, forType: .fileURL) }
            if let png = try? Data(contentsOf: file) {
                item.setData(png, forType: .png)
                if let tiff = NSImage(data: png)?.tiffRepresentation { item.setData(tiff, forType: .tiff) }
            }
        }
        return item
    }

    private func pngData() -> Data? {
        if let png = pasteboard.data(forType: .png) { return png }
        guard let tiff = pasteboard.data(forType: .tiff),
              let rep = NSBitmapImageRep(data: tiff)
        else { return nil }
        return rep.representation(using: .png, properties: [:])
    }
}
