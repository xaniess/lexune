import SwiftUI
import LFWDesignSystem

/// The app's single source of UI state, layered over `SharedStore` (the App Group
/// store the widget also reads). Every mutation writes through to the store and
/// reloads the widget so the two stay in lockstep.
@MainActor
final class AppModel: ObservableObject {
    let service: DailyWordService
    let store: SharedStore
    /// Difficulty is per-language because the ceiling is: English runs to band 6
    /// ("Arcane"), Japanese stops at 5 because its bands *are* JLPT N5…N1.
    private func difficulty(for language: Language) -> DifficultyModel {
        DifficultyModel(maxBand: language.maxBand)
    }
    private let engine: ReviewEngine
    /// On-device pronunciation. Held strongly here (the synthesizer must outlive its
    /// utterance) for the app's whole lifetime.
    private let speech = SpeechService()

    enum Tab: Hashable { case today, lexicon, practice, settings }

    @Published var theme: LFWThemeConfig
    @Published var selectedTab: Tab = .today
    @Published private(set) var enabledLanguages: [Language]
    @Published private(set) var bands: [Language: Int]
    @Published private(set) var onboardingComplete: Bool
    @Published private(set) var starredIDs: [Int]
    @Published private(set) var collectionState = CollectionState()
    /// Transient presentation state, intentionally independent of layout and persistence.
    @Published var filingWord: CollectedWord?

    func presentCollectionFiling(for word: CollectedWord) {
        bookmark(word)
        filingWord = word
    }
    /// Per-word in-app assessments (wordID → known). Published so the Today
    /// screen can reflect an answer the instant it's recorded — a mark that
    /// doesn't move the band (and so doesn't swap the day's word) still needs
    /// visible acknowledgement.
    @Published private(set) var difficultyMarks: [Int: Bool]
    /// Today's word per enabled language, in the user's language order.
    @Published private(set) var todaysWords: [Word]
    /// Number of starred words due to study now — drives the Practice tab's
    /// (secondary, opt-in) Study affordance.
    @Published private(set) var dueCount: Int = 0
    @Published private(set) var widgetPreferences: WidgetPreferences = .default
    @Published private(set) var widgetRotationHours: Int = 24
    /// A single-word view on Today, used for saved words and rotating-widget
    /// links that differ from the canonical daily word.
    @Published var focusedWordID: Int?
    /// The language fronted on the Today pager. Bound to the pager's selection and
    /// steered by widget taps so tapping a language's widget opens that language.
    @Published var todayLanguage: Language = .english
    /// The in-app "keep going" word per language: once you assess the day's word,
    /// Today advances to a fresh word from your band so a word you already know is
    /// never a dead end. In-app only — the widget keeps showing the canonical word
    /// of the day. Empty means Today is showing that canonical word.
    @Published private(set) var explorationWords: [Language: Word] = [:]
    /// Languages whose band has no more fresh words to explore this sitting.
    @Published private(set) var caughtUpLanguages: Set<Language> = []
    /// Words shown on Today this session per language (canonical + explored), so
    /// advancing never serves the same word twice in a sitting.
    private var seenThisSession: [Language: Set<Int>] = [:]
    @Published private(set) var discoveryBack: [Language: [Word]] = [:]
    @Published private(set) var discoveryForward: [Language: [Word]] = [:]
    /// The word currently being pronounced, or nil. Drives the speak button's
    /// active state; cleared when speech actually ends (not just when it starts).
    @Published private(set) var speakingWordID: Int?

    init(service: DailyWordService, store: SharedStore = .shared, engine: ReviewEngine = ReviewEngine()) {
        #if DEBUG
        Self.applyUITestLaunchOverrides(to: store)
        #endif
        self.service = service
        self.store = store
        self.engine = engine
        #if DEBUG
        if Set(ProcessInfo.processInfo.arguments).contains("-ScreenshotDemo") {
            ScreenshotDemoSeeder.seed(store: store, service: service)
        }
        #endif
        self.theme = store.theme
        let languages = store.enabledLanguages
        self.enabledLanguages = languages
        self.bands = Self.bandsSnapshot(store: store, languages: languages)
        self.onboardingComplete = store.onboardingComplete
        self.starredIDs = store.starredIDs
        self.collectionState = store.collectionState
        self.difficultyMarks = store.difficultyMarks
        self.todaysWords = service.todaysWords(store: store)
        self.widgetPreferences = store.widgetPreferences
        self.widgetRotationHours = store.widgetRotationHours
        recomputeDue()
        #if DEBUG
        applyLaunchTabSelection()
        #endif
    }

