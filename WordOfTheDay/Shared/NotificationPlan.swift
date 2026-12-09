import Foundation

/// Pure, testable local-time planner. End hour is exclusive; 24 means midnight.
struct NotificationPlan {
    let count: Int
    let startHour: Int
    let endHour: Int
    let calendar: Calendar
    static let limit = 56

    init(count: Int, startHour: Int, endHour: Int, calendar: Calendar = .current) {
        self.count = min(max(count, 1), 8)
        self.startHour = min(max(startHour, 0), 23)
        self.endHour = min(max(endHour, self.startHour + 1), 24)
        self.calendar = calendar
    }

    struct Slot {
        let date: Date
        let index: Int
    }

    func upcoming(after now: Date, installDate: Date, limit: Int = NotificationPlan.limit) -> [Slot] {
        let cap = min(max(limit, 0), Self.limit)
        guard cap > 0 else { return [] }
        let today = calendar.startOfDay(for: now)
        let origin = calendar.startOfDay(for: installDate)
        var result: [Slot] = []
        let span = (endHour - startHour) * 60
        for dayOffset in 0...Self.limit {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: today) else { continue }
            let dayIndex = max(0, calendar.dateComponents([.day], from: origin, to: day).day ?? 0)
            for position in 0..<count {
                // Spread alerts across the window, starting at its opening.
                let minute = startHour * 60 + position * span / count
                guard let date = calendar.date(bySettingHour: minute / 60, minute: minute % 60,
                    second: 0, of: day, matchingPolicy: .strict, repeatedTimePolicy: .first,
                    direction: .forward),
                    calendar.isDate(date, inSameDayAs: day), date > now else { continue }
                result.append(Slot(date: date, index: dayIndex * count + position))
                if result.count == cap { return result }
            }
        }
        return result
    }
}
