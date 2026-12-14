import SwiftUI

/// A heart never changes bookmarks or review scheduling. A bookmark saves first
/// and opens an optional filing sheet; dismissing keeps the word in All saved.
struct CollectionActions: View {
    @EnvironmentObject private var model: AppModel
    let word: CollectedWord
    var embedded = false
    @State private var filing = false

    var body: some View {
        Group {
            if embedded { buttons } else { buttons.modifier(LexuneActionCluster()) }
        }
        .sheet(isPresented: $filing) {
            CollectionFilingSheet(word: word)
                .environmentObject(model)
                .presentationDetents([.medium, .large])
        }
    }

    private var buttons: some View {
        HStack(spacing: 0) {
            Button {
                model.toggleFavorite(word)
            } label: {
                Image(systemName: model.isFavorite(word.id) ? "heart.fill" : "heart")
                    .foregroundStyle(model.isFavorite(word.id) ? model.theme.colors.accent : model.theme.colors.secondaryText)
                    .font(.system(size: 19, weight: .regular))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.isFavorite(word.id) ? "Remove favorite" : "Favorite word")
            Button {
                model.bookmark(word)
                filing = true
            } label: {
                Image(systemName: model.isBookmarked(word.id) ? "bookmark.fill" : "bookmark")
                    .foregroundStyle(model.isBookmarked(word.id) ? model.theme.colors.accent : model.theme.colors.secondaryText)
                    .font(.system(size: 19, weight: .regular))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.isBookmarked(word.id) ? "Manage bookmark" : "Bookmark word")
        }
    }
}

struct CollectionFilingSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let word: CollectedWord
    @State private var name = ""
    @FocusState private var editingName: Bool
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
                        .focused($editingName)
                        .submitLabel(.done)
                        .onSubmit(createAndAdd)
                    Button("Create and add", systemImage: "plus") {
                        createAndAdd()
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

    private func createAndAdd() {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if let id = model.createCollection(name) {
            model.setCollection(id, word: word, included: true)
            name = ""
            editingName = false
        } else { invalidName = true }
    }
}
