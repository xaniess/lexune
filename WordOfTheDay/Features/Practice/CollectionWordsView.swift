import SwiftUI
import LFWDesignSystem

enum CollectionRoute: Hashable {
    case all, favorites, unsorted, custom(UUID)
}

struct CollectionWordsView: View {
    @EnvironmentObject private var model: AppModel
    let route: CollectionRoute
    @State private var filingWord: CollectedWord?
    @State private var unavailable = false
    @State private var search = ""

    private var collection: WordCollection? {
        guard case .custom(let id) = route else { return nil }
        return model.collectionState.collections.first { $0.id == id }
    }

    private var title: String {
        switch route {
        case .all: return "All saved"
        case .favorites: return "Favorites"
        case .unsorted: return "Unsorted"
        case .custom: return collection?.name ?? "Collection"
        }
    }

    private var words: [CollectedWord] {
        let result: [CollectedWord]
        switch route {
        case .all: result = model.allBookmarks
        case .favorites: result = model.collectionState.favorites
        case .unsorted:
            let filed = Set(model.collectionState.collections.flatMap(\.wordIDs))
            result = model.allBookmarks.filter { !filed.contains($0.id) }
        case .custom:
            let ids = Set(collection?.wordIDs ?? [])
            result = model.allBookmarks.filter { ids.contains($0.id) }
        }
        let term = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return term.isEmpty ? result : result.filter { $0.headword.localizedCaseInsensitiveContains(term) }
    }

    var body: some View {
        List {
            ForEach(words) { word in
                HStack {
                    if let seed = model.service.word(id: word.id) {
                        Button { model.openWord(seed.id) } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                headword(word)
                                Text(seed.definition).font(.subheadline)
                                    .foregroundStyle(model.theme.colors.secondaryText).lineLimit(2)
                            }
                        }.buttonStyle(.plain)
                    } else {
                        // Resolve by stable ID in the current dictionary, not a stale
                        // definition or an assumed candidate/curated flag.
                        if let entry = try? LexiconDatabase.bundled().entry(id: Int64(word.id)) {
                            NavigationLink(value: entry) { headword(word) }
                        } else {
                            Button { unavailable = true } label: { headword(word) }
                                .buttonStyle(.plain)
                        }
                    }
                    Spacer(minLength: 8)
                    Button {
                        model.toggleFavorite(word)
                    } label: {
                        Image(systemName: model.isFavorite(word.id) ? "heart.fill" : "heart")
                            .foregroundStyle(model.isFavorite(word.id) ? model.theme.colors.accent : model.theme.colors.secondaryText)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(model.isFavorite(word.id) ? "Remove favorite" : "Favorite word")
                    Button {
                        model.bookmark(word)
                        filingWord = word
                    } label: {
                        Image(systemName: model.isBookmarked(word.id) ? "bookmark.fill" : "bookmark")
                            .foregroundStyle(model.isBookmarked(word.id) ? model.theme.colors.accent : model.theme.colors.secondaryText)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(model.isBookmarked(word.id) ? "Manage bookmark" : "Bookmark word")
                }
                .padding(.vertical, 4)
                .swipeActions {
                    if let collection {
                        Button(role: .destructive) {
                            model.setCollection(collection.id, word: word, included: false)
                        } label: { Label("Remove from collection", systemImage: "minus.circle") }
                    } else if route == .favorites {
                        Button(role: .destructive) {
                            if model.isFavorite(word.id) { model.toggleFavorite(word) }
                        } label: { Label("Remove favorite", systemImage: "heart.slash") }
                    }
                }
            }
        }
        .modifier(ThemedListChrome(palette: model.theme.colors))
        .overlay {
            if words.isEmpty {
                ContentUnavailableView(search.isEmpty ? "No words yet" : "No matching words",
                    systemImage: route == .favorites ? "heart" : "bookmark",
                    description: Text(search.isEmpty ? "Words you keep will appear here." : "Try another search."))
            }
        }
        .searchable(text: $search, prompt: "Find a word")
        .navigationTitle(title)
        .sheet(item: $filingWord) { word in
            CollectionFilingSheet(word: word).environmentObject(model)
                .presentationDetents([.medium, .large])
        }
        .alert("Word unavailable in this dictionary", isPresented: $unavailable) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your saved reference is still here. A future dictionary update may restore the entry.")
        }
    }

    private func headword(_ word: CollectedWord) -> some View {
        Text(word.headword)
            .font(LFWTypography.font(.uiTitle, typeface: model.theme.typeface, size: 24, weight: 400))
            .foregroundStyle(model.theme.colors.primaryText)
    }
}