    var corpusIsEmpty: Bool {
        enabledLanguages.allSatisfy { service.library.corpus(for: $0).words.isEmpty }
    }

    func refreshFromStore() {
        theme = store.theme
        onboardingComplete = store.onboardingComplete
        starredIDs = store.starredIDs
        collectionState = store.collectionState
        difficultyMarks = store.difficultyMarks
        syncLanguageState()
        widgetPreferences = store.widgetPreferences
        widgetRotationHours = store.widgetRotationHours
        recomputeDue()
    }

    /// Re-snapshot the per-language published state (enabled set, bands, daily
    /// words) from the store — the one incantation every language mutation ends in.
    private func syncLanguageState() {
        enabledLanguages = store.enabledLanguages
        bands = Self.bandsSnapshot(store: store, languages: enabledLanguages)
        todaysWords = service.todaysWords(store: store)
    }

    private static func bandsSnapshot(store: SharedStore, languages: [Language]) -> [Language: Int] {
        Dictionary(uniqueKeysWithValues: languages.map { ($0, store.band(for: $0)) })
    }

    // MARK: Theme

    /// Apply a theme. `reloadWidget` is false for continuous input (the accent
    /// slider) so we don't hammer `reloadAllTimelines()` on every step — the
    /// caller reloads once when the interaction ends via `reloadWidget()`.
    func setTheme(_ config: LFWThemeConfig, reloadWidget: Bool = true) {
        theme = config
        store.theme = config
        if reloadWidget { WidgetReloader.reload() }
    }

    /// Force a widget refresh for the current theme (used when a debounced
    /// interaction, like the accent slider, finishes).
    func reloadWidget() {
        WidgetReloader.reload()
    }

    func setWidgetPreferences(_ preferences: WidgetPreferences) {
        widgetPreferences = preferences
        store.widgetPreferences = preferences
        WidgetReloader.reload()
    }

    func setWidgetRotationHours(_ hours: Int) {
        store.widgetRotationHours = hours
        widgetRotationHours = store.widgetRotationHours
        WidgetReloader.reload()
    }

    // MARK: Languages

    /// Update the set of languages being learned (Settings). The store
    /// normalizes to `Language.allCases` order and guards against an empty set.
    func setLanguages(_ languages: [Language]) {
        store.enabledLanguages = languages
        syncLanguageState()
        WidgetReloader.reload()
    }

    // MARK: Difficulty

    func band(for language: Language) -> Int {
        bands[language] ?? store.band(for: language)
    }

    func setBand(_ value: Int, for language: Language) {
        let clamped = min(max(value, 1), language.maxBand)
        bands[language] = clamped
        store.setBand(clamped, for: language)
        // Only this language's daily word can change — don't re-shuffle the rest.
        if let idx = todaysWords.firstIndex(where: { $0.language == language }),
           let word = service.todaysWord(store: store, language: language) {
            todaysWords[idx] = word
        } else {
            todaysWords = service.todaysWords(store: store)
        }
        WidgetReloader.reload()
    }

    // MARK: Onboarding

    /// The calibrated starting band a set of swipe answers implies — exposed so
    /// onboarding can turn each language's deck into a level as it completes.
    /// Takes the language because the ceiling differs (English 6, Japanese 5).
    func calibratedBand(from answers: [DifficultyModel.Answer], for language: Language) -> Int {
        difficulty(for: language).calibratedBand(from: answers)
    }

    /// The gentle-middle starting band, for self-assessment defaults and
    /// empty-corpus fallbacks (single source of truth: `DifficultyModel`).
    var defaultBand: Int { DifficultyModel().defaultBand }

    /// Finish onboarding with the chosen languages and each one's starting band
    /// (from the swipe calibration or the self-assessment picker).
    func completeOnboarding(languages: [Language], bands chosen: [Language: Int]) {
        store.enabledLanguages = languages
        for (language, band) in chosen {
            store.setBand(min(max(band, 1), language.maxBand), for: language)
        }
        store.onboardingComplete = true
        onboardingComplete = true
        syncLanguageState()
        WidgetReloader.reload()
    }

