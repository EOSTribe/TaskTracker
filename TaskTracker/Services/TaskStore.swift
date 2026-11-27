import Foundation
import Observation

enum Gender: String, Codable, CaseIterable, Identifiable {
    case female, male
    var id: String { rawValue }
    var title: String { self == .female ? L("Female") : L("Male") }
    /// Avatar image in the asset catalog.
    var avatar: String { self == .female ? "AvatarFemale" : "AvatarMale" }
}

struct Profile: Codable, Hashable {
    var name: String = ""
    var language: AppLanguage = .system
    var onboarded = false
    var usageDays: Set<Day> = []
    var gender: Gender = .female

    init() {}

    /// Missing keys fall back to defaults, so profiles saved before `gender` existed keep loading.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        language = try c.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .system
        onboarded = try c.decodeIfPresent(Bool.self, forKey: .onboarded) ?? false
        usageDays = try c.decodeIfPresent(Set<Day>.self, forKey: .usageDays) ?? []
        gender = try c.decodeIfPresent(Gender.self, forKey: .gender) ?? .female
    }
}

/// Everything the app stores. Persisted as a single JSON file on the device.
struct AppData: Codable {
    /// Habits (the model type is still called TaskItem).
    var tasks: [TaskItem] = []
    /// Keyed by "<task uuid>|<yyyy-mm-dd>".
    var progress: [String: DayProgress] = [:]
    /// Running timers: task uuid string -> start time.
    var sessions: [String: Date] = [:]
    var profile = Profile()
    var todos: [TodoItem] = []
    var meditations: [Meditation] = []

    init() {}

    /// Missing keys fall back to defaults, so data saved by older versions keeps loading.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tasks = try c.decodeIfPresent([TaskItem].self, forKey: .tasks) ?? []
        progress = try c.decodeIfPresent([String: DayProgress].self, forKey: .progress) ?? [:]
        sessions = try c.decodeIfPresent([String: Date].self, forKey: .sessions) ?? [:]
        profile = try c.decodeIfPresent(Profile.self, forKey: .profile) ?? Profile()
        todos = try c.decodeIfPresent([TodoItem].self, forKey: .todos) ?? []
        meditations = try c.decodeIfPresent([Meditation].self, forKey: .meditations) ?? []
    }
}

struct PeriodStats {
    var success = 0
    var missed = 0
    var skipped = 0
    var completions = 0
    var seconds = 0
}

@Observable
final class TaskStore {
    static let shared = TaskStore()

    private(set) var data: AppData
    @ObservationIgnored private let fileURL: URL?
    @ObservationIgnored private var reminderRefresh: Task<Void, Never>?

    init(inMemory: Bool = false) {
        if inMemory {
            fileURL = nil
            data = AppData()
        } else {
            let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent("tasktracker.json")
            fileURL = url
            if let raw = try? Data(contentsOf: url),
               let decoded = try? JSONDecoder().decode(AppData.self, from: raw) {
                data = decoded
            } else {
                data = AppData()
            }
        }
        Localizer.shared.language = data.profile.language
        if fileURL != nil {
            MediaStore.prune(keeping: Set(data.tasks.compactMap(\.videoFile) + data.meditations.flatMap(\.storedFiles)))
        }
    }

    // MARK: Persistence

    private func save() {
        guard let fileURL else { return }
        do {
            let encoded = try JSONEncoder().encode(data)
            try encoded.write(to: fileURL, options: [.atomic, .completeFileProtection])
        } catch {
            print("TaskStore save failed: \(error)")
        }
    }

    private func mutate(refreshReminders: Bool = true, _ body: (inout AppData) -> Void) {
        body(&data)
        save()
        if refreshReminders { scheduleReminderRefresh() }
    }

