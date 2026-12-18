import Foundation
import GRDB
import Testing
@testable import ClipKit

@Suite("GRDBClipRepository")
struct GRDBClipRepositoryTests {
    let repo: GRDBClipRepository

    init() throws {
        repo = try GRDBClipRepository(db: DatabaseQueue())
    }

    private func at(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSince1970: 1_800_000_000 + seconds)
    }

    /// Saves one text clip and reads history back.
    /// The same clip (id, text, date, source app) must come out.
    @Test("A saved text clip comes back from history")
    func savedTextComesBack() throws {
        let clip = Clip(kind: .text("hello"), createdAt: at(0), sourceApp: "Safari")

        try repo.save(clip)

        #expect(try repo.recent(limit: 10) == [clip])
    }

    /// Saves three clips with different dates and asks for two.
    /// The two newest must come out, newest first.
    @Test("History is newest first and respects the limit")
    func newestFirstWithLimit() throws {
        let old = Clip(kind: .text("old"), createdAt: at(0))
        let mid = Clip(kind: .text("mid"), createdAt: at(10))
        let new = Clip(kind: .text("new"), createdAt: at(20))
        for clip in [mid, old, new] { try repo.save(clip) }

        #expect(try repo.recent(limit: 2) == [new, mid])
    }

    /// Saves an image, a link and a file clip.
    /// Each must come back with the same kind and URL.
    @Test("Image, link and file clips keep their kind and URL")
    func everyKindRoundTrips() throws {
        let clips = [
            Clip(kind: .image(URL(fileURLWithPath: "/tmp/a.png")), createdAt: at(0)),
            Clip(kind: .link(URL(string: "https://youtu.be/dQw4w9WgXcQ")!), createdAt: at(1)),
            Clip(kind: .file(URL(fileURLWithPath: "/Users/me/doc.pdf")), createdAt: at(2)),
        ]
        for clip in clips { try repo.save(clip) }

        #expect(try repo.recent(limit: 10) == clips.reversed())
    }

    /// Saves two clips and deletes one.
    /// Only the other clip must stay in history.
    @Test("A deleted clip is gone from history")
    func deleteRemovesClip() throws {
        let keep = Clip(kind: .text("keep"), createdAt: at(0))
        let drop = Clip(kind: .text("drop"), createdAt: at(1))
        try repo.save(keep)
        try repo.save(drop)

        try repo.delete(id: drop.id)

        #expect(try repo.recent(limit: 10) == [keep])
    }
}
