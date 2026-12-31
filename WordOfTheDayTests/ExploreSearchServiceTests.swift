import XCTest
@testable import WordOfTheDay

final class ExploreSearchServiceTests: XCTestCase {
    func testMissingAssetsUseSameLexicalResults() async throws {
        let service = ExploreSearchService(assetDirectory: nil)
        let query = "sadness longing"
        let expected = try LexiconDatabase.bundled().explore(query, uniqueness: 60)
        let result = try await service.search(query, uniqueness: 60, known: [])
        XCTAssertEqual(result.method, .lexical)
        XCTAssertEqual(result.matches.map(\.id), expected.map(\.id))
        XCTAssertEqual(result.matches.map(\.senseID), expected.map(\.senseID))
        let repeatResult = try await service.search(query, uniqueness: 100, known: [])
        let repeatExpected = try LexiconDatabase.bundled().explore(query, uniqueness: 100)
        XCTAssertEqual(repeatResult.matches.map(\.id), repeatExpected.map(\.id))
    }

    func testUnavailableAssetsDoNotAffectExactLookup() async throws {
        let service = ExploreSearchService(assetDirectory: nil)
        let entries = try await service.lookup("adept")
        XCTAssertEqual(entries.first?.headword, "adept")
        let empty = try await service.search("the", uniqueness: 60, known: [])
        XCTAssertTrue(empty.matches.isEmpty)
        XCTAssertEqual(empty.method, .lexical)
    }
}
