import Foundation
import Testing
@testable import TaskTracker

@MainActor
struct ScheduleTests {
    let start = Day(year: 2026, month: 11, day: 9)   // Monday

    @Test func dailyRespectsStartAndEnd() {
        let s = TaskSchedule(kind: .daily)
        #expect(!s.isScheduled(on: start.adding(days: -1), start: start, end: nil))
        #expect(s.isScheduled(on: start, start: start, end: nil))
        #expect(s.isScheduled(on: start.adding(days: 5), start: start, end: start.adding(days: 5)))
        #expect(!s.isScheduled(on: start.adding(days: 6), start: start, end: start.adding(days: 5)))
    }

    @Test func everyOtherDay() {
        var s = TaskSchedule(kind: .interval)
        s.intervalDays = 2
        let hits = (0..<6).map { s.isScheduled(on: start.adding(days: $0), start: start, end: nil) }
        #expect(hits == [true, false, true, false, true, false])
    }

    @Test func intervalAcrossMonthBoundary() {
        var s = TaskSchedule(kind: .interval)
        s.intervalDays = 3
        #expect(!s.isScheduled(on: Day(year: 2026, month: 12, day: 2), start: start, end: nil)) // +23 days
        #expect(s.isScheduled(on: Day(year: 2026, month: 12, day: 3), start: start, end: nil))  // +24 days
        #expect(s.isScheduled(on: start.adding(days: 30), start: start, end: nil))
    }

    @Test func weekdays() {
        var s = TaskSchedule(kind: .weekdays)
        s.weekdays = [2, 4, 6]   // Mon, Wed, Fri
        let hits = (0..<7).map { s.isScheduled(on: start.adding(days: $0), start: start, end: nil) }
        #expect(hits == [true, false, true, false, true, false, false])
    }

    @Test func monthDaysFallBackToLastDay() {
        var s = TaskSchedule(kind: .monthDays)
        s.monthDays = [31]
        #expect(s.isScheduled(on: Day(year: 2026, month: 11, day: 30), start: start, end: nil))
        #expect(!s.isScheduled(on: Day(year: 2026, month: 12, day: 30), start: start, end: nil))
        #expect(s.isScheduled(on: Day(year: 2026, month: 12, day: 31), start: start, end: nil))
        #expect(s.isScheduled(on: Day(year: 2027, month: 2, day: 28), start: start, end: nil))
    }

    @Test func specificDatesIgnoreStart() {
        var s = TaskSchedule(kind: .dates)
        let d = Day(year: 2026, month: 11, day: 1)
        s.dates = [d]
        #expect(s.isScheduled(on: d, start: start, end: nil))
        #expect(!s.isScheduled(on: d.adding(days: 1), start: start, end: nil))
    }

    @Test func dayRoundTrips() {
        let d = Day(year: 2026, month: 3, day: 29)
        #expect(Day(d.date) == d)
        #expect(Day(key: d.key) == d)
        #expect(Day(components: d.dateComponents()) == d)
        #expect(d.adding(days: 3) == Day(year: 2026, month: 4, day: 1))
    }
}

@MainActor
struct VideoTests {
    @Test func linkNormalization() {
        #expect(VideoLink.normalized("youtu.be/abc123")?.absoluteString == "https://youtu.be/abc123")
        #expect(VideoLink.normalized("  https://www.youtube.com/watch?v=x ")?.host() == "www.youtube.com")
        #expect(VideoLink.displayHost("https://www.youtube.com/watch?v=x") == "youtube.com")
        #expect(VideoLink.normalized("not a link") == nil)
        #expect(VideoLink.normalized("hello") == nil)
        #expect(VideoLink.normalized("") == nil)
    }

    @Test func oldSavedTasksStillDecode() throws {
        // Data saved before video fields existed must keep loading.
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(TaskItem(title: "Old"))) as! [String: Any]
        json["videoLink"] = nil
        json["videoFile"] = nil
        json["videoFileTitle"] = nil
        let task = try JSONDecoder().decode(TaskItem.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(task.title == "Old")
        #expect(!task.hasVideo)
    }

    @Test func storeTrimsAndClearsLink() {
        let store = TaskStore(inMemory: true)
        var task = TaskItem(title: "Yoga")
        task.videoLink = "  youtube.com/watch?v=abc  "
        store.upsert(task)
        #expect(store.task(task.id)?.videoLink == "youtube.com/watch?v=abc")
        #expect(store.task(task.id)?.hasVideo == true)
        task.videoLink = "   "
        store.upsert(task)
        #expect(store.task(task.id)?.videoLink == nil)
    }
}

