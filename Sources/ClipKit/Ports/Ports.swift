import Foundation

@MainActor
public protocol PasteboardReading: AnyObject {
    var changeCount: Int { get }
    func read() -> PasteboardSnapshot?
}

@MainActor
public protocol PasteboardWriting: AnyObject {
    /// Replaces the pasteboard with these items.
    func write(_ kinds: [ClipKind])
}

@MainActor
public protocol SourceAppProviding: AnyObject {
    /// Bundle id of the app in front, for example com.apple.Safari.
    func frontmostBundleID() -> String?
}

public protocol ImageStoring: Sendable {
    /// Saves PNG data and returns its file. Same data gives the same file.
    func store(_ png: Data) throws -> URL
    /// Deletes stored images that are not in `keep`.
    func removeAll(except keep: Set<URL>)
}

@MainActor
public protocol Paster: AnyObject {
    /// Presses Cmd+V in the app in front.
    func pressPaste()
}
