import Foundation
import SQLite3

/// Read-only, bundled dictionary. The learning corpus remains separate.
struct LexiconDatabase {
    struct Entry: Identifiable, Hashable {
        let id: Int64
        let headword: String
        let curated: Bool
    }

    struct Sense: Identifiable {
        let id: String
        let partOfSpeech: String
        let definition: String
        let source: String
        let related: [Entry]
    }

    enum Failure: LocalizedError {
        case unavailable
        case sqlite(String)

        var errorDescription: String? {
            switch self {
            case .unavailable: return "The offline dictionary was not bundled in this build."
            case .sqlite(let message): return "Dictionary error: \(message)"
            }
        }
    }

    let url: URL

    static func bundled() throws -> Self {
        guard let url = Bundle.main.url(forResource: "lexicon", withExtension: "sqlite") else {
            throw Failure.unavailable
        }
        return Self(url: url)
    }

    private enum Binding {
        case text(String)
        case integer(Int64)
    }

    private func query<T>(_ sql: String, _ bindings: [Binding],
                          map: (OpaquePointer) throws -> T) throws -> [T] {
        var db: OpaquePointer?
        let opened = sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil)
        defer { if let db { sqlite3_close(db) } }
        guard opened == SQLITE_OK, let db else {
            throw Failure.sqlite("Unable to open bundled database.")
        }
        var statement: OpaquePointer?
        let prepared = sqlite3_prepare_v2(db, sql, -1, &statement, nil)
        defer { if let statement { sqlite3_finalize(statement) } }
        guard prepared == SQLITE_OK, let statement else {
            throw Failure.sqlite(String(cString: sqlite3_errmsg(db)))
        }
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (offset, binding) in bindings.enumerated() {
            let index = Int32(offset + 1)
            let status: Int32
            switch binding {
            case .text(let value):
                status = value.withCString { sqlite3_bind_text(statement, index, $0, -1, transient) }
            case .integer(let value):
                status = sqlite3_bind_int64(statement, index, value)
            }
            guard status == SQLITE_OK else {
                throw Failure.sqlite(String(cString: sqlite3_errmsg(db)))
            }
        }
        var rows: [T] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: rows.append(try map(statement))
            case SQLITE_DONE: return rows
            default: throw Failure.sqlite(String(cString: sqlite3_errmsg(db)))
            }
        }
    }

    private static func text(_ statement: OpaquePointer, _ column: Int32) -> String {
        guard let value = sqlite3_column_text(statement, column) else { return "" }
        return String(cString: value)
    }

    private static func entry(_ row: OpaquePointer) -> Entry {
        Entry(id: sqlite3_column_int64(row, 0), headword: text(row, 1),
              curated: sqlite3_column_int(row, 2) == 1)
    }

    /// Prefix search. Literal input, bound parameters, bounded results.
    func search(_ input: String) throws -> [Entry] {
        let term = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !term.isEmpty, term.count <= 80 else { return [] }
        return try query("""
            SELECT id, headword, curated FROM (
                SELECT id, headword, 1 AS curated FROM entries WHERE language = 'en'
                UNION ALL
                SELECT id, headword, 0 AS curated FROM candidate_entries
            )
            WHERE instr(lower(headword), ?) = 1
            ORDER BY CASE WHEN lower(headword) = ? THEN 0 ELSE 1 END,
                     headword COLLATE NOCASE, id LIMIT 80
            """, [.text(term), .text(term)], map: Self.entry)
    }

    func senses(for entry: Entry) throws -> [Sense] {
        let sql = entry.curated ? """
            SELECT s.id, s.pos, s.definition, p.name
            FROM senses s JOIN sources p ON p.id = s.source_id
            WHERE s.entry_id = ?
            ORDER BY CASE WHEN s.source_id = 'seed-en' THEN 0 ELSE 1 END, s.id
            """ : """
            SELECT s.id, s.pos, s.definition, p.name
            FROM candidate_senses s JOIN sources p ON p.id = s.source_id
            WHERE s.entry_id = ? ORDER BY s.id
            """
        return try query(sql, [.integer(entry.id)]) { row in
            let id = Self.text(row, 0)
            let related = try relatedWords(senseID: id, entry: entry)
            return Sense(id: id, partOfSpeech: Self.text(row, 1),
                         definition: Self.text(row, 2), source: Self.text(row, 3),
                         related: related)
        }
    }

    private func relatedWords(senseID: String, entry: Entry) throws -> [Entry] {
        let sql = entry.curated ? """
            SELECT DISTINCT e.id, e.headword, 1
            FROM relationships r JOIN senses s ON s.id = r.to_sense
            JOIN entries e ON e.id = s.entry_id
            WHERE r.from_sense = ? AND r.kind = 'synonym' AND e.id != ?
            ORDER BY e.headword COLLATE NOCASE LIMIT 16
            """ : """
            SELECT DISTINCT e.id, e.headword, 0
            FROM candidate_senses a JOIN candidate_senses b ON a.synset_id = b.synset_id
            JOIN candidate_entries e ON e.id = b.entry_id
            WHERE a.id = ? AND e.id != ?
            ORDER BY e.headword COLLATE NOCASE LIMIT 16
            """
        return try query(sql, [.text(senseID), .integer(entry.id)], map: Self.entry)
    }
}
