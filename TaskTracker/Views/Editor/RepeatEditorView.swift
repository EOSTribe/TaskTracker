import SwiftUI

struct RepeatEditorView: View {
    @Binding var task: TaskItem

    private var schedule: Binding<TaskSchedule> { $task.schedule }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                EditorCard {
                    ForEach(Array(RepeatKind.allCases.enumerated()), id: \.element) { i, kind in
                        if i > 0 { EditorDivider(inset: 0) }
                        CheckRow(title: kind.title, checked: task.schedule.kind == kind) {
                            withAnimation(.snappy) { task.schedule.kind = kind }
                        }
                    }
                }
                EditorFootnote(text: task.schedule.kind.explanation)

                switch task.schedule.kind {
                case .daily: EmptyView()
                case .weekdays: weekdays
                case .monthDays: monthDays
                case .interval: interval
                case .dates: specificDates
                }
            }
            .padding(16)
        }
        .navigationTitle(L("Repeat"))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Weekly

    private var weekdays: some View {
        VStack(spacing: 8) {
            EditorSectionTitle(text: L("Which days?"))
            EditorCard {
                let days = Fmt.orderedWeekdays(short: false)
                ForEach(Array(days.enumerated()), id: \.element.0) { i, item in
                    if i > 0 { EditorDivider(inset: 36) }
                    CheckRow(title: item.1.lowercased(), checked: task.schedule.weekdays.contains(item.0), leadingCheck: true) {
                        if task.schedule.weekdays.contains(item.0) {
                            if task.schedule.weekdays.count > 1 { task.schedule.weekdays.remove(item.0) }
                        } else {
                            task.schedule.weekdays.insert(item.0)
                        }
                    }
                }
            }
        }
    }

    // MARK: Monthly

    private var monthDays: some View {
        VStack(spacing: 8) {
            EditorSectionTitle(text: L("Which dates?"))
            EditorCard {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
                    ForEach(1...31, id: \.self) { d in
                        let on = task.schedule.monthDays.contains(d)
                        Text("\(d)")
                            .font(.body)
                            .foregroundStyle(on ? .white : Color.ink)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background(on ? Color.lavender : .clear)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if on { task.schedule.monthDays.remove(d) } else { task.schedule.monthDays.insert(d) }
                            }
                    }
                }
                .padding(.vertical, 8)
                EditorDivider(inset: 0)
                Button(L("Select all dates")) { task.schedule.monthDays = Set(1...31) }
                    .foregroundStyle(Color.lavender)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 14)
                EditorDivider(inset: 0)
                Button(L("Reset selection")) { task.schedule.monthDays = [] }
                    .foregroundStyle(Color.lavender)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 14)
            }
            EditorFootnote(text: L("Note: if a selected date doesn't exist in a month (e.g. the 31st), the habit falls on the last day of that month."))
        }
    }

    // MARK: Interval

    private var interval: some View {
        VStack(spacing: 8) {
            EditorCard {
                HStack {
                    Text(L("Repeat every")).foregroundStyle(Color.ink)
                    Spacer()
                    Stepper(value: schedule.intervalDays, in: 1...365) {
                        Text("\(task.schedule.intervalDays) \(L("d."))")
                            .monospacedDigit()
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(Color.pill, in: RoundedRectangle(cornerRadius: 8))
                    }
                    .fixedSize()
                }
                .padding(.vertical, 10)
            }
            HStack(spacing: 8) {
                ForEach([2, 3, 7, 14], id: \.self) { n in
                    Button(n == 2 ? L("Every other day") : Fmt.days(n)) {
                        task.schedule.intervalDays = n
                    }
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(task.schedule.intervalDays == n ? Color.ink : Color.card, in: Capsule())
                    .foregroundStyle(task.schedule.intervalDays == n ? Color.card : Color.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                }
            }
            EditorSectionTitle(text: L("Upcoming dates"))
            UpcomingDates(task: task)
        }
    }

    // MARK: Specific dates

    private var specificDates: some View {
        VStack(spacing: 8) {
            EditorCard {
                MultiDatePicker(L("Dates"), selection: Binding(
                    get: { Set(task.schedule.dates.map { $0.dateComponents() }) },
                    set: { task.schedule.dates = Set($0.compactMap(Day.init(components:))) }
                ))
                .tint(Color.lavender)
                .padding(.vertical, 6)
                if !task.schedule.dates.isEmpty {
                    EditorDivider(inset: 0)
                    Button(L("Reset selection")) { task.schedule.dates = [] }
                        .foregroundStyle(Color.lavender)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 14)
                }
            }
            EditorFootnote(text: task.schedule.summary)
        }
    }
}

struct UpcomingDates: View {
    let task: TaskItem

    var body: some View {
        let today = Day.today
        let days = task.upcoming(from: max(today, task.startDay), count: 3)
        EditorCard {
            if days.isEmpty {
                Text(L("No upcoming dates")).foregroundStyle(Color.inkSecondary).padding(.vertical, 14)
            }
            ForEach(Array(days.enumerated()), id: \.element) { i, d in
                if i > 0 { EditorDivider(inset: 0) }
                HStack {
                    Text(Fmt.shortDay(d)).foregroundStyle(Color.ink)
                    Spacer()
                    if d == today { Text(L("Today")).font(.subheadline).foregroundStyle(Color.inkSecondary) }
                }
                .padding(.vertical, 14)
            }
        }
        EditorFootnote(text: task.schedule.summary)
    }
}
