import Foundation

/// WidgetKit-independent schedule, shared with tests. Generate real entries
/// ahead of time; do not rely on the app being opened or a per-hour background task.
struct WidgetTimelinePlan {
    let dates: [Date]
    let words: [Word?]
    let refresh: Date

    init(service: DailyWordService, store: SharedStore, language: Language, now: Date = Date()) {
        let selector = service.selector
        let install = store.installDate
        let hours = store.widgetRotationHours
        var dates = [now]
        let count = hours == 24 ? 5 : max(1, 24 / hours)
        for _ in 0..<count {
            dates.append(selector.nextRotation(after: dates[dates.count - 1], installDate: install, hours: hours))
        }
        self.dates = dates
        self.words = selector.rotatingWords(on: dates, installDate: install, salt: store.installSalt,
                                           band: store.band(for: language),
                                           corpus: service.library.corpus(for: language).words, hours: hours)
        self.refresh = selector.nextRotation(after: dates[dates.count - 1], installDate: install, hours: hours)
    }
}
