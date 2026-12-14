import SwiftUI
import LFWDesignSystem

struct ExploreView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage("lexune.explore.uniqueness") private var uniqueness = 60.0
    @AppStorage("lexune.explore.volumes") private var savedJSON = "[]"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var search = ""
    @State private var selectedID = ExploreVolume.builtIn[0].id
    @State private var wordLookup = false
    @State private var preferencesOpen = false

    private var crimson: Color { model.theme.colors.accent }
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
                    Text("explore").font(LFWTypography.font(.heroWord, typeface: model.theme.typeface, size: 42, weight: 400))
                        .accessibilityAddTraits(.isHeader)
                    Text("A library of language waiting to be discovered.")
                        .foregroundStyle(.secondary)
                    if input.isEmpty {
                        Text("The library").font(LFWTypography.font(.uiTitle, typeface: model.theme.typeface, size: 24))
                        shelf
                        if let selected {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(selected.title).font(LFWTypography.font(.uiTitle, typeface: model.theme.typeface, size: 28))
                                Text(selected.subtitle).foregroundStyle(.secondary)
                                NavigationLink(value: ExploreRequest(title: selected.title, query: selected.query, wordLookup: false, startsReading: true)) {
                                    Label("Open volume", systemImage: "book")
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                }.modifier(LexuneGlassButton(prominent: true))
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
                        }.modifier(LexuneGlassButton(prominent: true))
                        if !wordLookup {
                            Button("Save as a personal volume", systemImage: "bookmark") { saveVolume() }
                                .disabled(saved.count >= 100 || saved.contains { $0.query.caseInsensitiveCompare(input) == .orderedSame })
                        }
                    }
                    Button { preferencesOpen = true } label: {
                        Label("Uniqueness · \(Int(uniqueness))", systemImage: "slider.horizontal.3")
                            .frame(minHeight: 44)
                    }
                    .modifier(LexuneGlassButton())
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
            .background(model.theme.colors.backgroundTop)
            .sheet(isPresented: $preferencesOpen) {
                NavigationStack {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Choose how far beyond familiar language to explore.")
                            .foregroundStyle(.secondary)
                        UniquenessControl(value: $uniqueness)
                        Spacer(minLength: 0)
                    }.padding(24)
                    .navigationTitle("Uniqueness")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { preferencesOpen = false } } }
                }.presentationDetents([.medium, .large])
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
                            ExploreBookFace(volume: volume, active: active,
                                            reduceMotion: reduceMotion)
                        }
                        .buttonStyle(.plain)
                        .id(volume.id)
                        .accessibilityLabel(volume.title + ", " + volume.subtitle)
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                }.padding(.vertical, 8)
                    .padding(.horizontal, 4)
            }
        }
    }

    private func categoryList(_ items: [ExploreVolume]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(items) { volume in volumeLink(volume) }
        }
    }

    private func volumeLink(_ volume: ExploreVolume) -> some View {
        NavigationLink(value: ExploreRequest(title: volume.title, query: volume.query, wordLookup: false, startsReading: true)) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(volume.title).font(LFWTypography.font(.uiTitle, typeface: model.theme.typeface, size: 20))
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
    var startsReading = false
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
    @State private var pageMode: Bool
    @State private var filtersOpen = false
    @State private var page = 0

    init(request: ExploreRequest, defaultUniqueness: Double) {
        self.request = request
        _uniqueness = State(initialValue: defaultUniqueness)
        _appliedUniqueness = State(initialValue: defaultUniqueness)
        _pageMode = State(initialValue: request.startsReading && !request.wordLookup)
    }

    var body: some View {
        VStack(spacing: 8) {
            if !request.wordLookup {
                HStack(spacing: 8) {
                    Text("Definition matches · lexical preview")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 2)
                    HStack(spacing: 0) {
                        Button {
                            pageMode.toggle()
                        } label: {
                            Image(systemName: pageMode ? "list.bullet" : "book")
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(pageMode ? "List view" : "Reading view")
                        Button {
                            uniqueness = appliedUniqueness
                            filtersOpen = true
                        } label: {
                            Image(systemName: "slider.horizontal.3")
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Search preferences")
                    }
                    .modifier(LexuneActionCluster())
                }
                .padding(.horizontal, 20)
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
                                HStack {
                                    Text(request.title.uppercased())
                                        .font(.caption2.weight(.medium))
                                        .tracking(1.2)
                                        .foregroundStyle(model.theme.colors.secondaryText)
                                        .lineLimit(2)
                                    Spacer()
                                    CollectionActions(word: .init(id: Int(match.entryID), headword: match.headword))
                                }
                                Divider()
                                Text(match.headword)
                                    .font(LFWTypography.font(.heroWord, typeface: model.theme.typeface, size: 46, weight: 400))
                                    .foregroundStyle(model.theme.colors.primaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("reading-headword")
                                Text(partOfSpeech(match.partOfSpeech))
                                    .font(.system(.subheadline, design: .serif).italic())
                                    .foregroundStyle(model.theme.colors.accent)
                                Text(match.definition)
                                    .font(LFWTypography.font(.definition, typeface: model.theme.typeface, size: 24))
                                    .foregroundStyle(model.theme.colors.primaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                                Divider()
                                Text(match.source).font(.caption).foregroundStyle(.secondary)
                                NavigationLink("All meanings", value: entry(match))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(24)
                            .background(alignment: .leading) {
                                Rectangle()
                                    .fill(LinearGradient(colors: [.black.opacity(0.065), .clear],
                                                         startPoint: .leading, endPoint: .trailing))
                                    .frame(width: 14)
                                    .accessibilityHidden(true)
                            }
                        }.tag(index)
                    }
                }.tabViewStyle(.page(indexDisplayMode: .never))
                HStack {
                    Button { page -= 1 } label: { Label("Previous", systemImage: "chevron.left").frame(minHeight: 44) }
                        .disabled(page == 0)
                    Spacer()
                    Text("\(page + 1) / \(matches.count)").font(.caption)
                    Spacer()
                    Button { page += 1 } label: { Label("Next", systemImage: "chevron.right").frame(minHeight: 44) }
                        .disabled(page >= matches.count - 1)
                }.padding(.horizontal, 20)
            } else {
                List(matches) { match in
                    NavigationLink(value: entry(match)) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(match.headword).font(LFWTypography.font(.uiTitle, typeface: model.theme.typeface, size: 24, weight: 400))
                            Text(match.definition).font(.subheadline)
                            Text(match.source).font(.caption2).foregroundStyle(.secondary)
                        }.padding(.vertical, 5)
                    }
                }
            }
        }
        .navigationTitle(request.title)
        .navigationBarTitleDisplayMode(.inline)
        .background(model.theme.colors.backgroundTop)
        .sheet(isPresented: $filtersOpen) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 20) {
                    UniquenessControl(value: $uniqueness)
                    Text("Only changes the ranking of matching definitions for this search.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .padding(24)
                .navigationTitle("Search preferences")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { filtersOpen = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Apply") {
                            appliedUniqueness = uniqueness
                            filtersOpen = false
                        }
                    }
                }
            }.presentationDetents([.medium, .large])
        }
        .task(id: appliedUniqueness) { await load() }
    }

    private func partOfSpeech(_ value: String) -> String {
        ["n": "noun", "v": "verb", "adj": "adjective", "adv": "adverb"][value] ?? value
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
