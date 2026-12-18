import Foundation
import Observation

/// The core: turns pasteboard changes into history and pastes clips back.
@MainActor
@Observable
public final class ClipboardService {
    public private(set) var clips: [Clip] = []
    public private(set) var boards: [Board] = []
    /// Number of board colors in the app's palette.
    public static let boardColorCount = 8

    private let repository: HistoryStore
    private let writer: PasteboardWriting
    private let sourceApp: SourceAppProviding
    private let images: ImageStoring
    private let paster: Paster
    private let rules: ClipRules
    private let historyLimit: Int
    private let pasteGap: Duration
    private let now: () -> Date

    public init(
        repository: HistoryStore,
        writer: PasteboardWriting,
        sourceApp: SourceAppProviding,
        images: ImageStoring,
        paster: Paster,
        rules: ClipRules = .standard,
        historyLimit: Int = 500,
        pasteGap: Duration = .milliseconds(150),
        now: @escaping () -> Date = Date.init
    ) {
        self.repository = repository
        self.writer = writer
        self.sourceApp = sourceApp
        self.images = images
        self.paster = paster
        self.rules = rules
        self.historyLimit = historyLimit
        self.pasteGap = pasteGap
        self.now = now
    }

    public func reload() throws {
        clips = try repository.recent(limit: historyLimit)
        boards = try repository.boards()
    }

    public func handle(_ snapshot: PasteboardSnapshot) throws {
        let app = snapshot.isRemote ? nil : sourceApp.frontmostBundleID()
        guard !rules.shouldIgnore(snapshot, sourceApp: app) else { return }

        let kind: ClipKind
        switch snapshot.content {
        case .text(let text): kind = ClipRules.kind(forText: text)
        case .image(let png): kind = .image(try images.store(png))
        case .file(let url): kind = .file(url)
        }

        if let existing = try repository.first(matching: kind) {
            try repository.touch(id: existing.id, at: now())
        } else {
            try repository.save(Clip(kind: kind, createdAt: now(), sourceApp: app))
            if try repository.prune(keepingNewest: historyLimit) { removeUnusedImages() }
        }
        try reload()
    }

    /// Texts and links go in one Cmd+V. Images and files go one by one,
    /// because most apps read only one of them from the pasteboard.
    public func paste(_ clips: [Clip]) async {
        let items = Self.pasteboardItems(for: clips)
        let steps = items.count == 1 ? [items] : items.map { [$0] }
        for (index, step) in steps.enumerated() {
            if index > 0 { try? await Task.sleep(for: pasteGap) }
            writer.write(step)
            paster.pressPaste()
        }
        moveToTopIfSingle(clips)
    }

    public func paste(_ clip: Clip) async {
        await paste([clip])
    }

    /// Puts the clip on the pasteboard without pasting it.
    public func copy(_ clips: [Clip]) {
        guard !clips.isEmpty else { return }
        writer.write(Self.pasteboardItems(for: clips))
        moveToTopIfSingle(clips)
    }

    /// Our own writes are not saved again, so a single used card is moved up by hand.
    /// Several cards keep their places: no joined card, no reordering.
    private func moveToTopIfSingle(_ clips: [Clip]) {
        guard clips.count == 1, let clip = clips.first else { return }
        try? repository.touch(id: clip.id, at: now())
        try? reload()
    }

    public func copy(_ clip: Clip) {
        copy([clip])
    }

    /// Only texts and links: one text, one per line. Anything else: separate items.
    static func pasteboardItems(for clips: [Clip]) -> [ClipKind] {
        var lines: [String] = []
        for clip in clips {
            switch clip.kind {
            case .text(let text): lines.append(text)
            case .link(let url): lines.append(url.absoluteString)
            case .image, .file: return clips.map(\.kind)
            }
        }
        return clips.count == 1 ? [clips[0].kind] : [.text(lines.joined(separator: "\n"))]
    }

    public func search(_ query: String) throws -> [Clip] {
        try repository.search(query, limit: historyLimit)
    }

    // MARK: Boards

    public func createBoard(named name: String) throws -> Board {
        let used = Set(boards.map(\.colorIndex))
        let color = (0..<Self.boardColorCount).first { !used.contains($0) } ?? boards.count % Self.boardColorCount
        let board = Board(name: name, colorIndex: color)
        try repository.saveBoard(board)
        try reload()
        return board
    }

    public func renameBoard(_ board: Board, to name: String) throws {
        var renamed = board
        renamed.name = name
        try repository.saveBoard(renamed)
        try reload()
    }

    public func deleteBoard(_ board: Board) throws {
        try repository.deleteBoard(id: board.id)
        try reload()
    }

    /// Cards keep the order given: the first one ends up first on the board.
    public func add(_ clips: [Clip], to board: Board) throws {
        try repository.add(clipIDs: clips.map(\.id), to: board.id, at: now())
    }

    public func remove(_ clip: Clip, from board: Board) throws {
        try repository.remove(clipID: clip.id, from: board.id)
    }

    public func clips(in board: Board) throws -> [Clip] {
        try repository.clips(in: board.id)
    }

    public func delete(_ clip: Clip) throws {
        try delete([clip])
    }

    public func delete(_ clips: [Clip]) throws {
        try repository.delete(ids: clips.map(\.id))
        if clips.contains(where: { if case .image = $0.kind { true } else { false } }) { removeUnusedImages() }
        try reload()
    }

    /// Deletes every card that is not on a board, with its image files.
    public func clearHistory() throws {
        try repository.clearHistory()
        removeUnusedImages()
        try reload()
    }

    /// Run at launch: trims old cards and deletes image files nobody uses.
    public func cleanUp() throws {
        _ = try repository.prune(keepingNewest: historyLimit)
        removeUnusedImages()
        try reload()
    }

    private func removeUnusedImages() {
        guard let used = try? repository.imageFiles() else { return }
        images.removeAll(except: used)
    }
}