    /// The deck of words the swipe step calibrates on for one language.
    func calibrationDeck(for language: Language) -> [Word] {
        service.calibrationSample(language: language, salt: store.installSalt)
    }

    // MARK: Stars

    func isStarred(_ id: Int) -> Bool { starredIDs.contains(id) }

    func toggleStar(_ id: Int) {
        store.toggleStar(id)
        starredIDs = store.starredIDs
        collectionState = store.collectionState
        recomputeDue()
        WidgetReloader.reload()
    }

    var starredWords: [Word] { service.starredWords(store: store) }

    func unstar(_ ids: [Int]) {
        for id in ids where store.isStarred(id) { store.toggleStar(id) }
        store.removeReviewStates(ids)
        starredIDs = store.starredIDs
        collectionState = store.collectionState
        recomputeDue()
        WidgetReloader.reload()
    }

    // MARK: Personal collections

    var allBookmarks: [CollectedWord] {
        let seed = starredWords.map { CollectedWord(id: $0.id, headword: $0.word) }
        let ids = Set(seed.map(\.id))
        return seed + collectionState.dictionaryBookmarks.filter { !ids.contains($0.id) }
    }

    func isFavorite(_ id: Int) -> Bool {
        collectionState.favorites.contains { $0.id == id }
    }

    func isBookmarked(_ id: Int) -> Bool {
        isStarred(id) || collectionState.dictionaryBookmarks.contains { $0.id == id }
    }

    private func updateCollections(_ change: (inout CollectionState) -> Void) {
        var state = store.collectionState
        change(&state)
        store.collectionState = state
        collectionState = state
    }

    func toggleFavorite(_ word: CollectedWord) {
        updateCollections { $0.toggleFavorite(word) }
    }

    func bookmark(_ word: CollectedWord) {
        if service.word(id: word.id) != nil {
            if !store.isStarred(word.id) { toggleStar(word.id) }
        } else {
            updateCollections { $0.saveDictionaryWord(word) }
        }
    }

    func removeBookmark(_ id: Int) {
        if store.isStarred(id) { unstar([id]) }
        updateCollections { $0.removeBookmark(id) }
    }

    func createCollection(_ name: String) -> UUID? {
        var created: UUID?
        updateCollections { created = $0.create(name) }
        return created
    }

    func deleteCollection(_ id: UUID) {
        updateCollections { $0.collections.removeAll { $0.id == id } }
    }

    func setCollection(_ id: UUID, word: CollectedWord, included: Bool) {
        guard store.collectionState.collections.contains(where: { $0.id == id }) else { return }
        if included { bookmark(word) }
        updateCollections { $0.setMembership(wordID: word.id, collectionID: id, included: included) }
    }

    // MARK: Pronunciation (on-device TTS)

    /// Speak a word aloud, or stop if it's already the one speaking (tap-to-toggle).
    /// `speakingWordID` is set optimistically and cleared by the completion when
    /// audio truly ends, so the button reflects real playback.
    func speak(_ word: Word) {
        if speakingWordID == word.id {
            speech.stop()
            return
        }
        speakingWordID = word.id
        speech.speak(SpeechPlan.make(for: word)) { [weak self] in
            // Only clear if this word is still the one showing as speaking; a newer
            // tap may already have taken over.
            if self?.speakingWordID == word.id { self?.speakingWordID = nil }
        }
    }

    func stopSpeaking() {
        speech.stop()
    }

    // MARK: Review (in-app study — the lightweight Anki behind the widget)

    /// Words ready to study now: starred words whose schedule is due, or that have
    /// never been reviewed. Due-soonest first; never-reviewed words sort last, so a
    /// session clears pending reviews before introducing brand-new cards.
    func dueWords(now: Date = Date()) -> [Word] {
        let states = store.reviewStates
        return service.starredWords(store: store)
            .filter { engine.isDue(states[$0.id], now: now) }
            .sorted { lhs, rhs in
                switch (states[lhs.id]?.due, states[rhs.id]?.due) {
                case let (l?, r?): return l < r
                case (_?, nil):    return true     // scheduled words before brand-new
                case (nil, _?):    return false
                case (nil, nil):   return false
                }
            }
    }

    /// The base next-review interval (in whole days) each grade would schedule for a
    /// word, from its current saved state — so the study session can show "Good · 3d"
    /// under the buttons before the user commits. Fuzz-free, so it's the stable base
    /// the grade lands on (`grade()` then jitters the final due date a few percent).
    func reviewPreview(_ word: Word, now: Date = Date()) -> [ReviewGrade: Int] {
        engine.preview(store.reviewStates[word.id], now: now)
    }

