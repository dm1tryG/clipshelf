import Foundation
import GRDB
import Testing
@testable import ClipKit

@Suite("Housekeeping")
@MainActor
struct HousekeepingTests {
    let log = EventLog()
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    private func makeService(limit: Int = 500) throws -> ClipboardService {
        var tick = 0.0
        return ClipboardService(
            repository: try GRDBClipRepository(db: DatabaseQueue()),
            writer: FakePasteboard(log: log),
            sourceApp: FakeSourceApp("com.apple.Safari"),
            images: FileImageStore(folder: folder.appendingPathComponent("images")),
            paster: FakePaster(log: log),
            historyLimit: limit,
            pasteGap: .zero,
            now: { tick += 1; return Date(timeIntervalSince1970: tick) }
        )
    }

    private func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    /// History is limited to 3 cards; "a" is on a board. Five texts are copied.
    /// Only the newest 3 stay in history, old "b" is gone for good, and "a" stays on its board.
    @Test("Old cards are removed, cards on boards stay")
    func prunesOldCards() throws {
        let service = try makeService(limit: 3)
        for text in ["a", "b"] { try service.handle(PasteboardSnapshot(content: .text(text))) }
        let board = try service.createBoard(named: "Keep")
        try service.add([service.clips[1]], to: board)
        for text in ["c", "d", "e"] { try service.handle(PasteboardSnapshot(content: .text(text))) }

        #expect(service.clips.map(\.kind) == [.text("e"), .text("d"), .text("c")])
        #expect(try service.search("b").isEmpty)
        #expect(try service.clips(in: board).map(\.kind) == [.text("a")])
    }

    /// History is limited to 1 card. Two different images are copied.
    /// The file of the first image must be deleted from disk, the second must stay.
    @Test("Image files of removed cards are deleted")
    func removesImageFiles() throws {
        let service = try makeService(limit: 1)
        try service.handle(PasteboardSnapshot(content: .image(Data([1]))))
        guard case .image(let first) = service.clips[0].kind else { Issue.record("no image"); return }
        try service.handle(PasteboardSnapshot(content: .image(Data([2]))))
        guard case .image(let second) = service.clips[0].kind else { Issue.record("no image"); return }

        #expect(!exists(first))
        #expect(exists(second))
    }

    /// An image card is deleted by hand.
    /// Its file must be deleted from disk too.
    @Test("Deleting an image card deletes its file")
    func deleteRemovesFile() throws {
        let service = try makeService()
        try service.handle(PasteboardSnapshot(content: .image(Data([7]))))
        guard case .image(let file) = service.clips[0].kind else { Issue.record("no image"); return }

        try service.delete([service.clips[0]])

        #expect(!exists(file))
        #expect(service.clips.isEmpty)
    }

    /// Three cards, one of them on a board. The user picks Clear History.
    /// Only the board card must stay, and the board must still have it.
    @Test("Clear History keeps cards that are on boards")
    func clearKeepsBoards() throws {
        let service = try makeService()
        for text in ["a", "b", "c"] { try service.handle(PasteboardSnapshot(content: .text(text))) }
        let board = try service.createBoard(named: "Keep")
        try service.add([service.clips[2]], to: board)

        try service.clearHistory()

        #expect(service.clips.map(\.kind) == [.text("a")])
        #expect(try service.clips(in: board).map(\.kind) == [.text("a")])
    }

    /// Two of three cards are deleted in one go.
    /// Only the third card must stay.
    @Test("Several cards are deleted at once")
    func deletesSeveral() throws {
        let service = try makeService()
        for text in ["a", "b", "c"] { try service.handle(PasteboardSnapshot(content: .text(text))) }

        try service.delete(Array(service.clips.prefix(2)))

        #expect(service.clips.map(\.kind) == [.text("a")])
    }
}
