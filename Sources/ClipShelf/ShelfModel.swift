import ClipKit
import Foundation
import Observation

@MainActor
@Observable
final class ShelfModel {
    enum Naming: Equatable {
        case new
        case rename(Board)
    }

    let service: ClipboardService
    let media: MediaStore
    /// The card under the keyboard cursor.
    var selected = 0
    /// Extra selection from Shift or Cmd. Empty means "only the cursor card".
    private(set) var selection: Set<UUID> = []
    private var anchor = 0
    var focusRequest = 0
    /// When the panel was last opened; cards show "5 minutes ago" against it.
    private(set) var shownAt = Date()
    /// nil means the Clipboard tab (all history).
    private(set) var currentBoard: Board?
    private var boardClips: [Clip] = []
    /// A board name is being typed; the panel keys must not fire.
    var naming: Naming?
    var query = "" {
        didSet {
            searchResults = query.isEmpty || currentBoard != nil ? [] : (try? service.search(query)) ?? []
            resetSelection()
        }
    }
    private var searchResults: [Clip] = []

    var onPaste: ([Clip]) -> Void = { _ in }
    var onCopy: ([Clip]) -> Void = { _ in }
    var onClose: () -> Void = {}

    init(service: ClipboardService, media: MediaStore) {
        self.service = service
        self.media = media
    }

    var visible: [Clip] {
        guard currentBoard != nil else { return query.isEmpty ? service.clips : searchResults }
        guard !query.isEmpty else { return boardClips }
        return boardClips.filter { Self.matches($0, query) }
    }

    /// Selected cards in strip order.
    var selectedClips: [Clip] {
        if selection.isEmpty {
            return visible.indices.contains(selected) ? [visible[selected]] : []
        }
        return visible.filter { selection.contains($0.id) }
    }

    func isSelected(_ index: Int) -> Bool {
        selection.isEmpty ? index == selected : selection.contains(visible[index].id)
    }

    func prepareForShow() {
        shownAt = Date()
        naming = nil
        currentBoard = nil
        query = ""
        resetSelection()
        focusRequest += 1
    }

    // MARK: Tabs and boards

    func showBoard(_ board: Board?) {
        currentBoard = board
        reloadBoardClips()
        query = ""
        resetSelection()
    }

    /// Clipboard tab, then the boards; stops at both ends.
    func switchTab(_ step: Int) {
        let tabs: [Board?] = [nil] + service.boards.map { $0 }
        let index = tabs.firstIndex { $0?.id == currentBoard?.id } ?? 0
        showBoard(tabs[max(0, min(tabs.count - 1, index + step))])
    }

    func createBoard(named name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        naming = nil
        guard !name.isEmpty, let board = try? service.createBoard(named: name) else { return }
        showBoard(board)
    }

    func renameBoard(_ board: Board, to name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        naming = nil
        guard !name.isEmpty else { return }
        try? service.renameBoard(board, to: name)
        if currentBoard?.id == board.id { currentBoard = service.boards.first { $0.id == board.id } }
    }

    func deleteBoard(_ board: Board) {
        try? service.deleteBoard(board)
        if currentBoard?.id == board.id { showBoard(nil) }
    }

    /// A dragged selected card brings the whole selection; any other card goes alone.
    func drop(clipID: UUID, on board: Board) {
        let selectedIDs = Set(selectedClips.map(\.id))
        let clips: [Clip]
        if selectedIDs.contains(clipID) {
            clips = selectedClips
        } else if let clip = visible.first(where: { $0.id == clipID }) ?? service.clips.first(where: { $0.id == clipID }) {
            clips = [clip]
        } else {
            return
        }
        try? service.add(clips, to: board)
        if currentBoard?.id == board.id { reloadBoardClips() }
    }

    // MARK: Cursor and selection

    func move(_ step: Int, extend: Bool = false) {
        guard !visible.isEmpty else { return }
        let target = max(0, min(visible.count - 1, selected + step))
        if extend {
            selected = target
            selectRange(to: target)
        } else {
            selected = target
            anchor = target
            selection = []
        }
    }

    func click(_ index: Int, command: Bool, shift: Bool) {
        guard visible.indices.contains(index) else { return }
        if command {
            if selection.isEmpty, visible.indices.contains(selected) { selection = [visible[selected].id] }
            let id = visible[index].id
            if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
            selected = index
            anchor = index
        } else if shift {
            selected = index
            selectRange(to: index)
        } else {
            selected = index
            anchor = index
            selection = []
        }
    }

    // MARK: Actions

    func paste(at index: Int) {
        guard visible.indices.contains(index) else { return }
        onPaste([visible[index]])
    }

    func pasteSelected() {
        let clips = selectedClips
        if !clips.isEmpty { onPaste(clips) }
    }

    func copySelected() {
        let clips = selectedClips
        if !clips.isEmpty { onCopy(clips) }
    }

    /// In a board: takes the cards off the board. In Clipboard: deletes them from history.
    func deleteSelected() {
        let clips = selectedClips
        if let board = currentBoard {
            for clip in clips { try? service.remove(clip, from: board) }
            reloadBoardClips()
        } else {
            try? service.delete(clips)
            if !query.isEmpty { query = query }
        }
        selection = []
        selected = min(selected, max(0, visible.count - 1))
        anchor = selected
    }

    // MARK: Helpers

    private func reloadBoardClips() {
        boardClips = currentBoard.flatMap { try? service.clips(in: $0) } ?? []
    }

    private static func matches(_ clip: Clip, _ query: String) -> Bool {
        let text: String
        switch clip.kind {
        case .text(let value): text = value
        case .link(let url), .image(let url), .file(let url): text = url.absoluteString
        }
        return text.localizedCaseInsensitiveContains(query)
    }

    private func selectRange(to index: Int) {
        let range = min(anchor, index)...max(anchor, index)
        selection = Set(range.filter(visible.indices.contains).map { visible[$0].id })
    }

    private func resetSelection() {
        selected = 0
        anchor = 0
        selection = []
    }
}
