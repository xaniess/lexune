import Foundation
import SQLite3

/// Read-only, bundled dictionary. The learning corpus remains separate.
struct LexiconDatabase {
    struct Entry: Identifiable, Hashable, Sendable {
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

    func entry(id: Int64) throws -> Entry? {
        try query("""
            SELECT id, headword, 1 FROM entries WHERE id = ? AND language = 'en'
            UNION ALL
            SELECT id, headword, 0 FROM candidate_entries WHERE id = ?
            LIMIT 1
            """, [.integer(id), .integer(id)], map: Self.entry).first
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

    /// Fetch the bounded bundled English sense projection and rank lexical matches.
    /// Call off the main thread. No SQL is constructed from user input.
    func explore(_ input: String, uniqueness: Double, known: Set<Int64> = []) throws -> [ExploreRanking.Match] {
        guard input.count <= 240, !ExploreRanking.tokens(input).isEmpty else { return [] }
        return ExploreRanking.rank(try exploreRows(), query: input, uniqueness: uniqueness, known: known)
    }

    /// Canonical stable sense order shared with the experimental offline index.
    func exploreRows() throws -> [ExploreRanking.Match] {
        try query("""
            SELECT e.id, e.headword, 1, s.id, s.definition, s.pos, p.name, e.frequency
            FROM entries e JOIN senses s ON s.entry_id = e.id
            JOIN sources p ON p.id = s.source_id WHERE e.language = 'en'
            UNION ALL
            SELECT e.id, e.headword, 0, s.id, s.definition, s.pos, p.name, e.frequency
            FROM candidate_entries e JOIN candidate_senses s ON s.entry_id = e.id
            JOIN sources p ON p.id = s.source_id
            ORDER BY 1, 4
            """, []) { row in
            ExploreRanking.Match(entryID: sqlite3_column_int64(row, 0),
                headword: Self.text(row, 1), curated: sqlite3_column_int(row, 2) == 1,
                senseID: Self.text(row, 3), definition: Self.text(row, 4),
                partOfSpeech: Self.text(row, 5), source: Self.text(row, 6),
                frequency: sqlite3_column_type(row, 7) == SQLITE_NULL ? nil : sqlite3_column_double(row, 7))
        }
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

