import XCTest
@testable import WordOfTheDay

final class BookMotionTests: XCTestCase {
    func testShelfInterpolatesAdjacentVolumes() {
        let position = BookMotion.shelfPosition(index: 2, translation: -56, count: 5)
        XCTAssertEqual(position, 2.5)
        XCTAssertEqual(BookMotion.opening(at: 2, position: position), 0.5)
        XCTAssertEqual(BookMotion.opening(at: 3, position: position), 0.5)
        XCTAssertEqual(BookMotion.width(opening: 0.5), 100)
        XCTAssertEqual(BookMotion.opening(at: 1, position: position), 0)
    }

    func testGestureBoundariesAndThresholds() {
        XCTAssertEqual(BookMotion.target(index: 0, translation: 90, predicted: 180, count: 5), 0)
        XCTAssertEqual(BookMotion.target(index: 4, translation: -90, predicted: -180, count: 5), 4)
        XCTAssertEqual(BookMotion.target(index: 2, translation: -5, predicted: -100, count: 5), 2)
        XCTAssertEqual(BookMotion.target(index: 2, translation: -25, predicted: -80, count: 5), 3)
        XCTAssertEqual(BookMotion.shelfPosition(index: 0, translation: 80, count: 5), 0)
    }
}
