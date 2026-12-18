import Foundation

/// Stores clipboard history.
public protocol ClipRepository: Sendable {
    func save(_ clip: Clip) throws
    /// Newest first.
    func recent(limit: Int) throws -> [Clip]
    /// Newest first; matches text or URL, case-insensitive.
    func search(_ query: String, limit: Int) throws -> [Clip]
    func first(matching kind: ClipKind) throws -> Clip?
    /// Moves a card to the top of history without changing its id, so it stays on its boards.
    func touch(id: UUID, at date: Date) throws
    func delete(id: UUID) throws
    func delete(ids: [UUID]) throws
    /// Deletes cards past the newest `limit`, except cards on boards. True when something was deleted.
    func prune(keepingNewest limit: Int) throws -> Bool
    /// Deletes every card that is not on a board.
    func clearHistory() throws
    /// Files of all image cards, to find image files nobody uses.
    func imageFiles() throws -> Set<URL>
}
