import Foundation
import LFWDesignSystem

/// All mutable user state, persisted in the App Group so the app and widget read
/// one source of truth. It's tiny — a few arrays and a theme blob — so plain
/// `UserDefaults` beats a database here. Injectable for tests.
///
/// Nothing here ever leaves the device. No identifiers, no analytics, no network.
final class SharedStore {
    private let defaults: UserDefaults
    private let keyPrefix: String

    init(defaults: UserDefaults, keyPrefix: String = "") {
        self.defaults = defaults
        self.keyPrefix = keyPrefix
    }

    private func key(_ name: String) -> String { keyPrefix + name }

    /// Use a stable namespace only in personal groups; do not change the
    /// production store's existing keys. This avoids incidental collisions with
    /// unrelated apps that happen to use the same pre-provisioned group.
    static let personalKeyPrefix = "studio.lutera.lexune."
    static let shared: SharedStore = {
        let personal = AppGroup.isPersonalGroup && AppGroup.isAvailable
        let store = SharedStore(defaults: AppGroup.defaults,
                                keyPrefix: personal ? personalKeyPrefix : "")
        if personal, Bundle.main.bundleURL.pathExtension == "app",
           let old = UserDefaults(suiteName: AppGroup.defaultIdentifier) {
            store.migrateLegacyDefaults(from: old)
        }
        return store
    }()

    private enum Key {
        static let starred = "starredIDs"
        static let collections = "lexune.collections.v1"
        static let band = "difficultyBand"
        static let languages = "enabledLanguages"
        static let onboarding = "onboardingComplete"
        static let salt = "installSalt"
        static let installDate = "installDate"
        static let theme = "themeConfig"
        static let marks = "difficultyMarks"
        static let reviewStates = "reviewStates"
        static let widgetPreferences = "widgetPreferences"
        static let widgetRotationHours = "lexune.widgetRotationHours"
    }

    /// Copy only known Lexūne keys, once, from the previous app's suite. Never
    /// inspect or copy unrelated group keys and never overwrite target values.
    func migrateLegacyDefaults(from source: UserDefaults) {
        let marker = key("migrationFromDefaultGroup.v1")
        guard !keyPrefix.isEmpty, !defaults.bool(forKey: marker) else { return }
        let fields = [Key.starred, Key.collections, Key.band, Key.languages, Key.onboarding,
                      Key.salt, Key.installDate, Key.theme, Key.marks, Key.reviewStates,
                      Key.widgetPreferences, Key.widgetRotationHours] +
            Language.allCases.filter { $0 != .english }.map { "\(Key.band).\($0.rawValue)" }
        for field in fields {
            if defaults.object(forKey: key(field)) == nil, let value = source.object(forKey: field) {
                defaults.set(value, forKey: key(field))
            }
        }
        defaults.set(true, forKey: marker)
    }

