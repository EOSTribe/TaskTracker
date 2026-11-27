import SwiftUI

/// Week strip plus the habits and to-dos of the selected day. Past days can be marked as done.
struct CalendarView: View {
    @Environment(TaskStore.self) private var store
    @State private var selected: Day = .today
    @State private var showMonth = false
    @State private var newTodo: TodoItem?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    WeekStrip(selected: $selected, onTitleTap: { showMonth = true })
                    dayHeader
                    dayContent
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color.appBackground)
            .navigationTitle(L("Calendar"))
            .navigationDestination(for: UUID.self) { TaskDetailView(taskID: $0) }
        }
        .sheet(item: $newTodo) { TodoEditorView(original: nil, draft: $0) }
        .sheet(isPresented: $showMonth) {
            NavigationStack {
                DatePicker("", selection: Binding(get: { selected.date }, set: { selected = Day($0); showMonth = false }),
                           displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .tint(Color.lavender)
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
    private var dayContent: some View {
        let habits = store.tasks(on: selected)
        let todos = store.todos(on: selected)
        if habits.isEmpty && todos.isEmpty {
            EmptyStateCard(symbol: "calendar.badge.plus",
                           title: L("Nothing planned"),
                           message: L("Nothing is scheduled for this day."),
                           actionTitle: L("Add to-do")) { newTodo = TodoItem(day: selected) }
        } else {
            let totals = store.calendarTotals(selected)
            ProgressView(value: Double(totals.done), total: Double(max(1, totals.scheduled))) {
                Text(LF("%ld of %ld done", totals.done, totals.scheduled))
                    .font(.footnote)
                    .foregroundStyle(Color.inkSecondary)
            }
            .tint(Color.lavender)

            if !habits.isEmpty {
                SectionCaption(text: L("Habits"))
                ForEach(habits) { TaskRowView(task: $0, day: selected) }
            }
            SectionCaption(text: L("To-dos"))
            ForEach(todos) { TodoRowView(todo: $0, showDate: false) }
            AddRowButton(title: L("Add to-do")) { newTodo = TodoItem(day: selected) }
        }
    }
}

/// Small uppercase caption above a group of rows.
struct SectionCaption: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(Color.inkSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
    }
}

/// Dashed "+ Add …" row at the end of a list.
struct AddRowButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "plus")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.lavender)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.lavender.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct WeekStrip: View {
    @Binding var selected: Day
    var onTitleTap: (() -> Void)? = nil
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
                Button { onTitleTap?() } label: {
                    HStack(spacing: 4) {
                        Text(Fmt.monthYear(start.adding(days: 3)))
                        if onTitleTap != nil {
                            Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                }
                .accessibilityLabel(L("Pick a date"))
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
                            totals: store.calendarTotals(d))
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
                Circle().stroke((isSelected ? Color.card : Color.lavender).opacity(0.3), lineWidth: 2.5)
                if totals.scheduled > 0 {
                    Circle()
                        .trim(from: 0, to: CGFloat(totals.done) / CGFloat(totals.scheduled))
                        .stroke(isSelected ? Color.card : Color.lavender, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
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
