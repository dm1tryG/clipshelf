import Foundation

/// A named group of cards, like "Code Snippets". A card can be on many boards.
public struct Board: Identifiable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    /// Index in the app's color palette.
    public let colorIndex: Int

    public init(id: UUID = UUID(), name: String, colorIndex: Int) {
        self.id = id
        self.name = name
        self.colorIndex = colorIndex
    }
}
