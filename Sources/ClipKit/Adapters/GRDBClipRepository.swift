import Foundation
import GRDB

public final class GRDBClipRepository: ClipRepository, BoardRepository {
    private let db: DatabaseQueue

    /// GRDB turns foreign keys on, so deleting a card or a board also clears board_item.
    public init(db: DatabaseQueue) throws {
        self.db = db
        try Self.migrator.migrate(db)
    }

    /// Opens (or creates) the history database file.
    public static func open(at url: URL) throws -> GRDBClipRepository {
        try GRDBClipRepository(db: DatabaseQueue(path: url.path))
    }

    public func save(_ clip: Clip) throws {
        let (kind, text, url) = Self.encode(clip.kind)
        try db.write { db in
            try db.execute(
                sql: """
                    INSERT INTO clip (id, kind, text, url, createdAt, sourceApp)
                    VALUES (?, ?, ?, ?, ?, ?)
                    ON CONFLICT(id) DO UPDATE SET
                        kind = excluded.kind, text = excluded.text, url = excluded.url,
                        createdAt = excluded.createdAt, sourceApp = excluded.sourceApp
                    """,
                arguments: [clip.id.uuidString, kind, text, url, clip.createdAt.timeIntervalSince1970, clip.sourceApp]
            )
        }
    }

