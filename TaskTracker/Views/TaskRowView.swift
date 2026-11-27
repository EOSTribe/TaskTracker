import SwiftUI

/// Circle that shows progress toward the daily goal; tap to complete.
struct CompletionButton: View {
    let task: TaskItem
    let day: Day
    @Environment(TaskStore.self) private var store

    var body: some View {
        let status = store.status(task, day)
        let count = store.progress(task, day).count
        let goal = max(1, task.goalPerDay)
        let color = task.color.color

        Button {
            withAnimation(.snappy) { store.toggle(task, on: day) }
        } label: {
            ZStack {
                Circle().stroke(color.opacity(0.18), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: CGFloat(count) / CGFloat(goal))
                    .stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                switch status {
                case .done:
                    Circle().fill(color)
                    Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(.white)
                case .skipped:
                    Image(systemName: "arrow.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.inkSecondary)
                default:
                    if goal > 1 {
                        Text("\(count)/\(goal)").font(.system(size: 11, weight: .semibold)).foregroundStyle(color)
                    }
                }
            }
            .frame(width: 34, height: 34)
            .padding(4)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: status == .done) { _, new in new }
        .accessibilityLabel(status == .done ? L("Done") : L("Mark as done"))
    }
}

/// A task in a day list: icon, title, details, timer/start button and completion circle.
struct TaskRowView: View {
    let task: TaskItem
    let day: Day
    @Environment(TaskStore.self) private var store

    private var isToday: Bool { day == .today }

    var body: some View {
        let status = store.status(task, day)
        let running = isToday ? store.sessionStart(task) : nil

        HStack(spacing: 12) {
            NavigationLink(value: task.id) {
                HStack(spacing: 12) {
                    IconTile(symbol: task.icon, color: task.color.color, size: 42)
                        .opacity(status == .done ? 0.55 : 1)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(task.title)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Color.ink)
                            .strikethrough(status == .done, color: Color.inkSecondary)
                            .lineLimit(2)
                        if let running {
                            TimerLabel(start: running, durationMinutes: task.durationMinutes, color: task.color.color)
                        } else {
                            Text(subtitle(status))
                                .font(.footnote)
                                .foregroundStyle(Color.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isToday && running == nil && status != .done && status != .skipped {
                Button {
                    withAnimation(.snappy) { store.start(task) }
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(task.color.color)
                        .frame(width: 34, height: 34)
                        .background(task.color.color.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Start"))
            }

            if task.hasVideo && isToday && status != .done && status != .skipped {
                VideoRowButton(task: task)
            }

            CompletionButton(task: task, day: day)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contextMenu { menu(status: status, running: running != nil) }
    }

    private func subtitle(_ status: DayStatus) -> String {
        var parts: [String] = []
        if status == .skipped { parts.append(L("Skipped")) }
        if status == .missed { parts.append(L("Not done")) }
        if task.durationMinutes > 0 { parts.append(Fmt.duration(task.durationMinutes)) }
        if task.goalPerDay > 1 { parts.append(task.goalText) }
        if let r = task.reminders.min() { parts.append(r.formatted) }
        else if !task.timesOfDay.isEmpty { parts.append(task.timesOfDayText) }
        if parts.isEmpty { parts.append(task.schedule.summary) }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private func menu(status: DayStatus, running: Bool) -> some View {
        if status != .done {
            Button(L("Mark as done"), systemImage: "checkmark.circle") { store.complete(task, on: day) }
        }
        if isToday && !running && status != .done {
            Button(L("Start"), systemImage: "play") { store.start(task) }
        }
        if running {
            Button(L("Cancel timer"), systemImage: "stop", role: .destructive) { store.cancelTimer(task) }
        }
        Button(status == .skipped ? L("Undo skip") : L("Skip"), systemImage: "arrow.right.circle") {
            store.toggleSkip(task, on: day)
        }
        if store.progress(task, day).count > 0 || status == .skipped {
            Button(L("Reset"), systemImage: "arrow.uturn.backward") { store.reset(task, on: day) }
        }
    }
}

/// Live elapsed time "05:12 / 20:00".
struct TimerLabel: View {
    let start: Date
    let durationMinutes: Int
    let color: Color

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let elapsed = Int(ctx.date.timeIntervalSince(start))
            let total = durationMinutes * 60
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 7, height: 7)
                    .opacity(elapsed % 2 == 0 ? 1 : 0.35)
                Text(total > 0 ? "\(Fmt.clock(elapsed)) / \(Fmt.clock(total))" : Fmt.clock(elapsed))
                    .monospacedDigit()
                if total > 0 && elapsed >= total {
                    Text(L("Time's up!")).fontWeight(.semibold)
                }
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(color)
        }
    }
}

/// Empty-state card.
struct EmptyStateCard: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 34)).foregroundStyle(Color.lavender)
            Text(title).font(.headline).foregroundStyle(Color.ink)
            Text(message).font(.subheadline).foregroundStyle(Color.inkSecondary).multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.borderedProminent)
                    .tint(Color.ink)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 16)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
