import AppKit
import ClipKit
import LinkPresentation
import Observation
import UniformTypeIdentifiers

struct LinkPreview {
    let title: String?
    let image: NSImage?
}

struct ThumbnailImage {
    let image: NSImage
    let width: Int
    let height: Int
}

/// What is saved on disk for a link: its title and a small PNG of its picture.
private struct LinkRecord: Codable {
    let title: String?
    let image: Data?
}

/// Image thumbnails and link previews for the cards.
/// Both are made off the main thread and kept on disk, so scrolling and restarts stay fast.
@MainActor
@Observable
final class MediaStore {
    private(set) var previews: [URL: LinkPreview] = [:]
    private(set) var thumbnails: [URL: ThumbnailImage] = [:]
    @ObservationIgnored private var loading: Set<URL> = []
    @ObservationIgnored private let cache: DiskCache?

    init(cache: DiskCache? = nil) {
        self.cache = cache
    }

    /// The app runs for weeks: keep only a screenful or two of images in memory.
    /// Everything is on disk, so dropping it costs one fast reload.
    func trimMemory(limit: Int = 80) {
        if thumbnails.count > limit { thumbnails.removeAll() }
        if previews.count > limit { previews.removeAll() }
    }

    func loadThumbnail(_ file: URL) {
        guard thumbnails[file] == nil, !loading.contains(file) else { return }
        loading.insert(file)
        let cache = cache
        Task {
            let thumbnail = await Task.detached(priority: .userInitiated) { () -> Thumbnail? in
                let key = "thumb:" + file.path
                if let cached = cache?.thumbnail(for: key) { return cached }
                guard let made = Thumbnailer.make(fromFile: file) else { return nil }
                cache?.store(made, for: key)
                return made
            }.value
            if let thumbnail, let image = NSImage(data: thumbnail.png) {
                thumbnails[file] = ThumbnailImage(image: image, width: thumbnail.originalWidth, height: thumbnail.originalHeight)
            }
            loading.remove(file)
        }
    }

    func loadPreview(_ url: URL) {
        guard previews[url] == nil, !loading.contains(url), Self.isPublic(url) else { return }
        loading.insert(url)
        let cache = cache
        Task {
            let record = await Task.detached(priority: .utility) { () -> LinkRecord in
                let key = "link:" + url.absoluteString
                if let data = cache?.data(for: key), let saved = try? JSONDecoder().decode(LinkRecord.self, from: data) {
                    return saved
                }
                let fetched = await Self.fetch(url)
                if fetched.title != nil || fetched.image != nil, let data = try? JSONEncoder().encode(fetched) {
                    cache?.store(data, for: key)
                }
                return fetched
            }.value
            previews[url] = LinkPreview(title: record.title, image: record.image.flatMap(NSImage.init(data:)))
            loading.remove(url)
        }
    }

    private nonisolated static func fetch(_ url: URL) async -> LinkRecord {
        let provider = LPMetadataProvider()
        provider.timeout = 8
        guard let metadata = try? await provider.startFetchingMetadata(for: url) else { return LinkRecord(title: nil, image: nil) }
        let title = metadata.title
        guard let imageProvider = metadata.imageProvider ?? metadata.iconProvider else { return LinkRecord(title: title, image: nil) }
        let data: Data? = await withCheckedContinuation { continuation in
            _ = imageProvider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                continuation.resume(returning: data)
            }
        }
        return LinkRecord(title: title, image: data.flatMap { Thumbnailer.make(from: $0)?.png })
    }

    /// No requests to the local network: localhost, *.local, private IPs.
    static func isPublic(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased() else { return false }
        if host == "localhost" || host.hasSuffix(".local") || host.hasSuffix(".localhost") { return false }
        let privatePrefixes = ["127.", "10.", "192.168.", "169.254.", "0."]
        if privatePrefixes.contains(where: host.hasPrefix) { return false }
        if host.hasPrefix("172."), let second = Int(host.split(separator: ".").dropFirst().first ?? ""), (16...31).contains(second) {
            return false
        }
        return true
    }
}
