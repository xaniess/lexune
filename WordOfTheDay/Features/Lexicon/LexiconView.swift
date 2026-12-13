import SwiftUI
import LFWDesignSystem

/// The first independent lexūne dictionary surface. Unreviewed entries are
/// searchable but cannot be added to the learning feed or FSRS yet.
struct LexiconView: View {
    @EnvironmentObject private var model: AppModel
    @State private var search = ""
    @State private var results: [LexiconDatabase.Entry] = []
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                if let error {
                    Text(error).foregroundStyle(.secondary)
                } else if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Find the right word.")
                            .font(.system(.largeTitle, design: .serif))
                        Text("Explore definitions and related meanings in your offline English dictionary.")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 18)
                    .listRowBackground(Color.clear)
                } else if results.isEmpty {
                    Text("No matching words.").foregroundStyle(.secondary)
                }
                ForEach(results) { entry in
                    NavigationLink(value: entry) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(entry.headword).font(.system(.title2, design: .serif))
                            Text(entry.curated ? "Discovery & dictionary" : "Dictionary")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 5)
                    }
                }
            }
            .navigationTitle("Lexicon")
            .searchable(text: $search, prompt: "Find a word")
            .onChange(of: search) { _, _ in refresh() }
            .onAppear { refresh() }
            .navigationDestination(for: LexiconDatabase.Entry.self) { entry in
                LexiconDetailView(entry: entry)
            }
        }
    }

    private func refresh() {
        do {
            results = try LexiconDatabase.bundled().search(search)
            error = nil
        } catch {
            results = []
            self.error = error.localizedDescription
        }
    }
}

struct LexiconDetailView: View {
    @EnvironmentObject private var model: AppModel
    let entry: LexiconDatabase.Entry
    @State private var senses: [LexiconDatabase.Sense] = []
    @State private var error: String?

    private func pos(_ value: String) -> String {
        ["n": "noun", "v": "verb", "adj": "adjective", "adv": "adverb"][value] ?? value
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text(entry.headword)
                    .font(LFWTypography.font(.heroWord, typeface: model.theme.typeface, size: 46))
                    .minimumScaleFactor(0.55)
                    .accessibilityAddTraits(.isHeader)
                if let word = model.service.word(id: Int(entry.id)), entry.curated {
                    HStack {
                        Button { model.speak(word) } label: {
                            Label("Pronounce", systemImage: "speaker.wave.2")
                        }
                        Spacer()
                        Button { model.toggleStar(word.id) } label: {
                            Label(model.isStarred(word.id) ? "Saved" : "Save",
                                  systemImage: model.isStarred(word.id) ? "star.fill" : "star")
                        }
                    }
                }
                if let error {
                    Text(error).foregroundStyle(.secondary)
                }
                ForEach(senses) { sense in
                    VStack(alignment: .leading, spacing: 9) {
                        Text(pos(sense.partOfSpeech)).font(.subheadline).italic()
                            .foregroundStyle(.secondary)
                        Text(sense.definition).font(LFWTypography.font(.definition, typeface: model.theme.typeface, size: 22))
                        if !sense.related.isEmpty {
                            Text("Related meanings").font(.caption).foregroundStyle(.secondary)
                            ForEach(sense.related) { related in
                                NavigationLink(value: related) {
                                    Label(related.headword, systemImage: "arrow.turn.down.right")
                                }
                            }
                        }
                        Text(sense.source).font(.caption2).foregroundStyle(.secondary)
                    }
                    Divider()
                }
                if !entry.curated {
                    Text("Dictionary entry. Discovery difficulty has not been assigned.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Text("Sources: the original seed corpus and Open English WordNet 2025 (CC BY 4.0). Frequency selection uses wordfreq 3.1.1. See the project notices.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .navigationBarTitleDisplayMode(.inline)
        .task(id: entry.id) {
            do {
                senses = try LexiconDatabase.bundled().senses(for: entry)
                error = nil
            } catch {
                senses = []
                self.error = error.localizedDescription
            }
        }
    }
}
