import XCTest
@testable import WordOfTheDay

final class NotificationPlanTests: XCTestCase {
    func testWindowAndQueueLimit() {
        let day = Fixtures.day(2026, 1, 1)
        let planner = NotificationPlan(count: 8, startHour: 9, endHour: 21, calendar: Fixtures.utc)
        let slots = planner.upcoming(after: day, installDate: day, limit: 100)
        XCTAssertEqual(slots.count, 56)
        XCTAssertEqual(Set(slots.map(\.date)).count, 56)
        XCTAssertTrue(slots.allSatisfy {
            (9..<21).contains(Fixtures.utc.component(.hour, from: $0.date))
        })
        XCTAssertEqual(slots.first?.date, day.addingTimeInterval(9 * 3600))
    }

    func testRefillKeepsFutureSlotIdentity() {
        let day = Fixtures.day(2026, 1, 1)
        let planner = NotificationPlan(count: 4, startHour: 9, endHour: 21, calendar: Fixtures.utc)
        let original = planner.upcoming(after: day, installDate: day, limit: 8)
        let refill = planner.upcoming(after: day.addingTimeInterval(10 * 3600), installDate: day, limit: 7)
        XCTAssertEqual(Array(original.dropFirst().map(\.index)), refill.map(\.index))
        XCTAssertEqual(Array(original.dropFirst().map(\.date)), refill.map(\.date))
    }

    func testZeroCapacity() {
        let now = Date()
        XCTAssertTrue(NotificationPlan(count: 4, startHour: 9, endHour: 21)
            .upcoming(after: now, installDate: now, limit: 0).isEmpty)
    }
}
