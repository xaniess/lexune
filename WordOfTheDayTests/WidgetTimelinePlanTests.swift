import XCTest
@testable import WordOfTheDay

final class WidgetTimelinePlanTests: XCTestCase {
    func testTimelineMatchesIndividualWordSelectionAtEveryCadence() {
        let service = Fixtures.service()
        let store = Fixtures.volatileStore()
        store.setBand(2, for: .english)
        let now = store.installDate.addingTimeInterval(72 * 3600 + 123)
        for hours in [1, 3, 6, 12, 24] {
            store.widgetRotationHours = hours
            let plan = WidgetTimelinePlan(service: service, store: store, language: .english, now: now)
            XCTAssertEqual(plan.dates.count, hours == 24 ? 6 : 1 + 24 / hours)
            XCTAssertEqual(plan.dates.first, now)
            XCTAssertTrue(zip(plan.dates, plan.dates.dropFirst()).allSatisfy { $0.0 < $0.1 })
            XCTAssertGreaterThan(plan.refresh, plan.dates.last!)
            XCTAssertTrue(plan.words.allSatisfy { $0 != nil })
            XCTAssertEqual(plan.words, plan.dates.map {
                service.widgetWord(store: store, language: .english, now: $0)
            })
        }
    }

    func testMissingCorpusStillProducesDatedEntriesAndFutureRefresh() {
        let service = DailyWordService(library: CorpusLibrary(corpora: [:]))
        let store = Fixtures.volatileStore()
        store.widgetRotationHours = 1
        let plan = WidgetTimelinePlan(service: service, store: store, language: .japanese)
        XCTAssertEqual(plan.dates.count, 25)
        XCTAssertEqual(plan.words.count, 25)
        XCTAssertTrue(plan.words.allSatisfy { $0 == nil })
        XCTAssertGreaterThan(plan.refresh, plan.dates.last!)
    }
}
