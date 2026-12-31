import Foundation

/// Lexical baseline only. Semantic embeddings are a separate future retrieval stage.
struct ExploreRanking {
    struct Match: Identifiable, Sendable {
        let entryID: Int64
        let headword: String
        let curated: Bool
        let senseID: String
        let definition: String
        let partOfSpeech: String
        let source: String
        let frequency: Double?
        var id: Int64 { entryID }
    }

    private static let stop: Set<String> = [
        "a", "an", "the", "of", "to", "in", "on", "for", "and", "or", "is",
        "are", "be", "being", "that", "it", "with", "i", "you", "your",
        "someone", "something", "words", "word", "about", "as", "by"
    ]

    static func tokens(_ text: String) -> Set<String> {
        Set(text.lowercased().split { !$0.isLetter }.map(String.init)
            .filter { $0.count >= 2 && !stop.contains($0) })
    }

    /// Unknown frequency is neutral, not a claim of rarity.
    static func rarity(_ frequency: Double?) -> Double {
        guard let frequency, frequency.isFinite, frequency > 0 else { return 0.5 }
        return min(1, max(0, (5 - frequency) / 4))
    }

    private static func score(row: Match, overlap: Int, headHits: Int,
                              termCount: Int, preference: Double, known: Set<Int64>) -> Double {
        let coverage = Double(overlap) / Double(termCount)
        let bonus = (preference - 0.5) * 0.4 * (rarity(row.frequency) - 0.5)
        let novelty = known.contains(row.entryID) ? -0.05 : 0
        return coverage * 4 + Double(headHits) * 0.12 + bonus + novelty
    }

    private static func insert(_ row: Match, score: Double, into best: inout [Int64: (Match, Double)]) {
        if let old = best[row.entryID], old.1 > score || (old.1 == score && old.0.senseID < row.senseID) {
            return
        }
        best[row.entryID] = (row, score)
    }

    private static func sorted(_ best: [Int64: (Match, Double)], limit: Int) -> [Match] {
        best.values.sorted {
            if $0.1 != $1.1 { return $0.1 > $1.1 }
            if $0.0.headword != $1.0.headword { return $0.0.headword < $1.0.headword }
            return $0.0.entryID < $1.0.entryID
        }.prefix(limit).map { $0.0 }
    }

    static func rank(_ rows: [Match], query: String, uniqueness: Double,
                     known: Set<Int64> = [], limit: Int = 80) -> [Match] {
        let terms = tokens(query)
        guard !terms.isEmpty, limit > 0 else { return [] }
        let preference = min(100, max(0, uniqueness)) / 100
        var best: [Int64: (Match, Double)] = [:]
        for row in rows {
            let head = tokens(row.headword)
            let definition = tokens(row.definition)
            let overlap = terms.intersection(head.union(definition))
            guard !overlap.isEmpty else { continue }
            // Rarity and familiarity cannot create a match.
            let score = Self.score(row: row, overlap: overlap.count, headHits: terms.intersection(head).count,
                              termCount: terms.count, preference: preference, known: known)
            insert(row, score: score, into: &best)
        }
        return sorted(best, limit: limit)
    }

    /// In-memory inverted index for the same lexical score. Each token's
    /// posting encodes the row offset and a one-bit headword match flag.
    /// No tokenization of dictionary definitions is repeated per query.
    struct Index {
        private struct Counts {
            var all = 0
            var head = 0
        }

        let rows: [Match]
        private let postings: [String: [Int32]]
        let postingCount: Int

        init(rows: [Match]) throws {
            var table: [String: [Int32]] = [:]
            var count = 0
            for (offset, row) in rows.enumerated() {
                if offset % 256 == 0 { try Task.checkCancellation() }
                let head = ExploreRanking.tokens(row.headword)
                let all = head.union(ExploreRanking.tokens(row.definition))
                for token in all {
                    table[token, default: []].append(Int32(offset * 2 + (head.contains(token) ? 1 : 0)))
                    count += 1
                }
            }
            self.rows = rows
            self.postings = table
            self.postingCount = count
        }

        func rank(query: String, uniqueness: Double, known: Set<Int64> = [],
                  limit: Int = 80) throws -> [Match] {
            let terms = ExploreRanking.tokens(query)
            guard !terms.isEmpty, limit > 0 else { return [] }
            try Task.checkCancellation()
            var counts: [Int: Counts] = [:]
            for term in terms {
                guard let list = postings[term] else { continue }
                for (i, posting) in list.enumerated() {
                    if i % 256 == 0 { try Task.checkCancellation() }
                    counts[Int(posting / 2), default: Counts()].all += 1
                    if posting % 2 == 1 {
                        counts[Int(posting / 2), default: Counts()].head += 1
                    }
                }
            }
            let preference = min(100, max(0, uniqueness)) / 100
            var best: [Int64: (Match, Double)] = [:]
            // Match the full scan even for duplicate synthetic row identities.
            for (i, offset) in counts.keys.sorted().enumerated() {
                if i % 256 == 0 { try Task.checkCancellation() }
                guard let hits = counts[offset] else { continue }
                let row = rows[offset]
                let score = ExploreRanking.score(row: row, overlap: hits.all, headHits: hits.head,
                    termCount: terms.count, preference: preference, known: known)
                ExploreRanking.insert(row, score: score, into: &best)
            }
            try Task.checkCancellation()
            return ExploreRanking.sorted(best, limit: limit)
        }
    }
}
