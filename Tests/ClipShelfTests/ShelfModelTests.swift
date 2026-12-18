import ClipKit
import Foundation
import GRDB
import Testing
@testable import ClipShelf

@MainActor
final class NoopPasteboard: PasteboardWriting, SourceAppProviding, Paster {
    func write(_ kinds: [ClipKind]) {}
    func frontmostBundleID() -> String? { nil }
    func pressPaste() {}
}

struct NoopImages: ImageStoring {
    func store(_ png: Data) throws -> URL { URL(fileURLWithPath: "/dev/null") }
    func removeAll(except keep: Set<URL>) {}
}

@Suite("ShelfModel")
@MainActor
struct ShelfModelTests {
    let model: ShelfModel

    init() throws {
        let noop = NoopPasteboard()
        var tick = 0.0
        let service = ClipboardService(
            repository: try GRDBClipRepository(db: DatabaseQueue()),
            writer: noop, sourceApp: noop, images: NoopImages(), paster: noop,
            now: { tick += 1; return Date(timeIntervalSince1970: tick) }
        )
        for text in ["one", "two", "three"] {
            try service.handle(PasteboardSnapshot(content: .text(text)))
        }
        model = ShelfModel(service: service, media: MediaStore())
    }

    /// Three cards; the user presses → five times, then ← ten times.
    /// The selection must stop at the last card, then at the first one.
    @Test("Arrows move the selection and stop at the edges")
    func arrowsStopAtEdges() {
        for _ in 0..<5 { model.move(1) }
        #expect(model.selected == 2)
        for _ in 0..<10 { model.move(-1) }
        #expect(model.selected == 0)
    }

    /// The user presses Cmd+2, then Cmd+9 with only three cards.
    /// Cmd+2 must paste the second card; Cmd+9 must do nothing.
    @Test("Cmd+number pastes that card, out of range does nothing")
    func commandNumberPastes() {
        var pasted: [ClipKind] = []
        model.onPaste = { pasted += $0.map(\.kind) }

        model.paste(at: 1)
        model.paste(at: 8)

        #expect(pasted == [.text("two")])
    }

    /// The user moves to the third card, then types a search.
    /// Only matching cards show and the selection goes back to the first one.
    @Test("Typing a search filters cards and resets the selection")
    func searchFiltersAndResets() {
        model.move(2)

        model.query = "tw"

        #expect(model.visible.map(\.kind) == [.text("two")])
        #expect(model.selected == 0)
    }

    /// The panel opens again after a search.
    /// The old search text must be gone so the full history shows.
    @Test("Opening the panel clears the old search")
    func showClearsSearch() {
        model.query = "tw"

        model.prepareForShow()

        #expect(model.visible.count == 3)
    }

    /// Cards: three, two, one. The user presses Shift+→ twice from the first card.
    /// All three cards must be selected.
    @Test("Shift+arrow extends the selection")
    func shiftArrowExtends() {
        model.move(1, extend: true)
        model.move(1, extend: true)

        #expect(model.selectedClips.map(\.kind) == [.text("three"), .text("two"), .text("one")])
    }

    /// After a Shift selection the user presses → without Shift.
    /// Only the card under the cursor must stay selected.
    @Test("A plain arrow drops the multi-selection")
    func plainArrowResets() {
        model.move(1, extend: true)

        model.move(1)

        #expect(model.selectedClips.map(\.kind) == [.text("one")])
    }

    /// The user Cmd-clicks the third card, then Cmd-clicks the first one again.
    /// Only the third card must stay selected.
    @Test("Cmd+click toggles a card")
    func commandClickToggles() {
        model.click(2, command: true, shift: false)
        model.click(0, command: true, shift: false)

        #expect(model.selectedClips.map(\.kind) == [.text("one")])
    }

    /// The user Shift-clicks the third card while the first is selected.
    /// The whole range must be selected.
    @Test("Shift+click selects a range")
    func shiftClickRange() {
        model.click(2, command: false, shift: true)

        #expect(model.selectedClips.count == 3)
    }

    /// Two cards are selected and the user presses Enter.
    /// Both must be sent to paste, in the order they show on the strip.
    @Test("Enter pastes all selected cards in strip order")
    func enterPastesAll() {
        var pasted: [ClipKind] = []
        model.onPaste = { pasted = $0.map(\.kind) }
        model.click(2, command: true, shift: false)

        model.pasteSelected()

        #expect(pasted == [.text("three"), .text("one")])
    }

    /// A board holds only "two".
    /// Opening the board must show only that card.
    @Test("A board shows only its cards")
    func boardShowsItsCards() throws {
        let board = try model.service.createBoard(named: "Snippets")
        try model.service.add([model.visible[1]], to: board)

        model.showBoard(board)

        #expect(model.visible.map(\.kind) == [.text("two")])
    }

    /// Inside a board the user presses Cmd+Backspace.
    /// The card must leave the board but stay in history.
    @Test("Delete inside a board only takes the card off the board")
    func deleteInBoardKeepsHistory() throws {
        let board = try model.service.createBoard(named: "Snippets")
        try model.service.add([model.visible[0]], to: board)
        model.showBoard(board)

        model.deleteSelected()

        #expect(model.visible.isEmpty)
        #expect(model.service.clips.count == 3)
    }

    /// Cards "three" and "one" are selected; the user drags "one" to a board.
    /// Both selected cards must land on the board.
    @Test("Dragging a selected card drops the whole selection")
    func dropSelection() throws {
        let board = try model.service.createBoard(named: "Snippets")
        model.click(2, command: true, shift: false)

        model.drop(clipID: model.visible[2].id, on: board)

        #expect(try model.service.clips(in: board).map(\.kind) == [.text("three"), .text("one")])
    }

    /// Card "three" is selected; the user drags card "two", which is not selected.
    /// Only "two" must land on the board.
    @Test("Dragging a card that is not selected drops only it")
    func dropSingle() throws {
        let board = try model.service.createBoard(named: "Snippets")

        model.drop(clipID: model.visible[1].id, on: board)

        #expect(try model.service.clips(in: board).map(\.kind) == [.text("two")])
    }

    /// A board holds "one" and "two"; the user types "tw".
    /// Only "two" must show.
    @Test("Search inside a board filters its cards")
    func searchInBoard() throws {
        let board = try model.service.createBoard(named: "Snippets")
        try model.service.add([model.visible[1], model.visible[2]], to: board)
        model.showBoard(board)

        model.query = "TW"

        #expect(model.visible.map(\.kind) == [.text("two")])
    }

    /// Tabs: Clipboard, A, B. The user presses Cmd+→ three times, then Cmd+← once.
    /// It must stop at B, then go back to A.
    @Test("Cmd+arrows switch tabs and stop at the ends")
    func switchTabs() throws {
        let a = try model.service.createBoard(named: "A")
        let b = try model.service.createBoard(named: "B")

        for _ in 0..<3 { model.switchTab(1) }
        #expect(model.currentBoard == b)
        model.switchTab(-1)
        #expect(model.currentBoard == a)
    }

    /// The user types a name for a new board, with spaces around it, and presses Enter.
    /// A board with the trimmed name must be created and opened. A blank name must do nothing.
    @Test("Naming a new board creates and opens it")
    func createBoardFromName() {
        model.createBoard(named: "  Links  ")
        model.createBoard(named: "   ")

        #expect(model.service.boards.map(\.name) == ["Links"])
        #expect(model.currentBoard?.name == "Links")
    }
}