    /// Record a recall grade for a word and persist its new FSRS schedule.
    func grade(_ word: Word, _ grade: ReviewGrade, now: Date = Date()) {
        var states = store.reviewStates
        states[word.id] = engine.grade(states[word.id], grade, now: now)
        store.reviewStates = states
        recomputeDue(now: now)
    }

    /// Refresh the published due count that drives the Practice tab's Study affordance.
    func recomputeDue(now: Date = Date()) {
        dueCount = dueWords(now: now).count
    }

    // MARK: In-app word marking (nudges the band)

    func mark(_ word: Word, known: Bool) {
        // "New to me" is also a save: a word you didn't know goes straight onto
        // the Practice list so it isn't lost when Today advances. Runs before the
        // idempotency guard so re-answering a word you've since unstarred saves
        // it again. "I know this" never unstars — a deliberate star stays.
        if !known, !store.isStarred(word.id) {
            store.toggleStar(word.id)
            starredIDs = store.starredIDs
            recomputeDue()
            WidgetReloader.reload()   // the widget's star must flip even if the band guard below returns early
        }
        var marks = store.difficultyMarks
        // Idempotent: only the *first* (or a changed) mark for a word nudges the
        // band. Tapping the same answer repeatedly must not ratchet difficulty.
        guard marks[word.id] != known else { return }
        marks[word.id] = known
        store.difficultyMarks = marks
        difficultyMarks = marks
        let language = word.language
        setBand(difficulty(for: language).adjusted(band: band(for: language),
                                                   markedKnown: known,
                                                   wordBand: word.band),
                for: language)
    }

    /// The in-app assessment recorded for a word: `true` = known, `false` = still
    /// learning, `nil` = not yet marked. Drives the Today screen's answered state
    /// so a tap is acknowledged even when it doesn't move the band (and so the
    /// day's word doesn't visibly change).
    func markState(for id: Int) -> Bool? { difficultyMarks[id] }

    // MARK: Today's "keep going" flow (in-app; widget shows the canonical word)

    /// The word Today should show for a language: the in-app exploration word once
    /// the user has advanced, otherwise the canonical word of the day.
    func displayWord(for language: Language) -> Word? {
        explorationWords[language] ?? todaysWords.first { $0.language == language }
    }

    /// The words Today shows across enabled languages, in order — the exploration
    /// word where the user has advanced, the canonical daily word otherwise. When
    /// nobody has advanced, this equals `todaysWords`.
    var displayWords: [Word] {
        enabledLanguages.compactMap { displayWord(for: $0) }
    }

    /// True once the user has advanced past this language's canonical daily word.
    func isExploring(_ language: Language) -> Bool { explorationWords[language] != nil }

    /// True when this language's band has no more fresh words to serve right now.
    func isCaughtUp(_ language: Language) -> Bool { caughtUpLanguages.contains(language) }

    /// Record an assessment for the word currently shown on Today and advance to a
    /// fresh word from the band. The band nudge + widget refresh happen in `mark`;
    /// the advance is in-app only, so the widget keeps showing the canonical word.
    func assess(_ word: Word, known: Bool) {
        mark(word, known: known)
        discoveryForward[word.language] = []
        advanceExploration(from: word)
    }

    /// Browsing does not mutate saved words, difficulty or review history.
    func nextDiscovery(from word: Word) {
        guard focusedWordID == nil else { return }
        let language = word.language
        stopSpeaking()
        if let next = discoveryForward[language]?.popLast() {
            discoveryBack[language, default: []].append(word)
            explorationWords[language] = next
            caughtUpLanguages.remove(language)
        } else {
            advanceExploration(from: word)
        }
    }

    func previousDiscovery(from word: Word) {
        guard focusedWordID == nil,
              let previous = discoveryBack[word.language]?.popLast() else { return }
        stopSpeaking()
        discoveryForward[word.language, default: []].append(word)
        explorationWords[word.language] = previous
        caughtUpLanguages.remove(word.language)
    }

    func canGoBack(_ language: Language) -> Bool {
        !(discoveryBack[language] ?? []).isEmpty
    }

    func canGoForward(_ language: Language) -> Bool {
        !(discoveryForward[language] ?? []).isEmpty || !isCaughtUp(language)
    }

