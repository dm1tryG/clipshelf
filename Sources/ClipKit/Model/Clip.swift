import Foundation

public enum ClipKind: Equatable, Sendable {
    case text(String)
    case image(URL)
    case link(URL)
    case file(URL)
}

public struct Clip: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let kind: ClipKind
    public let createdAt: Date
    public let sourceApp: String?

    public init(id: UUID = UUID(), kind: ClipKind, createdAt: Date = Date(), sourceApp: String? = nil) {
        self.id = id
        self.kind = kind
        self.createdAt = createdAt
        self.sourceApp = sourceApp
    }
}
