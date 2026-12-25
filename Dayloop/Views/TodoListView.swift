import SwiftData
import SwiftUI

enum TodoFilter: String, CaseIterable, Identifiable {
    case myDay = "My Day"
    case planned = "Planned"
    case important = "Important"
    case all = "All"

    var id: String { rawValue }
}

struct TodoListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TodoItem.createdAt, order: .reverse) private var allTodos: [TodoItem]

    var addRequest: Int = 0

    @State private var filter: TodoFilter = .myDay
    @State private var searchText = ""
    @State private var editingTodo: TodoItem?
    @State private var isQuickAdding = false
    @State private var completionCount = 0
    @State private var showCompleted = false
    @State private var undoMessage: String?
    @State private var undoAction: (() -> Void)?
    @State private var undoToken = 0

    private var todos: [TodoItem] {
        allTodos.filter { !$0.isDeleted }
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
        if lhs.isStarred != rhs.isStarred { return lhs.isStarred }
        if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
        switch (lhs.dueDate, rhs.dueDate) {
        case let (left?, right?): return left < right
        case (_?, nil): return true
        case (nil, _?): return false
        case (nil, nil): return lhs.createdAt > rhs.createdAt
        }
    }

    // MARK: My Day

    private var myDayFocus: [TodoItem] {
        active.filter { $0.isInMyDay || $0.isDueToday || $0.isOverdue }
    }

    private var myDayDaytime: [TodoItem] {
        myDayFocus.filter { !isEvening($0) }
    }

    private var myDayEvening: [TodoItem] {
        myDayFocus.filter { isEvening($0) }
    }

    private func isEvening(_ todo: TodoItem) -> Bool {
        guard let dueDate = todo.dueDate, todo.isDueToday else { return false }
        return Calendar.current.component(.hour, from: dueDate) >= 17
    }

    /// Explainable suggestions: starred, due tomorrow, or due this week,
    /// never auto-added. Capped so the tray stays a tray, not a pile.
    private var suggestions: [TodoItem] {
        let calendar = Calendar.current
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: Date()) ?? Date()
        return active.filter { todo in
            guard !myDayFocus.contains(where: { $0.id == todo.id }) else { return false }
            if todo.isStarred { return true }
            if let dueDate = todo.dueDate, dueDate <= weekEnd { return true }
            return false
        }
        .prefix(5)
        .map { $0 }
    }

    private var myDayCompleted: [TodoItem] {
        completed.filter {
            $0.isInMyDay || Calendar.current.isDateInToday($0.completedAt ?? .distantPast)
        }
    }

    // MARK: Planned

    private func plannedGroup(_ todo: TodoItem) -> String {
        guard let dueDate = todo.dueDate else { return "No date" }
        let calendar = Calendar.current
        if todo.isOverdue { return "Earlier" }
        if calendar.isDateInToday(dueDate) { return "Today" }
        if calendar.isDateInTomorrow(dueDate) { return "Tomorrow" }
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: Date()) ?? Date()
        if dueDate <= weekEnd { return "This week" }
        return "Later"
    }

    private var plannedSections: [(String, [TodoItem])] {
        let order = ["Earlier", "Today", "Tomorrow", "This week", "Later", "No date"]
        let grouped = Dictionary(grouping: active, by: plannedGroup)
        return order.compactMap { key in
            grouped[key].map { (key, $0) }
        }
    }

    private var importantTodos: [TodoItem] {
        active.filter(\.isStarred)
    }

    private var overallProgress: Double {
        let doneToday = myDayCompleted.count
        let totalToday = myDayFocus.count + doneToday
        guard totalToday > 0 else { return 0 }
        return Double(doneToday) / Double(totalToday)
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
                            .listRowInsets(EdgeInsets(top: 12, leading: 20, bottom: 4, trailing: 20))
                    }

                    Section {
                        filterBar
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
                    }

                    contentSections

                    Section {
                        Color.clear
                            .frame(height: 110)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .searchable(
                    text: $searchText,
                    placement: .navigationBarDrawer(displayMode: .automatic),
                    prompt: "Search todos"
                )

                if let undoMessage {
                    UndoToast(message: undoMessage) {
                        undoAction?()
                        dismissUndo()
                    }
                    .padding(.bottom, 92)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .navigationTitle("Todo")
            .navigationBarTitleDisplayMode(.inline)
            .tint(Color.ember)
            .sheet(isPresented: $isQuickAdding) {
                QuickAddView()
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

    @ViewBuilder
    private var contentSections: some View {
        switch filter {
        case .myDay:
            if myDayFocus.isEmpty && suggestions.isEmpty && myDayCompleted.isEmpty {
                emptySection
            } else {
                if !myDayDaytime.isEmpty {
                    todoSection(title: "Focus", todos: myDayDaytime)
                }
                if !myDayEvening.isEmpty {
                    todoSection(title: "This evening", todos: myDayEvening)
                }
                if !suggestions.isEmpty {
                    Section {
                        ForEach(suggestions) { todo in
                            suggestionRow(todo)
                        }
                    } header: {
                        DayloopSectionHeader(title: "Suggested for today", count: suggestions.count)
                            .listRowInsets(EdgeInsets(top: 18, leading: 20, bottom: 2, trailing: 20))
                    }
                }
                completedSection(myDayCompleted)
            }
        case .planned:
            if active.isEmpty {
                emptySection
            } else {
                ForEach(plannedSections, id: \.0) { title, group in
                    todoSection(title: title, todos: group)
                }
                completedSection(completed)
            }
        case .important:
            if importantTodos.isEmpty {
                emptySection
            } else {
                todoSection(title: "Starred", todos: importantTodos)
                completedSection(completed.filter(\.isStarred))
            }
        case .all:
            if active.isEmpty && completed.isEmpty {
                emptySection
            } else {
                if !active.isEmpty {
                    todoSection(title: "Up next", todos: active, reorderable: true)
                }
                completedSection(completed)
            }
        }
    }

    private func todoSection(
        title: String,
        todos: [TodoItem],
        reorderable: Bool = false
    ) -> some View {
        Section {
            ForEach(todos) { todo in
                todoRow(todo)
            }
            .onMove { offsets, destination in
                guard reorderable else { return }
                var reordered = todos
                reordered.move(fromOffsets: offsets, toOffset: destination)
                for (index, todo) in reordered.enumerated() {
                    todo.sortOrder = Double(index)
                }
            }
        } header: {
            DayloopSectionHeader(title: title, count: todos.count)
                .listRowInsets(EdgeInsets(top: 14, leading: 20, bottom: 2, trailing: 20))
        }
    }

    @ViewBuilder
    private func completedSection(_ items: [TodoItem]) -> some View {
        if !items.isEmpty {
            Section {
                if showCompleted {
                    ForEach(items) { todo in
                        todoRow(todo)
                    }
                }
            } header: {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showCompleted.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text("Completed · \(items.count)")
                            .font(.caption.weight(.semibold))
                            .tracking(0.8)
                            .textCase(.uppercase)
                        Image(systemName: showCompleted ? "chevron.down" : "chevron.right")
                            .font(.caption2.weight(.bold))
                        Spacer()
                    }
                    .foregroundStyle(Color.inkSecondary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets(top: 14, leading: 20, bottom: 2, trailing: 20))
                .accessibilityLabel("Completed, \(items.count) todos")
                .accessibilityHint(showCompleted ? "Double tap to collapse" : "Double tap to expand")
            }
        }
    }

    private var emptySection: some View {
        Section {
            emptyState
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 24, leading: 20, bottom: 24, trailing: 20))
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

            if myDayFocus.count + myDayCompleted.count > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressBar(progress: overallProgress, color: .doneGreen)
                    Text("\(myDayCompleted.count) of \(myDayFocus.count + myDayCompleted.count) done today")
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
        if todos.isEmpty { return "Nothing on the page yet. Add the first thing worth doing." }
        if myDayFocus.isEmpty && myDayCompleted.isEmpty {
            return "A fresh page. Pull one thing into today, or capture a new one."
        }
        if myDayFocus.isEmpty {
            return "Today's page is complete. The loop rests."
        }
        let remaining = myDayFocus.count
        return "\(remaining) \(remaining == 1 ? "thing" : "things") on today's page. One check at a time."
    }

    // MARK: Filters

    private var filterBar: some View {
        HStack(spacing: 18) {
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

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    todo.isStarred.toggle()
                }
            } label: {
                Image(systemName: todo.isStarred ? "star.fill" : "star")
                    .font(.body.weight(.medium))
                    .foregroundStyle(todo.isStarred ? Color.ember : Color.inkSecondary.opacity(0.55))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(todo.isStarred ? "Unstar \(todo.title)" : "Star \(todo.title)")
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture { editingTodo = todo }
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(Color.hairline)
        .listRowInsets(EdgeInsets(top: 2, leading: 20, bottom: 2, trailing: 12))
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                toggle(todo)
            } label: {
                Label(todo.isCompleted ? "Undo" : "Done", systemImage: todo.isCompleted ? "arrow.uturn.backward" : "checkmark")
            }
            .tint(Color.doneGreen)
            if !todo.isCompleted {
                Button {
                    toggleMyDay(todo)
                } label: {
                    Label(todo.isInMyDay ? "Remove" : "My Day", systemImage: "sun.max.fill")
                }
                .tint(Color.ember)
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                delete(todo)
            } label: {
                Label("Delete", systemImage: "trash")
            }
            Button {
                scheduleTomorrow(todo)
            } label: {
                Label("Tomorrow", systemImage: "calendar.badge.clock")
            }
            .tint(Color.inkSecondary)
        }
        .contextMenu {
            Button {
                todo.isStarred.toggle()
            } label: {
                Label(todo.isStarred ? "Unstar" : "Star", systemImage: "star")
            }
            Button {
                toggleMyDay(todo)
            } label: {
                Label(todo.isInMyDay ? "Remove from My Day" : "Add to My Day", systemImage: "sun.max.fill")
            }
            Button {
                scheduleTomorrow(todo)
            } label: {
                Label("Schedule tomorrow", systemImage: "calendar.badge.clock")
            }
            Button {
                editingTodo = todo
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            Button(role: .destructive) {
                delete(todo)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func suggestionRow(_ todo: TodoItem) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(todo.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                Text(suggestionReason(todo))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.inkSecondary)
            }
            Spacer(minLength: 0)
            Button {
                addToMyDay(todo)
            } label: {
                Image(systemName: "plus")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.ember)
                    .frame(width: 44, height: 44)
                    .background(Color.ember.opacity(0.10), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add \(todo.title) to My Day")
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .onTapGesture { editingTodo = todo }
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(Color.hairline)
        .listRowInsets(EdgeInsets(top: 2, leading: 20, bottom: 2, trailing: 20))
    }

    private func suggestionReason(_ todo: TodoItem) -> String {
        if todo.isStarred { return "Starred" }
        if let dueDate = todo.dueDate {
            if Calendar.current.isDateInTomorrow(dueDate) { return "Due tomorrow" }
            return "Due \(dueDate.formatted(.dateTime.weekday(.wide)))"
        }
        return "From your list"
    }

    private func metaLine(_ todo: TodoItem) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(todo.category.color)
                .frame(width: 7, height: 7)
            Text(todo.category.rawValue)
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.inkSecondary)

            if !todo.steps.isEmpty {
                Text("·").font(.caption).foregroundStyle(Color.inkSecondary)
                Text("\(todo.completedStepCount) of \(todo.steps.count) steps")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.inkSecondary)
            }

            if todo.repeatRule != .none {
                Text("·").font(.caption).foregroundStyle(Color.inkSecondary)
                Image(systemName: "repeat")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.inkSecondary)
                    .accessibilityLabel(todo.repeatRule.title)
            }

            if let dueDate = todo.dueDate {
                Text("·").font(.caption).foregroundStyle(Color.inkSecondary)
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
                isQuickAdding = true
            } else {
                searchText = ""
            }
        }
    }

    private var emptyIcon: String {
        if !searchText.isEmpty { return "magnifyingglass" }
        switch filter {
        case .myDay: return "sun.max"
        case .planned: return "calendar"
        case .important: return "star"
        case .all: return "circle.dashed"
        }
    }

    private var emptyTitle: String {
        if !searchText.isEmpty { return "No matches" }
        switch filter {
        case .myDay: return "A fresh page"
        case .planned: return "Nothing scheduled"
        case .important: return "Nothing starred"
        case .all: return "A clear page"
        }
    }

    private var emptyMessage: String {
        if !searchText.isEmpty {
            return "No todos match \"\(searchText)\". Try a shorter search, or clear it to see everything."
        }
        switch filter {
        case .myDay:
            return "My Day starts blank each morning. Add one thing worth doing today, and suggestions will offer yesterday's unfinished work back."
        case .planned:
            return "Todos with a due date land here, grouped Earlier, Today, Tomorrow, and beyond."
        case .important:
            return "Tap the star on any todo and it collects here, across every list."
        case .all:
            return "Write down the first thing worth doing. Try \"Call home tomorrow 6pm\" and Dayloop reads the date for you."
        }
    }

    // MARK: Actions

    private func toggle(_ todo: TodoItem) {
        let wasCompleted = todo.isCompleted
        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
            todo.isCompleted.toggle()
            todo.completedAt = todo.isCompleted ? Date() : nil
        }
        if todo.isCompleted {
            completionCount += 1
            NotificationManager.cancelTodoReminder(for: todo.id)
            // Repeating todos roll to their next occurrence, Google Tasks style.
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
            showUndo(message: "Done. \(todo.title)") {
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
            todo.isDeleted = true
        }
        showUndo(message: "Deleted \(todo.title)") {
            todo.isDeleted = false
            Task { await NotificationManager.scheduleTodoReminder(for: todo) }
        }
    }

    private func addToMyDay(_ todo: TodoItem) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            todo.myDayDate = Calendar.current.startOfDay(for: Date())
        }
    }

    private func toggleMyDay(_ todo: TodoItem) {
        withAnimation(.easeInOut(duration: 0.2)) {
            todo.myDayDate = todo.isInMyDay ? nil : Calendar.current.startOfDay(for: Date())
        }
    }

    private func scheduleTomorrow(_ todo: TodoItem) {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        let previousDue = todo.dueDate
        withAnimation(.easeInOut(duration: 0.2)) {
            todo.dueDate = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow)
        }
        Task { await NotificationManager.scheduleTodoReminder(for: todo) }
        showUndo(message: "Moved to tomorrow") {
            todo.dueDate = previousDue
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

/// Glass-sheet composer with natural-language parsing. Parsed fragments
/// become chips under the field, Todoist style, kept deliberately small.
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
            VStack(alignment: .leading, spacing: 16) {
                TextField("Call home tomorrow 6pm", text: $text)
                    .font(.serif(.title3))
                    .foregroundStyle(Color.ink)
                    .focused($isFocused)
                    .submitLabel(.done)
                    .onSubmit { save(keepOpen: true) }
                    .padding(.top, 8)

                if !text.isEmpty {
                    parsedChips
                }

                Text("Try: today, tomorrow, friday, next monday, 5pm, every day, weekdays, #tag, !important")
                    .font(.caption)
                    .foregroundStyle(Color.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if addedCount > 0 {
                    Text("\(addedCount) added. Keep going, or tap Done.")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.doneGreen)
                }

                Spacer()
            }
            .padding(.horizontal, 20)
            .background(Color.paper)
            .navigationTitle("Quick add")
            .navigationBarTitleDisplayMode(.inline)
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
        .presentationDetents([.height(300), .medium])
        .presentationDragIndicator(.visible)
        .onAppear { isFocused = true }
    }

    private var parsedChips: some View {
        HStack(spacing: 8) {
            if let dueDate = parsed.dueDate {
                chip(
                    icon: "calendar",
                    text: dueDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
                )
            }
            if parsed.isStarred {
                chip(icon: "star.fill", text: "Important")
            }
            if parsed.repeatRule != .none {
                chip(icon: "repeat", text: parsed.repeatRule.title)
            }
            ForEach(parsed.tags, id: \.self) { tag in
                chip(icon: "number", text: tag)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: text)
    }

    private func chip(icon: String, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.ember)
            Text(text)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.ink)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.surface, in: Capsule())
        .overlay {
            Capsule().strokeBorder(Color.hairline, lineWidth: 1)
        }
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
