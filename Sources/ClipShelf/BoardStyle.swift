import ClipKit
import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

enum BoardStyle {
    static let colors: [Color] = [
        Color(red: 0.94, green: 0.33, blue: 0.31),
        Color(red: 0.98, green: 0.76, blue: 0.18),
        Color(red: 0.74, green: 0.36, blue: 0.95),
        Color(red: 0.29, green: 0.78, blue: 0.44),
        Color(red: 0.30, green: 0.56, blue: 0.98),
        Color(red: 0.98, green: 0.55, blue: 0.22),
        Color(red: 0.95, green: 0.40, blue: 0.66),
        Color(red: 0.20, green: 0.74, blue: 0.76),
    ]

    static func color(_ board: Board) -> Color {
        colors[board.colorIndex % colors.count]
    }
}

extension UTType {
    static let clipShelfCard = UTType(exportedAs: "app.clipshelf.clip")
}

/// What travels when a card is dragged onto a board tab.
struct CardDrag: Codable, Transferable {
    let id: UUID

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .clipShelfCard)
    }
}
