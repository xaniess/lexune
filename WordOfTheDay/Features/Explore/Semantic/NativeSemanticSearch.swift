import Foundation

/// Experimental reusable offline pipeline. Keep one instance off-main-thread
/// and serialize calls; nothing automatically activates it in the shipping UI.
final class NativeSemanticSearch {
    struct Result {
        let lexical: [ExploreRanking.Match]
        let semantic: [ExploreRanking.Match]
        let hybrid: [ExploreRanking.Match]
        let embedding: [Float]
        let encodingSeconds: Double
        let rankingSeconds: Double
    }

    let rows: [ExploreRanking.Match]
    let index: CompactSemanticIndex
    let encoder: MiniLMEncoder

    init(database: LexiconDatabase, assetDirectory: URL, compiledModelURL: URL) throws {
        let loadedRows = try database.exploreRows()
        rows = loadedRows
        index = try CompactSemanticIndex(directory: assetDirectory,
                                         databaseURL: database.url, rows: loadedRows)
        encoder = try MiniLMEncoder(modelURL: compiledModelURL,
            vocabularyURL: assetDirectory.appendingPathComponent("vocabulary.json"))
    }

    func search(_ query: String, uniqueness: Double = 60,
                known: Set<Int64> = []) throws -> Result? {
        guard query.count <= 240,
              !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !ExploreRanking.tokens(query).isEmpty else { return nil }
        try Task.checkCancellation()
        let start = ProcessInfo.processInfo.systemUptime
        let embedding = try encoder.encode(query)
        let encoded = ProcessInfo.processInfo.systemUptime
        let semantic = try SemanticRanking.top(rows, scores: index.scores(query: embedding))
        let lexical = ExploreRanking.rank(rows, query: query, uniqueness: uniqueness,
                                          known: known, limit: 100)
        try Task.checkCancellation()
        let hybrid = SemanticRanking.fuse(lexical: lexical, semantic: semantic)
        return Result(lexical: lexical, semantic: semantic, hybrid: hybrid,
            embedding: embedding, encodingSeconds: encoded-start,
            rankingSeconds: ProcessInfo.processInfo.systemUptime-encoded)
    }
}
