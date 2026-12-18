import Foundation

/// macOS has no "pasteboard changed" event, so we look at changeCount on a timer.
@MainActor
public final class PollingWatcher {
    private let pasteboard: PasteboardReading
    private var lastChangeCount: Int
    private var task: Task<Void, Never>?

    public init(pasteboard: PasteboardReading) {
        self.pasteboard = pasteboard
        self.lastChangeCount = pasteboard.changeCount
    }

    /// Returns the pasteboard content if it changed since the last poll.
    public func poll() -> PasteboardSnapshot? {
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return nil }
        lastChangeCount = count
        return pasteboard.read()
    }

    public func start(every interval: Duration = .milliseconds(400), onChange: @escaping @MainActor (PasteboardSnapshot) -> Void) {
        task?.cancel()
        task = Task { [weak self] in
            while !Task.isCancelled {
                if let snapshot = self?.poll() { onChange(snapshot) }
                try? await Task.sleep(for: interval)
            }
        }
    }

    public func stop() {
        task?.cancel()
        task = nil
    }
}
