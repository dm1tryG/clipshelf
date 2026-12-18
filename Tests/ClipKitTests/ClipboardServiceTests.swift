import Foundation
import GRDB
import Testing
@testable import ClipKit

@Suite("ClipboardService")
@MainActor
struct ClipboardServiceTests {
    let log = EventLog()
    let pasteboard: FakePasteboard
    let app = FakeSourceApp("com.apple.Safari")
    let service: ClipboardService

    init() throws {
        pasteboard = FakePasteboard(log: log)
        var tick = 0.0
        service = ClipboardService(
            repository: try GRDBClipRepository(db: DatabaseQueue()),
            writer: pasteboard,
            sourceApp: app,
            images: FakeImageStore(),
            paster: FakePaster(log: log),
            rules: ClipRules(ignoredApps: ["com.1password.1password"]),
            pasteGap: .zero,
            now: { tick += 1; return Date(timeIntervalSince1970: tick) }
        )
    }

    /// The user copies text in Safari.
    /// It must be first in history, with Safari as its source.
    @Test("A copy goes to the top of history with its source app")
    func copyGoesToTop() throws {
        try service.handle(PasteboardSnapshot(content: .text("a")))
        try service.handle(PasteboardSnapshot(content: .text("b")))

        #expect(service.clips.map(\.kind) == [.text("b"), .text("a")])
        #expect(service.clips.first?.sourceApp == "com.apple.Safari")
    }

    /// The same text is copied again later from another app.
    /// History must keep one card, move it to the top and keep the first source app.
    @Test("Copying the same text again moves it to the top, no duplicate")
    func duplicateMovesToTop() throws {
        try service.handle(PasteboardSnapshot(content: .text("a")))
        try service.handle(PasteboardSnapshot(content: .text("b")))
        app.bundleID = "com.apple.Notes"

        try service.handle(PasteboardSnapshot(content: .text("a")))

        #expect(service.clips.map(\.kind) == [.text("a"), .text("b")])
        #expect(service.clips.first?.sourceApp == "com.apple.Safari")
    }

    /// The user copies a screenshot.
    /// Its PNG must go to the image store and the clip must point to that file.
    @Test("An image is stored as a file")
    func imageStoredAsFile() throws {
        try service.handle(PasteboardSnapshot(content: .image(Data(count: 42))))

        #expect(service.clips.first?.kind == .image(URL(fileURLWithPath: "/images/42.png")))
    }

    /// A password manager copies a secret.
    /// History must stay empty.
    @Test("Ignored copies are not saved")
    func ignoredNotSaved() throws {
        try service.handle(PasteboardSnapshot(content: .text("pw"), isConcealed: true))

        #expect(service.clips.isEmpty)
    }

    /// The user picks a card and presses Enter.
    /// The clip must be written to the pasteboard before Cmd+V is pressed.
    @Test("Paste writes the clip first, then presses Cmd+V")
    func pasteOrder() async throws {
        try service.handle(PasteboardSnapshot(content: .text("hello")))

        await service.paste(service.clips[0])

        #expect(log.events == ["write text(\"hello\")", "cmd+v"])
    }

    /// Two clips, the user searches for part of one, in other letter case.
    /// Only the matching clip must come back.
    @Test("Search finds clips by part of the text")
    func searchFindsPart() throws {
        try service.handle(PasteboardSnapshot(content: .text("Hello world")))
        try service.handle(PasteboardSnapshot(content: .text("bye")))

        #expect(try service.search("WORLD").map(\.kind) == [.text("Hello world")])
    }

    /// A Russian clip, searched in other letter case.
    /// SQLite lower() only knows ASCII, so this must still match.
    @Test("Search ignores letter case in Russian too")
    func searchRussianCase() throws {
        try service.handle(PasteboardSnapshot(content: .text("Привет мир")))

        #expect(try service.search("МИР").map(\.kind) == [.text("Привет мир")])
    }

    /// The user picks a card and presses Cmd+C.
    /// The clip must go to the pasteboard, and Cmd+V must not be pressed.
    @Test("Copy writes the clip but does not paste")
    func copyDoesNotPaste() throws {
        try service.handle(PasteboardSnapshot(content: .text("hello")))

        service.copy(service.clips[0])

        #expect(log.events == ["write text(\"hello\")"])
    }

    /// The user selects two text cards and pastes.
    /// They must go to the pasteboard as one text, one per line, then Cmd+V once.
    @Test("Several text clips paste as one text, line by line")
    func severalTextsJoin() async throws {
        try service.handle(PasteboardSnapshot(content: .text("a")))
        try service.handle(PasteboardSnapshot(content: .text("https://x.com")))

        await service.paste(service.clips)

        #expect(log.events == ["write text(\"https://x.com\\na\")", "cmd+v"])
    }

    /// The user selects a text card and an image card and copies.
    /// Both must go to the pasteboard as separate items.
    @Test("Text and image clips copy as separate items")
    func mixedStaysSeparate() throws {
        try service.handle(PasteboardSnapshot(content: .text("a")))
        try service.handle(PasteboardSnapshot(content: .image(Data(count: 7))))

        service.copy(service.clips)

        #expect(log.events == ["write image(file:///images/7.png), text(\"a\")"])
    }

    /// The user selects two images and presses Enter.
    /// Most apps read only one image from the pasteboard,
    /// so each image must be written and pasted on its own, in strip order.
    @Test("Several images paste one by one")
    func imagesPasteOneByOne() async throws {
        try service.handle(PasteboardSnapshot(content: .image(Data(count: 1))))
        try service.handle(PasteboardSnapshot(content: .image(Data(count: 2))))

        await service.paste(service.clips)

        #expect(log.events == [
            "write image(file:///images/2.png)", "cmd+v",
            "write image(file:///images/1.png)", "cmd+v",
        ])
    }

    /// History: b, a. The user copies the older card "a" with Cmd+C.
    /// "a" must move to the top, and no new card must appear.
    @Test("Copying one card moves it to the top")
    func copyOneMovesToTop() throws {
        try service.handle(PasteboardSnapshot(content: .text("a")))
        try service.handle(PasteboardSnapshot(content: .text("b")))

        service.copy(service.clips[1])

        #expect(service.clips.map(\.kind) == [.text("a"), .text("b")])
    }

    /// History: b, a. The user copies both cards together.
    /// History must stay as it was: no joined card, same order.
    @Test("Copying several cards keeps history as it was")
    func copySeveralKeepsHistory() throws {
        try service.handle(PasteboardSnapshot(content: .text("a")))
        try service.handle(PasteboardSnapshot(content: .text("b")))

        service.copy(service.clips)

        #expect(service.clips.map(\.kind) == [.text("b"), .text("a")])
    }

    /// The user copies in Notes on the iPhone; Claude happens to be in front on the Mac.
    /// The card must have no source app instead of a wrong one.
    @Test("Copies from another device have no source app")
    func remoteHasNoApp() throws {
        try service.handle(PasteboardSnapshot(content: .text("from iPhone"), isRemote: true))

        #expect(service.clips.first?.sourceApp == nil)
    }
}