    /// Start a new pass, still excluding words marked known.
    func restartDiscovery(from word: Word) {
        guard focusedWordID == nil else { return }
        let language = word.language
        seenThisSession[language] = []
        discoveryBack[language] = []
        discoveryForward[language] = []
        advanceExploration(from: word)
    }

    /// Return a language's Today view to its canonical word of the day.
    func backToToday(_ language: Language) {
        explorationWords[language] = nil
        discoveryBack[language] = []
        discoveryForward[language] = []
        caughtUpLanguages.remove(language)
        // Keep `seenThisSession` so resuming the sweep doesn't re-serve words
        // already seen this sitting.
    }

    /// Pick the next fresh word for a language, skipping everything shown this
    /// session and every word the user has ever marked "known" (so we surface
    /// words worth learning). Flags the language caught-up when the pool is dry.
    private func advanceExploration(from word: Word) {
        let language = word.language
        var seen = seenThisSession[language] ?? []
        if let daily = todaysWords.first(where: { $0.language == language }) {
            seen.insert(daily.id)   // never advance straight back to today's word
        }
        seen.insert(word.id)
        seenThisSession[language] = seen

        let skip = seen.union(knownMarkedIDs())
        if let next = service.explorationWord(store: store, language: language, seen: skip) {
            discoveryBack[language, default: []].append(word)
            explorationWords[language] = next
            caughtUpLanguages.remove(language)
        } else {
            caughtUpLanguages.insert(language)   // stay on the current word
        }
    }

    private func knownMarkedIDs() -> Set<Int> {
        Set(difficultyMarks.compactMap { $0.value ? $0.key : nil })
    }

    // MARK: Deep links

    /// Open a saved word (from Practice) as a single-word takeover on Today. Sets
    /// the tab explicitly (not just the focused id) so reselecting the *same* word
    /// still navigates — a value-only `onChange` would miss an unchanged id.
    func openWord(_ id: Int) {
        focusedWordID = id
        selectedTab = .today
    }

    /// A widget tap. Rather than the forked single-word takeover, open the main
    /// app on Today and front the tapped word's language on the normal pager,
    /// showing that language's canonical daily word (what the widget shows). Falls
    /// back to a focused view only if the word's language is no longer enabled, so
    /// the tap is never silently dropped.
    func openDailyWord(id: Int) {
        selectedTab = .today
        guard let language = service.word(id: id)?.language else { return }
        if enabledLanguages.contains(language) {
            focusedWordID = nil
            backToToday(language)     // show today's word, not an in-app exploration
            todayLanguage = language
        } else {
            focusedWordID = id
        }
    }

    func handle(url: URL) {
        guard url.host == "word", let id = Int(url.lastPathComponent) else { return }
        // The old scheme retains its legacy daily-pager behavior. New widget
        // links always resolve the exact displayed word, including stale entries.
        if url.scheme == "lexune" {
            guard service.word(id: id) != nil else { return }
            if todaysWords.contains(where: { $0.id == id }) {
                openDailyWord(id: id)
            } else {
                openWord(id)
            }
        } else if url.scheme == "wordoftheday" {
            openDailyWord(id: id)
        }
    }

    #if DEBUG
    /// UI-test launch flags. `-UITestResetOnboarding` clears persisted state so
    /// each test run starts from the onboarding gate; `-UITestSkipOnboarding`
    /// jumps straight to the tab shell (after reset).
    private static func applyUITestLaunchOverrides(to store: SharedStore) {
        let args = Set(ProcessInfo.processInfo.arguments)
        guard args.contains("-UITestResetOnboarding") || args.contains("-UITestSkipOnboarding") else { return }
        let suite = AppGroup.identifier
        UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)
        UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
        if args.contains("-UITestSkipOnboarding") {
            store.onboardingComplete = true
            store.setBand(2, for: .english)
            if args.contains("-UITestBilingual") {
                store.enabledLanguages = [.english, .japanese]
            }
            if args.contains("-UITestCrimson") {
                store.theme = .init(typeface: .newsreader, palette: .lexuneCrimson)
            }
        }
    }

    private func applyLaunchTabSelection() {
        let args = Set(ProcessInfo.processInfo.arguments)
        if args.contains("-OpenTabSettings") { selectedTab = .settings }
        else if args.contains("-OpenTabPractice") { selectedTab = .practice }
    }
    #endif
}
