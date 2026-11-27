import SwiftUI

/// "Привычки": today's habits to check off, then the other active habits and the archive.
struct HabitsView: View {
    @Environment(TaskStore.self) private var store
    @State private var showEditor = false

    var body: some View {
        let today = Day.today
        let todays = store.tasks(on: today)
        let others = store.activeTasks.filter { !$0.isScheduled(on: today) }
        let archived = store.archivedTasks

        ScrollView {
            VStack(spacing: 10) {
                if todays.isEmpty && others.isEmpty && archived.isEmpty {
                    EmptyStateCard(symbol: "sparkles",
                                   title: L("No habits yet"),
                                   message: L("Create your first habit and choose when to repeat it."),
                                   actionTitle: L("New habit")) { showEditor = true }
                } else {
                    SerifTitle(text: L("Today"))
                    if todays.isEmpty {
                        Text(L("Nothing is scheduled for today."))
                            .font(.subheadline)
                            .foregroundStyle(Color.inkSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        let totals = store.dayTotals(today)
                        ProgressView(value: Double(totals.done), total: Double(max(1, totals.scheduled))) {
                            Text(LF("%ld of %ld done", totals.done, totals.scheduled))
                                .font(.footnote)
                                .foregroundStyle(Color.inkSecondary)
                        }
                        .tint(Color.lavender)
                        ForEach(groups(todays), id: \.0) { title, items in
                            if let title { SectionCaption(text: title) }
                            ForEach(items) { TaskRowView(task: $0, day: today) }
                        }
                    }
                    AddRowButton(title: L("New habit")) { showEditor = true }

                    if !others.isEmpty {
                        SerifTitle(text: L("Other habits")).padding(.top, 12)
                        ForEach(others) { HabitListRow(task: $0) }
                    }
                    if !archived.isEmpty {
                        SerifTitle(text: L("Archived")).padding(.top, 12)
                        ForEach(archived) { HabitListRow(task: $0) }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Color.appBackground)
        .navigationTitle(L("Habits"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showEditor = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel(L("New habit"))
            }
        }
        .sheet(isPresented: $showEditor) { TaskEditorView(original: nil) }
    }

    /// Groups habits by their first time of day; untimed ones go last under "Any time".
    private func groups(_ tasks: [TaskItem]) -> [(String?, [TaskItem])] {
        let hasTimes = tasks.contains { !$0.timesOfDay.isEmpty }
        guard hasTimes else { return [(nil, tasks)] }
        var result: [(String?, [TaskItem])] = []
        for tod in TimeOfDay.allCases {
            let items = tasks.filter { $0.timesOfDay.min() == tod }
            if !items.isEmpty { result.append((tod.title, items)) }
        }
        let rest = tasks.filter { $0.timesOfDay.isEmpty }
        if !rest.isEmpty { result.append((L("Any time"), rest)) }
        return result
    }
}

/// A habit that isn't due today: opens its details; long-press to archive or restore.
struct HabitListRow: View {
    let task: TaskItem
    @Environment(TaskStore.self) private var store

    var body: some View {
        NavigationLink(value: task.id) {
            HStack(spacing: 12) {
                IconTile(symbol: task.icon, color: task.color.color, size: 42)
                    .opacity(task.isArchived ? 0.5 : 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text(task.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.ink)
                        .lineLimit(2)
                    Text(task.schedule.summary)
                        .font(.footnote)
                        .foregroundStyle(Color.inkSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                let streak = store.currentStreak(task)
                if streak > 0 {
                    Label("\(streak)", systemImage: "flame.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.orange)
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.inkSecondary)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(task.isArchived ? L("Restore") : L("Archive"), systemImage: "archivebox") {
                store.setArchived(task.id, !task.isArchived)
            }
        }
    }
}
