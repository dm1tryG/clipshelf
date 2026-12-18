import Foundation
import Testing
@testable import ClipKit

@Suite("PollingWatcher")
@MainActor
struct PollingWatcherTests {
    /// Something was on the pasteboard before the app started.
    /// The first poll must not report it as a new copy.
    @Test("Content from before start is not reported")
    func ignoresStartupContent() {
        let pasteboard = FakePasteboard()
        pasteboard.copy(.text("old"))
        let watcher = PollingWatcher(pasteboard: pasteboard)

        #expect(watcher.poll() == nil)
    }

    /// The user copies once, then the watcher polls twice.
    /// The copy must be reported exactly once.
    @Test("A new copy is reported once")
    func reportsNewCopyOnce() {
        let pasteboard = FakePasteboard()
        let watcher = PollingWatcher(pasteboard: pasteboard)

        pasteboard.copy(.text("new"))

        #expect(watcher.poll() == PasteboardSnapshot(content: .text("new")))
        #expect(watcher.poll() == nil)
    }
}
