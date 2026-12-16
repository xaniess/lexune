import Foundation

/// Pure geometry and gesture decisions, shared by the shelf and reader.
enum BookMotion {
    static func clamp(_ value: Double, count: Int) -> Double {
        min(max(value, 0), Double(max(0, count - 1)))
    }

    static func shelfPosition(index: Int, translation: Double, count: Int) -> Double {
        clamp(Double(index) - translation / 112, count: count)
    }

    static func opening(at index: Int, position: Double) -> Double {
        max(0, 1 - abs(Double(index) - position))
    }

    static func width(opening: Double) -> Double {
        46 + 108 * min(max(opening, 0), 1)
    }

    static func target(index: Int, translation: Double, predicted: Double, count: Int) -> Int {
        let distance = abs(translation) >= 38 ? translation : predicted
        guard abs(translation) >= 18, abs(distance) >= 38 else { return index }
        return Int(clamp(Double(index + (distance < 0 ? 1 : -1)), count: count))
    }
}
