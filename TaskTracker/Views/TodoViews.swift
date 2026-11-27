import SwiftUI

/// "Дела": one-off to-dos grouped into overdue, today, upcoming and completed.
struct TodosView: View {
    @Environment(TaskStore.self) private var store
    @State private var newTodo: TodoItem?

    var body: some View {
        let today = Day.today
        let all = store.todos
        let open = all.filter { !$0.isDone }
        let overdue = open.filter { $0.day < today }
        let todays = open.filter { $0.day == today }
        let upcoming = open.filter { $0.day > today }
        let done = all.filter(\.isDone)

        ScrollView {
            VStack(spacing: 10) {
                if all.isEmpty {
                    EmptyStateCard(symbol: "checklist.checked",
                                   title: L("No to-dos yet"),
                                   message: L("Add things you need to do, with a date and comments."),
                                   actionTitle: L("Add to-do")) { newTodo = TodoItem() }
                } else {
                    section(L("Overdue"), overdue)
                    section(L("Today"), todays)
                    section(L("Upcoming"), upcoming)
                    AddRowButton(title: L("Add to-do")) { newTodo = TodoItem() }
                    section(L("Completed"), done)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Color.appBackground)
        .navigationTitle(L("To-dos"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { newTodo = TodoItem() } label: { Image(systemName: "plus") }
                    .accessibilityLabel(L("Add to-do"))
            }
        }
        .sheet(item: $newTodo) { TodoEditorView(original: nil, draft: $0) }
    }

    @ViewBuilder
    private func section(_ title: String, _ items: [TodoItem]) -> some View {
        if !items.isEmpty {
            SectionCaption(text: title)
            ForEach(items) { TodoRowView(todo: $0) }
        }
    }
}

/// A to-do card: tap the circle to check it off, tap the row to edit it.
struct TodoRowView: View {
    let todo: TodoItem
    var showDate = true
    @Environment(TaskStore.self) private var store
    @State private var editing = false

    var body: some View {
        HStack(spacing: 12) {
            Button {
                withAnimation(.snappy) { store.toggleTodo(todo.id) }
            } label: {
                Image(systemName: todo.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(todo.isDone ? Color.lavender : Color.inkSecondary.opacity(0.6))
                    .frame(width: 42, height: 42)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.success, trigger: todo.isDone) { _, new in new }
            .accessibilityLabel(todo.isDone ? L("Done") : L("Mark as done"))

            VStack(alignment: .leading, spacing: 3) {
                Text(todo.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(todo.isDone ? Color.inkSecondary : Color.ink)
                    .strikethrough(todo.isDone, color: Color.inkSecondary)
                    .lineLimit(2)
                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(!todo.isDone && todo.day < .today ? Color.red.opacity(0.8) : Color.inkSecondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            if !todo.notes.isEmpty {
                Image(systemName: "text.bubble")
                    .font(.footnote)
                    .foregroundStyle(Color.inkSecondary)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture { editing = true }
        .contextMenu {
            Button(todo.isDone ? L("Not done") : L("Mark as done"), systemImage: "checkmark.circle") {
                store.toggleTodo(todo.id)
            }
            Button(L("Delete"), systemImage: "trash", role: .destructive) { store.deleteTodo(todo.id) }
        }
        .sheet(isPresented: $editing) { TodoEditorView(original: todo) }
    }

    private var subtitle: String? {
        var parts: [String] = []
        if showDate { parts.append(Fmt.relativeDay(todo.day)) }
        if let line = todo.notes.split(whereSeparator: \.isNewline).first { parts.append(String(line)) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// Create / edit a to-do: title, date and comments. No reminders.
struct TodoEditorView: View {
    let original: TodoItem?
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: TodoItem
    @State private var confirmDelete = false
    @FocusState private var titleFocused: Bool

    init(original: TodoItem?, draft: TodoItem? = nil) {
        self.original = original
        _draft = State(initialValue: original ?? draft ?? TodoItem())
    }

    private var canSave: Bool { !draft.title.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    TextField(L("To-do"), text: $draft.title, axis: .vertical)
                        .font(.title3)
                        .focused($titleFocused)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                        .background(Color.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    EditorCard {
                        DatePicker(selection: Binding(get: { draft.day.date }, set: { draft.day = Day($0) }),
                                   displayedComponents: .date) {
                            Label(L("Date"), systemImage: "calendar")
                                .foregroundStyle(Color.ink)
                        }
                        .tint(Color.lavender)
                        .padding(.vertical, 10)
                    }

                    EditorSectionTitle(text: L("Comments"))
                    TextEditor(text: $draft.notes)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 160)
                        .overlay(alignment: .topLeading) {
                            if draft.notes.isEmpty {
                                Text(L("Add a comment…"))
                                    .foregroundStyle(Color.inkSecondary)
                                    .padding(.top, 8).padding(.leading, 5)
                                    .allowsHitTesting(false)
                            }
                        }
                        .card()

                    if original != nil {
                        EditorCard {
                            Button {
                                draft.isDone.toggle()
                                draft.doneAt = draft.isDone ? Date() : nil
                            } label: {
                                Label(draft.isDone ? L("Not done") : L("Mark as done"),
                                      systemImage: draft.isDone ? "arrow.uturn.backward" : "checkmark.circle")
                                    .foregroundStyle(Color.lavender)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 14)
                            }
                            EditorDivider(inset: 0)
                            Button { confirmDelete = true } label: {
                                Text(L("Delete to-do"))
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
            .navigationTitle(original == nil ? L("New to-do") : L("Edit to-do"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(L("Cancel"))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        store.upsertTodo(draft)
                        dismiss()
                    } label: { Image(systemName: "checkmark") }
                        .buttonStyle(.borderedProminent)
                        .tint(Color.lavender)
                        .disabled(!canSave)
                        .accessibilityLabel(L("Save"))
                }
            }
            .confirmationDialog(L("Delete this to-do?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(L("Delete"), role: .destructive) {
                    store.deleteTodo(draft.id)
                    dismiss()
                }
            }
            .onAppear { if original == nil { titleFocused = true } }
        }
        .tint(Color.ink)
    }
}
