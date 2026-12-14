import SwiftUI
import UIKit
import LFWDesignSystem

/// Personal library with an optional review queue for eligible seed bookmarks.
struct PracticeView: View {
    @EnvironmentObject private var model: AppModel
    @State private var exportURL: ExportFile?
    @State private var exportFailed = false
    @State private var studying = false
    @State private var creating = false
    @State private var collectionName = ""
    @State private var invalidName = false
    @State private var pendingDelete: WordCollection?

    private var typeface: LFWTypeface { model.theme.typeface }
    private var palette: LFWPaletteColors { model.theme.colors }

    var body: some View {
        ThemedScreen(theme: model.theme) {
            NavigationStack {
                VStack(spacing: 0) {
                    library
                    if model.dueCount > 0 { studyBar }
                }
                .navigationTitle("Collections")
                .navigationDestination(for: CollectionRoute.self) { route in
                    CollectionWordsView(route: route)
                }
                .navigationDestination(for: LexiconDatabase.Entry.self) { entry in
                    LexiconDetailView(entry: entry)
                }
                .alert("New collection", isPresented: $creating) {
                    TextField("Name", text: $collectionName)
                    Button("Create") {
                        if model.createCollection(collectionName) == nil { invalidName = true }
                    }
                    Button("Cancel", role: .cancel) {}
                }
                .alert("Choose a unique collection name", isPresented: $invalidName) {
                    Button("OK", role: .cancel) {}
                }
                .confirmationDialog("Delete collection?", isPresented: Binding(
                    get: { pendingDelete != nil },
                    set: { if !$0 { pendingDelete = nil } }
                ), titleVisibility: .visible) {
                    Button("Delete collection", role: .destructive) {
                        if let id = pendingDelete?.id { model.deleteCollection(id) }
                        pendingDelete = nil
                    }
                } message: {
                    Text("Your bookmarks and favorites will be kept.")
                }
                // `dueCount` is time-based: cards can come due while the app stays
                // resident, so refresh it whenever the Practice tab is shown.
                .onAppear { model.recomputeDue() }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { collectionName = ""; creating = true } label: {
                            Label("New collection", systemImage: "plus")
                        }
                    }
                    if !model.starredWords.isEmpty {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button {
                                if let file = makeExport() {
                                    exportURL = file
                                } else {
                                    exportFailed = true
                                }
                            } label: {
                                Label("Export review words to Anki", systemImage: "square.and.arrow.up")
                            }
                            .tint(palette.accent)
                        }
                    }
                }
                .sheet(item: $exportURL) { file in
                    ShareSheet(url: file.url)
                }
                .alert("Couldn't create the export file", isPresented: $exportFailed) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text("Something went wrong writing the file. Please try again.")
                }
                .fullScreenCover(isPresented: $studying, onDismiss: { model.recomputeDue() }) {
                    ReviewSessionView().environmentObject(model)
                }
            }
        }
    }

    /// A quiet entry point into the study session — present only when words are due.
    /// The saved-words list below remains the tab's primary content.
    private var studyBar: some View {
        Button { studying = true } label: {
            HStack(spacing: 10) {
                Image(systemName: "rectangle.stack.fill")
                Text("Review vocabulary")
                    .font(LFWTypography.font(.uiTitle, typeface: typeface, size: 19, weight: 400))
                Text("\(model.dueCount) due").font(.caption).foregroundStyle(palette.secondaryText)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(palette.primaryText)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: LFWRadius.surface, style: .continuous)
                    .fill(palette.accent.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: LFWRadius.surface, style: .continuous)
                    .strokeBorder(palette.accent.opacity(0.15), lineWidth: 1)
            )
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .accessibilityLabel("Study \(model.dueCount) words due for review")
    }

    private var library: some View {
        List {
            Section {
                collectionLink("All saved", symbol: "bookmark", count: model.allBookmarks.count, route: .all)
                collectionLink("Favorites", symbol: "heart", count: model.collectionState.favorites.count, route: .favorites)
                let filed = Set(model.collectionState.collections.flatMap(\.wordIDs))
                collectionLink("Unsorted", symbol: "tray", count: model.allBookmarks.filter { !filed.contains($0.id) }.count, route: .unsorted)
            }
            Section("Your collections") {
                ForEach(model.collectionState.collections) { collection in
                    let count = model.allBookmarks.filter { collection.wordIDs.contains($0.id) }.count
                    collectionLink(collection.name, symbol: "folder", count: count, route: .custom(collection.id))
                        .swipeActions {
                            Button(role: .destructive) { pendingDelete = collection } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                }
                if model.collectionState.collections.isEmpty {
                    Text("Create a collection for words you want to keep together.")
                        .foregroundStyle(palette.secondaryText)
                }
                Button("New collection", systemImage: "plus") {
                    collectionName = ""
                    creating = true
                }
            }
        }
        .modifier(ThemedListChrome(palette: palette))
    }

    private func collectionLink(_ title: String, symbol: String, count: Int, route: CollectionRoute) -> some View {
        NavigationLink(value: route) {
            HStack(spacing: 12) {
                if case .custom(let id) = route {
                    CollectionCover(id: id)
                } else {
                    Image(systemName: symbol).font(.system(size: 21, weight: .regular))
                        .foregroundStyle(palette.accent).frame(width: 40, height: 44)
                }
                Text(title).font(LFWTypography.font(.uiTitle, typeface: typeface, size: 23, weight: 400))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                Text(String(count)).font(.subheadline.monospacedDigit()).foregroundStyle(palette.secondaryText)
            }.padding(.vertical, 8)
        }
    }

    private func makeExport() -> ExportFile? {
        let tsv = AnkiExporter.tsv(for: model.starredWords)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("word-of-the-day-anki.txt")
        do {
            try tsv.write(to: url, atomically: true, encoding: .utf8)
            return ExportFile(url: url)
        } catch {
            return nil
        }
    }
}

/// Identifiable wrapper so the share sheet binds to a value.
private struct ExportFile: Identifiable {
    let url: URL
    var id: String { url.path }
}

/// Minimal UIActivityViewController bridge (SwiftUI's ShareLink can't share an
/// arbitrary on-disk file with a custom UTI as cleanly across iOS versions).
private struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
