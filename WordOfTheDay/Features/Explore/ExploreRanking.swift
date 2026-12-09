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
            // Rarity and familiarity cannot create a match. Full term coverage
            // outranks any rarity adjustment for this lexical baseline.
            let coverage = Double(overlap.count) / Double(terms.count)
            let bonus = (preference - 0.5) * 0.4 * (rarity(row.frequency) - 0.5)
            let novelty = known.contains(row.entryID) ? -0.05 : 0
            let score = coverage * 4 + Double(terms.intersection(head).count) * 0.12 + bonus + novelty
            if let old = best[row.entryID], old.1 > score || (old.1 == score && old.0.senseID < row.senseID) {
                continue
            }
            best[row.entryID] = (row, score)
        }
        return best.values.sorted {
            if $0.1 != $1.1 { return $0.1 > $1.1 }
            if $0.0.headword != $1.0.headword { return $0.0.headword < $1.0.headword }
            return $0.0.entryID < $1.0.entryID
        }.prefix(limit).map { $0.0 }
    }
}
