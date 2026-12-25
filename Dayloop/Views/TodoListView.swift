import SwiftData
import SwiftUI

/// One calm list. Today first, Later folded away, Completed quiet at the
/// bottom. Everything advanced lives in the editor, not on this screen.
struct TodoListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TodoItem.createdAt, order: .reverse) private var allTodos: [TodoItem]

    var addRequest: Int = 0

    @State private var searchText = ""
    @State private var showSearch = false
    @State private var editingTodo: TodoItem?
    @State private var isQuickAdding = false
    @State private var completionCount = 0
    @State private var showLater = false
    @State private var showCompleted = false
    @State private var undoMessage: String?
    @State private var undoAction: (() -> Void)?
    @State private var undoToken = 0

    private var todos: [TodoItem] {
        allTodos.filter { !$0.isTrashed }
    }

    private var searched: [TodoItem] {
        guard !searchText.isEmpty else { return todos }
        return todos.filter {
            $0.title.localizedCaseInsensitiveContains(searchText)
                || $0.notes.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var active: [TodoItem] {
        searched.filter { !$0.isCompleted }.sorted(by: sortTodos)
    }

    private var completed: [TodoItem] {
        searched.filter(\.isCompleted)
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    private func sortTodos(_ lhs: TodoItem, _ rhs: TodoItem) -> Bool {
        if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
        switch (lhs.dueDate, rhs.dueDate) {
        case let (left?, right?): return left < right
        case (_?, nil): return true
        case (nil, _?): return false
        case (nil, nil): return lhs.createdAt > rhs.createdAt
        }
    }

    /// Today is everything due today or earlier, plus anything with no
    /// date. Later is only what is scheduled ahead.
    private var todayTodos: [TodoItem] {
        active.filter { todo in
            guard let dueDate = todo.dueDate else { return true }
            return dueDate <= Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_399)
                || todo.isInMyDay
        }
    }

    private var laterTodos: [TodoItem] {
        active.filter { todo in
            !todayTodos.contains(where: { $0.id == todo.id })
        }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                DayloopBackground()

                List {
                    Section {
                        header
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 20, leading: 24, bottom: 12, trailing: 24))
                    }

                    if searchText.isEmpty {
                        if todayTodos.isEmpty && laterTodos.isEmpty && completed.isEmpty {
                            emptySection
                        } else {
                            if todayTodos.isEmpty {
                                Section {
                                    Text("Nothing for today.")
                                        .font(.body)
                                        .foregroundStyle(Color.inkSecondary)
                                        .listRowBackground(Color.clear)
                                        .listRowSeparator(.hidden)
                                        .listRowInsets(EdgeInsets(top: 8, leading: 24, bottom: 8, trailing: 24))
                                }
                            } else {
                                Section {
                                    ForEach(todayTodos) { todo in
                                        todoRow(todo)
                                    }
                                    .onMove { move($0, to: $1, in: todayTodos) }
                                }
                            }

                            foldedSection(
                                title: "Later",
                                items: laterTodos,
                                isExpanded: $showLater
                            )
                            foldedSection(
                                title: "Completed",
                                items: completed,
                                isExpanded: $showCompleted
                            )
                        }
                    } else if active.isEmpty && completed.isEmpty {
                        emptySection
                    } else {
                        Section {
                            ForEach(active) { todo in
                                todoRow(todo)
                            }
                        }
                        foldedSection(
                            title: "Completed",
                            items: completed,
                            isExpanded: $showCompleted
                        )
                    }

                    Section {
                        Color.clear
                            .frame(height: 110)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)

                if let undoMessage {
                    UndoToast(message: undoMessage) {
                        undoAction?()
                        dismissUndo()
                    }
                    .padding(.bottom, 92)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSearch = true
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.body.weight(.medium))
                            .foregroundStyle(Color.inkSecondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Search todos")
                }
            }
            .tint(Color.ember)
            .sheet(isPresented: $isQuickAdding) {
                QuickAddView()
            }
            .sheet(isPresented: $showSearch) {
                TodoSearchView { todo in
                    showSearch = false
                    editingTodo = todo
                }
            }
            .sheet(item: $editingTodo) { todo in
                TodoEditorView(todo: todo)
            }
            .sensoryFeedback(.success, trigger: completionCount)
            .animation(.easeInOut(duration: 0.22), value: undoMessage)
            .onChange(of: addRequest) { _, _ in
                isQuickAdding = true
            }
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(.subheadline)
                .foregroundStyle(Color.inkSecondary)
            Text("Today")
                .font(.serif(.largeTitle))
                .foregroundStyle(Color.ink)
            if !todayTodos.isEmpty {
                Text("\(todayTodos.count) to do")
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSecondary)
                    .contentTransition(.numericText())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Folded sections

    @ViewBuilder
    private func foldedSection(
        title: String,
        items: [TodoItem],
        isExpanded: Binding<Bool>
    ) -> some View {
        if !items.isEmpty {
            Section {
                if isExpanded.wrappedValue {
                    ForEach(items) { todo in
                        todoRow(todo)
                    }
                }
            } header: {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isExpanded.wrappedValue.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text("\(title) · \(items.count)")
                            .font(.subheadline.weight(.medium))
                        Image(systemName: isExpanded.wrappedValue ? "chevron.down" : "chevron.right")
                            .font(.caption2.weight(.bold))
                        Spacer()
                    }
                    .foregroundStyle(Color.inkSecondary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets(top: 16, leading: 24, bottom: 0, trailing: 24))
                .accessibilityLabel("\(title), \(items.count) todos")
                .accessibilityHint(isExpanded.wrappedValue ? "Double tap to collapse" : "Double tap to expand")
            }
        }
    }

    private var emptySection: some View {
        Section {
            PaperEmptyState(
                icon: searchText.isEmpty ? "circle.dashed" : "magnifyingglass",
                title: searchText.isEmpty ? "A clear page" : "No matches",
                message: searchText.isEmpty
                    ? "Add the first thing worth doing."
                    : "Nothing matches \"\(searchText)\".",
                buttonTitle: searchText.isEmpty ? "Add a todo" : "Clear search"
            ) {
                if searchText.isEmpty {
                    isQuickAdding = true
                } else {
                    searchText = ""
                }
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 32, leading: 24, bottom: 24, trailing: 24))
        }
    }

    // MARK: Row

    private func todoRow(_ todo: TodoItem) -> some View {
        HStack(spacing: 14) {
            FillCheckbox(isChecked: todo.isCompleted, color: .doneGreen, size: 26) {
                toggle(todo)
            }

            Text(todo.title)
                .font(.body)
                .foregroundStyle(todo.isCompleted ? Color.inkSecondary : Color.ink)
                .strikethrough(todo.isCompleted, color: Color.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            if todo.isStarred && !todo.isCompleted {
                Image(systemName: "star.fill")
                    .font(.caption)
                    .foregroundStyle(Color.ember)
                    .accessibilityLabel("Important")
            }

            if let label = timeLabel(todo) {
                Text(label)
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(todo.isOverdue && !todo.isCompleted ? Color.ember : Color.inkSecondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .onTapGesture { editingTodo = todo }
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(Color.hairline)
        .listRowInsets(EdgeInsets(top: 2, leading: 24, bottom: 2, trailing: 24))
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                toggle(todo)
            } label: {
                Label(todo.isCompleted ? "Undo" : "Done",
                      systemImage: todo.isCompleted ? "arrow.uturn.backward" : "checkmark")
            }
            .tint(Color.doneGreen)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                delete(todo)
            } label: {
                Label("Delete", systemImage: "trash")
            }
            if !todo.isCompleted {
                Button {
                    scheduleTomorrow(todo)
                } label: {
                    Label("Tomorrow", systemImage: "calendar.badge.clock")
                }
                .tint(Color.inkSecondary)
            }
        }
        .contextMenu {
            Button {
                editingTodo = todo
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            Button {
                todo.isStarred.toggle()
            } label: {
                Label(todo.isStarred ? "Unstar" : "Star", systemImage: "star")
            }
            if !todo.isCompleted {
                Button {
                    scheduleTomorrow(todo)
                } label: {
                    Label("Tomorrow", systemImage: "calendar.badge.clock")
                }
            }
            Button(role: .destructive) {
                delete(todo)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// Only one quiet label on the right: the time today, the day later.
    private func timeLabel(_ todo: TodoItem) -> String? {
        guard let dueDate = todo.dueDate, !todo.isCompleted else { return nil }
        let calendar = Calendar.current
        if calendar.isDateInToday(dueDate) {
            return dueDate.formatted(.dateTime.hour().minute())
        }
        if calendar.isDateInTomorrow(dueDate) {
            return "Tomorrow"
        }
        if todo.isOverdue {
            return dueDate.formatted(.dateTime.day().month(.abbreviated))
        }
        return dueDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    // MARK: Actions

    private func move(_ offsets: IndexSet, to destination: Int, in items: [TodoItem]) {
        var reordered = items
        reordered.move(fromOffsets: offsets, toOffset: destination)
        for (index, todo) in reordered.enumerated() {
            todo.sortOrder = Double(index)
        }
    }

    private func toggle(_ todo: TodoItem) {
        let wasCompleted = todo.isCompleted
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            todo.isCompleted.toggle()
            todo.completedAt = todo.isCompleted ? Date() : nil
        }
        if todo.isCompleted {
            completionCount += 1
            NotificationManager.cancelTodoReminder(for: todo.id)
            if todo.repeatRule != .none, let dueDate = todo.dueDate,
               let next = todo.repeatRule.nextDate(after: dueDate) {
                let nextTodo = TodoItem(
                    title: todo.title,
                    notes: todo.notes,
                    dueDate: next,
                    priority: todo.priority,
                    category: todo.category,
                    reminderEnabled: todo.reminderEnabled
                )
                nextTodo.isStarred = todo.isStarred
                nextTodo.repeatRule = todo.repeatRule
                nextTodo.steps = todo.steps.map { TodoStep(title: $0.title) }
                modelContext.insert(nextTodo)
                Task { await NotificationManager.scheduleTodoReminder(for: nextTodo) }
            }
            showUndo(message: "Done") {
                todo.isCompleted = wasCompleted
                todo.completedAt = nil
            }
        } else {
            Task { await NotificationManager.scheduleTodoReminder(for: todo) }
        }
    }

    private func delete(_ todo: TodoItem) {
        NotificationManager.cancelTodoReminder(for: todo.id)
        withAnimation {
            todo.isTrashed = true
        }
        showUndo(message: "Deleted") {
            todo.isTrashed = false
            Task { await NotificationManager.scheduleTodoReminder(for: todo) }
        }
    }

    private func scheduleTomorrow(_ todo: TodoItem) {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        let previousDue = todo.dueDate
        let previousMyDay = todo.myDayDate
        withAnimation(.easeInOut(duration: 0.2)) {
            todo.dueDate = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow)
            todo.myDayDate = nil
        }
        Task { await NotificationManager.scheduleTodoReminder(for: todo) }
        showUndo(message: "Moved to tomorrow") {
            todo.dueDate = previousDue
            todo.myDayDate = previousMyDay
        }
    }

    private func showUndo(message: String, action: @escaping () -> Void) {
        undoMessage = message
        undoAction = action
        undoToken += 1
        let token = undoToken
        Task {
            try? await Task.sleep(for: .seconds(5))
            if undoToken == token {
                dismissUndo()
            }
        }
    }

    private func dismissUndo() {
        undoMessage = nil
        undoAction = nil
    }
}

// MARK: - Quick add

/// One field. Dates typed in plain words are understood quietly.
struct QuickAddView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var text = ""
    @State private var addedCount = 0
    @FocusState private var isFocused: Bool

    private var parsed: ParsedQuickAdd {
        QuickAddParser.parse(text)
    }

    private var canSave: Bool {
        !parsed.title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                TextField("What needs doing?", text: $text)
                    .font(.serif(.title3))
                    .foregroundStyle(Color.ink)
                    .focused($isFocused)
                    .submitLabel(.done)
                    .onSubmit { save(keepOpen: true) }
                    .padding(.top, 12)

                if let dueDate = parsed.dueDate, !text.isEmpty {
                    Text(dueDate.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute()))
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSecondary)
                }

                if addedCount > 0 {
                    Text("\(addedCount) added")
                        .font(.subheadline)
                        .foregroundStyle(Color.doneGreen)
                }

                Spacer()
            }
            .padding(.horizontal, 24)
            .background(Color.paper)
            .navigationTitle("New todo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSearch = true
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.body.weight(.medium))
                            .foregroundStyle(Color.inkSecondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Search todos")
                }
            }
            .tint(Color.ember)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if canSave { save(keepOpen: false) } else { dismiss() }
                    }
                    .fontWeight(.semibold)
                }
            }
            .sensoryFeedback(.success, trigger: addedCount)
        }
        .presentationDetents([.height(240), .medium])
        .presentationDragIndicator(.visible)
        .onAppear { isFocused = true }
    }

    private func save(keepOpen: Bool) {
        guard canSave else { return }
        let result = parsed
        let todo = TodoItem(
            title: result.title,
            dueDate: result.dueDate,
            priority: result.isStarred ? .high : .normal,
            reminderEnabled: result.dueDate != nil
        )
        todo.isStarred = result.isStarred
        todo.repeatRule = result.repeatRule
        if result.dueDate == nil || Calendar.current.isDateInToday(result.dueDate ?? .distantPast) {
            todo.myDayDate = Calendar.current.startOfDay(for: Date())
        }
        modelContext.insert(todo)
        Task { await NotificationManager.scheduleTodoReminder(for: todo) }
        addedCount += 1
        text = ""
        if keepOpen {
            isFocused = true
        } else {
            dismiss()
        }
    }
}


/// Search lives behind the toolbar icon, never on the main screen.
struct TodoSearchView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \TodoItem.createdAt, order: .reverse) private var allTodos: [TodoItem]
    @State private var query = ""
    @FocusState private var isFocused: Bool
    var onSelect: (TodoItem) -> Void

    private var results: [TodoItem] {
        let visible = allTodos.filter { !$0.isTrashed }
        guard !query.isEmpty else { return visible }
        return visible.filter {
            $0.title.localizedCaseInsensitiveContains(query)
                || $0.notes.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Search todos", text: $query)
                        .font(.body)
                        .focused($isFocused)
                        .autocorrectionDisabled()
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                Section {
                    ForEach(results) { todo in
                        Button {
                            onSelect(todo)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(todo.isCompleted ? Color.doneGreen : Color.inkSecondary)
                                Text(todo.title)
                                    .font(.body)
                                    .foregroundStyle(todo.isCompleted ? Color.inkSecondary : Color.ink)
                                    .strikethrough(todo.isCompleted, color: Color.inkSecondary)
                                Spacer()
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .listRowSeparatorTint(Color.hairline)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .tint(Color.ember)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear { isFocused = true }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