    public func recent(limit: Int) throws -> [Clip] {
        try db.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM clip ORDER BY createdAt DESC LIMIT ?", arguments: [limit])
                .compactMap(Self.decode)
        }
    }

    public func search(_ query: String, limit: Int) throws -> [Clip] {
        try db.read { db in
            try Row.fetchAll(
                db,
                sql: """
                    SELECT * FROM clip
                    WHERE instr(swiftLowercaseString(coalesce(text, '') || ' ' || coalesce(url, '')), swiftLowercaseString(?)) > 0
                    ORDER BY createdAt DESC LIMIT ?
                    """,
                arguments: [query, limit]
            ).compactMap(Self.decode)
        }
    }

    public func first(matching kind: ClipKind) throws -> Clip? {
        let (kindName, text, url) = Self.encode(kind)
        return try db.read { db in
            try Row.fetchOne(
                db,
                sql: "SELECT * FROM clip WHERE kind = ? AND text IS ? AND url IS ? ORDER BY createdAt DESC LIMIT 1",
                arguments: [kindName, text, url]
            ).flatMap(Self.decode)
        }
    }

    public func touch(id: UUID, at date: Date) throws {
        try db.write { db in
            try db.execute(
                sql: "UPDATE clip SET createdAt = ? WHERE id = ?",
                arguments: [date.timeIntervalSince1970, id.uuidString]
            )
        }
    }

    public func boards() throws -> [Board] {
        try db.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM board ORDER BY position").compactMap { row in
                guard let id = UUID(uuidString: row["id"]) else { return nil }
                return Board(id: id, name: row["name"], colorIndex: row["colorIndex"])
            }
        }
    }

    public func saveBoard(_ board: Board) throws {
        try db.write { db in
            try db.execute(
                sql: """
                    INSERT INTO board (id, name, colorIndex, position)
                    VALUES (?, ?, ?, (SELECT coalesce(max(position), 0) + 1 FROM board))
                    ON CONFLICT(id) DO UPDATE SET name = excluded.name
                    """,
                arguments: [board.id.uuidString, board.name, board.colorIndex]
            )
        }
    }

    public func deleteBoard(id: UUID) throws {
        try db.write { db in
            try db.execute(sql: "DELETE FROM board WHERE id = ?", arguments: [id.uuidString])
        }
    }

    public func add(clipIDs: [UUID], to boardID: UUID, at date: Date) throws {
        try db.write { db in
            for (offset, clipID) in clipIDs.reversed().enumerated() {
                try db.execute(
                    sql: "INSERT OR IGNORE INTO board_item (boardID, clipID, addedAt) VALUES (?, ?, ?)",
                    arguments: [boardID.uuidString, clipID.uuidString, date.timeIntervalSince1970 + Double(offset) / 1000]
                )
            }
        }
    }

    public func remove(clipID: UUID, from boardID: UUID) throws {
        try db.write { db in
            try db.execute(
                sql: "DELETE FROM board_item WHERE boardID = ? AND clipID = ?",
                arguments: [boardID.uuidString, clipID.uuidString]
            )
        }
    }

    public func clips(in boardID: UUID) throws -> [Clip] {
        try db.read { db in
            try Row.fetchAll(
                db,
                sql: """
                    SELECT clip.* FROM clip JOIN board_item ON board_item.clipID = clip.id
                    WHERE board_item.boardID = ? ORDER BY board_item.addedAt DESC
                    """,
                arguments: [boardID.uuidString]
            ).compactMap(Self.decode)
        }
    }

    public func delete(id: UUID) throws {
        try db.write { db in
            try db.execute(sql: "DELETE FROM clip WHERE id = ?", arguments: [id.uuidString])
        }
    }

    public func delete(ids: [UUID]) throws {
        try db.write { db in
            for id in ids {
                try db.execute(sql: "DELETE FROM clip WHERE id = ?", arguments: [id.uuidString])
            }
        }
    }

    public func prune(keepingNewest limit: Int) throws -> Bool {
        try db.write { db in
            try db.execute(
                sql: """
                    DELETE FROM clip
                    WHERE id NOT IN (SELECT clipID FROM board_item)
                      AND id NOT IN (SELECT id FROM clip ORDER BY createdAt DESC LIMIT ?)
                    """,
                arguments: [limit]
            )
            return db.changesCount > 0
        }
    }

    public func clearHistory() throws {
        try db.write { db in
            try db.execute(sql: "DELETE FROM clip WHERE id NOT IN (SELECT clipID FROM board_item)")
        }
    }

    public func imageFiles() throws -> Set<URL> {
        try db.read { db in
            let urls = try String.fetchAll(db, sql: "SELECT url FROM clip WHERE kind = 'image'")
            return Set(urls.compactMap(URL.init(string:)))
        }
    }

    private static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.create(table: "clip") { t in
                t.primaryKey("id", .text)
                t.column("kind", .text).notNull()
                t.column("text", .text)
                t.column("url", .text)
                t.column("createdAt", .double).notNull().indexed()
                t.column("sourceApp", .text)
            }
        }
        migrator.registerMigration("v2-boards") { db in
            try db.create(table: "board") { t in
                t.primaryKey("id", .text)
                t.column("name", .text).notNull()
                t.column("colorIndex", .integer).notNull()
                t.column("position", .integer).notNull()
            }
            try db.create(table: "board_item") { t in
                t.column("boardID", .text).notNull().references("board", onDelete: .cascade)
                t.column("clipID", .text).notNull().references("clip", onDelete: .cascade)
                t.column("addedAt", .double).notNull()
                t.primaryKey(["boardID", "clipID"])
            }
        }
        return migrator
    }

    private static func encode(_ kind: ClipKind) -> (String, String?, String?) {
        switch kind {
        case .text(let text): ("text", text, nil)
        case .image(let url): ("image", nil, url.absoluteString)
        case .link(let url): ("link", nil, url.absoluteString)
        case .file(let url): ("file", nil, url.absoluteString)
        }
    }

    private static func decode(_ row: Row) -> Clip? {
        guard let id = UUID(uuidString: row["id"]) else { return nil }
        let url: URL? = (row["url"] as String?).flatMap(URL.init(string:))
        let kind: ClipKind
        switch row["kind"] as String {
        case "text": kind = .text(row["text"] ?? "")
        case "image": guard let url else { return nil }; kind = .image(url)
        case "link": guard let url else { return nil }; kind = .link(url)
        case "file": guard let url else { return nil }; kind = .file(url)
        default: return nil
        }
        return Clip(
            id: id,
            kind: kind,
            createdAt: Date(timeIntervalSince1970: row["createdAt"]),
            sourceApp: row["sourceApp"]
        )
    }
}
