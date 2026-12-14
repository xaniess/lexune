import Foundation

/// Stable references, not copies of dictionary definitions. Seed bookmarks remain
/// in starredIDs for compatibility with WidgetKit and FSRS.
struct CollectedWord: Codable, Hashable, Identifiable {
    let id: Int
    let headword: String
}

struct WordCollection: Codable, Hashable, Identifiable {
    let id: UUID
    var name: String
    var wordIDs: [Int] = []
}

struct CollectionState: Codable, Equatable {
    var favorites: [CollectedWord] = []
    var dictionaryBookmarks: [CollectedWord] = []
    var collections: [WordCollection] = []

    mutating func toggleFavorite(_ word: CollectedWord) {
        if favorites.contains(where: { $0.id == word.id }) {
            favorites.removeAll { $0.id == word.id }
        } else {
            favorites.insert(word, at: 0)
        }
    }

    mutating func saveDictionaryWord(_ word: CollectedWord) {
        if !dictionaryBookmarks.contains(where: { $0.id == word.id }) {
            dictionaryBookmarks.insert(word, at: 0)
        }
    }

    mutating func removeBookmark(_ id: Int) {
        dictionaryBookmarks.removeAll { $0.id == id }
        for index in collections.indices {
            collections[index].wordIDs.removeAll { $0 == id }
        }
    }

    mutating func create(_ name: String) -> UUID? {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, clean.count <= 80,
              !["All saved", "Favorites", "Unsorted"].contains(where: { $0.caseInsensitiveCompare(clean) == .orderedSame }),
              !collections.contains(where: { $0.name.caseInsensitiveCompare(clean) == .orderedSame }) else { return nil }
        let id = UUID()
        collections.append(.init(id: id, name: clean))
        return id
    }

    mutating func setMembership(wordID: Int, collectionID: UUID, included: Bool) {
        guard let index = collections.firstIndex(where: { $0.id == collectionID }) else { return }
        collections[index].wordIDs.removeAll { $0 == wordID }
        if included { collections[index].wordIDs.insert(wordID, at: 0) }
    }
}
