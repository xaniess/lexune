import XCTest
@testable import WordOfTheDay

final class LexiconDatabaseTests: XCTestCase {
    func testBundledDictionaryExactSearchAndDefinitions() throws {
        let db = try LexiconDatabase.bundled()
        let entries = try db.search("adept")
        let first = try XCTUnwrap(entries.first)
        XCTAssertEqual(first.headword, "adept")
        XCTAssertTrue(first.curated)
        XCTAssertFalse(try db.senses(for: first).isEmpty)
        XCTAssertTrue(try db.search("' OR 1=1 --").isEmpty)
        XCTAssertTrue(try db.search(" ").isEmpty)
    }

    func testExploreReturnsRealMatchedDefinitionsWithoutDuplicates() throws {
        let db = try LexiconDatabase.bundled()
        let results = try db.explore("sadness longing", uniqueness: 60)
        XCTAssertFalse(results.isEmpty)
        XCTAssertEqual(Set(results.map(\.id)).count, results.count)
        XCTAssertTrue(results.allSatisfy { !$0.definition.isEmpty && !$0.source.isEmpty })
        XCTAssertTrue(try db.explore("the", uniqueness: 100).isEmpty)
    }

    func testCandidateDictionaryIsSearchable() throws {
        let db = try LexiconDatabase.bundled()
        // Select a real candidate from the built snapshot, not a guessed word.
        let prefix = ["a", "b", "c", "d", "e"]
        let entries = try prefix.flatMap { try db.search($0) }
        let candidate = try XCTUnwrap(entries.first(where: { !$0.curated }))
        XCTAssertFalse(try db.senses(for: candidate).isEmpty)
    }
}
