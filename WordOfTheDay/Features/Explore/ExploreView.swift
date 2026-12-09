import SwiftUI

struct ExploreView: View {
    @AppStorage("lexune.explore.uniqueness") private var uniqueness = 60.0
    @AppStorage("lexune.explore.volumes") private var savedJSON = "[]"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var search = ""
    @State private var selectedID = ExploreVolume.builtIn[0].id
    @State private var wordLookup = false

    private let crimson = Color(red: 138/255.0, green: 0, blue: 1/255.0)
    private var saved: [ExploreVolume] {
        (try? JSONDecoder().decode([ExploreVolume].self, from: Data(savedJSON.utf8))) ?? []
    }
    private var volumes: [ExploreVolume] { ExploreVolume.builtIn + saved }
    private var selected: ExploreVolume? { volumes.first { $0.id == selectedID } }
    private var input: String { search.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("explore.").font(.system(.largeTitle, design: .serif))
                        .accessibilityAddTraits(.isHeader)
                    Text("A library of language waiting to be discovered.")
                        .foregroundStyle(.secondary)
                    if input.isEmpty {
                        Text("The library").font(.system(.title2, design: .serif))
                        shelf
                        if let selected {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(selected.title).font(.system(.title, design: .serif))
                                Text(selected.subtitle).foregroundStyle(.secondary)
                                NavigationLink(value: ExploreRequest(title: selected.title, query: selected.query, wordLookup: false)) {
                                    Label("Open volume", systemImage: "book")
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                }.buttonStyle(.borderedProminent)
                            }
                        }
                        DisclosureGroup("All volumes") { categoryList(volumes) }
                    } else {
                        Picker("Search type", selection: $wordLookup) {
                            Text("Meaning").tag(false)
                            Text("Word").tag(true)
                        }.pickerStyle(.segmented)
                        let matching = volumes.filter { $0.matches(input) }
                        if !matching.isEmpty {
                            Text("Matching volumes").font(.headline)
                            categoryList(matching)
                        }
                        NavigationLink(value: ExploreRequest(title: input, query: input, wordLookup: wordLookup)) {
                            Label(wordLookup ? "Look up word" : "Explore this meaning", systemImage: "magnifyingglass")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }.buttonStyle(.borderedProminent)
                        if !wordLookup {
                            Button("Save as a personal volume", systemImage: "bookmark") { saveVolume() }
                                .disabled(saved.count >= 100 || saved.contains { $0.query.caseInsensitiveCompare(input) == .orderedSame })
                        }
                    }
                    UniquenessControl(value: $uniqueness)
                    if !saved.isEmpty {
                        Text("Your volumes").font(.system(.title2, design: .serif))
                        ForEach(saved) { volume in
                            HStack {
                                volumeLink(volume)
                                Button(role: .destructive) {
                                    persist(saved.filter { $0.id != volume.id })
                                    if selectedID == volume.id { selectedID = ExploreVolume.builtIn[0].id }
                                } label: { Image(systemName: "trash") }
                                .accessibilityLabel("Remove volume \(volume.title)")
                            }
                        }
                    }
                }.padding(24)
            }
            .searchable(text: $search, prompt: "A word, a feeling, a thought...")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: ExploreRequest.self) { request in
                ExploreResultsView(request: request, defaultUniqueness: uniqueness)
            }
            .navigationDestination(for: LexiconDatabase.Entry.self) { entry in
                LexiconDetailView(entry: entry)
            }
        }
        .tint(crimson)
    }

    private var shelf: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .bottom, spacing: 5) {
                    ForEach(volumes) { volume in
                        let active = volume.id == selectedID
                        Button {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.32)) {
                                selectedID = volume.id
                                proxy.scrollTo(volume.id, anchor: .center)
                            }
                        } label: {
                            ZStack {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(active ? Color(red: 0.98, green: 0.96, blue: 0.93) : crimson)
                                RoundedRectangle(cornerRadius: 3)
                                    .strokeBorder(active ? crimson.opacity(0.55) : Color.white.opacity(0.25), lineWidth: 1)
                                    .padding(5)
                                if active {
                                    VStack(spacing: 12) {
                                        Text("lexūne").font(.caption2)
                                        Text(volume.title).font(.system(.title3, design: .serif))
                                            .multilineTextAlignment(.center).lineLimit(4)
                                        Image(systemName: "book.closed").font(.title2)
                                    }.padding(13).foregroundStyle(crimson)
                                } else {
                                    Text(volume.title).font(.system(size: 12, design: .serif))
                                        .lineLimit(1).fixedSize().rotationEffect(.degrees(-90))
                                        .foregroundStyle(.white)
                                }
                            }
                            .frame(width: active ? 145 : 44, height: 205)
                            .overlay(alignment: .leading) {
                                Rectangle().fill(Color.black.opacity(0.10)).frame(width: 4)
                            }
                            .rotation3DEffect(.degrees(active || reduceMotion ? 0 : -8),
                                              axis: (x: 0, y: 1, z: 0), perspective: 0.45)
                        }
                        .buttonStyle(.plain)
                        .id(volume.id)
                        .accessibilityLabel(volume.title + ", " + volume.subtitle)
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                }.padding(.vertical, 8)
            }
        }
    }

    private func categoryList(_ items: [ExploreVolume]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(items) { volume in volumeLink(volume) }
        }
    }

    private func volumeLink(_ volume: ExploreVolume) -> some View {
        NavigationLink(value: ExploreRequest(title: volume.title, query: volume.query, wordLookup: false)) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(volume.title).font(.system(.headline, design: .serif))
                    Text(volume.subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption)
            }.frame(minHeight: 44)
        }
    }

    private func persist(_ items: [ExploreVolume]) {
        if let data = try? JSONEncoder().encode(items),
           let text = String(data: data, encoding: .utf8) { savedJSON = text }
    }

    private func saveVolume() {
        guard saved.count < 100, let volume = ExploreVolume.custom(input),
              !saved.contains(where: { $0.query.caseInsensitiveCompare(volume.query) == .orderedSame }) else { return }
        persist(saved + [volume])
        selectedID = volume.id
        search = ""
    }
}

