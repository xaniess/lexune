import WidgetKit
import SwiftUI
import AppIntents
import LFWDesignSystem

/// One timeline entry — a day and its word, plus the resolved theme, widget prefs,
/// and star state. The word is computed deterministically, so the widget always
/// matches the app without any shared write; the look is resolved per widget from
/// its Edit-Widget configuration (falling back to the in-app defaults).
struct WordProvider: AppIntentTimelineProvider {
    typealias Entry = WordEntry
    typealias Intent = WordWidgetConfigurationIntent

    private let service = DailyWordService(library: .load(bundles: [.main]))

    func placeholder(in context: Context) -> WordEntry {
        WordEntry(date: Date(),
                  word: Word(id: 0, word: "lucent", pos: "adj", definition: "Giving off light or a soft glow.", band: 2),
                  theme: .lexuneDefault,
                  widgetPreferences: .default,
                  isStarred: false)
    }

    func snapshot(for configuration: WordWidgetConfigurationIntent, in context: Context) async -> WordEntry {
        entry(for: Date(), configuration: configuration)
    }

    func timeline(for configuration: WordWidgetConfigurationIntent, in context: Context) async -> Timeline<WordEntry> {
        let now = Date()
        let store = SharedStore.shared
        let language = configuration.language.resolved ?? store.primaryLanguage
        let plan = WidgetTimelinePlan(service: service, store: store, language: language, now: now)
        let entries = zip(plan.dates, plan.words).map { pair in
            makeEntry(date: pair.0, word: pair.1, store: store, configuration: configuration)
        }
        return Timeline(entries: entries, policy: .after(plan.refresh))
    }

    /// Resolve this widget's configuration against the in-app defaults (App Group).
    /// Any option left as "App Default" (`resolved == nil`) falls back to the Settings
    /// value, so an unconfigured widget looks exactly as it did before.
    private func entry(for date: Date, configuration: WordWidgetConfigurationIntent) -> WordEntry {
        let store = SharedStore.shared
        // "App Default" follows the user's primary (first-enabled) language, so a
        // widget placed before multilanguage existed keeps showing English.
        let language = configuration.language.resolved ?? store.primaryLanguage
        let word = service.widgetWord(store: store, language: language, now: date)
        return makeEntry(date: date, word: word, store: store, configuration: configuration)
    }

    private func makeEntry(date: Date, word: Word?, store: SharedStore,
                           configuration: WordWidgetConfigurationIntent) -> WordEntry {
        let baseTheme = store.theme
        let basePrefs = store.widgetPreferences

        let theme = LFWThemeConfig(
            typeface: configuration.typeface.resolved ?? baseTheme.typeface,
            palette: configuration.palette.resolved ?? baseTheme.palette,
            accentHueShift: baseTheme.accentHueShift)
        let prefs = WidgetPreferences(
            detailLevel: configuration.detail.resolved ?? basePrefs.detailLevel,
            backgroundStyle: configuration.background.resolved ?? basePrefs.backgroundStyle,
            layoutStyle: configuration.layout.resolved ?? basePrefs.layoutStyle)

        return WordEntry(date: date,
                         word: word,
                         theme: theme,
                         widgetPreferences: prefs,
                         isStarred: word.map { store.isStarred($0.id) } ?? false)
    }
}

struct WordWidget: Widget {
    let kind = "WordWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind,
                               intent: WordWidgetConfigurationIntent.self,
                               provider: WordProvider()) { entry in
            WordWidgetView(entry: entry, interactiveStar: AppGroup.isAvailable)
                .containerBackground(for: .widget) {
                    WidgetBackground(theme: entry.theme,
                                     style: entry.widgetPreferences.backgroundStyle)
                }
        }
        .configurationDisplayName("lexūne")
        .description("Discover words throughout the day. Set rotation in lexūne Settings.")
        .supportedFamilies(supportedFamilies)
    }

    private var supportedFamilies: [WidgetFamily] {
        var families: [WidgetFamily] = [
            .systemSmall, .systemMedium, .systemLarge,
            .accessoryRectangular, .accessoryInline,
        ]
        if #available(iOSApplicationExtension 17.0, *) {
            families.insert(.systemExtraLarge, at: 3)
        }
        return families
    }
}
