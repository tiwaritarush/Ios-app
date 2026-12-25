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
    @State private var isStarred: Bool
    @State private var inMyDay: Bool
    @State private var repeatRule: TodoRepeat
    @State private var steps: [TodoStep]
    @State private var newStep = ""

    init(todo: TodoItem?) {
        self.todo = todo
        _title = State(initialValue: todo?.title ?? "")
        _notes = State(initialValue: todo?.notes ?? "")
        _hasDueDate = State(initialValue: todo?.dueDate != nil)
        _dueDate = State(initialValue: todo?.dueDate ?? Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date())
        _priority = State(initialValue: todo?.priority ?? .normal)
        _category = State(initialValue: todo?.category ?? .personal)
        _reminderEnabled = State(initialValue: todo?.reminderEnabled ?? false)
        _isStarred = State(initialValue: todo?.isStarred ?? false)
        _inMyDay = State(initialValue: todo?.isInMyDay ?? false)
        _repeatRule = State(initialValue: todo?.repeatRule ?? .none)
        _steps = State(initialValue: todo?.steps ?? [])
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

                Section {
                    Toggle(isOn: $isStarred) {
                        Label("Important", systemImage: "star.fill")
                    }
                    Toggle(isOn: $inMyDay) {
                        Label("Add to My Day", systemImage: "sun.max.fill")
                    }
                }

                Section("Steps") {
                    ForEach($steps) { $step in
                        HStack(spacing: 10) {
                            Button {
                                $step.wrappedValue.isDone.toggle()
                            } label: {
                                Image(systemName: step.isDone ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(step.isDone ? Color.doneGreen : Color.inkSecondary)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(step.isDone ? "Step done" : "Step not done")
                            TextField("Step", text: $step.title)
                                .strikethrough(step.isDone, color: Color.inkSecondary)
                                .foregroundStyle(step.isDone ? Color.inkSecondary : Color.ink)
                        }
                    }
                    .onDelete { steps.remove(atOffsets: $0) }

                    HStack(spacing: 10) {
                        Image(systemName: "plus.circle")
                            .foregroundStyle(Color.ember)
                            .frame(width: 44, height: 44)
                        TextField("Add a step", text: $newStep)
                            .submitLabel(.done)
                            .onSubmit { addStep() }
                    }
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
                        Picker("Repeat", selection: $repeatRule) {
                            ForEach(TodoRepeat.allCases) { option in
                                Text(option.title).tag(option)
                            }
                        }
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

    private func addStep() {
        let title = newStep.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        steps.append(TodoStep(title: title))
        newStep = ""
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
            todo.isStarred = isStarred
            todo.myDayDate = inMyDay ? Calendar.current.startOfDay(for: Date()) : nil
            todo.repeatRule = hasDueDate ? repeatRule : .none
            todo.steps = steps.filter { !$0.title.trimmingCharacters(in: .whitespaces).isEmpty }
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
            newTodo.isStarred = isStarred
            newTodo.myDayDate = inMyDay ? Calendar.current.startOfDay(for: Date()) : nil
            newTodo.repeatRule = hasDueDate ? repeatRule : .none
            newTodo.steps = steps.filter { !$0.title.trimmingCharacters(in: .whitespaces).isEmpty }
            modelContext.insert(newTodo)
            savedTodo = newTodo
        }

        Task { await NotificationManager.scheduleTodoReminder(for: savedTodo) }
        dismiss()
    }
}
