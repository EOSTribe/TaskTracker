import SwiftUI

/// Week strip + tasks for the selected day. Past days can be marked as done or skipped.
struct PlannerView: View {
    @Environment(TaskStore.self) private var store
    @State private var selected: Day = .today
    @State private var showEditor = false
    @State private var showMonth = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    WeekStrip(selected: $selected)
                    dayHeader
                    dayList
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color.appBackground)
            .navigationTitle(L("Planner"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink(value: ListRoute.allTasks) {
                        Image(systemName: "list.bullet")
                    }
                    .accessibilityLabel(L("All tasks"))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showMonth = true } label: { Image(systemName: "calendar") }
                        .accessibilityLabel(L("Pick a date"))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showEditor = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel(L("New task"))
                }
            }
            .navigationDestination(for: UUID.self) { TaskDetailView(taskID: $0) }
            .navigationDestination(for: ListRoute.self) { _ in AllTasksView() }
        }
        .sheet(isPresented: $showEditor) {
            TaskEditorView(original: nil, initialStart: max(selected, .today))
        }
        .sheet(isPresented: $showMonth) {
            NavigationStack {
                DatePicker("", selection: Binding(get: { selected.date }, set: { selected = Day($0); showMonth = false }),
                           displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .padding()
                    .navigationTitle(L("Pick a date"))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(L("Today")) { selected = .today; showMonth = false }
                        }
                    }
                Spacer()
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var dayHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            SerifTitle(text: selected == .today ? L("Today") : Fmt.longDay(selected))
            if selected != .today {
                Button(L("Today")) { withAnimation { selected = .today } }
                    .font(.subheadline.weight(.medium))
                    .tint(Color.ink)
            }
        }
    }

    @ViewBuilder
    private var dayList: some View {
        let tasks = store.tasks(on: selected)
        if tasks.isEmpty {
            EmptyStateCard(symbol: "calendar.badge.plus",
                           title: L("Nothing planned"),
                           message: L("No tasks are scheduled for this day."),
                           actionTitle: L("New task")) { showEditor = true }
        } else {
            let totals = store.dayTotals(selected)
            ProgressView(value: Double(totals.done), total: Double(max(1, totals.scheduled))) {
                Text(LF("%ld of %ld done", totals.done, totals.scheduled))
                    .font(.footnote)
                    .foregroundStyle(Color.inkSecondary)
            }
            .tint(Color.gold)
            ForEach(tasks) { TaskRowView(task: $0, day: selected) }
        }
    }
}

struct WeekStrip: View {
    @Binding var selected: Day
    @Environment(TaskStore.self) private var store

    private var weekStart: Day {
        let first = Localizer.shared.calendar.firstWeekday
        let back = (selected.weekday - first + 7) % 7
        return selected.adding(days: -back)
    }

    var body: some View {
        let start = weekStart
        let symbols = Dictionary(uniqueKeysWithValues: Fmt.orderedWeekdays())
        VStack(spacing: 10) {
            HStack {
                Button { withAnimation { selected = selected.adding(days: -7) } } label: {
                    Image(systemName: "chevron.left")
                }
                Spacer()
                Text(Fmt.monthYear(start.adding(days: 3)))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                Spacer()
                Button { withAnimation { selected = selected.adding(days: 7) } } label: {
                    Image(systemName: "chevron.right")
                }
            }
            .tint(Color.ink)
            .padding(.horizontal, 6)

            HStack(spacing: 4) {
                ForEach(0..<7, id: \.self) { i in
                    let d = start.adding(days: i)
                    DayCell(day: d, symbol: symbols[d.weekday] ?? "", isSelected: d == selected,
                            totals: store.dayTotals(d))
                        .onTapGesture { withAnimation(.snappy) { selected = d } }
                }
            }
        }
        .card(padding: 12)
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in
            if v.translation.width < -40 { withAnimation { selected = selected.adding(days: 7) } }
            if v.translation.width > 40 { withAnimation { selected = selected.adding(days: -7) } }
        })
    }
}

private struct DayCell: View {
    let day: Day
    let symbol: String
    let isSelected: Bool
    let totals: (done: Int, scheduled: Int)

    var body: some View {
        let isToday = day == .today
        VStack(spacing: 6) {
            Text(symbol)
                .font(.caption2.weight(.medium))
                .foregroundStyle(isSelected ? Color.card : Color.inkSecondary)
            Text("\(day.day)")
                .font(.callout.weight(isToday ? .bold : .medium))
                .foregroundStyle(isSelected ? Color.card : Color.ink)
            ZStack {
                Circle().stroke((isSelected ? Color.card : Color.gold).opacity(0.3), lineWidth: 2.5)
                if totals.scheduled > 0 {
                    Circle()
                        .trim(from: 0, to: CGFloat(totals.done) / CGFloat(totals.scheduled))
                        .stroke(isSelected ? Color.card : Color.gold, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
            }
            .frame(width: 14, height: 14)
            .opacity(totals.scheduled > 0 ? 1 : 0)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(isSelected ? Color.ink : (isToday ? Color.pill : .clear),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(Rectangle())
    }
}

/// All tasks (active and archived).
struct AllTasksView: View {
    @Environment(TaskStore.self) private var store
    @State private var showEditor = false

    var body: some View {
        List {
            if store.activeTasks.isEmpty && store.archivedTasks.isEmpty {
                Text(L("No tasks yet")).foregroundStyle(Color.inkSecondary)
            }
            if !store.activeTasks.isEmpty {
                Section(L("Active")) {
                    ForEach(store.activeTasks) { row($0) }
                }
            }
            if !store.archivedTasks.isEmpty {
                Section(L("Archive")) {
                    ForEach(store.archivedTasks) { row($0) }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.appBackground)
        .navigationTitle(L("All tasks"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showEditor = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showEditor) { TaskEditorView(original: nil) }
    }

    private func row(_ task: TaskItem) -> some View {
        NavigationLink(value: task.id) {
            HStack(spacing: 12) {
                IconTile(symbol: task.icon, color: task.color.color, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(task.title).foregroundStyle(Color.ink)
                    Text(task.schedule.summary).font(.footnote).foregroundStyle(Color.inkSecondary)
                }
                Spacer()
                let streak = store.currentStreak(task)
                if streak > 0 {
                    Label("\(streak)", systemImage: "flame.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }
        }
        .swipeActions {
            Button(task.isArchived ? L("Restore") : L("Archive"), systemImage: "archivebox") {
                store.setArchived(task.id, !task.isArchived)
            }
            .tint(.gray)
        }
        .listRowBackground(Color.card)
    }
}
