import Foundation
import CoreML

private struct RankingFixture: Decodable {
    let query: String
    let targets: [String]
    let embedding: [Float]
    let tokenIDs: [Int32]
    let attentionMask: [Int32]
    let lexical: [Int64]
    let semanticInt8: [Int64]
    let hybridFloat32: [Int64]
    let hybridInt8: [Int64]
}

private enum ProbeError: Error { case invalidArguments, invalidFixture, parityFailed, selfTestFailed }

private func overlap(_ actual: [Int64], _ expected: [Int64]) -> Double {
    let a = Set(actual.prefix(10)), b = Set(expected.prefix(10))
    if b.isEmpty { return a.isEmpty ? 1 : 0 }
    return Double(a.intersection(b).count) / Double(b.count)
}

private func cosine(_ a: [Float], _ b: [Float]) throws -> Double {
    guard a.count == 384, b.count == 384,
          a.allSatisfy({ $0.isFinite }), b.allSatisfy({ $0.isFinite }) else {
        throw ProbeError.invalidFixture
    }
    let x = a.map(Double.init), y = b.map(Double.init)
    let nx = sqrt(x.reduce(0) { $0 + $1 * $1 })
    let ny = sqrt(y.reduce(0) { $0 + $1 * $1 })
    guard nx > 0, ny > 0 else { throw ProbeError.invalidFixture }
    return zip(x, y).reduce(0) { $0 + $1.0 * $1.1 } / (nx * ny)
}

private func mean(_ a: [Double]) -> Double { a.reduce(0, +) / Double(max(1, a.count)) }
private func median(_ a: [Double]) -> Double {
    let s = a.sorted()
    guard !s.isEmpty else { return 0 }
    let i = s.count / 2
    return s.count % 2 == 0 ? (s[i-1] + s[i])/2 : s[i]
}

private struct Metrics {
    var count = 0
    var hit5 = 0
    var hit10 = 0
    var reciprocalRank = 0.0
    var recall = 0.0

    mutating func add(_ ids: [Int64], targets: [String], words: [Int64: String]) {
        guard !targets.isEmpty else { return }
        let target = Set(targets.map { $0.lowercased() })
        let top = ids.prefix(10).map { words[$0, default: ""].lowercased() }
        count += 1
        if let rank = top.firstIndex(where: { target.contains($0) }) {
            hit10 += 1
            if rank < 5 { hit5 += 1 }
            reciprocalRank += 1 / Double(rank+1)
        }
        recall += Double(Set(top).intersection(target).count) / Double(target.count)
    }

    var report: [String: Double] {
        let n = Double(max(1, count))
        return ["hit5": Double(hit5)/n, "hit10": Double(hit10)/n,
                "rr10": reciprocalRank/n, "example_recall10": recall/n]
    }
}

private func selfTest() throws {
    // Two unit axes, one negative axis, and one zero row, with little-endian
    // scales of 1.0. These do not depend on model or dictionary downloads.
    var packed = Data(repeating: 0, count: 4*384)
    packed[0] = 127
    packed[384+1] = 127
    packed[768] = UInt8(bitPattern: -127)
    let scale = Data(Array(repeating: [UInt8(0), 0, 128, 63], count: 4).flatMap { $0 })
    let index = try CompactSemanticIndex(packed: packed, scales: scale, count: 4)
    var query = [Float](repeating: 0, count: 384)
    query[0] = 1
    guard try index.scores(query: query) == [1, 0, -1, 0] else {
        throw ProbeError.selfTestFailed
    }
    do {
        _ = try index.scores(query: [Float](repeating: 0, count: 384))
        throw ProbeError.selfTestFailed
    } catch CompactSemanticIndex.Failure.invalidQuery {}
    do {
        _ = try CompactSemanticIndex(packed: packed, scales: Data(repeating: 0, count: 16), count: 4)
        throw ProbeError.selfTestFailed
    } catch CompactSemanticIndex.Failure.invalidIndex {}
    let matches = [("a", 1, "1"), ("a", 1, "2"), ("b", 2, "3")].map {
        ExploreRanking.Match(entryID: Int64($0.1), headword: $0.0, curated: false,
            senseID: $0.2, definition: "", partOfSpeech: "", source: "", frequency: nil)
    }
    let top = try SemanticRanking.top(matches, scores: [0.5, 0.9, 0.2])
    guard top.map(\.senseID) == ["2", "3"],
          SemanticRanking.fuse(lexical: [matches[0]], semantic: top).first?.senseID == "2"
    else { throw ProbeError.selfTestFailed }
}

