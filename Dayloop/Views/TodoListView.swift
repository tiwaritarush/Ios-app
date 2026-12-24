import SwiftData
import SwiftUI

enum TodoFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case today = "Today"
    case upcoming = "Upcoming"
    case done = "Done"

    var id: String { rawValue }
}

struct TodoListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TodoItem.createdAt, order: .reverse) private var todos: [TodoItem]

    @State private var filter: TodoFilter = .all
    @State private var searchText = ""
    @State private var editingTodo: TodoItem?
    @State private var isAddingTodo = false
    @State private var completionCount = 0

    private var filteredTodos: [TodoItem] {
        todos.filter { todo in
            let matchesSearch = searchText.isEmpty
                || todo.title.localizedCaseInsensitiveContains(searchText)
                || todo.notes.localizedCaseInsensitiveContains(searchText)
            guard matchesSearch else { return false }

            switch filter {
            case .all:
                return true
            case .today:
                return !todo.isCompleted && (todo.isDueToday || todo.isOverdue)
            case .upcoming:
                guard let dueDate = todo.dueDate else { return false }
                return !todo.isCompleted && dueDate > Calendar.current.startOfDay(for: Date())
                    && !Calendar.current.isDateInToday(dueDate)
            case .done:
                return todo.isCompleted
            }
        }
        .sorted(by: sortTodos)
    }

    private func sortTodos(_ lhs: TodoItem, _ rhs: TodoItem) -> Bool {
        if lhs.isCompleted != rhs.isCompleted { return !lhs.isCompleted }
        if lhs.priorityRaw != rhs.priorityRaw { return lhs.priorityRaw > rhs.priorityRaw }
        switch (lhs.dueDate, rhs.dueDate) {
        case let (left?, right?): return left < right
        case (_?, nil): return true
        case (nil, _?): return false
        case (nil, nil): return lhs.createdAt > rhs.createdAt
        }
    }

    private var activeTodos: [TodoItem] { filteredTodos.filter { !$0.isCompleted } }
    private var completedTodos: [TodoItem] { filteredTodos.filter(\.isCompleted) }

    private var overallProgress: Double {
        guard !todos.isEmpty else { return 0 }
        return Double(todos.filter(\.isCompleted).count) / Double(todos.count)
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                DayloopBackground()

                List {
                    Section {
                        header
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 4, trailing: 20))
                    }

                    Section {
                        filterBar
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
                    }

                    if filteredTodos.isEmpty {
                        Section {
                            emptyState
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 24, leading: 20, bottom: 24, trailing: 20))
                        }
                    } else {
                        if !activeTodos.isEmpty {
                            Section {
                                ForEach(activeTodos) { todo in
                                    todoRow(todo)
                                }
                            } header: {
                                DayloopSectionHeader(
                                    title: filter == .done ? "Done" : "Up next",
                                    count: activeTodos.count
                                )
                                .listRowInsets(EdgeInsets(top: 14, leading: 20, bottom: 2, trailing: 20))
                            }
                        }

                        if !completedTodos.isEmpty {
                            Section {
                                ForEach(completedTodos) { todo in
                                    todoRow(todo)
                                }
                            } header: {
                                DayloopSectionHeader(title: "Completed", count: completedTodos.count)
                                    .listRowInsets(EdgeInsets(top: 18, leading: 20, bottom: 2, trailing: 20))
                            }
                        }
                    }

                    Section {
                        Color.clear
                            .frame(height: 96)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search todos")

                AddCircleButton(label: "Add todo") {
                    isAddingTodo = true
                }
                .padding(.trailing, 22)
                .padding(.bottom, 104)
            }
            .navigationTitle("Todo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .tint(Color.ember)
            .sheet(isPresented: $isAddingTodo) {
                TodoEditorView(todo: nil)
            }
            .sheet(item: $editingTodo) { todo in
                TodoEditorView(todo: todo)
            }
            .sensoryFeedback(.success, trigger: completionCount)
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Color.inkSecondary)

            Text(greeting)
                .font(.serif(.largeTitle))
                .foregroundStyle(Color.ink)

            Text(headerSubtitle)
                .font(.body)
                .foregroundStyle(Color.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if !todos.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressBar(progress: overallProgress, color: .doneGreen)
                    Text("\(todos.filter(\.isCompleted).count) of \(todos.count) done · \(Int((overallProgress * 100).rounded()))%")
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Color.inkSecondary)
                        .contentTransition(.numericText())
                }
                .padding(.top, 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Still looping"
        }
    }

    private var headerSubtitle: String {
        let remaining = todos.filter { !$0.isCompleted }.count
        if todos.isEmpty { return "Nothing on the page yet. Add the first thing worth doing." }
        if remaining == 0 { return "Everything is done. The page is clear." }
        return "\(remaining) \(remaining == 1 ? "thing" : "things") left. One check at a time."
    }

    // MARK: Filters

    private var filterBar: some View {
        HStack(spacing: 20) {
            ForEach(TodoFilter.allCases) { option in
                let isSelected = filter == option
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        filter = option
                    }
                } label: {
                    VStack(spacing: 6) {
                        Text(option.rawValue)
                            .font(.subheadline.weight(isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .fixedSize()
                            .foregroundStyle(isSelected ? Color.ink : Color.inkSecondary)
                        Rectangle()
                            .fill(isSelected ? Color.ember : Color.clear)
                            .frame(height: 2)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
            Spacer(minLength: 0)
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.hairline)
                .frame(height: 1)
        }
    }

    // MARK: Rows

    private func todoRow(_ todo: TodoItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            FillCheckbox(isChecked: todo.isCompleted, color: .doneGreen, size: 28) {
                toggle(todo)
            }
            .padding(.top, -6)

            VStack(alignment: .leading, spacing: 4) {
                Text(todo.title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(todo.isCompleted ? Color.inkSecondary : Color.ink)
                    .strikethrough(todo.isCompleted, color: Color.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if !todo.notes.isEmpty {
                    Text(todo.notes)
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSecondary)
                        .lineLimit(2)
                }

                metaLine(todo)
                    .padding(.top, 2)
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture { editingTodo = todo }
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(Color.hairline)
        .listRowInsets(EdgeInsets(top: 2, leading: 20, bottom: 2, trailing: 20))
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                delete(todo)
            } label: {
                Label("Delete", systemImage: "trash")
            }
            Button {
                editingTodo = todo
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            .tint(Color.inkSecondary)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                toggle(todo)
            } label: {
                Label(todo.isCompleted ? "Undo" : "Done", systemImage: todo.isCompleted ? "arrow.uturn.backward" : "checkmark")
            }
            .tint(Color.doneGreen)
        }
        .accessibilityElement(children: .contain)
    }

    private func metaLine(_ todo: TodoItem) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(todo.category.color)
                .frame(width: 7, height: 7)
            Text(todo.category.rawValue)
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.inkSecondary)

            if todo.priority == .high && !todo.isCompleted {
                Text("·")
                    .font(.caption)
                    .foregroundStyle(Color.inkSecondary)
                HStack(spacing: 3) {
                    Image(systemName: "flag.fill")
                        .font(.caption2.weight(.semibold))
                    Text("High")
                        .font(.caption.weight(.semibold))
                }
                .foregroundStyle(Color.ember)
            }

            if let dueDate = todo.dueDate {
                Text("·")
                    .font(.caption)
                    .foregroundStyle(Color.inkSecondary)
                Text(dueLabel(for: todo, dueDate: dueDate))
                    .font(.caption.weight(todo.isOverdue || todo.isDueToday ? .semibold : .medium))
                    .foregroundStyle(dueColor(for: todo))
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func dueColor(for todo: TodoItem) -> Color {
        if todo.isCompleted { return .inkSecondary }
        if todo.isOverdue { return .ember }
        if todo.isDueToday { return .ink }
        return .inkSecondary
    }

    /// Human due label: "Today 6:00 PM", "Tomorrow", "Fri 12 Dec",
    /// prefixed with "Overdue ·" when the time has passed.
    private func dueLabel(for todo: TodoItem, dueDate: Date) -> String {
        let calendar = Calendar.current
        let base: String
        if calendar.isDateInToday(dueDate) {
            base = "Today \(dueDate.formatted(.dateTime.hour().minute()))"
        } else if calendar.isDateInTomorrow(dueDate) {
            base = "Tomorrow \(dueDate.formatted(.dateTime.hour().minute()))"
        } else if calendar.isDate(dueDate, equalTo: Date(), toGranularity: .year) {
            base = dueDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        } else {
            base = dueDate.formatted(.dateTime.day().month(.abbreviated).year())
        }
        return todo.isOverdue ? "Overdue · \(base)" : base
    }

    // MARK: Empty state

    private var emptyState: some View {
        PaperEmptyState(
            icon: emptyIcon,
            title: emptyTitle,
            message: emptyMessage,
            buttonTitle: searchText.isEmpty ? "Add a todo" : "Clear search"
        ) {
            if searchText.isEmpty {
                isAddingTodo = true
            } else {
                searchText = ""
            }
        }
    }

    private var emptyIcon: String {
        if !searchText.isEmpty { return "magnifyingglass" }
        return filter == .done ? "checkmark.circle" : "circle.dashed"
    }

    private var emptyTitle: String {
        if !searchText.isEmpty { return "No matches" }
        switch filter {
        case .all: return "A clear page"
        case .today: return "Nothing due today"
        case .upcoming: return "Nothing coming up"
        case .done: return "Nothing done yet"
        }
    }

    private var emptyMessage: String {
        if !searchText.isEmpty {
            return "No todos match \"\(searchText)\". Try a shorter search, or clear it to see everything."
        }
        switch filter {
        case .all:
            return "Write down the first thing worth doing, give it a day if it has one, and check it off when it is done."
        case .today:
            return "Todos due today, and anything overdue, land here. Add one with today's date to see it on this page."
        case .upcoming:
            return "Todos with a future due date land here, in the order they come due."
        case .done:
            return "Checked-off todos collect here, so you can see what the day actually held."
        }
    }

    // MARK: Actions

    private func toggle(_ todo: TodoItem) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            todo.isCompleted.toggle()
            todo.completedAt = todo.isCompleted ? Date() : nil
        }
        if todo.isCompleted {
            completionCount += 1
            NotificationManager.cancelTodoReminder(for: todo.id)
        } else {
            Task { await NotificationManager.scheduleTodoReminder(for: todo) }
        }
    }

    private func delete(_ todo: TodoItem) {
        NotificationManager.cancelTodoReminder(for: todo.id)
        withAnimation {
            modelContext.delete(todo)
        }
    }
}
