import Foundation
import GRDB
import Testing
@testable import ClipKit

@Suite("Boards")
@MainActor
struct BoardTests {
    let log = EventLog()
    let service: ClipboardService

    init() throws {
        var tick = 0.0
        let pasteboard = FakePasteboard(log: log)
        service = ClipboardService(
            repository: try GRDBClipRepository(db: DatabaseQueue()),
            writer: pasteboard,
            sourceApp: FakeSourceApp("com.apple.Safari"),
            images: FakeImageStore(),
            paster: FakePaster(log: log),
            pasteGap: .zero,
            now: { tick += 1; return Date(timeIntervalSince1970: tick) }
        )
    }

    private func copy(_ text: String) throws {
        try service.handle(PasteboardSnapshot(content: .text(text)))
    }

    /// The user creates two boards.
    /// They must be listed in creation order, each with its own color.
    @Test("New boards are listed in order with different colors")
    func createBoards() throws {
        let links = try service.createBoard(named: "Useful Links")
        let code = try service.createBoard(named: "Code Snippets")

        #expect(service.boards == [links, code])
        #expect(links.colorIndex != code.colorIndex)
    }

    /// Two cards are dropped on a board, one by one.
    /// The board must show both, the last dropped first; history keeps both too.
    @Test("Dropped cards show on the board, last dropped first")
    func dropOnBoard() throws {
        try copy("a")
        try copy("b")
        let board = try service.createBoard(named: "Snippets")
        let a = service.clips[1], b = service.clips[0]

        try service.add([a], to: board)
        try service.add([b], to: board)

        #expect(try service.clips(in: board) == [b, a])
        #expect(service.clips.count == 2)
    }

    /// The same card is dropped on a board twice.
    /// It must be on the board once.
    @Test("A card is on a board only once")
    func noDuplicatesOnBoard() throws {
        try copy("a")
        let board = try service.createBoard(named: "Snippets")

        try service.add(service.clips, to: board)
        try service.add(service.clips, to: board)

        #expect(try service.clips(in: board).count == 1)
    }

    /// A card on a board is copied again from another app, then used with Cmd+C.
    /// Moving it to the top of history must not take it off the board.
    @Test("Moving a card to the top keeps it on its boards")
    func touchKeepsBoard() throws {
        try copy("a")
        let board = try service.createBoard(named: "Snippets")
        try service.add(service.clips, to: board)
        try copy("b")

        try copy("a")
        service.copy(service.clips[0])

        #expect(try service.clips(in: board).map(\.kind) == [.text("a")])
    }

    /// The user removes a card from a board.
    /// It must leave the board but stay in history.
    @Test("Removing from a board keeps the card in history")
    func removeFromBoard() throws {
        try copy("a")
        let board = try service.createBoard(named: "Snippets")
        try service.add(service.clips, to: board)

        try service.remove(service.clips[0], from: board)

        #expect(try service.clips(in: board).isEmpty)
        #expect(service.clips.count == 1)
    }

    /// The user deletes a board.
    /// The board must go away, its cards must stay in history.
    @Test("Deleting a board keeps its cards in history")
    func deleteBoard() throws {
        try copy("a")
        let board = try service.createBoard(named: "Snippets")
        try service.add(service.clips, to: board)

        try service.deleteBoard(board)

        #expect(service.boards.isEmpty)
        #expect(service.clips.count == 1)
    }

    /// The user renames a board.
    /// The new name must be saved and the color must stay.
    @Test("Renaming a board keeps its color")
    func renameBoard() throws {
        let board = try service.createBoard(named: "Old")

        try service.renameBoard(board, to: "New")

        #expect(service.boards.map(\.name) == ["New"])
        #expect(service.boards[0].colorIndex == board.colorIndex)
    }

    /// A card is on a board and the user deletes it from history.
    /// It must be gone from the board as well.
    @Test("Deleting a card from history removes it from boards")
    func deleteClipEverywhere() throws {
        try copy("a")
        let board = try service.createBoard(named: "Snippets")
        try service.add(service.clips, to: board)

        try service.delete(service.clips[0])

        #expect(try service.clips(in: board).isEmpty)
    }
}
