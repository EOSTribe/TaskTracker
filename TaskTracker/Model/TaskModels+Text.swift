import Foundation

extension RepeatKind {
    var title: String {
        switch self {
        case .daily: L("Every day")
        case .weekdays: L("Weekly")
        case .monthDays: L("Monthly")
        case .interval: L("Interval")
        case .dates: L("Specific dates")
        }
    }

    var explanation: String {
        switch self {
        case .daily: L("The habit repeats every day.")
        case .weekdays: L("Choose the days of the week to repeat this habit. Perfect for a regular weekly routine.")
        case .monthDays: L("Choose dates of the month. The habit repeats on these dates every month.")
        case .interval: L("Repeat every few days regardless of the weekday or date.")
        case .dates: L("Pick specific days on the calendar. The habit appears only on those days.")
        }
    }
}

extension TimeOfDay {
    var title: String {
        switch self {
        case .morning: L("Morning")
        case .afternoon: L("Afternoon")
        case .evening: L("Evening")
        }
    }
}

extension TaskSchedule {
    var summary: String {
        switch kind {
        case .daily:
            return L("Every day")
        case .weekdays:
            if weekdays.count == 7 { return L("Every day") }
            if weekdays.isEmpty { return L("No days selected") }
            if weekdays == [2, 3, 4, 5, 6] { return L("Weekdays") }
            if weekdays == [1, 7] { return L("Weekends") }
            return Fmt.orderedWeekdays()
                .filter { weekdays.contains($0.0) }
                .map(\.1)
                .joined(separator: ", ")
        case .monthDays:
            if monthDays.isEmpty { return L("No dates selected") }
            if monthDays.count == 31 { return L("Every day") }
            let list = monthDays.sorted().map(String.init).joined(separator: ", ")
            return "\(L("Monthly")): \(list)"
        case .interval:
            if intervalDays <= 1 { return L("Every day") }
            if intervalDays == 2 { return L("Every other day") }
            return LF("Every %@", Fmt.days(intervalDays))
        case .dates:
            if dates.isEmpty { return L("No dates selected") }
            if dates.count == 1, let d = dates.first { return Fmt.shortDay(d) }
            return plural(dates.count, en: ("date", "dates"), ru: ("дата", "даты", "дат"))
        }
    }
}

extension TaskItem {
    var timesOfDayText: String {
        if timesOfDay.isEmpty { return L("Any time") }
        return timesOfDay.sorted().map(\.title).joined(separator: ", ")
    }

    var goalText: String {
        LF("%@ a day", Fmt.times(goalPerDay))
    }

    var remindersText: String {
        if reminders.isEmpty { return L("None") }
        return reminders.sorted().map(\.formatted).joined(separator: ", ")
    }

    var durationText: String {
        durationMinutes > 0 ? Fmt.duration(durationMinutes) : L("No duration")
    }

    /// Editor summary: first line of the notes, plus the attached video if any.
    var notesText: String {
        let note = notes.split(whereSeparator: \.isNewline).first.map(String.init)
        let video = hasVideo ? "▶︎ " + videoText : nil
        let parts = [note, video].compactMap { $0 }
        return parts.isEmpty ? L("None") : parts.joined(separator: " · ")
    }

    var videoText: String {
        let parts = [videoLink.flatMap(VideoLink.displayHost),
                     videoFile != nil ? (videoFileTitle ?? L("Video file")) : nil].compactMap { $0 }
        return parts.isEmpty ? L("None") : parts.joined(separator: " + ")
    }
}
