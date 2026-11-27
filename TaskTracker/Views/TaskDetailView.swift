import SwiftUI

struct TaskDetailView: View {
    let taskID: UUID
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var tab = 0
    @State private var month: Day = Day.today.firstOfMonth
    @State private var showEditor = false
    @State private var confirmDelete = false

    var body: some View {
        Group {
            if let task = store.task(taskID) {
                content(task)
            } else {
                ContentUnavailableView(L("Habit deleted"), systemImage: "trash")
                    .onAppear { dismiss() }
            }
        }
        .background(Color.appBackground)
    }

    private func content(_ task: TaskItem) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 12) {
                        IconTile(symbol: task.icon, color: task.color.color, size: 40)
                        Text(task.title)
                            .font(.system(.title, design: .default).weight(.bold))
                            .foregroundStyle(Color.ink)
                    }
                    Text([task.schedule.summary, task.durationMinutes > 0 ? Fmt.duration(task.durationMinutes) : nil,
                          task.isArchived ? L("Archived") : nil]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSecondary)
                }

                Picker("", selection: $tab) {
                    Label(L("Statistics"), systemImage: "chart.bar").tag(0)
                    Label(L("Notes"), systemImage: "pencil").tag(1)
                }
                .pickerStyle(.segmented)

                if tab == 0 {
                    TodayActionCard(task: task)
                    VideoCard(task: task)
                    StreakCard(task: task)
                    statsGrid(task)
                    MonthCalendarCard(task: task, month: $month)
                } else {
                    NotesEditor(task: task)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(L("Edit")) { showEditor = true }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(task.isArchived ? L("Restore") : L("Archive"), systemImage: "archivebox") {
                        store.setArchived(task.id, !task.isArchived)
                    }
                    Button(L("Delete"), systemImage: "trash", role: .destructive) { confirmDelete = true }
                } label: {
                    Image(systemName: "ellipsis")
                }
            }
        }
        .sheet(isPresented: $showEditor) { TaskEditorView(original: task) }
        .confirmationDialog(L("Delete this habit?"), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(L("Delete"), role: .destructive) { store.delete(task.id) }
        } message: {
            Text(L("The habit and its history will be removed. This cannot be undone."))
        }
    }

    private func statsGrid(_ task: TaskItem) -> some View {
        let s = store.stats(task, from: month, to: month.adding(days: month.daysInMonth - 1))
        return VStack(alignment: .leading, spacing: 10) {
            Text(Fmt.monthYear(month))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.inkSecondary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                StatTile(symbol: "checkmark", title: L("Success"), value: Fmt.days(s.success), tint: .green)
                StatTile(symbol: "xmark", title: L("Not done"), value: Fmt.days(s.missed), tint: .red)
                StatTile(symbol: "arrow.right", title: L("Skipped"), value: Fmt.days(s.skipped), tint: .gray)
                StatTile(symbol: "sum", title: L("Total"), value: Fmt.times(s.completions), tint: Color.lavender)
                if s.seconds > 0 {
                    StatTile(symbol: "timer", title: L("Time"), value: Fmt.duration(s.seconds / 60), tint: .blue)
                }
                StatTile(symbol: "trophy", title: L("Best streak"), value: Fmt.days(store.bestStreak(task)), tint: .orange)
            }
        }
    }
}

/// Start / complete / skip for today, with live timer.
private struct TodayActionCard: View {
    let task: TaskItem
    @Environment(TaskStore.self) private var store

