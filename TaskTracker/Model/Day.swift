import Foundation

/// A calendar day (no time, no time zone). Used as the key for schedules and progress
/// so that values stay stable when the device time zone changes.
struct Day: Codable, Hashable, Comparable, Identifiable, Sendable {
    var year: Int
    var month: Int
    var day: Int

    nonisolated static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal
    }

    nonisolated init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    nonisolated init(_ date: Date) {
        let c = Day.calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year ?? 2000, month: c.month ?? 1, day: c.day ?? 1)
    }

    nonisolated static var today: Day { Day(Date()) }

    nonisolated var id: String { key }
    nonisolated var key: String { String(format: "%04d-%02d-%02d", year, month, day) }

    /// Midnight at the start of this day in the current time zone.
    nonisolated var date: Date {
        Day.calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? Date()
    }

    nonisolated func adding(days n: Int) -> Day {
        Day(Day.calendar.date(byAdding: .day, value: n, to: date) ?? date)
    }

    nonisolated func adding(months n: Int) -> Day {
        Day(Day.calendar.date(byAdding: .month, value: n, to: date) ?? date)
    }

    /// Number of days from `self` to `other` (positive if other is later).
    nonisolated func days(to other: Day) -> Int {
        Day.calendar.dateComponents([.day], from: date, to: other.date).day ?? 0
    }

    /// 1 = Sunday ... 7 = Saturday (Gregorian convention).
    nonisolated var weekday: Int { Day.calendar.component(.weekday, from: date) }

    nonisolated var daysInMonth: Int {
        Day.calendar.range(of: .day, in: .month, for: date)?.count ?? 30
    }

    nonisolated var firstOfMonth: Day { Day(year: year, month: month, day: 1) }

    nonisolated func dateComponents() -> DateComponents {
        Day.calendar.dateComponents([.calendar, .era, .year, .month, .day], from: date)
    }

    nonisolated init?(components c: DateComponents) {
        guard let y = c.year, let m = c.month, let d = c.day else { return nil }
        self.init(year: y, month: m, day: d)
    }

    nonisolated static func < (lhs: Day, rhs: Day) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }
}