@MainActor
struct TodoAndMeditationTests {
    @Test func oldSaveFileWithoutTodosStillLoads() throws {
        // A file saved before to-dos and meditations existed has only these keys.
        let json = #"{"tasks":[],"progress":{},"sessions":{},"profile":{"name":"Eugene","language":"ru","onboarded":true,"usageDays":[]}}"#
        let data = try JSONDecoder().decode(AppData.self, from: Data(json.utf8))
        #expect(data.profile.name == "Eugene")
        #expect(data.profile.gender == .female)   // default when older saves have no gender
        #expect(data.todos.isEmpty)
        #expect(data.meditations.isEmpty)
    }

    @Test func todosSortAndToggle() {
        let store = TaskStore(inMemory: true)
        let today = Day.today
        store.upsertTodo(TodoItem(title: " Later ", day: today.adding(days: 2)))
        store.upsertTodo(TodoItem(title: "Now", day: today))
        #expect(store.todos.map(\.title) == ["Now", "Later"])
        #expect(store.openTodoCount == 2)

        let now = store.todos[0]
        store.toggleTodo(now.id)
        #expect(store.todo(now.id)?.isDone == true)
        #expect(store.todos.last?.id == now.id)   // done items go last
        store.deleteTodo(now.id)
        #expect(store.todos.count == 1)
    }

    @Test func meditationItemTypes() {
        #expect(MeditationItem(title: "a", storedFile: "x.mp4").isPlayable)
        #expect(MeditationItem(title: "a", storedFile: "x.m4a").isPlayable)
        #expect(!MeditationItem(title: "a", storedFile: "x.pdf").isPlayable)
        #expect(MeditationItem(title: "a", link: "https://youtu.be/x").symbol == "play.rectangle.fill")
        #expect(MeditationItem(title: "a", link: "example.com").linkURL?.host() == "example.com")
    }

    @Test func meditationUpsertAndDelete() {
        let store = TaskStore(inMemory: true)
        var m = Meditation(title: "  Morning calm ")
        m.items = [MeditationItem(title: "Guide", link: "https://example.com/guide")]
        store.upsertMeditation(m)
        #expect(store.meditation(m.id)?.title == "Morning calm")
        #expect(store.meditations.first?.items.count == 1)
        store.deleteMeditation(m.id)
        #expect(store.meditations.isEmpty)
    }
}

@MainActor
struct QuoteTests {
    @Test func threeQuotesByDifferentAuthorsEveryDay() {
        var day = Day(year: 2026, month: 1, day: 1)
        var firstQuotes = Set<String>()
        for _ in 0..<730 {
            for russian in [true, false] {
                let quotes = QuoteCard.quotes(for: day, russian: russian)
                #expect(quotes.count == 3)
                #expect(Set(quotes.map(\.author)).count == 3)
                if russian { firstQuotes.insert(quotes[0].text) }
            }
            day = day.adding(days: 1)
        }
        #expect(firstQuotes.count == QuoteCard.russian.count)   // every Russian quote leads some day
    }
}

@MainActor
struct StoreTests {
    @Test func completionAndStreak() {
        let store = TaskStore(inMemory: true)
        var task = TaskItem(title: "Read")
        task.startDay = Day.today.adding(days: -3)
        store.upsert(task)
        let today = Day.today
        #expect(store.status(task, today) == .pending)
        #expect(store.status(task, today.adding(days: -1)) == .missed)

        store.complete(task, on: today.adding(days: -2))
        store.complete(task, on: today.adding(days: -1))
        #expect(store.currentStreak(task) == 2)   // today pending doesn't break it
        store.complete(task, on: today)
        #expect(store.currentStreak(task) == 3)
        #expect(store.bestStreak(task) == 3)

        store.toggle(task, on: today)   // undo
        #expect(store.status(task, today) == .pending)
    }

    @Test func goalCountsAndSkip() {
        let store = TaskStore(inMemory: true)
        var task = TaskItem(title: "Water")
        task.goalPerDay = 2
        store.upsert(task)
        store.complete(task)
        #expect(store.status(task, .today) == .partial)
        store.complete(task)
        #expect(store.status(task, .today) == .done)
        store.reset(task, on: .today)
        store.toggleSkip(task, on: .today)
        #expect(store.status(task, .today) == .skipped)
    }

    @Test func timerAddsSeconds() {
        let store = TaskStore(inMemory: true)
        let task = TaskItem(title: "Run")
        store.upsert(task)
        store.start(task)
        #expect(store.sessionStart(task) != nil)
        store.complete(task)
        #expect(store.sessionStart(task) == nil)
        #expect(store.status(task, .today) == .done)
    }
}