    var body: some View {
        let today = Day.today
        let status = store.status(task, today)
        let running = store.sessionStart(task)
        let p = store.progress(task, today)

        if task.isScheduled(on: today) || p.count > 0, !task.isArchived {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L("Today")).font(.headline).foregroundStyle(Color.ink)
                    Spacer()
                    Text(statusText(status, p))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(status == .done ? .green : Color.inkSecondary)
                }
                if let running {
                    TimerLabel(start: running, durationMinutes: task.durationMinutes, color: task.color.color)
                        .font(.title3)
                }
                HStack(spacing: 10) {
                    if status != .done {
                        if running == nil {
                            Button { store.start(task) } label: {
                                Label(L("Start"), systemImage: "play.fill").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        } else {
                            Button(role: .destructive) { store.cancelTimer(task) } label: {
                                Label(L("Cancel"), systemImage: "stop.fill").frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                        Button { withAnimation { store.complete(task) } } label: {
                            Label(L("Complete"), systemImage: "checkmark").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        Button { withAnimation { store.undoCompletion(task, on: today) } } label: {
                            Label(L("Undo"), systemImage: "arrow.uturn.backward").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .controlSize(.large)
                .tint(task.color.color)
            }
            .card()
        }
    }

    private func statusText(_ s: DayStatus, _ p: DayProgress) -> String {
        switch s {
        case .done: L("Done")
        case .skipped: L("Skipped")
        default: task.goalPerDay > 1 ? "\(p.count) / \(task.goalPerDay)" : L("Not done yet")
        }
    }
}

private struct StreakCard: View {
    let task: TaskItem
    @Environment(TaskStore.self) private var store

    var body: some View {
        let streak = store.currentStreak(task)
        let today = Day.today
        let days = (0..<7).map { today.adding(days: $0 - 6) }
        let names = Dictionary(uniqueKeysWithValues: Fmt.orderedWeekdays())

        VStack(spacing: 14) {
            ZStack {
                Image(systemName: "flame.fill")
                    .font(.system(size: 96))
                    .foregroundStyle(streak > 0
                                     ? AnyShapeStyle(LinearGradient(colors: [.yellow, .orange, .red], startPoint: .top, endPoint: .bottom))
                                     : AnyShapeStyle(Color.gray.opacity(0.5)))
                Text("\(streak)")
                    .font(.system(size: 56, weight: .heavy, design: .rounded))
                    .foregroundStyle(streak > 0 ? Color.ink : Color.gray)
                    .padding(.horizontal, 8)
                    .background(Color.card.opacity(0.85), in: Capsule())
                    .offset(y: 40)
            }
            .padding(.bottom, 30)
            Text(L("Day streak!")).font(.title3.weight(.semibold)).foregroundStyle(Color.ink)
            Text(streak > 0 ? L("Great job! Keep it going day by day.") : L("Everything is ahead. Start today and keep going day by day."))
                .font(.subheadline)
                .foregroundStyle(Color.inkSecondary)
                .multilineTextAlignment(.center)
            HStack {
                ForEach(days) { d in
                    VStack(spacing: 6) {
                        dot(store.status(task, d))
                        Text(names[d.weekday] ?? "").font(.caption2).foregroundStyle(Color.inkSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 12)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    @ViewBuilder
    private func dot(_ s: DayStatus) -> some View {
        let color = task.color.color
        ZStack {
            switch s {
            case .done:
                Circle().fill(color)
                Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
            case .missed:
                Circle().fill(Color.red.opacity(0.15))
                Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.red)
            case .skipped:
                Circle().fill(Color.pill)
                Image(systemName: "arrow.right").font(.system(size: 12, weight: .bold)).foregroundStyle(.gray)
            case .partial:
                Circle().fill(color.opacity(0.3))
            case .pending:
                Circle().stroke(color.opacity(0.5), lineWidth: 2)
            case .notScheduled:
                Circle().fill(Color.pill.opacity(0.6))
            }
        }
        .frame(width: 36, height: 36)
    }
}

struct StatTile: View {
    let symbol: String
    let title: String
    let value: String
    var tint: Color = .gray

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title.uppercased(), systemImage: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.inkSecondary)
                .labelStyle(TintedIconLabelStyle(tint: tint))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(.title3.weight(.bold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 14)
    }
}

private struct TintedIconLabelStyle: LabelStyle {
    let tint: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.foregroundStyle(tint)
            configuration.title
        }
    }
}

/// Month grid coloured by daily status. Tap a past/today day to toggle completion.
struct MonthCalendarCard: View {
    let task: TaskItem
    @Binding var month: Day
    @Environment(TaskStore.self) private var store

    var body: some View {
        let first = month.firstOfMonth
        let weekdays = Fmt.orderedWeekdays()
        let lead = (first.weekday - Localizer.shared.calendar.firstWeekday + 7) % 7
        let cells: [Day?] = Array(repeating: nil, count: lead) + (0..<first.daysInMonth).map { first.adding(days: $0) }
        let today = Day.today

        VStack(spacing: 12) {
            HStack {
                Button { month = first.adding(months: -1) } label: { Image(systemName: "chevron.left") }
                Spacer()
                Text(Fmt.monthYear(first)).font(.headline).foregroundStyle(Color.ink)
                Spacer()
                Button { month = first.adding(months: 1) } label: { Image(systemName: "chevron.right") }
            }
            .tint(Color.ink)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                ForEach(weekdays, id: \.0) { Text($0.1).font(.caption2).foregroundStyle(Color.inkSecondary) }
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        cell(day, today: today)
                    } else {
                        Color.clear.frame(height: 36)
                    }
                }
            }
            Text(L("Tap a day to mark it done or undo."))
                .font(.caption)
                .foregroundStyle(Color.inkSecondary)
        }
        .card()
    }

    private func cell(_ day: Day, today: Day) -> some View {
        let s = store.status(task, day, today: today)
        let color = task.color.color
        let fill: Color = switch s {
        case .done: color
        case .partial: color.opacity(0.35)
        case .missed: Color.red.opacity(0.15)
        case .skipped: Color.pill
        case .pending: color.opacity(0.1)
        case .notScheduled: .clear
        }
        return Text("\(day.day)")
            .font(.subheadline.weight(day == today ? .bold : .regular))
            .foregroundStyle(s == .done ? .white : (day > today ? Color.inkSecondary : Color.ink))
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay {
                if day == today {
                    RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Color.ink, lineWidth: 1.5)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                guard day <= today else { return }
                withAnimation(.snappy) { store.toggle(task, on: day) }
            }
    }
}

private struct NotesEditor: View {
    let task: TaskItem
    @Environment(TaskStore.self) private var store
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextEditor(text: $text)
            .focused($focused)
            .scrollContentBackground(.hidden)
            .frame(minHeight: 260)
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(L("Write notes about this habit…"))
                        .foregroundStyle(Color.inkSecondary)
                        .padding(.top, 8).padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
            .card()
            .onAppear { text = task.notes }
            .onChange(of: text) { _, new in store.updateNotes(task.id, new) }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(L("Done")) { focused = false }
                }
            }
    }
}
