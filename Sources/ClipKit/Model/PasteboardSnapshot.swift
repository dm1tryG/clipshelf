import Foundation

public enum PasteboardContent: Equatable, Sendable {
    case text(String)
    case image(Data)
    case file(URL)
}

public struct PasteboardSnapshot: Equatable, Sendable {
    public let content: PasteboardContent
    /// Marked by password managers with org.nspasteboard.ConcealedType or TransientType.
    public let isConcealed: Bool
    /// Written by ClipShelf itself (paste or Cmd+C from the panel).
    public let isOwn: Bool
    /// Came from another device through Universal Clipboard (iPhone, iPad, other Mac).
    public let isRemote: Bool

    public init(content: PasteboardContent, isConcealed: Bool = false, isOwn: Bool = false, isRemote: Bool = false) {
        self.content = content
        self.isConcealed = isConcealed
        self.isOwn = isOwn
        self.isRemote = isRemote
    }
}