    var collectionState: CollectionState {
        get {
            guard let data = defaults.data(forKey: key(Key.collections)) else { return CollectionState() }
            return (try? JSONDecoder().decode(CollectionState.self, from: data)) ?? CollectionState()
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: key(Key.collections))
            }
        }
    }

    // MARK: Stars (legacy bookmark storage and review deck)

    var starredIDs: [Int] {
        get { (defaults.array(forKey: key(Key.starred)) as? [Int]) ?? [] }
        set { defaults.set(newValue, forKey: key(Key.starred)) }
    }

    func isStarred(_ id: Int) -> Bool { starredIDs.contains(id) }

    /// Toggle a star. Returns the new state. Newest stars sort first.
    /// When unstarring, drops any saved review schedule for that word.
    @discardableResult
    func toggleStar(_ id: Int) -> Bool {
        var ids = starredIDs
        if let idx = ids.firstIndex(of: id) {
            ids.remove(at: idx)
            starredIDs = ids
            removeReviewStates([id])
            var library = collectionState
            library.removeBookmark(id)
            collectionState = library
            return false
        } else {
            starredIDs = [id] + ids
            return true
        }
    }

    // MARK: Languages

    /// The languages the user is learning. Defaults to English, which is also
    /// what every pre-multilanguage install "has". Normalized here at the
    /// boundary — deduped and in `Language.allCases` order — so no caller can
    /// persist a malformed set.
    var enabledLanguages: [Language] {
        get {
            let stored = Set((defaults.array(forKey: key(Key.languages)) as? [String])?
                .compactMap(Language.init(rawValue:)) ?? [])
            let ordered = Language.allCases.filter(stored.contains)
            return ordered.isEmpty ? [.english] : ordered
        }
        set {
            let chosen = Set(newValue)
            let ordered = Language.allCases.filter(chosen.contains)
            defaults.set((ordered.isEmpty ? [.english] : ordered).map(\.rawValue),
                         forKey: key(Key.languages))
        }
    }

    /// The language an unconfigured ("App Default") widget shows.
    var primaryLanguage: Language { enabledLanguages.first ?? .english }

    // MARK: Difficulty

    /// English keeps the pre-multilanguage bare key so existing installs read
    /// their calibrated band unchanged; other languages get a suffixed key.
    private func bandKey(for language: Language) -> String {
        key(language == .english ? Key.band : "\(Key.band).\(language.rawValue)")
    }

    func band(for language: Language) -> Int {
        let key = bandKey(for: language)
        guard defaults.object(forKey: key) != nil else { return 2 }
        return defaults.integer(forKey: key)
    }

    func setBand(_ value: Int, for language: Language) {
        defaults.set(value, forKey: bandKey(for: language))
    }

    /// In-app per-word marks (wordID → known). Feeds band nudges; local only.
    var difficultyMarks: [Int: Bool] {
        get {
            guard let raw = defaults.dictionary(forKey: key(Key.marks)) as? [String: Bool] else { return [:] }
            return Dictionary(uniqueKeysWithValues: raw.compactMap { key, value in
                Int(key).map { ($0, value) }
            })
        }
        set {
            let raw = Dictionary(uniqueKeysWithValues: newValue.map { (String($0.key), $0.value) })
            defaults.set(raw, forKey: key(Key.marks))
        }
    }

    // MARK: Onboarding

    var onboardingComplete: Bool {
        get { defaults.bool(forKey: key(Key.onboarding)) }
        set { defaults.set(newValue, forKey: key(Key.onboarding)) }
    }

    // MARK: Install identity (for deterministic daily selection)

    /// Per-install seed for the daily permutation. Generated once on first read
    /// and persisted; stable thereafter. Randomness here only chooses *which*
    /// stable sequence — selection itself stays deterministic.
    var installSalt: UInt64 {
        if let existing = defaults.object(forKey: key(Key.salt)) as? NSNumber {
            return existing.uint64Value
        }
        let salt = UInt64.random(in: UInt64.min...UInt64.max)
        defaults.set(NSNumber(value: salt), forKey: key(Key.salt))
        return salt
    }

    /// Install date (start of the day counter). Set once on first read.
    var installDate: Date {
        if let existing = defaults.object(forKey: key(Key.installDate)) as? Date {
            return existing
        }
        let now = Date()
        defaults.set(now, forKey: key(Key.installDate))
        return now
    }

    // MARK: Theme

    var theme: LFWThemeConfig {
        get {
            guard let data = defaults.data(forKey: key(Key.theme)),
                  let config = try? JSONDecoder().decode(LFWThemeConfig.self, from: data)
            else { return .lexuneDefault }
            return config
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: key(Key.theme))
            }
        }
    }

    // MARK: Widget display

    var widgetPreferences: WidgetPreferences {
        get {
            guard let data = defaults.data(forKey: key(Key.widgetPreferences)),
                  let prefs = try? JSONDecoder().decode(WidgetPreferences.self, from: data)
            else { return .default }
            return prefs
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: key(Key.widgetPreferences))
            }
        }
    }

    /// Global rotation cadence shared with WidgetKit. Default preserves daily mode.
    var widgetRotationHours: Int {
        get {
            let value = defaults.integer(forKey: key(Key.widgetRotationHours))
            return [1, 3, 6, 12, 24].contains(value) ? value : 24
        }
        set {
            defaults.set([1, 3, 6, 12, 24].contains(newValue) ? newValue : 24,
                         forKey: key(Key.widgetRotationHours))
        }
    }

    // MARK: Review schedules (per-word FSRS state)

    /// Per-word review schedules, keyed by `Word.id`, JSON-encoded like `theme`
    /// (the values are structs, so the plist-friendly `dictionary` accessor that
    /// `difficultyMarks` uses won't serialize them). App-only in practice: the
    /// widget shares the container but never reads this key.
    var reviewStates: [Int: ReviewState] {
        get {
            guard let data = defaults.data(forKey: key(Key.reviewStates)) else { return [:] }
            do {
                let raw = try JSONDecoder().decode([String: ReviewState].self, from: data)
                return Dictionary(uniqueKeysWithValues: raw.compactMap { key, value in
                    Int(key).map { ($0, value) }
                })
            } catch {
                // Don't silently wipe review progress on corruption — surface it so
                // it's diagnosable. We still degrade to empty so the app keeps working.
                NSLog("[WordOfTheDay] reviewStates failed to decode (%d bytes); treating as empty: %@",
                      data.count, String(describing: error))
                return [:]
            }
        }
        set {
            let raw = Dictionary(uniqueKeysWithValues: newValue.map { (String($0.key), $0.value) })
            do {
                defaults.set(try JSONEncoder().encode(raw), forKey: key(Key.reviewStates))
            } catch {
                // A dropped write silently loses review progress otherwise — log it.
                NSLog("[WordOfTheDay] reviewStates failed to encode (%d entries): %@",
                      raw.count, String(describing: error))
            }
        }
    }

    /// Drop schedules for words that left the deck (unstarred), so stale FSRS state
    /// can't linger or silently resurrect if the word is starred again.
    func removeReviewStates(_ ids: [Int]) {
        guard !ids.isEmpty else { return }
        var states = reviewStates
        for id in ids { states.removeValue(forKey: id) }
        reviewStates = states
    }
}
