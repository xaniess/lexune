import XCTest
@testable import WordOfTheDay

final class BookMotionTests: XCTestCase {
    func testShelfInterpolatesAdjacentVolumes() {
        let position = BookMotion.shelfPosition(index: 2, translation: -56, count: 5)
        XCTAssertEqual(position, 2.5)
        XCTAssertEqual(BookMotion.opening(at: 2, position: position), 0.5)
        XCTAssertEqual(BookMotion.opening(at: 3, position: position), 0.5)
        XCTAssertEqual(BookMotion.opening(at: 1, position: position), 0)
        XCTAssertGreaterThan(BookMotion.width(opening: 0.5), BookMotion.spineWidth)
    }

    func testPullBeginsBeforeRotationAndRestingFaces() {
        let closed = BookMotion.pose(opening: 0)
        let pulling = BookMotion.pose(opening: 0.12)
        let open = BookMotion.pose(opening: 1)
        XCTAssertEqual(closed.width, BookMotion.spineWidth, accuracy: 0.00001)
        XCTAssertEqual(closed.front.visibleWidth, 0, accuracy: 0.00001)
        XCTAssertGreaterThan(pulling.pull, 0)
        XCTAssertEqual(pulling.turn, 0, accuracy: 0.00001)
        XCTAssertLessThan(pulling.front.project(u: 0, v: 0).y,
                          closed.front.project(u: 0, v: 0).y)
        XCTAssertEqual(open.turn, 1, accuracy: 0.00001)
        XCTAssertEqual(open.spine.visibleWidth, 0, accuracy: 0.00001)
        XCTAssertGreaterThan(open.width, BookMotion.coverWidth)
    }

    func testProjectionPreservesSharedHingeAndFootprint() {
        for step in 0...100 {
            let pose = BookMotion.pose(opening: Double(step) / 100)
            for y in [0.0, BookMotion.bookHeight] {
                let frontHinge = pose.front.project(u: 0, v: y)
                let spineHinge = pose.spine.project(u: BookMotion.spineWidth, v: y)
                XCTAssertEqual(frontHinge.x, spineHinge.x, accuracy: 0.00001)
                XCTAssertEqual(frontHinge.y, spineHinge.y, accuracy: 0.00001)
                XCTAssertEqual(pose.spine.project(u: 0, v: y).x, 0, accuracy: 0.00001)
                XCTAssertEqual(pose.front.project(u: BookMotion.coverWidth, v: y).x,
                               pose.width, accuracy: 0.00001)
                for point in [frontHinge, spineHinge, pose.spine.project(u: 0, v: y),
                              pose.front.project(u: BookMotion.coverWidth, v: y)] {
                    XCTAssertTrue(point.x.isFinite && point.y.isFinite)
                    XCTAssertGreaterThanOrEqual(point.y, 0)
                    XCTAssertLessThanOrEqual(point.y, BookMotion.shelfHeight)
                }
            }
        }
    }

    func testShelfLayoutNeverOverlapsAndClampsAtEdges() {
        let viewport = 320.0
        for step in 0...100 {
            let layout = BookMotion.shelfLayout(count: 11, position: Double(step) / 10,
                                               viewport: viewport)
            for i in 0..<10 {
                XCTAssertEqual(layout.origins[i+1],
                               layout.origins[i] + layout.poses[i].width + BookMotion.gap,
                               accuracy: 0.00001)
            }
            XCTAssertLessThanOrEqual(layout.offset, 0)
            XCTAssertGreaterThanOrEqual(layout.offset, -max(0, layout.totalWidth - viewport))
        }
        let first = BookMotion.shelfLayout(count: 11, position: 0, viewport: viewport)
        let last = BookMotion.shelfLayout(count: 11, position: 10, viewport: viewport)
        XCTAssertEqual(first.offset, 0, accuracy: 0.00001)
        XCTAssertEqual(last.offset + last.totalWidth, viewport, accuracy: 0.00001)
        XCTAssertTrue(BookMotion.shelfLayout(count: 0, position: 2, viewport: viewport).poses.isEmpty)
    }

    func testReduceMotionUsesStaticFacesWithoutPulling() {
        for progress in [0.0, 0.2, 0.49] {
            let pose = BookMotion.pose(opening: progress, reduceMotion: true)
            XCTAssertEqual(pose.width, BookMotion.spineWidth, accuracy: 0.00001)
            XCTAssertEqual(pose.pull, 0)
        }
        for progress in [0.5, 0.8, 1.0] {
            let pose = BookMotion.pose(opening: progress, reduceMotion: true)
            XCTAssertEqual(pose.width, BookMotion.coverWidth, accuracy: 0.00001)
            XCTAssertEqual(pose.pull, 0)
        }
    }

    func testShelfPanDirectionRejectsVerticalDiagonalAndStationaryTouches() {
        XCTAssertTrue(BookMotion.isHorizontalPan(x: -95, y: 0))
        XCTAssertTrue(BookMotion.isHorizontalPan(x: 95, y: 35))
        XCTAssertFalse(BookMotion.isHorizontalPan(x: 0, y: 0))
        XCTAssertFalse(BookMotion.isHorizontalPan(x: 25, y: -95))
        XCTAssertFalse(BookMotion.isHorizontalPan(x: 50, y: 50))
        XCTAssertFalse(BookMotion.isHorizontalPan(x: 13, y: 10))
    }

    func testGestureBoundariesAndThresholds() {
        XCTAssertEqual(BookMotion.target(index: 0, translation: 90, predicted: 180, count: 5), 0)
        XCTAssertEqual(BookMotion.target(index: 4, translation: -90, predicted: -180, count: 5), 4)
        XCTAssertEqual(BookMotion.target(index: 2, translation: -5, predicted: -100, count: 5), 2)
        XCTAssertEqual(BookMotion.target(index: 2, translation: -25, predicted: -80, count: 5), 3)
        XCTAssertEqual(BookMotion.target(index: 2, translation: 95, predicted: 95, count: 5), 1)
        XCTAssertEqual(BookMotion.target(index: 2, translation: -95, predicted: -95, count: 5), 3)
        XCTAssertEqual(BookMotion.shelfPosition(index: 0, translation: 80, count: 5), 0)
    }
}
