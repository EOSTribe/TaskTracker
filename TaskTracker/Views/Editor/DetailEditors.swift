import SwiftUI

// MARK: - Goal

struct GoalEditorView: View {
    @Binding var task: TaskItem

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                EditorCard {
                    HStack(spacing: 0) {
                        Picker("", selection: $task.goalPerDay) {
                            ForEach(1...20, id: \.self) { Text("\($0)").tag($0) }
                        }
                        .pickerStyle(.wheel)
                        .frame(maxWidth: .infinity)
                        Text(L("times a day"))
                            .foregroundStyle(Color.ink)
                            .frame(maxWidth: .infinity)
                    }
                    .frame(height: 180)
                }
                EditorFootnote(text: L("How many times per day the habit should be completed. Each tap on the circle counts once."))
            }
            .padding(16)
        }
        .navigationTitle(L("Goal"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Duration

struct DurationEditorView: View {
    @Binding var task: TaskItem
    private let presets = [5, 10, 15, 20, 30, 45, 60, 90]

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                EditorCard {
                    Toggle(L("Set duration"), isOn: Binding(
                        get: { task.durationMinutes > 0 },
                        set: { task.durationMinutes = $0 ? 20 : 0 }
                    ))
                    .tint(.green)
                    .padding(.vertical, 10)
                    if task.durationMinutes > 0 {
                        EditorDivider(inset: 0)
                        HStack(spacing: 0) {
                            Picker("", selection: hours) {
                                ForEach(0...12, id: \.self) { Text("\($0) \(L("h"))").tag($0) }
                            }
                            .pickerStyle(.wheel)
                            Picker("", selection: minutes) {
                                ForEach(Array(stride(from: 0, through: 55, by: 5)), id: \.self) {
                                    Text("\($0) \(L("min"))").tag($0)
                                }
                            }
                            .pickerStyle(.wheel)
                        }
                        .frame(height: 160)
                    }
                }
                if task.durationMinutes > 0 {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                        ForEach(presets, id: \.self) { m in
                            Button(Fmt.duration(m)) { task.durationMinutes = m }
                                .font(.subheadline.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(task.durationMinutes == m ? Color.ink : Color.card,
                                            in: RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(task.durationMinutes == m ? Color.card : Color.ink)
                        }
                    }
                }
                EditorFootnote(text: L("Optional. Press Start to run a timer; you'll get a notification when the time is up."))
            }
            .padding(16)
        }
        .navigationTitle(L("Duration"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var hours: Binding<Int> {
        Binding(get: { task.durationMinutes / 60 },
                set: { task.durationMinutes = max(5, $0 * 60 + task.durationMinutes % 60) })
    }

    private var minutes: Binding<Int> {
        Binding(get: { (task.durationMinutes % 60) / 5 * 5 },
                set: { task.durationMinutes = max(5, (task.durationMinutes / 60) * 60 + $0) })
    }
}

// MARK: - Time of day

struct TimeOfDayEditorView: View {
    @Binding var task: TaskItem

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                EditorCard {
                    ForEach(Array(TimeOfDay.allCases.enumerated()), id: \.element) { i, tod in
                        if i > 0 { EditorDivider(inset: 0) }
                        Button {
                            if task.timesOfDay.contains(tod) { task.timesOfDay.remove(tod) } else { task.timesOfDay.insert(tod) }
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: tod.symbol).foregroundStyle(.orange).frame(width: 24)
                                Text(tod.title).foregroundStyle(Color.ink)
                                Spacer()
                                if task.timesOfDay.contains(tod) {
                                    Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.lavender)
                                }
                            }
                            .padding(.vertical, 15)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                EditorFootnote(text: L("Used to group habits in the list. Leave empty for any time."))
            }
            .padding(16)
        }
        .navigationTitle(L("Time of day"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Reminders

struct RemindersEditorView: View {
    @Binding var task: TaskItem
    private var notifications: NotificationManager { NotificationManager.shared }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if notifications.authorization == .denied {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(L("Notifications are turned off"), systemImage: "bell.slash")
                            .font(.subheadline.weight(.semibold))
                        Text(L("Allow notifications for this app in Settings to receive reminders."))
                            .font(.footnote)
                            .foregroundStyle(Color.inkSecondary)
                        Button(L("Open Settings")) { notifications.openSystemSettings() }
                            .font(.subheadline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                }
                EditorSectionTitle(text: L("Time"))
                EditorCard {
                    ForEach(Array(task.reminders.enumerated()), id: \.offset) { i, _ in
                        HStack(spacing: 10) {
                            Image(systemName: "bell.fill").foregroundStyle(Color.lavender)
                            DatePicker("", selection: binding(i), displayedComponents: .hourAndMinute)
                                .labelsHidden()
                            Spacer()
                            Button {
                                withAnimation { _ = task.reminders.remove(at: i) }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Color.inkSecondary)
                                    .frame(width: 32, height: 32)
                                    .background(Color.pill, in: Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L("Delete"))
                        }
                        .padding(.vertical, 10)
                        EditorDivider(inset: 0)
                    }
                    Button {
                        withAnimation { task.reminders.append(nextSuggestion) }
                        Task { await notifications.requestAuthorization() }
                    } label: {
                        Label(L("Add time reminder"), systemImage: "plus")
                            .foregroundStyle(Color.lavender)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 15)
                    }
                    .buttonStyle(.plain)
                }
                EditorFootnote(text: L("You'll get a notification on every scheduled day. Reminders for today stop once the habit is done."))
            }
            .padding(16)
        }
        .navigationTitle(L("Reminders"))
        .navigationBarTitleDisplayMode(.inline)
        .task { await notifications.refreshAuthorization() }
    }

    private func binding(_ i: Int) -> Binding<Date> {
        Binding(
            get: { i < task.reminders.count ? task.reminders[i].date(on: .today) : Date() },
            set: { if i < task.reminders.count { task.reminders[i] = ReminderTime(date: $0) } }
        )
    }

    private var nextSuggestion: ReminderTime {
        if let last = task.reminders.max() {
            return ReminderTime(hour: min(23, last.hour + 1), minute: last.minute)
        }
        if task.timesOfDay.contains(.morning) { return ReminderTime(hour: 8, minute: 0) }
        if task.timesOfDay.contains(.afternoon) { return ReminderTime(hour: 13, minute: 0) }
        if task.timesOfDay.contains(.evening) { return ReminderTime(hour: 19, minute: 0) }
        return ReminderTime(hour: 9, minute: 0)
    }
}

// MARK: - Dates

struct StartDateEditorView: View {
    @Binding var task: TaskItem

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                EditorCard {
                    DatePicker("", selection: Binding(get: { task.startDay.date }, set: { task.startDay = Day($0) }),
                               displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .tint(Color.lavender)
                }
                EditorFootnote(text: L("The habit starts appearing in your plan from this date."))
            }
            .padding(16)
        }
        .navigationTitle(L("Start date"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct EndDateEditorView: View {
    @Binding var task: TaskItem

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                EditorCard {
                    CheckRow(title: L("Never"), checked: task.endDay == nil) { task.endDay = nil }
                    EditorDivider(inset: 0)
                    CheckRow(title: L("On date"), checked: task.endDay != nil) {
                        if task.endDay == nil { task.endDay = max(task.startDay, .today).adding(days: 30) }
                    }
                }
                if let end = task.endDay {
                    EditorCard {
                        DatePicker("", selection: Binding(get: { end.date }, set: { task.endDay = Day($0) }),
                                   in: task.startDay.date..., displayedComponents: .date)
                            .datePickerStyle(.graphical)
                            .tint(Color.lavender)
                    }
                }
            }
            .padding(16)
        }
        .navigationTitle(L("End"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Icon

struct IconPickerView: View {
    @Binding var task: TaskItem

    static let symbols = [
        "checkmark.circle.fill", "star.fill", "flame.fill", "target", "sparkles", "heart.fill",
        "figure.walk", "figure.run", "figure.yoga", "dumbbell.fill", "bicycle", "wind",
        "drop.fill", "cup.and.saucer.fill", "fork.knife", "pills.fill", "bed.double.fill", "shower.fill",
        "book.fill", "pencil", "brain.head.profile", "graduationcap.fill", "globe", "music.note",
        "paintbrush.fill", "laptopcomputer", "briefcase.fill", "envelope.fill", "phone.fill", "cart.fill",
        "house.fill", "leaf.fill", "sun.max.fill", "moon.fill", "pawprint.fill", "dollarsign.circle.fill",
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                IconTile(symbol: task.icon, color: task.color.color, size: 72)
                    .padding(.top, 8)
                EditorCard {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 12) {
                        ForEach(TaskColor.allCases) { c in
                            Circle()
                                .fill(c.color)
                                .frame(width: 36, height: 36)
                                .overlay(Circle().stroke(Color.ink, lineWidth: task.color == c ? 3 : 0).padding(-4))
                                .onTapGesture { task.color = c }
                                .accessibilityLabel(c.rawValue)
                        }
                    }
                    .padding(.vertical, 14)
                }
                EditorCard {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 14) {
                        ForEach(Self.symbols, id: \.self) { s in
                            Image(systemName: s)
                                .font(.system(size: 20))
                                .foregroundStyle(task.icon == s ? .white : task.color.color)
                                .frame(width: 44, height: 44)
                                .background(task.icon == s ? task.color.color : task.color.color.opacity(0.1),
                                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .onTapGesture { task.icon = s }
                        }
                    }
                    .padding(.vertical, 14)
                }
            }
            .padding(16)
        }
        .navigationTitle(L("Icon"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
