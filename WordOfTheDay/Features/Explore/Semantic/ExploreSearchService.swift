import Foundation
import CoreML

/// All dictionary and Core ML work is serialized away from the UI actor.
/// Optional generated assets enable hybrid search in a development build.
/// Ordinary builds continue to use the indexed lexical search offline.
actor ExploreSearchService {
    static let shared = ExploreSearchService()

    enum Method: Sendable, Equatable {
        case lexical
        case hybrid

        var label: String {
            switch self {
            case .lexical: return "Definition matches · lexical preview"
            case .hybrid: return "Semantic + definition matches · preview"
            }
        }
    }

    struct Result: Sendable {
        let matches: [ExploreRanking.Match]
        let method: Method
    }

    private let assetDirectory: URL?
    private var engine: NativeSemanticSearch?
    private var lexicalIndex: ExploreRanking.Index?
    private var attemptedSemanticLoad = false

    init(assetDirectory: URL? = Bundle.main.url(forResource: "SemanticResources", withExtension: nil)) {
        self.assetDirectory = assetDirectory
    }

    func lookup(_ query: String) throws -> [LexiconDatabase.Entry] {
        try Task.checkCancellation()
        let entries = try LexiconDatabase.bundled().search(query)
        try Task.checkCancellation()
        return entries
    }

    func search(_ query: String, uniqueness: Double, known: Set<Int64>,
                forceLexical: Bool = false) throws -> Result {
        try Task.checkCancellation()
        let database = try LexiconDatabase.bundled()
        if !forceLexical {
            try loadSemanticIfAvailable(database: database)
            if let engine {
                do {
                    let result = try engine.search(query, uniqueness: uniqueness, known: known)
                    try Task.checkCancellation()
                    return Result(matches: Array((result?.hybrid ?? []).prefix(80)), method: .hybrid)
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    // Invalid assets/predictions must never disable ordinary
                    // dictionary browsing or silently label lexical hits semantic.
                    lexicalIndex = engine.lexicalIndex
                    self.engine = nil
                }
            }
        }
        if lexicalIndex == nil {
            if let engine {
                lexicalIndex = engine.lexicalIndex
            } else {
                lexicalIndex = try ExploreRanking.Index(rows: database.exploreRows())
            }
        }
        guard query.count <= 240 else { return Result(matches: [], method: .lexical) }
        let matches = try lexicalIndex?.rank(query: query, uniqueness: uniqueness, known: known) ?? []
        try Task.checkCancellation()
        return Result(matches: matches, method: .lexical)
    }

    private func loadSemanticIfAvailable(database: LexiconDatabase) throws {
        guard !attemptedSemanticLoad else { return }
        guard let directory = assetDirectory,
              FileManager.default.fileExists(atPath: directory.appendingPathComponent("MiniLM.mlpackage").path)
        else {
            attemptedSemanticLoad = true
            return
        }
        do {
            try Task.checkCancellation()
            // Compile the private local package for this platform on first use.
            // The compiled model is kept in Core ML's temporary directory for
            // the lifetime of this process. No network request is performed.
            let compiled = try MLModel.compileModel(at: directory.appendingPathComponent("MiniLM.mlpackage"))
            try Task.checkCancellation()
            let loaded = try NativeSemanticSearch(database: database, assetDirectory: directory,
                                                  compiledModelURL: compiled)
            // The engine owns the same cached lexical index; avoid duplicate storage.
            lexicalIndex = nil
            engine = loaded
            attemptedSemanticLoad = true
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            attemptedSemanticLoad = true
        }
    }
}
