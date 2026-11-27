import Foundation
import Observation
import UIKit
import UserNotifications

/// Local notifications: scheduled task reminders, timer-finished alerts and the "Done" action.
///
/// iOS allows at most 64 pending local notifications per app, so reminders are scheduled as
/// one-shot notifications for the nearest upcoming occurrences and re-generated every time
/// the app becomes active or a task changes. Today's reminders are skipped once a task is done.
@Observable
final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()

    private(set) var authorization: UNAuthorizationStatus = .notDetermined

    @ObservationIgnored private let center = UNUserNotificationCenter.current()
    nonisolated private static let reminderPrefix = "rem|"
    nonisolated private static let timerPrefix = "timer|"
    nonisolated private static let category = "TASK"
    nonisolated private static let completeAction = "COMPLETE"
    nonisolated private static let maxReminders = 60   // keep a few slots free for timers
    nonisolated private static let horizonDays = 45

    func configure() {
        center.delegate = self
        registerCategories()
        Task { await refreshAuthorization() }
    }

    private func registerCategories() {
        let done = UNNotificationAction(identifier: Self.completeAction,
                                        title: L("Mark as done"),
                                        options: [],
                                        icon: UNNotificationActionIcon(systemImageName: "checkmark.circle"))
        let cat = UNNotificationCategory(identifier: Self.category, actions: [done], intentIdentifiers: [])
        center.setNotificationCategories([cat])
    }

    func refreshAuthorization() async {
        authorization = await center.notificationSettings().authorizationStatus
    }

    var isAllowed: Bool {
        authorization == .authorized || authorization == .provisional || authorization == .ephemeral
    }

    @discardableResult
    func requestAuthorization() async -> Bool {
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        await refreshAuthorization()
        if granted { await reschedule(store: TaskStore.shared) }
        return granted
    }

    func openSystemSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: Reminders

    func reschedule(store: TaskStore) async {
        await refreshAuthorization()
        registerCategories()   // action title follows the app language
        guard isAllowed else { return }

        let pending = await center.pendingNotificationRequests()
        let old = pending.map(\.identifier).filter { $0.hasPrefix(Self.reminderPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: old)

        let now = Date()
        let today = Day.today
        var candidates: [(date: Date, task: TaskItem, day: Day, time: ReminderTime)] = []
        for task in store.activeTasks where !task.reminders.isEmpty {
            var day = today
            for _ in 0..<Self.horizonDays {
                if task.isScheduled(on: day), !(day == today && store.isDone(task, day)) {
                    for r in task.reminders {
                        let fire = r.date(on: day)
                        if fire > now { candidates.append((fire, task, day, r)) }
                    }
                }
                day = day.adding(days: 1)
            }
        }
        candidates.sort { $0.date < $1.date }

        for c in candidates.prefix(Self.maxReminders) {
            let content = UNMutableNotificationContent()
            content.title = c.task.title
            content.body = c.task.durationMinutes > 0
                ? LF("Time for your habit · %@", Fmt.duration(c.task.durationMinutes))
                : L("Time for your habit")
            content.sound = .default
            content.categoryIdentifier = Self.category
            content.threadIdentifier = c.task.id.uuidString
            content.userInfo = ["taskID": c.task.id.uuidString, "day": c.day.key]

            var comps = DateComponents(year: c.day.year, month: c.day.month, day: c.day.day,
                                       hour: c.time.hour, minute: c.time.minute)
            comps.calendar = Day.calendar
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let id = "\(Self.reminderPrefix)\(c.task.id.uuidString)|\(c.day.key)|\(c.time.id)"
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    func clearDelivered(taskID: UUID, day: Day) {
        let prefix = "\(Self.reminderPrefix)\(taskID.uuidString)|\(day.key)"
        Task {
            let delivered = await center.deliveredNotifications()
            let ids = delivered.map(\.request.identifier).filter { $0.hasPrefix(prefix) }
            center.removeDeliveredNotifications(withIdentifiers: ids)
        }
    }

    // MARK: Timer

    func scheduleTimer(task: TaskItem, fireAt: Date) {
        guard isAllowed else { return }
        let content = UNMutableNotificationContent()
        content.title = L("Time's up!")
        content.body = LF("%@ — %@ done. Mark it as completed?", task.title, Fmt.duration(task.durationMinutes))
        content.sound = .default
        content.categoryIdentifier = Self.category
        content.userInfo = ["taskID": task.id.uuidString, "day": Day.today.key]
        let interval = max(1, fireAt.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        center.add(UNNotificationRequest(identifier: Self.timerPrefix + task.id.uuidString,
                                         content: content, trigger: trigger))
    }

    func cancelTimer(taskID: UUID) {
        center.removePendingNotificationRequests(withIdentifiers: [Self.timerPrefix + taskID.uuidString])
    }

    // MARK: UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == Self.completeAction else { return }
        let info = response.notification.request.content.userInfo
        guard let idString = info["taskID"] as? String, let id = UUID(uuidString: idString) else { return }
        let dayKey = info["day"] as? String
        await MainActor.run {
            let store = TaskStore.shared
            guard let task = store.task(id) else { return }
            let day = dayKey.flatMap(Day.init(key:)) ?? .today
            if !store.isDone(task, day) { store.complete(task, on: day) }
        }
    }
}

extension Day {
    nonisolated init?(key: String) {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }
}
