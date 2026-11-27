import SwiftUI

enum EditorRoute: Hashable {
    case icon, repeatRule, goal, duration, timeOfDay, reminders, video, startDate, endDate
}

/// Create / edit sheet, styled like iOS settings cards.
struct TaskEditorView: View {
    let original: TaskItem?
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: TaskItem
    @State private var confirmDelete = false
    @FocusState private var titleFocused: Bool

    init(original: TaskItem?, initialStart: Day = .today) {
        self.original = original
        var t = original ?? TaskItem()
        if original == nil { t.startDay = initialStart }
        _draft = State(initialValue: t)
    }

    private var canSave: Bool { !draft.title.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    titleRow
                    EditorCard {
                        NavigationLink(value: EditorRoute.repeatRule) {
                            SettingRow(symbol: "repeat", color: .blue, label: L("Repeat"), value: draft.schedule.summary)
                        }
                        EditorDivider()
                        NavigationLink(value: EditorRoute.goal) {
                            SettingRow(symbol: "scope", color: .green, label: L("Goal"), value: draft.goalText)
                        }
                        EditorDivider()
                        NavigationLink(value: EditorRoute.duration) {
                            SettingRow(symbol: "timer", color: .teal, label: L("Duration"), value: draft.durationText)
                        }
                        EditorDivider()
                        NavigationLink(value: EditorRoute.timeOfDay) {
                            SettingRow(symbol: "sun.max.fill", color: .orange, label: L("Time of day"), value: draft.timesOfDayText)
                        }
                    }
                    EditorCard {
                        NavigationLink(value: EditorRoute.reminders) {
                            SettingRow(symbol: "bell.fill", color: .purple, label: L("Reminders"), value: draft.remindersText)
                        }
                        EditorDivider()
                        NavigationLink(value: EditorRoute.video) {
                            SettingRow(symbol: "text.bubble.fill", color: .pink, label: L("Comments and notes"), value: draft.notesText)
                        }
                    }
                    EditorCard {
                        NavigationLink(value: EditorRoute.startDate) {
                            SettingRow(symbol: "calendar", color: .indigo, label: L("Start date"),
                                       value: draft.startDay == .today ? L("Today") : Fmt.shortDay(draft.startDay))
                        }
                        EditorDivider()
                        NavigationLink(value: EditorRoute.endDate) {
                            SettingRow(symbol: "calendar.badge.checkmark", color: Color(white: 0.3), label: L("End"),
                                       value: draft.endDay.map { Fmt.shortDay($0) } ?? L("Never"))
                        }
                    }
                    if original != nil {
                        EditorCard {
                            Button {
                                store.setArchived(draft.id, !draft.isArchived)
                                dismiss()
                            } label: {
                                Text(draft.isArchived ? L("Restore this habit") : L("Archive this habit"))
                                    .foregroundStyle(Color.inkSecondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 14)
                            }
                            EditorDivider(inset: 0)
                            Button { confirmDelete = true } label: {
                                Text(L("Delete this habit"))
                                    .foregroundStyle(.red)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 14)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(Color.appBackground)
            .buttonStyle(.plain)
            .navigationTitle(original == nil ? L("New habit") : L("Edit habit"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(L("Cancel"))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { save() } label: { Image(systemName: "checkmark") }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.lavender)
                        .disabled(!canSave)
                        .accessibilityLabel(L("Save"))
                }
            }
            .navigationDestination(for: EditorRoute.self) { route in
                Group {
                    switch route {
                    case .icon: IconPickerView(task: $draft)
                    case .repeatRule: RepeatEditorView(task: $draft)
                    case .goal: GoalEditorView(task: $draft)
                    case .duration: DurationEditorView(task: $draft)
                    case .timeOfDay: TimeOfDayEditorView(task: $draft)
                    case .reminders: RemindersEditorView(task: $draft)
                    case .video: VideoEditorView(task: $draft)
                    case .startDate: StartDateEditorView(task: $draft)
                    case .endDate: EndDateEditorView(task: $draft)
                    }
                }
                .background(Color.appBackground)
            }
            .confirmationDialog(L("Delete this habit?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(L("Delete"), role: .destructive) {
                    store.delete(draft.id)
                    dismiss()
                }
            } message: {
                Text(L("The habit and its history will be removed. This cannot be undone."))
            }
            .onAppear { if original == nil { titleFocused = true } }
        }
        .tint(Color.ink)
        .interactiveDismissDisabled(draft != (original ?? draft) && original != nil)
    }

    private var titleRow: some View {
        HStack(spacing: 10) {
            NavigationLink(value: EditorRoute.icon) {
                Image(systemName: draft.icon)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(draft.color.color)
                    .frame(width: 60, height: 60)
                    .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .accessibilityLabel(L("Icon"))
            TextField(L("Habit name"), text: $draft.title)
                .font(.title3)
                .focused($titleFocused)
                .submitLabel(.done)
                .padding(.horizontal, 16)
                .frame(height: 60)
                .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func save() {
        guard canSave else { return }
        store.upsert(draft)
        if !draft.reminders.isEmpty || draft.durationMinutes > 0 {
            Task { await NotificationManager.shared.requestAuthorization() }
        }
        dismiss()
    }
}

// MARK: - Building blocks

struct EditorCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .padding(.horizontal, 16)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct EditorDivider: View {
    var inset: CGFloat = 52
    var body: some View {
        Divider().padding(.leading, inset)
    }
}

struct SettingRow: View {
    let symbol: String
    let color: Color
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 16) {
            IconTile(symbol: symbol, color: color, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(label.uppercased())
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.inkSecondary)
                Text(value)
                    .foregroundStyle(Color.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.inkSecondary)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

/// Plain row with a trailing checkmark for selection lists.
struct CheckRow: View {
    let title: String
    let checked: Bool
    var leadingCheck = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                if leadingCheck {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.lavender)
                        .opacity(checked ? 1 : 0)
                }
                Text(title).foregroundStyle(Color.ink)
                Spacer()
                if !leadingCheck && checked {
                    Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Color.lavender)
                }
            }
            .padding(.vertical, 15)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct EditorFootnote: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(Color.inkSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
    }
}

struct EditorSectionTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.headline)
            .foregroundStyle(Color.inkSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.top, 6)
    }
}
