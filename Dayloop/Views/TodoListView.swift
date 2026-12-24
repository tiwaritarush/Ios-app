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
                            .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
                    }

                    Section {
                        filterBar
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 2, leading: 20, bottom: 10, trailing: 20))
                    }

                    if filteredTodos.isEmpty {
                        Section {
                            emptyState
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .listRowInsets(EdgeInsets(top: 30, leading: 20, bottom: 30, trailing: 20))
                        }
                    } else {
                        if !activeTodos.isEmpty {
                            Section {
                                ForEach(activeTodos) { todo in
                                    todoRow(todo)
                                }
                            } header: {
                                sectionHeader(filter == .done ? "Done" : "Up next", count: activeTodos.count)
                            }
                        }

                        if !completedTodos.isEmpty {
                            Section {
                                ForEach(completedTodos) { todo in
                                    todoRow(todo)
                                }
                            } header: {
                                sectionHeader("Completed", count: completedTodos.count)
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

                addButton
                    .padding(.trailing, 22)
                    .padding(.bottom, 104)
            }
            .navigationTitle("Todo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .sheet(isPresented: $isAddingTodo) {
                TodoEditorView(todo: nil)
            }
            .sheet(item: $editingTodo) { todo in
                TodoEditorView(todo: todo)
            }
            .sensoryFeedback(.success, trigger: completionCount)
        }
    }

    private var header: some View {
        HStack(spacing: 18) {
            ZStack {
                ProgressRing(progress: overallProgress, color: .teal, lineWidth: 10, size: 82)
                Text("\(Int((overallProgress * 100).rounded()))%")
                    .font(.system(size: 19, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(greeting)
                    .font(.system(size: 27, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                Text(headerSubtitle)
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .dayloopCard()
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
        if todos.isEmpty { return "Add your first todo and start the loop." }
        if remaining == 0 { return "Everything is done. Beautifully clear." }
        return "\(remaining) \(remaining == 1 ? "thing" : "things") left. One check at a time."
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            ForEach(TodoFilter.allCases) { option in
                Button {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                        filter = option
                    }
                } label: {
                    Text(option.rawValue)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(filter == option ? Color.white : Color.white.opacity(0.75))
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(
                            filter == option ? AnyShapeStyle(Color.indigo.gradient) : AnyShapeStyle(Color.white.opacity(0.12)),
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(filter == option ? [.isSelected] : [])
            }
        }
    }

    private func sectionHeader(_ title: String, count: Int) -> some View {
        HStack {
            Text(title.uppercased())
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
            Text("\(count)")
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(.horizontal, 4)
    }

    private func todoRow(_ todo: TodoItem) -> some View {
        HStack(spacing: 13) {
            FillCheckbox(isChecked: todo.isCompleted, color: todo.category.color, size: 32) {
                toggle(todo)
            }

            VStack(alignment: .leading, spacing: 7) {
                Text(todo.title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(todo.isCompleted ? 0.55 : 1))
                    .strikethrough(todo.isCompleted, color: .white.opacity(0.6))
                    .fixedSize(horizontal: false, vertical: true)

                if !todo.notes.isEmpty {
                    Text(todo.notes)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(2)
                }

                HStack(spacing: 7) {
                    Chip(icon: todo.category.icon, text: todo.category.rawValue, color: todo.category.color)
                    if todo.priority == .high {
                        Chip(icon: todo.priority.icon, text: "High", color: .orange)
                    }
                    if let dueDate = todo.dueDate {
                        Chip(
                            icon: "calendar",
                            text: dueDate.formatted(.dateTime.day().month(.abbreviated).hour().minute()),
                            color: todo.isOverdue ? .red : .teal
                        )
                    }
                }
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white.opacity(0.35))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .dayloopCard(cornerRadius: 22)
        .contentShape(Rectangle())
        .onTapGesture { editingTodo = todo }
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 5, leading: 20, bottom: 5, trailing: 20))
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
            .tint(.indigo)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                toggle(todo)
            } label: {
                Label(todo.isCompleted ? "Undo" : "Done", systemImage: todo.isCompleted ? "arrow.uturn.backward" : "checkmark")
            }
            .tint(.teal)
        }
        .accessibilityElement(children: .contain)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: filter == .done ? "checkmark.seal.fill" : "sparkles")
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(.white.opacity(0.9))
            Text(emptyTitle)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Text(emptySubtitle)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.72))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .dayloopCard()
    }

    private var emptyTitle: String {
        switch filter {
        case .all: return "A clear loop"
        case .today: return "Nothing due today"
        case .upcoming: return "No upcoming todos"
        case .done: return "Nothing completed yet"
        }
    }

    private var emptySubtitle: String {
        searchText.isEmpty
            ? "Tap the plus button to add something worth doing."
            : "No todos match your search."
    }

    private var addButton: some View {
        Button {
            isAddingTodo = true
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 24, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 62, height: 62)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(.indigo).interactive(), in: .circle)
        .shadow(color: Color.black.opacity(0.28), radius: 18, y: 8)
        .accessibilityLabel("Add todo")
    }

    private func toggle(_ todo: TodoItem) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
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
