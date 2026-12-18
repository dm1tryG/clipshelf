import AppKit

public final class NSWorkspaceAdapter: SourceAppProviding {
    public init() {}

    public func frontmostBundleID() -> String? {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    }
}
