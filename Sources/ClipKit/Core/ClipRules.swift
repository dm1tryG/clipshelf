import Foundation

public struct ClipRules: Sendable {
    public var ignoredApps: Set<String>

    public init(ignoredApps: Set<String>) {
        self.ignoredApps = ignoredApps
    }

    public static let standard = ClipRules(ignoredApps: [
        "com.1password.1password",
        "com.agilebits.onepassword7",
        "com.bitwarden.desktop",
        "com.apple.keychainaccess",
        "com.apple.Passwords",
    ])

    public func shouldIgnore(_ snapshot: PasteboardSnapshot, sourceApp: String?) -> Bool {
        if snapshot.isConcealed || snapshot.isOwn { return true }
        if let sourceApp, ignoredApps.contains(sourceApp) { return true }
        if case .text(let text) = snapshot.content,
           text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return true
        }
        return false
    }

    public static func kind(forText text: String) -> ClipKind {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.contains(where: \.isWhitespace),
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              url.host() != nil
        else { return .text(text) }
        return .link(url)
    }
}
