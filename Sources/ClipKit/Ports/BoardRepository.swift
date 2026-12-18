import Foundation

/// Stores boards and which cards are on them.
public protocol BoardRepository: Sendable {
    /// In creation order.
    func boards() throws -> [Board]
    /// Inserts a new board or updates the name of an existing one.
    func saveBoard(_ board: Board) throws
    /// Removes the board; its cards stay in history.
    func deleteBoard(id: UUID) throws
    /// Adds cards to a board; cards already there are skipped.
    func add(clipIDs: [UUID], to boardID: UUID, at date: Date) throws
    func remove(clipID: UUID, from boardID: UUID) throws
    /// Last added first.
    func clips(in boardID: UUID) throws -> [Clip]
}

public typealias HistoryStore = ClipRepository & BoardRepository
