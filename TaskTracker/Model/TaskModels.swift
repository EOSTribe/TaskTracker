import Foundation
import SwiftUI

// MARK: - Schedule

enum RepeatKind: String, Codable, CaseIterable, Identifiable {
    case daily        // every day
    case weekdays     // chosen days of the week
    case monthDays    // chosen dates of the month
    case interval     // every N days
    case dates        // specific calendar dates
    var id: String { rawValue }
}

struct TaskSchedule: Codable, Hashable {
    var kind: RepeatKind = .daily
    /// Gregorian weekdays, 1 = Sunday ... 7 = Saturday.
    var weekdays: Set<Int> = Set(1...7)
    /// Days of month 1...31. If a month is shorter, the task falls on its last day.
    var monthDays: Set<Int> = [1]
    /// Repeat every N days counted from the start day.
    var intervalDays: Int = 2
    /// Specific dates picked on the calendar.
    var dates: Set<Day> = []

    func isScheduled(on day: Day, start: Day, end: Day?) -> Bool {
        if let end, day > end { return false }
        if kind != .dates, day < start { return false }
        switch kind {
        case .daily:
            return true
        case .weekdays:
            return weekdays.contains(day.weekday)
        case .monthDays:
            if monthDays.contains(day.day) { return true }
            // Last day of a short month picks up selected dates that don't exist in it.
            let last = day.daysInMonth
            return day.day == last && monthDays.contains(where: { $0 > last })
        case .interval:
            let n = max(1, intervalDays)
            return start.days(to: day) % n == 0
        case .dates:
            return dates.contains(day)
        }
    }
}

// MARK: - Supporting types

enum TimeOfDay: String, Codable, CaseIterable, Identifiable, Comparable {
    case morning, afternoon, evening
    var id: String { rawValue }
    var order: Int { TimeOfDay.allCases.firstIndex(of: self) ?? 0 }
    static func < (l: TimeOfDay, r: TimeOfDay) -> Bool { l.order < r.order }

    var symbol: String {
        switch self {
        case .morning: "sunrise.fill"
        case .afternoon: "sun.max.fill"
        case .evening: "moon.stars.fill"
        }
    }
}

struct ReminderTime: Codable, Hashable, Comparable, Identifiable {
    var hour: Int
    var minute: Int
    var id: Int { hour * 60 + minute }

    static func < (l: ReminderTime, r: ReminderTime) -> Bool { l.id < r.id }

    func date(on day: Day) -> Date {
        Day.calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day.date) ?? day.date
    }

    init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }

    init(date: Date) {
        let c = Day.calendar.dateComponents([.hour, .minute], from: date)
        self.init(hour: c.hour ?? 9, minute: c.minute ?? 0)
    }

    var formatted: String { String(format: "%02d:%02d", hour, minute) }
}

enum TaskColor: String, Codable, CaseIterable, Identifiable {
    case lavender, blue, green, orange, red, purple, pink, teal, indigo, brown, gold
    var id: String { rawValue }
    var color: Color {
        switch self {
        case .lavender: Color(hex: 0x9481CC)
        case .blue: Color(hex: 0x3B6FE0)
        case .green: Color(hex: 0x4CAF50)
        case .orange: Color(hex: 0xE8A33D)
        case .red: Color(hex: 0xD9534F)
        case .purple: Color(hex: 0x8E44AD)
        case .pink: Color(hex: 0xE26A9A)
        case .teal: Color(hex: 0x2A9D8F)
        case .indigo: Color(hex: 0x3F3CBB)
        case .brown: Color(hex: 0x8B6B4E)
        case .gold: Color(hex: 0xB08D57)
        }
    }
}

// MARK: - Task

struct TaskItem: Codable, Hashable, Identifiable {
    var id = UUID()
    var title: String = ""
    var icon: String = "sparkles"
    var color: TaskColor = .lavender
    var notes: String = ""
    var schedule = TaskSchedule()
    /// How many times per day the task should be completed.
    var goalPerDay: Int = 1
    /// Optional duration in minutes, 0 = no duration.
    var durationMinutes: Int = 0
    var timesOfDay: Set<TimeOfDay> = []
    var reminders: [ReminderTime] = []
    var startDay: Day = .today
    var endDay: Day? = nil
    var isArchived = false
    var createdAt = Date()
    /// Optional web link to a video (YouTube etc.), opened in the YouTube app or Safari.
    var videoLink: String? = nil
    /// Optional video file copied into `MediaStore`; this is its stored file name.
    var videoFile: String? = nil
    /// Original name of the attached video file, for display.
    var videoFileTitle: String? = nil

    var videoURL: URL? { videoLink.flatMap(VideoLink.normalized) }
    var hasVideo: Bool { videoURL != nil || videoFile != nil }

    func isScheduled(on day: Day) -> Bool {
        schedule.isScheduled(on: day, start: startDay, end: endDay)
    }

    /// Upcoming scheduled days starting at `from` (inclusive).
    func upcoming(from: Day, count: Int, searchDays: Int = 800) -> [Day] {
        var result: [Day] = []
        var d = from
        for _ in 0..<searchDays where result.count < count {
            if isScheduled(on: d) { result.append(d) }
            d = d.adding(days: 1)
        }
        return result
    }

    /// Sort key: time of day first, then earliest reminder, then title.
    var sortKey: (Int, Int, String) {
        let tod = timesOfDay.min()?.order ?? 3
        let rem = reminders.min()?.id ?? 24 * 60
        return (tod, rem, title.lowercased())
    }
}

// MARK: - Progress

struct DayProgress: Codable, Hashable {
    var count = 0
    var skipped = false
    /// Seconds tracked with the timer on that day.
    var seconds = 0
}

enum DayStatus {
    case notScheduled, pending, partial, done, skipped, missed
}