struct ExploreRequest: Hashable {
    let title: String
    let query: String
    let wordLookup: Bool
}

private struct UniquenessControl: View {
    @Binding var value: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Uniqueness").font(.headline)
                Spacer()
                Button("Reset") { value = 60 }
            }
            Slider(value: $value, in: 0...100, step: 5)
                .accessibilityLabel("Uniqueness")
                .accessibilityValue(value < 35 ? "Everyday" : value > 75 ? "Obscure" : "Balanced")
            HStack {
                Text("Everyday")
                Spacer()
                Text("Balanced")
                Spacer()
                Text("Obscure")
            }.font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct ExploreResultsView: View {
    @EnvironmentObject private var model: AppModel
    let request: ExploreRequest
    @State private var uniqueness: Double
    @State private var appliedUniqueness: Double
    @State private var matches: [ExploreRanking.Match] = []
    @State private var entries: [LexiconDatabase.Entry] = []
    @State private var error: String?
    @State private var loading = true
    @State private var pageMode = false
    @State private var page = 0

    init(request: ExploreRequest, defaultUniqueness: Double) {
        self.request = request
        _uniqueness = State(initialValue: defaultUniqueness)
        _appliedUniqueness = State(initialValue: defaultUniqueness)
    }

    var body: some View {
        VStack(spacing: 8) {
            if !request.wordLookup {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Definition matches · lexical preview").font(.caption).foregroundStyle(.secondary)
                    UniquenessControl(value: $uniqueness)
                    Button("Apply preference") { appliedUniqueness = uniqueness }
                        .disabled(appliedUniqueness == uniqueness)
                    Toggle("Reading view", isOn: $pageMode)
                }.padding(.horizontal, 24)
            }
            if loading {
                Spacer()
                ProgressView("Exploring words")
                Spacer()
            } else if let error {
                ContentUnavailableView("Dictionary unavailable", systemImage: "book.closed",
                                       description: Text(error))
            } else if request.wordLookup {
                List(entries) { entry in
                    NavigationLink(value: entry) {
                        Text(entry.headword).font(.system(.title2, design: .serif))
                    }
                }
                .overlay { if entries.isEmpty { ContentUnavailableView("No matching words", systemImage: "magnifyingglass") } }
            } else if matches.isEmpty {
                ContentUnavailableView("No matching definitions", systemImage: "magnifyingglass",
                                       description: Text("Try a shorter phrase or different keywords."))
            } else if pageMode {
                TabView(selection: $page) {
                    ForEach(Array(matches.enumerated()), id: \.element.id) { index, match in
                        ScrollView {
                            VStack(alignment: .leading, spacing: 18) {
                                Text(match.headword).font(.system(.largeTitle, design: .serif))
                                Text(match.definition).font(.system(.title2, design: .serif))
                                Text(match.source).font(.caption).foregroundStyle(.secondary)
                                NavigationLink("All meanings", value: entry(match))
                            }.frame(maxWidth: .infinity, alignment: .leading).padding(28)
                        }.tag(index)
                    }
                }.tabViewStyle(.page(indexDisplayMode: .never))
                HStack {
                    Button("Previous") { page -= 1 }.disabled(page == 0)
                    Spacer()
                    Text("\(page + 1) / \(matches.count)").font(.caption)
                    Spacer()
                    Button("Next") { page += 1 }.disabled(page >= matches.count - 1)
                }.padding()
            } else {
                List(matches) { match in
                    NavigationLink(value: entry(match)) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(match.headword).font(.system(.title2, design: .serif))
                            Text(match.definition).font(.subheadline)
                            Text(match.source).font(.caption2).foregroundStyle(.secondary)
                        }.padding(.vertical, 5)
                    }
                }
            }
        }
        .navigationTitle(request.title)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: appliedUniqueness) { await load() }
    }

    private func entry(_ match: ExploreRanking.Match) -> LexiconDatabase.Entry {
        .init(id: match.entryID, headword: match.headword, curated: match.curated)
    }

    @MainActor private func load() async {
        loading = true
        error = nil
        page = 0
        let query = request.query
        let direct = request.wordLookup
        let preference = appliedUniqueness
        let known = Set(model.difficultyMarks.compactMap { $0.value ? Int64($0.key) : nil })
        do {
            if direct {
                let result = try await Task.detached(priority: .userInitiated) {
                    try LexiconDatabase.bundled().search(query)
                }.value
                guard !Task.isCancelled else { return }
                entries = result
            } else {
                let result = try await Task.detached(priority: .userInitiated) {
                    try LexiconDatabase.bundled().explore(query, uniqueness: preference, known: known)
                }.value
                guard !Task.isCancelled else { return }
                matches = result
            }
        } catch {
            guard !Task.isCancelled else { return }
            self.error = error.localizedDescription
        }
        loading = false
    }
}
