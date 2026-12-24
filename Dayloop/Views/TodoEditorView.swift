import SwiftData
import SwiftUI

struct TodoEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let todo: TodoItem?

    @State private var title: String
    @State private var notes: String
    @State private var hasDueDate: Bool
    @State private var dueDate: Date
    @State private var priority: TodoPriority
    @State private var category: TodoCategory
    @State private var reminderEnabled: Bool

    init(todo: TodoItem?) {
        self.todo = todo
        _title = State(initialValue: todo?.title ?? "")
        _notes = State(initialValue: todo?.notes ?? "")
        _hasDueDate = State(initialValue: todo?.dueDate != nil)
        _dueDate = State(initialValue: todo?.dueDate ?? Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date())
        _priority = State(initialValue: todo?.priority ?? .normal)
        _category = State(initialValue: todo?.category ?? .personal)
        _reminderEnabled = State(initialValue: todo?.reminderEnabled ?? false)
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Todo") {
                    TextField("What needs doing?", text: $title)
                        .font(.serif(.title3))
                        .foregroundStyle(Color.ink)
                    TextField("Notes", text: $notes, axis: .vertical)
                        .font(.body)
                        .lineLimit(3...6)
                }

                Section("Category") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 10)], spacing: 10) {
                        ForEach(TodoCategory.allCases) { option in
                            Button {
                                category = option
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: option.icon)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(category == option ? Color.paper : option.color)
                                    Text(option.rawValue)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(category == option ? Color.paper : Color.ink)
                                }
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 44)
                                .background(
                                    category == option ? Color.ink : Color.surface,
                                    in: Capsule()
                                )
                                .overlay {
                                    Capsule().strokeBorder(Color.hairline, lineWidth: 1)
                                }
                                .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(category == option ? [.isSelected] : [])
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Priority") {
                    Picker("Priority", selection: $priority) {
                        ForEach(TodoPriority.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Schedule") {
                    Toggle("Due date", isOn: $hasDueDate.animation())
                    if hasDueDate {
                        DatePicker("Due", selection: $dueDate)
                        Toggle("Remind me at due time", isOn: $reminderEnabled)
                            .onChange(of: reminderEnabled) { _, enabled in
                                if enabled {
                                    Task { _ = await NotificationManager.requestPermission() }
                                }
                            }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .navigationTitle(todo == nil ? "New Todo" : "Edit Todo")
            .navigationBarTitleDisplayMode(.inline)
            .tint(Color.ember)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func save() {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let savedTodo: TodoItem

        if let todo {
            todo.title = cleanTitle
            todo.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            todo.dueDate = hasDueDate ? dueDate : nil
            todo.priority = priority
            todo.category = category
            todo.reminderEnabled = hasDueDate && reminderEnabled
            savedTodo = todo
        } else {
            let newTodo = TodoItem(
                title: cleanTitle,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                dueDate: hasDueDate ? dueDate : nil,
                priority: priority,
                category: category,
                reminderEnabled: hasDueDate && reminderEnabled
            )
            modelContext.insert(newTodo)
            savedTodo = newTodo
        }

        Task { await NotificationManager.scheduleTodoReminder(for: savedTodo) }
        dismiss()
    }
}