private func run() throws {
    try selfTest()
    if CommandLine.arguments == [CommandLine.arguments[0], "--self-test"] {
        print("Native compact-index and fusion self-tests passed")
        return
    }
    guard CommandLine.arguments.count == 4 else { throw ProbeError.invalidArguments }
    let directory = URL(fileURLWithPath: CommandLine.arguments[1])
    let database = LexiconDatabase(url: URL(fileURLWithPath: CommandLine.arguments[2]))
    let output = URL(fileURLWithPath: CommandLine.arguments[3])
    let fixtures = try JSONDecoder().decode([RankingFixture].self,
        from: Data(contentsOf: directory.appendingPathComponent("ranking-fixtures.json")))
    guard fixtures.count == 34 else { throw ProbeError.invalidFixture }
    let start = ProcessInfo.processInfo.systemUptime
    let compiled = try MLModel.compileModel(at: directory.appendingPathComponent("MiniLM.mlpackage"))
    defer { try? FileManager.default.removeItem(at: compiled) }
    let search = try NativeSemanticSearch(database: database, assetDirectory: directory,
                                           compiledModelURL: compiled)
    let load = ProcessInfo.processInfo.systemUptime-start
    var words: [Int64: String] = [:]
    for row in search.rows { words[row.id] = row.headword }
    var fp32 = Metrics(), int8 = Metrics(), native = Metrics(), lexical = Metrics()
    var embeddingParity: [Double] = [], lexicalOverlap: [Double] = []
    var compactOverlap: [Double] = [], fp32Overlap: [Double] = [], semanticOverlap: [Double] = []
    var encTimes: [Double] = [], rankTimes: [Double] = [], totalTimes: [Double] = []
    var semanticTimes: [Double] = [], lexicalTimes: [Double] = [], oldLexicalTimes: [Double] = []
    var lexicalExact = 0
    var perCase: [[String: Any]] = []
    for (i, fixture) in fixtures.enumerated() {
        let tokens = search.encoder.tokens(fixture.query)
        guard tokens.tokenIDs == fixture.tokenIDs, tokens.attentionMask == fixture.attentionMask,
              let result = try search.search(fixture.query) else { throw ProbeError.invalidFixture }
        let baselineStart = ProcessInfo.processInfo.systemUptime
        let baseline = ExploreRanking.rank(search.rows, query: fixture.query, uniqueness: 60, limit: 100)
        oldLexicalTimes.append(ProcessInfo.processInfo.systemUptime - baselineStart)
        let exact = baseline.map(\.senseID) == result.lexical.map(\.senseID)
            && baseline.map(\.id) == result.lexical.map(\.id)
        if exact { lexicalExact += 1 }
        semanticTimes.append(result.semanticSeconds)
        lexicalTimes.append(result.lexicalSeconds)
        let l = result.lexical.map(\.id), s = result.semantic.map(\.id), h = result.hybrid.map(\.id)
        let similarity = try cosine(result.embedding, fixture.embedding)
        let lo = overlap(l, fixture.lexical), so = overlap(s, fixture.semanticInt8)
        let co = overlap(h, fixture.hybridInt8), fo = overlap(h, fixture.hybridFloat32)
        embeddingParity.append(similarity); lexicalOverlap.append(lo); semanticOverlap.append(so)
        compactOverlap.append(co); fp32Overlap.append(fo)
        encTimes.append(result.encodingSeconds); rankTimes.append(result.rankingSeconds)
        totalTimes.append(result.encodingSeconds + result.rankingSeconds)
        fp32.add(fixture.hybridFloat32, targets: fixture.targets, words: words)
        int8.add(fixture.hybridInt8, targets: fixture.targets, words: words)
        native.add(h, targets: fixture.targets, words: words)
        lexical.add(l, targets: fixture.targets, words: words)
        perCase.append(["case": i+1, "covered": !fixture.targets.isEmpty,
                        "embedding_cosine": similarity, "lexical_overlap": lo,
                        "semantic_int8_overlap": so, "hybrid_int8_overlap": co,
                        "hybrid_float32_overlap": fo])
    }
    let summary: [String: Any] = [
        "platform": "macOS", "compute_units": "CPU only",
        "cases": fixtures.count, "tokenizer_exact_matches": fixtures.count, "rows": search.rows.count,
        "covered_cases": native.count, "minimum_embedding_cosine": embeddingParity.min() ?? 0,
        "mean_lexical_top10_overlap": mean(lexicalOverlap),
        "indexed_lexical_exact_rank_and_sense_matches": lexicalExact,
        "lexical_posting_count": search.lexicalIndex.postingCount,
        "median_warm_indexed_lexical_seconds": median(Array(lexicalTimes.dropFirst())),
        "median_warm_baseline_lexical_seconds": median(Array(oldLexicalTimes.dropFirst())),
        "median_warm_semantic_scoring_seconds": median(Array(semanticTimes.dropFirst())),
        "mean_semantic_int8_top10_overlap": mean(semanticOverlap),
        "mean_hybrid_int8_top10_overlap": mean(compactOverlap),
        "mean_hybrid_float32_top10_overlap": mean(fp32Overlap),
        "minimum_hybrid_float32_top10_overlap": fp32Overlap.min() ?? 0,
        "load_and_compile_seconds": load,
        "first_query_seconds": totalTimes[0],
        "median_warm_encoding_seconds": median(Array(encTimes.dropFirst())),
        "median_warm_ranking_seconds": median(Array(rankTimes.dropFirst())),
        "median_warm_query_seconds": median(Array(totalTimes.dropFirst())),
        "metrics": ["python_float32_hybrid": fp32.report, "python_int8_hybrid": int8.report,
                    "native_hybrid": native.report, "native_lexical": lexical.report],
        "per_case": perCase
    ]
    let data = try JSONSerialization.data(withJSONObject: summary, options: [.prettyPrinted, .sortedKeys])
    try data.write(to: output)
    print(String(decoding: data, as: UTF8.self))
    // Predeclared migration gates, not human relevance or abstention claims.
    guard native.count > 0, (embeddingParity.min() ?? 0) >= 0.9995,
          lexicalExact == fixtures.count,
          mean(lexicalOverlap) >= 0.98, mean(fp32Overlap) >= 0.95,
          (fp32Overlap.min() ?? 0) >= 0.8,
          native.hit10 >= fp32.hit10 - 1 else { throw ProbeError.parityFailed }
}

@main
struct NativeRetrievalProbe {
    static func main() {
        do { try run() } catch {
            FileHandle.standardError.write(Data("Native retrieval probe failed: \(error)\n".utf8))
            exit(1)
        }
    }
}

