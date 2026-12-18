import XCTest
@testable import WordOfTheDay

final class SemanticRankingTests: XCTestCase {
    private func match(_ id: Int64, _ sense: String, _ word: String) -> ExploreRanking.Match {
        .init(entryID: id, headword: word, curated: false, senseID: sense,
              definition: "", partOfSpeech: "", source: "", frequency: nil)
    }

    func testGroupingAndFusionPreserveSemanticSense() throws {
        let rows = [match(1, "a", "first"), match(1, "b", "first"), match(2, "c", "second")]
        let top = try SemanticRanking.top(rows, scores: [0.1, 0.9, 0.5])
        XCTAssertEqual(top.map(\.senseID), ["b", "c"])
        XCTAssertEqual(SemanticRanking.fuse(lexical: [rows[0]], semantic: top).map(\.senseID), ["b", "c"])
        XCTAssertThrowsError(try SemanticRanking.top(rows, scores: []))
    }

    func testCompactCosineAndBadInputs() throws {
        var data = Data(repeating: 0, count: 768)
        data[0] = 127
        data[384] = UInt8(bitPattern: -127)
        let scales = Data([0, 0, 128, 63, 0, 0, 128, 63])
        let index = try CompactSemanticIndex(packed: data, scales: scales, count: 2)
        var query = [Float](repeating: 0, count: 384)
        query[0] = 1
        XCTAssertEqual(try index.scores(query: query), [1, -1])
        XCTAssertThrowsError(try index.scores(query: []))
        query[1] = .nan
        XCTAssertThrowsError(try index.scores(query: query))
        XCTAssertThrowsError(try CompactSemanticIndex(packed: data, scales: Data(), count: 2))
    }
}