    func scheduleReminderRefresh() {
        reminderRefresh?.cancel()
        reminderRefresh = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard let self, !Task.isCancelled else { return }
            await NotificationManager.shared.reschedule(store: self)
        }
    }

    // MARK: Profile

    var profile: Profile { data.profile }

    func setName(_ name: String) {
        mutate(refreshReminders: false) { $0.profile.name = name }
    }

    func setGender(_ gender: Gender) {
        mutate(refreshReminders: false) { $0.profile.gender = gender }
    }

    func setLanguage(_ lang: AppLanguage) {
        Localizer.shared.language = lang
        mutate { $0.profile.language = lang }   // reminders are re-generated in the new language
    }

    func finishOnboarding() {
        mutate(refreshReminders: false) { $0.profile.onboarded = true }
    }

    func markUsageToday() {
        let today = Day.today
        guard !data.profile.usageDays.contains(today) else { return }
        mutate(refreshReminders: false) { $0.profile.usageDays.insert(today) }
    }

    // MARK: Tasks

    var activeTasks: [TaskItem] {
        data.tasks.filter { !$0.isArchived }.sorted { $0.sortKey < $1.sortKey }
    }

    var archivedTasks: [TaskItem] {
        data.tasks.filter(\.isArchived).sorted { $0.title.lowercased() < $1.title.lowercased() }
    }

    func task(_ id: UUID) -> TaskItem? { data.tasks.first { $0.id == id } }

    func tasks(on day: Day) -> [TaskItem] {
        activeTasks.filter { $0.isScheduled(on: day) }
    }

    func upsert(_ task: TaskItem) {
        var t = task
        t.title = t.title.trimmingCharacters(in: .whitespacesAndNewlines)
        t.reminders = Array(Set(t.reminders)).sorted()
        t.videoLink = t.videoLink?.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.videoLink?.isEmpty == true { t.videoLink = nil }
        if let old = self.task(t.id)?.videoFile, old != t.videoFile { MediaStore.delete(old) }
        mutate { data in
            if let i = data.tasks.firstIndex(where: { $0.id == t.id }) {
                data.tasks[i] = t
            } else {
                data.tasks.append(t)
            }
        }
    }

    func updateNotes(_ id: UUID, _ notes: String) {
        mutate(refreshReminders: false) { data in
            if let i = data.tasks.firstIndex(where: { $0.id == id }) { data.tasks[i].notes = notes }
        }
    }

    func setArchived(_ id: UUID, _ archived: Bool) {
        mutate { data in
            if let i = data.tasks.firstIndex(where: { $0.id == id }) { data.tasks[i].isArchived = archived }
            data.sessions[id.uuidString] = nil
        }
        NotificationManager.shared.cancelTimer(taskID: id)
    }

    func delete(_ id: UUID) {
        MediaStore.delete(task(id)?.videoFile)
        let prefix = id.uuidString + "|"
        mutate { data in
            data.tasks.removeAll { $0.id == id }
            data.progress = data.progress.filter { !$0.key.hasPrefix(prefix) }
            data.sessions[id.uuidString] = nil
        }
        NotificationManager.shared.cancelTimer(taskID: id)
    }

    // MARK: To-dos

    /// Open to-dos first (by date), then completed ones (most recent first).
    var todos: [TodoItem] {
        data.todos.sorted { a, b in
            if a.isDone != b.isDone { return !a.isDone }
            if a.isDone { return (a.doneAt ?? a.createdAt) > (b.doneAt ?? b.createdAt) }
            if a.day != b.day { return a.day < b.day }
            return a.createdAt < b.createdAt
        }
    }

    var openTodoCount: Int { data.todos.filter { !$0.isDone }.count }

    func todo(_ id: UUID) -> TodoItem? { data.todos.first { $0.id == id } }

    func todos(on day: Day) -> [TodoItem] { todos.filter { $0.day == day } }

    func upsertTodo(_ todo: TodoItem) {
        var t = todo
        t.title = t.title.trimmingCharacters(in: .whitespacesAndNewlines)
        t.notes = t.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        mutate(refreshReminders: false) { data in
            if let i = data.todos.firstIndex(where: { $0.id == t.id }) { data.todos[i] = t } else { data.todos.append(t) }
        }
    }

    func toggleTodo(_ id: UUID) {
        mutate(refreshReminders: false) { data in
            guard let i = data.todos.firstIndex(where: { $0.id == id }) else { return }
            data.todos[i].isDone.toggle()
            data.todos[i].doneAt = data.todos[i].isDone ? Date() : nil
        }
    }

    func deleteTodo(_ id: UUID) {
        mutate(refreshReminders: false) { $0.todos.removeAll { $0.id == id } }
    }

    // MARK: Meditations

    var meditations: [Meditation] { data.meditations.sorted { $0.createdAt < $1.createdAt } }

    func meditation(_ id: UUID) -> Meditation? { data.meditations.first { $0.id == id } }

    func upsertMeditation(_ meditation: Meditation) {
        var m = meditation
        m.title = m.title.trimmingCharacters(in: .whitespacesAndNewlines)
        // Files removed from the folder are deleted from the app's storage.
        let kept = Set(m.storedFiles)
        self.meditation(m.id)?.storedFiles.filter { !kept.contains($0) }.forEach(MediaStore.delete)
        mutate(refreshReminders: false) { data in
            if let i = data.meditations.firstIndex(where: { $0.id == m.id }) { data.meditations[i] = m } else { data.meditations.append(m) }
        }
    }

    func deleteMeditation(_ id: UUID) {
        meditation(id)?.storedFiles.forEach(MediaStore.delete)
        mutate(refreshReminders: false) { $0.meditations.removeAll { $0.id == id } }
    }

    // MARK: Progress

    private func key(_ id: UUID, _ day: Day) -> String { "\(id.uuidString)|\(day.key)" }

    func progress(_ task: TaskItem, _ day: Day) -> DayProgress {
        data.progress[key(task.id, day)] ?? DayProgress()
    }

    func status(_ task: TaskItem, _ day: Day, today: Day = .today) -> DayStatus {
        guard task.isScheduled(on: day) else {
            // Completions on unscheduled days still count as done.
            return progress(task, day).count >= task.goalPerDay ? .done : .notScheduled
        }
        let p = progress(task, day)
        if p.count >= max(1, task.goalPerDay) { return .done }
        if p.skipped { return .skipped }
        if day < today { return .missed }
        if p.count > 0 { return .partial }
        return .pending
    }

    func isDone(_ task: TaskItem, _ day: Day) -> Bool { status(task, day) == .done }

    /// Records one completion. Adds timer time if a timer was running.
    func complete(_ task: TaskItem, on day: Day = .today) {
        let k = key(task.id, day)
        let sessionStart = data.sessions[task.id.uuidString]
        mutate { data in
            var p = data.progress[k] ?? DayProgress()
            p.count = min(p.count + 1, max(1, task.goalPerDay))
            p.skipped = false
            if let sessionStart, day == .today {
                p.seconds += Int(Date().timeIntervalSince(sessionStart))
                data.sessions[task.id.uuidString] = nil
            }
            data.progress[k] = p
        }
        if sessionStart != nil { NotificationManager.shared.cancelTimer(taskID: task.id) }
        if isDone(task, day), day == .today {
            NotificationManager.shared.clearDelivered(taskID: task.id, day: day)
        }
    }

    /// Removes one completion.
    func undoCompletion(_ task: TaskItem, on day: Day) {
        let k = key(task.id, day)
        mutate { data in
            var p = data.progress[k] ?? DayProgress()
            p.count = max(0, p.count - 1)
            data.progress[k] = p
        }
    }

    /// Tap on the completion circle: completes, or undoes one step when already done.
    func toggle(_ task: TaskItem, on day: Day) {
        if isDone(task, day) { undoCompletion(task, on: day) } else { complete(task, on: day) }
    }

    func toggleSkip(_ task: TaskItem, on day: Day) {
        let k = key(task.id, day)
        mutate { data in
            var p = data.progress[k] ?? DayProgress()
            p.skipped.toggle()
            if p.skipped { p.count = 0 }
            data.progress[k] = p
        }
    }

    func reset(_ task: TaskItem, on day: Day) {
        let k = key(task.id, day)
        mutate { data in
            var p = data.progress[k] ?? DayProgress()
            p.count = 0
            p.skipped = false
            data.progress[k] = p
        }
    }

    // MARK: Timer

    func sessionStart(_ task: TaskItem) -> Date? { data.sessions[task.id.uuidString] }

    func start(_ task: TaskItem) {
        let now = Date()
        mutate(refreshReminders: false) { $0.sessions[task.id.uuidString] = now }
        if task.durationMinutes > 0 {
            NotificationManager.shared.scheduleTimer(task: task,
                                                     fireAt: now.addingTimeInterval(TimeInterval(task.durationMinutes * 60)))
        }
    }

    func cancelTimer(_ task: TaskItem) {
        mutate(refreshReminders: false) { $0.sessions[task.id.uuidString] = nil }
        NotificationManager.shared.cancelTimer(taskID: task.id)
    }

    // MARK: Statistics

    /// Consecutive scheduled days completed. Today counts only when done; skipped days don't break the streak.
    func currentStreak(_ task: TaskItem) -> Int {
        let today = Day.today
        var day = today
        var streak = 0
        for _ in 0..<3650 {
            if day < task.startDay && task.schedule.kind != .dates { break }
            switch status(task, day, today: today) {
            case .done: streak += 1
            case .missed: return streak
            case .partial, .pending:
                if day != today { return streak }
            case .skipped, .notScheduled: break
            }
            day = day.adding(days: -1)
        }
        return streak
    }

    func bestStreak(_ task: TaskItem) -> Int {
        let today = Day.today
        var start = task.startDay
        if task.schedule.kind == .dates, let first = task.schedule.dates.min(), first < start { start = first }
        var best = 0, run = 0
        var day = start
        while day <= today {
            switch status(task, day, today: today) {
            case .done: run += 1; best = max(best, run)
            case .missed: run = 0
            default: break
            }
            day = day.adding(days: 1)
        }
        return best
    }

    func stats(_ task: TaskItem, from: Day, to: Day) -> PeriodStats {
        var s = PeriodStats()
        let today = Day.today
        var day = from
        while day <= to {
            let p = progress(task, day)
            s.completions += p.count
            s.seconds += p.seconds
            switch status(task, day, today: today) {
            case .done: s.success += 1
            case .missed: s.missed += 1
            case .skipped: s.skipped += 1
            default: break
            }
            day = day.adding(days: 1)
        }
        return s
    }

    /// (done, total) for habits plus to-dos on a day, for the calendar strip.
    func calendarTotals(_ day: Day) -> (done: Int, scheduled: Int) {
        let habits = dayTotals(day)
        let list = data.todos.filter { $0.day == day }
        return (habits.done + list.filter(\.isDone).count, habits.scheduled + list.count)
    }

    /// (done, scheduled) for all active tasks on a given day.
    func dayTotals(_ day: Day) -> (done: Int, scheduled: Int) {
        let list = tasks(on: day)
        let done = list.filter { isDone($0, day) }.count
        return (done, list.count)
    }

    /// Share of scheduled tasks completed over the last `days` days, including today.
    func completionRate(lastDays days: Int) -> Double {
        var done = 0, scheduled = 0
        let today = Day.today
        for offset in 0..<days {
            let d = today.adding(days: -offset)
            let t = dayTotals(d)
            done += t.done
            scheduled += t.scheduled
        }
        return scheduled == 0 ? 0 : Double(done) / Double(scheduled)
    }

    var totalSeconds: Int { data.progress.values.reduce(0) { $0 + $1.seconds } }
    var totalCompletions: Int { data.progress.values.reduce(0) { $0 + $1.count } }

    func secondsOn(_ day: Day) -> Int {
        let suffix = "|" + day.key
        return data.progress.filter { $0.key.hasSuffix(suffix) }.values.reduce(0) { $0 + $1.seconds }
    }
}
