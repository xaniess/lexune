import SwiftUI

/// A heart never changes bookmarks or review scheduling. A bookmark saves first
/// and opens an optional filing sheet; dismissing keeps the word in All saved.
struct CollectionActions: View {
    @EnvironmentObject private var model: AppModel
    let word: CollectedWord
    @State private var filing = false

    var body: some View {
        HStack(spacing: 4) {
            Button {
                model.toggleFavorite(word)
            } label: {
                Image(systemName: model.isFavorite(word.id) ? "heart.fill" : "heart")
                    .foregroundStyle(model.isFavorite(word.id) ? model.theme.colors.accent : model.theme.colors.secondaryText)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .modifier(LexuneGlassButton())
            .accessibilityLabel(model.isFavorite(word.id) ? "Remove favorite" : "Favorite word")
            Button {
                model.bookmark(word)
                filing = true
            } label: {
                Image(systemName: model.isBookmarked(word.id) ? "bookmark.fill" : "bookmark")
                    .foregroundStyle(model.isBookmarked(word.id) ? model.theme.colors.accent : model.theme.colors.secondaryText)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .modifier(LexuneGlassButton())
            .accessibilityLabel(model.isBookmarked(word.id) ? "Manage bookmark" : "Bookmark word")
        }
        .sheet(isPresented: $filing) {
            CollectionFilingSheet(word: word)
                .environmentObject(model)
                .presentationDetents([.medium, .large])
        }
    }
}

struct CollectionFilingSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let word: CollectedWord
    @State private var name = ""
    @State private var invalidName = false
    @State private var confirmRemoval = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("Saved to All saved", systemImage: "bookmark.fill")
                    Text("Add this word to any of your collections, or leave it unsorted.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("Collections") {
                    ForEach(model.collectionState.collections) { collection in
                        Toggle(collection.name, isOn: Binding(
                            get: { model.collectionState.collections.first(where: { $0.id == collection.id })?.wordIDs.contains(word.id) == true },
                            set: { model.setCollection(collection.id, word: word, included: $0) }
                        ))
                    }
                    TextField("New collection", text: $name)
                    Button("Create and add", systemImage: "plus") {
                        if let id = model.createCollection(name) {
                            model.setCollection(id, word: word, included: true)
                            name = ""
                        } else { invalidName = true }
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Section {
                    Button("Remove bookmark", role: .destructive) { confirmRemoval = true }
                }
            }
            .navigationTitle(word.headword)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Choose a different collection name", isPresented: $invalidName) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Use a unique name of 1 to 80 characters.")
            }
            .confirmationDialog("Remove this bookmark?", isPresented: $confirmRemoval, titleVisibility: .visible) {
                Button("Remove bookmark", role: .destructive) {
                    model.removeBookmark(word.id)
                    dismiss()
                }
            } message: {
                Text("This removes the word from its collections and any saved review schedule. Its heart is kept.")
            }
        }
        .tint(model.theme.colors.accent)
    }
}
