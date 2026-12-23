import Foundation

/// Pure geometry and gesture decisions, shared by the shelf and reader.
enum BookMotion {
    static let spineWidth = 46.0
    static let coverWidth = 154.0
    static let bookHeight = 224.0
    static let shelfHeight = 252.0
    static let gap = 5.0
    private static let cameraDistance = 800.0
    private static let restingCenterY = 130.0

    struct Point: Equatable {
        let x: Double
        let y: Double
    }

    /// A vertical plane projected by a common perspective camera.
    /// Local coordinates are measured from the untransformed top-left of
    /// the face. Both faces share the same camera and spine-cover hinge.
    struct Face {
        let width: Double
        let x: Double
        let z: Double
        let dx: Double
        let dz: Double
        let shiftX: Double
        let shiftY: Double

        var denominator: Double { 1 - z / BookMotion.cameraDistance }
        var depthSlope: Double { -dz / BookMotion.cameraDistance }

        func project(u: Double, v: Double) -> Point {
            let d = denominator + depthSlope * u
            return Point(x: (x + dx * u) / d + shiftX,
                         y: (v - BookMotion.bookHeight / 2) / d + shiftY)
        }

        var visibleWidth: Double {
            abs(project(u: width, v: 0).x - project(u: 0, v: 0).x)
        }
    }

    struct Pose {
        let front: Face
        let spine: Face
        let width: Double
        let pull: Double
        let turn: Double
    }

    struct ShelfLayout {
        let poses: [Pose]
        let origins: [Double]
        let offset: Double
        let totalWidth: Double
    }

    static func clamp(_ value: Double, count: Int) -> Double {
        min(max(value, 0), Double(max(0, count - 1)))
    }

    static func shelfPosition(index: Int, translation: Double, count: Int) -> Double {
        clamp(Double(index) - translation / 112, count: count)
    }

    static func opening(at index: Int, position: Double) -> Double {
        max(0, 1 - abs(Double(index) - position))
    }

    private static func unit(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }

    private static func smooth(_ value: Double) -> Double {
        let t = unit(value)
        return t * t * (3 - 2 * t)
    }

    /// Pull toward the camera before turning the two rigid faces together.
    /// Use the projected footprint (including intermediate angles) for
    /// layout so neighboring volumes never occupy the same horizontal slot.
    static func pose(opening: Double, reduceMotion: Bool = false) -> Pose {
        let p = unit(opening)
        let pull = reduceMotion ? 0 : smooth(p / 0.34)
        let turn = reduceMotion ? (p >= 0.5 ? 1.0 : 0.0) : smooth((p - 0.16) / 0.84)
        let angle = .pi / 2 * turn
        let c = cos(angle), s = sin(angle)
        let depth = 26 * pull
        let y = restingCenterY - 11 * pull

        // The front extends right and away from the camera; the spine
        // extends left and away from the exact same near vertical edge.
        let spineX = -spineWidth * c
        let spineZ = depth - spineWidth * s
        let left = spineX / (1 - spineZ / cameraDistance)
        let right = coverWidth * s / (1 - (depth - coverWidth * c) / cameraDistance)
        let shift = -left
        let front = Face(width: coverWidth, x: 0, z: depth, dx: s, dz: -c,
                         shiftX: shift, shiftY: y)
        let spine = Face(width: spineWidth, x: spineX, z: spineZ, dx: c, dz: s,
                         shiftX: shift, shiftY: y)
        return Pose(front: front, spine: spine, width: right - left, pull: pull, turn: turn)
    }

    static func width(opening: Double) -> Double {
        pose(opening: opening).width
    }

    /// Calculate the actual projected book widths and a shared scroll offset.
    /// The selected volume follows the finger and stays centered where possible.
    static func shelfLayout(count: Int, position: Double, viewport: Double,
                            reduceMotion: Bool = false) -> ShelfLayout {
        guard count > 0 else { return ShelfLayout(poses: [], origins: [], offset: 0, totalWidth: 0) }
        let position = clamp(position, count: count)
        let poses = (0..<count).map { pose(opening: opening(at: $0, position: position),
                                         reduceMotion: reduceMotion) }
        var origins: [Double] = []
        var cursor = 0.0
        for pose in poses {
            origins.append(cursor)
            cursor += pose.width + gap
        }
        let total = cursor - gap
        let lower = Int(position.rounded(.down))
        let upper = min(lower + 1, count - 1)
        let a = origins[lower] + poses[lower].width / 2
        let b = origins[upper] + poses[upper].width / 2
        let center = a + (b - a) * (position - Double(lower))
        let maxScroll = max(0, total - viewport)
        let scroll = min(max(0, center - viewport / 2), maxScroll)
        return ShelfLayout(poses: poses, origins: origins, offset: -scroll, totalWidth: total)
    }

    /// Lock the shelf only for a clearly horizontal initial motion.
    static func isHorizontalPan(x: Double, y: Double) -> Bool {
        abs(x) > abs(y) * 1.3
    }

    static func target(index: Int, translation: Double, predicted: Double, count: Int) -> Int {
        let distance = abs(translation) >= 38 ? translation : predicted
        guard abs(translation) >= 18, abs(distance) >= 38 else { return index }
        return Int(clamp(Double(index + (distance < 0 ? 1 : -1)), count: count))
    }
}
