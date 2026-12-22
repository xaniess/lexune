import XCTest
@testable import WordOfTheDay

final class ExploreRankingTests: XCTestCase {
    private func match(_ id: Int64, _ word: String, _ definition: String, _ frequency: Double?) -> ExploreRanking.Match {
        .init(entryID: id, headword: word, curated: false, senseID: String(id),
              definition: definition, partOfSpeech: "n", source: "fixture", frequency: frequency)
    }

    func testUniquenessReranksRelevantWordsOnly() {
        let rows = [match(1, "longing", "sad desire", 4.9),
                    match(2, "desiderium", "sad desire", 1.1),
                    match(3, "unrelated", "a plant", 0.1)]
        // Query avoids a direct headword hit to isolate rarity preference.
        XCTAssertEqual(ExploreRanking.rank(rows, query: "sad desire", uniqueness: 0).map(\.id), [1, 2])
        XCTAssertEqual(ExploreRanking.rank(rows, query: "sad desire", uniqueness: 100).map(\.id), [2, 1])
    }

    func testCoverageOutranksRarityAndEmptySearch() {
        let rows = [match(1, "ordinary", "sad desire", 4.9), match(2, "unusual", "sad feeling", 0.5)]
        XCTAssertEqual(ExploreRanking.rank(rows, query: "sad desire", uniqueness: 100).first?.id, 1)
        XCTAssertTrue(ExploreRanking.rank(rows, query: "the", uniqueness: 50).isEmpty)
        XCTAssertEqual(ExploreRanking.rarity(nil), 0.5)
        XCTAssertEqual(ExploreRanking.rarity(0), 0.5)
    }

    func testIndexedRankingPreservesFullOrderAndSense() throws {
        let rows = [
            match(1, "longing", "sad desire", 4.9),
            .init(entryID: 1, headword: "longing", curated: false, senseID: "alternate",
                  definition: "desire for an absent person", partOfSpeech: "n", source: "fixture", frequency: 4.9),
            match(2, "desiderium", "sad desire for an absent person", 1.1),
            match(3, "desire", "a sad desire", 3),
            match(4, "unrelated", "a plant", nil),
            match(5, "Élan", "a style and manner", 2.9)
        ]
        let index = try ExploreRanking.Index(rows: rows)
        for query in ["sad desire", "DESIRE!", "longing absent person", "elan", "ÉLAN", "the", "", "plant"] {
            for uniqueness in [0.0, 60.0, 100.0] {
                for limit in [0, 1, 80] {
                    let expected = ExploreRanking.rank(rows, query: query, uniqueness: uniqueness,
                                                      known: [2], limit: limit)
                    let actual = try index.rank(query: query, uniqueness: uniqueness, known: [2], limit: limit)
                    XCTAssertEqual(actual.map(\.id), expected.map(\.id))
                    XCTAssertEqual(actual.map(\.senseID), expected.map(\.senseID))
                }
            }
        }
        XCTAssertGreaterThan(index.postingCount, 0)
    }

    func testVolumeSearchAndValidation() {
        XCTAssertTrue(ExploreVolume.builtIn.contains { $0.matches("relationships") })
        XCTAssertNil(ExploreVolume.custom("   "))
        XCTAssertEqual(ExploreVolume.custom(" quiet sadness ")?.query, "quiet sadness")
    }
}

