import Foundation
import Observation

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case system, en, ru
    var id: String { rawValue }
}

/// Lightweight in-app localization (English / Russian) that can be switched at runtime.
/// Because it is `@Observable`, any SwiftUI view calling `L(...)` re-renders when the language changes.
@Observable
final class Localizer {
    static let shared = Localizer()

    var language: AppLanguage = .system

    var isRussian: Bool {
        switch language {
        case .ru: true
        case .en: false
        case .system: Locale.preferredLanguages.first?.hasPrefix("ru") ?? false
        }
    }

    var locale: Locale {
        if isRussian { return Locale(identifier: "ru_RU") }
        if Locale.current.language.languageCode?.identifier == "en" { return Locale.current }
        return Locale(identifier: "en_US")
    }

    var calendar: Calendar {
        var cal = Day.calendar
        cal.locale = locale
        return cal
    }

    func string(_ key: String) -> String {
        guard isRussian else { return key }
        return RussianStrings.table[key] ?? key
    }
}

/// Localize an English source string.
func L(_ key: String) -> String { Localizer.shared.string(key) }

/// Localize a format string (e.g. "Every %d days") and fill it in.
func LF(_ key: String, _ args: CVarArg...) -> String {
    String(format: L(key), locale: Localizer.shared.locale, arguments: args)
}

/// Pluralized count, e.g. "3 days" / "3 дня".
func plural(_ n: Int, en: (String, String), ru: (String, String, String)) -> String {
    if Localizer.shared.isRussian {
        let m10 = n % 10, m100 = n % 100
        let word: String
        if m10 == 1 && m100 != 11 { word = ru.0 }
        else if (2...4).contains(m10) && !(12...14).contains(m100) { word = ru.1 }
        else { word = ru.2 }
        return "\(n) \(word)"
    }
    return "\(n) \(n == 1 ? en.0 : en.1)"
}

enum Fmt {
    static func days(_ n: Int) -> String { plural(n, en: ("day", "days"), ru: ("день", "дня", "дней")) }
    static func times(_ n: Int) -> String { plural(n, en: ("time", "times"), ru: ("раз", "раза", "раз")) }
    static func minutes(_ n: Int) -> String { plural(n, en: ("min", "min"), ru: ("минута", "минуты", "минут")) }
    static func items(_ n: Int) -> String { plural(n, en: ("item", "items"), ru: ("материал", "материала", "материалов")) }

    /// Compact duration: "20 min", "1 h 30 min" / "20 мин", "1 ч 30 мин".
    static func duration(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        let hs = L("h"), ms = L("min")
        if h > 0 && m > 0 { return "\(h) \(hs) \(m) \(ms)" }
        if h > 0 { return "\(h) \(hs)" }
        return "\(m) \(ms)"
    }

    static func clock(_ seconds: Int) -> String {
        let s = max(0, seconds)
        if s >= 3600 { return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) }
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    static func date(_ day: Day, _ style: Date.FormatStyle) -> String {
        day.date.formatted(style.locale(Localizer.shared.locale))
    }

    /// "Monday, 9 November"
    static func longDay(_ day: Day) -> String {
        date(day, .dateTime.weekday(.wide).day().month(.wide)).capitalizedFirst
    }

    /// "Today", "Tomorrow", "Yesterday", or "Mon, 9 Nov".
    static func relativeDay(_ day: Day) -> String {
        let today = Day.today
        if day == today { return L("Today") }
        if day == today.adding(days: 1) { return L("Tomorrow") }
        if day == today.adding(days: -1) { return L("Yesterday") }
        return shortDay(day)
    }

    /// "Mon, 9 Nov"
    static func shortDay(_ day: Day) -> String {
        date(day, .dateTime.weekday(.abbreviated).day().month(.abbreviated)).capitalizedFirst
    }

    /// "November 2026"
    static func monthYear(_ day: Day) -> String {
        let style = Date.FormatStyle.dateTime.month(.wide).year()
        if Localizer.shared.isRussian {
            // Standalone month name ("ноябрь 2026"), not genitive.
            let f = DateFormatter()
            f.locale = Localizer.shared.locale
            f.dateFormat = "LLLL yyyy"
            return f.string(from: day.date).capitalizedFirst
        }
        return date(day, style).capitalizedFirst
    }

    /// Weekday symbols ordered from the locale's first weekday, as (gregorian weekday, short name).
    static func orderedWeekdays(short: Bool = true) -> [(Int, String)] {
        let cal = Localizer.shared.calendar
        let symbols = short ? cal.shortWeekdaySymbols : cal.weekdaySymbols
        let first = cal.firstWeekday
        return (0..<7).map { i in
            let wd = (first - 1 + i) % 7 + 1
            return (wd, symbols[wd - 1].capitalizedFirst)
        }
    }
}
