import Foundation
import Testing
@testable import ClipKit

@Suite("ClipRules")
struct ClipRulesTests {
    let rules = ClipRules(ignoredApps: ["com.1password.1password"])

    /// Password managers mark secrets as concealed on the pasteboard.
    /// Such a copy must never reach history.
    @Test("Concealed copies are ignored")
    func concealedIgnored() {
        let snap = PasteboardSnapshot(content: .text("s3cret"), isConcealed: true)
        #expect(rules.shouldIgnore(snap, sourceApp: "com.apple.Safari"))
    }

    /// A copy made while an ignored app is in front.
    /// It must be ignored even if it is not marked concealed.
    @Test("Copies from ignored apps are ignored")
    func ignoredAppIgnored() {
        let snap = PasteboardSnapshot(content: .text("hi"))
        #expect(rules.shouldIgnore(snap, sourceApp: "com.1password.1password"))
    }

    /// Spaces and new lines only.
    /// Empty text gives an empty card, so it must be ignored.
    @Test("Blank text is ignored")
    func blankIgnored() {
        #expect(rules.shouldIgnore(PasteboardSnapshot(content: .text("  \n ")), sourceApp: nil))
    }

    /// Plain text from a normal app.
    /// It must be kept.
    @Test("Normal text is kept")
    func normalKept() {
        #expect(!rules.shouldIgnore(PasteboardSnapshot(content: .text("hello")), sourceApp: "com.apple.Notes"))
    }

    /// A copied web address, with spaces around it.
    /// It must become a link clip so the card can show a preview.
    @Test("A single http URL becomes a link")
    func urlBecomesLink() {
        #expect(ClipRules.kind(forText: " https://youtu.be/abc ") == .link(URL(string: "https://youtu.be/abc")!))
    }

    /// Text that only contains a URL inside a sentence, and a non-web scheme.
    /// Both must stay plain text.
    @Test("Text with a URL inside stays text")
    func sentenceStaysText() {
        #expect(ClipRules.kind(forText: "see https://a.com now") == .text("see https://a.com now"))
        #expect(ClipRules.kind(forText: "mailto:me@a.com") == .text("mailto:me@a.com"))
    }

    /// ClipShelf itself wrote to the pasteboard (paste or Cmd+C).
    /// It must not come back as a new card.
    @Test("Our own writes are ignored")
    func ownIgnored() {
        #expect(rules.shouldIgnore(PasteboardSnapshot(content: .text("a\nb"), isOwn: true), sourceApp: nil))
    }
}
