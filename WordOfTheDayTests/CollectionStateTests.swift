import XCTest
@testable import WordOfTheDay

final class CollectionStateTests: XCTestCase {
    func testFavoriteAndBookmarkAreIndependent() {
        var state = CollectionState()
        let word = CollectedWord(id: 42, headword: "lucid")
        state.toggleFavorite(word)
        XCTAssertTrue(state.dictionaryBookmarks.isEmpty)
        state.saveDictionaryWord(word)
        let id = state.create("Poetic words")!
        state.setMembership(wordID: word.id, collectionID: id, included: true)
        state.removeBookmark(word.id)
        XCTAssertEqual(state.favorites, [word])
        XCTAssertTrue(state.dictionaryBookmarks.isEmpty)
        XCTAssertTrue(state.collections[0].wordIDs.isEmpty)
    }

    func testMultipleMembershipAndRoundTrip() throws {
        var state = CollectionState()
        let a = try XCTUnwrap(state.create("Beautiful words"))
        let b = try XCTUnwrap(state.create("Writing"))
        XCTAssertNil(state.create(" beautiful WORDS "))
        XCTAssertNil(state.create("Favorites"))
        state.setMembership(wordID: 42, collectionID: a, included: true)
        state.setMembership(wordID: 42, collectionID: a, included: true)
        state.setMembership(wordID: 42, collectionID: b, included: true)
        XCTAssertEqual(state.collections.map(\.wordIDs), [[42], [42]])
        let data = try JSONEncoder().encode(state)
        XCTAssertEqual(try JSONDecoder().decode(CollectionState.self, from: data), state)
        state.collections.removeAll { $0.id == a }
        XCTAssertEqual(state.collections[0].wordIDs, [42])
    }

    func testLegacyBookmarkRemovalKeepsFavoriteAndCleansMembership() throws {
        let store = Fixtures.volatileStore()
        let word = CollectedWord(id: 42, headword: "lucid")
        store.toggleStar(word.id)
        var state = store.collectionState
        state.toggleFavorite(word)
        let id = try XCTUnwrap(state.create("Writing"))
        state.setMembership(wordID: word.id, collectionID: id, included: true)
        store.collectionState = state
        store.toggleStar(word.id)
        XCTAssertEqual(store.collectionState.favorites, [word])
        XCTAssertTrue(store.collectionState.collections[0].wordIDs.isEmpty)
        XCTAssertFalse(store.isStarred(word.id))
    }
}
