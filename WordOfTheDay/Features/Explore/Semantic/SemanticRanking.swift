import Foundation

/// Development retrieval layer. The shipping Explore screen still uses its
/// lexical path; this ranker intentionally reproduces experiment 003 RRF.
enum SemanticRanking {
    enum Failure: Error { case rowCountMismatch }
    typealias Match = ExploreRanking.Match

    static func top(_ rows: [Match], scores: [Float], limit: Int = 100) throws -> [Match] {
        guard rows.count == scores.count else { throw Failure.rowCountMismatch }
        guard limit > 0 else { return [] }
        var best: [Int64: (Match, Float)] = [:]
        for (i, row) in rows.enumerated() {
            if i % 256 == 0 { try Task.checkCancellation() }
            let score = scores[i]
            guard score.isFinite, score > 0 else { continue }
            if let old = best[row.id],
               old.1 > score || (old.1 == score && old.0.senseID <= row.senseID) { continue }
            best[row.id] = (row, score)
        }
        return best.values.sorted {
            if $0.1 != $1.1 { return $0.1 > $1.1 }
            return precedes($0.0, $1.0)
        }.prefix(limit).map { $0.0 }
    }

    static func fuse(lexical: [Match], semantic: [Match], limit: Int = 100) -> [Match] {
        guard limit > 0 else { return [] }
        var best: [Int64: Match] = [:]
        var scores: [Int64: Double] = [:]
        for ranked in [lexical, semantic] {
            var seen = Set<Int64>()
            for (rank, match) in ranked.enumerated() where seen.insert(match.id).inserted {
                scores[match.id, default: 0] += 1 / Double(61 + rank)
                best[match.id] = match // semantic sense wins when both find this entry
            }
        }
        return best.values.sorted {
            let left = scores[$0.id, default: 0], right = scores[$1.id, default: 0]
            if left != right { return left > right }
            return precedes($0, $1)
        }.prefix(limit).map { $0 }
    }

    private static func precedes(_ lhs: Match, _ rhs: Match) -> Bool {
        lhs.headword == rhs.headword ? lhs.id < rhs.id : lhs.headword < rhs.headword
    }
}
