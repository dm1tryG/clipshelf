import Foundation
@testable import ClipKit

@MainActor
final class EventLog {
    var events: [String] = []
}

@MainActor
final class FakePasteboard: PasteboardReading, PasteboardWriting {
    var changeCount = 0
    var current: PasteboardSnapshot?
    let log: EventLog

    init(log: EventLog = EventLog()) { self.log = log }

    func copy(_ content: PasteboardContent, concealed: Bool = false) {
        current = PasteboardSnapshot(content: content, isConcealed: concealed)
        changeCount += 1
    }

    func read() -> PasteboardSnapshot? { current }

    func write(_ kinds: [ClipKind]) {
        log.events.append("write " + kinds.map { "\($0)" }.joined(separator: ", "))
        changeCount += 1
    }
}

@MainActor
final class FakeSourceApp: SourceAppProviding {
    var bundleID: String?
    init(_ bundleID: String? = nil) { self.bundleID = bundleID }
    func frontmostBundleID() -> String? { bundleID }
}

@MainActor
final class FakePaster: Paster {
    let log: EventLog
    init(log: EventLog) { self.log = log }
    func pressPaste() { log.events.append("cmd+v") }
}

struct FakeImageStore: ImageStoring {
    func store(_ png: Data) throws -> URL {
        URL(fileURLWithPath: "/images/\(png.count).png")
    }

    func removeAll(except keep: Set<URL>) {}
}
