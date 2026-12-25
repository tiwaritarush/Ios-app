import SwiftData
import SwiftUI

enum DayloopTab: String, CaseIterable {
    case todo = "Todo"
    case tracker = "Tracker"

    var icon: String {
        switch self {
        case .todo: return "checklist"
        case .tracker: return "flame.fill"
        }
    }
}

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var allTodos: [TodoItem]
    @Query private var allPlans: [TrackerPlan]
    @State private var selectedTab: DayloopTab = .todo
    @State private var addRequest = 0
    @Namespace private var chromeNamespace

    var body: some View {
        ZStack(alignment: .bottom) {
            DayloopBackground()

            Group {
                switch selectedTab {
                case .todo:
                    TodoListView(addRequest: addRequest)
                case .tracker:
                    TrackerListView(addRequest: addRequest)
                }
            }
            .transition(.opacity)

            bottomChrome
                .padding(.horizontal, 20)
                .padding(.bottom, 14)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: selectedTab)
        .sensoryFeedback(.selection, trigger: selectedTab)
        .task {
            DemoSeed.seedIfNeeded(in: modelContext)
            refreshWidgetSnapshot()
        }
        .onChange(of: widgetSnapshotFingerprint) {
            refreshWidgetSnapshot()
        }
        .onOpenURL { url in
            // Widget tap: dayloop://tracker or dayloop://todo
            switch url.host {
            case "tracker":
                selectedTab = .tracker
            case "todo":
                selectedTab = .todo
            default:
                break
            }
        }
    }

    /// Changes whenever anything the widget shows changes, so the shared
    /// snapshot and widget timelines stay current without polling.
    private var widgetSnapshotFingerprint: String {
        let todoPart = allTodos
            .map { "\($0.id)|\($0.title)|\($0.isCompleted)|\($0.isTrashed)|\($0.myDayDate?.timeIntervalSince1970 ?? 0)|\($0.dueDate?.timeIntervalSince1970 ?? 0)" }
            .joined(separator: ";")
        let planPart = allPlans
            .map { plan in
                let today = plan.todayDay
                return "\(plan.id)|\(plan.title)|\(plan.currentStreak)|\(today?.isCompleted ?? false)|\(today?.stateRaw ?? "")"
            }
            .joined(separator: ";")
        return todoPart + "#" + planPart
    }

    private func refreshWidgetSnapshot() {
        WidgetSnapshotWriter.refresh(todos: allTodos, plans: allPlans)
    }

    /// Floating Liquid Glass chrome: one untinted glass pane with a solid
    /// ink selection pill, plus the single ember glassProminent add button.
    /// Glass is chrome; the paper content scrolls underneath it.
    private var bottomChrome: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                HStack(spacing: 0) {
                    ForEach(DayloopTab.allCases, id: \.self) { tab in
                        let isSelected = selectedTab == tab
                        Button {
                            selectedTab = tab
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: tab.icon)
                                    .font(.subheadline.weight(.semibold))
                                Text(tab.rawValue)
                                    .font(.subheadline.weight(.semibold))
                            }
                            .foregroundStyle(isSelected ? Color.paper : Color.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(Color.ink)
                                        .matchedGeometryEffect(
                                            id: "selectionPill",
                                            in: chromeNamespace
                                        )
                                }
                            }
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(tab.rawValue)
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
                .padding(5)
                .glassEffect(.regular, in: .capsule)

                Button {
                    addRequest += 1
                } label: {
                    Image(systemName: "plus")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 58, height: 58)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.tint(.ember).interactive(), in: .circle)
                .accessibilityLabel(selectedTab == .todo ? "Add todo" : "Add tracker")
            }
        }
        .shadow(color: Color.ink.opacity(0.16), radius: 18, y: 8)
    }
}

/// Demo content for simulator screenshots only. It seeds once, only in the
/// simulator, and only when the store is completely empty, so it can never
/// appear on a real device or duplicate itself.
enum DemoSeed {
    static func seedIfNeeded(in modelContext: ModelContext) {
        guard ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] != nil else {
            return
        }
        let todoCount = (try? modelContext.fetchCount(FetchDescriptor<TodoItem>())) ?? 0
        let planCount = (try? modelContext.fetchCount(FetchDescriptor<TrackerPlan>())) ?? 0
        guard todoCount == 0, planCount == 0 else { return }

        let calendar = Calendar.current
        let now = Date()
        let todayEvening = calendar.date(
            bySettingHour: 18, minute: 30, second: 0, of: now
        ) ?? now
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
        let tomorrowMorning = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: tomorrow) ?? tomorrow

        let graphProblems = TodoItem(
            title: "Finish graph problems",
            notes: "BFS, DFS, topological sort",
            dueDate: todayEvening,
            priority: .high,
            category: .study
        )
        graphProblems.isStarred = true
        graphProblems.myDayDate = calendar.startOfDay(for: now)
        graphProblems.steps = [
            TodoStep(title: "BFS on grid", isDone: true),
            TodoStep(title: "DFS cycle check", isDone: true),
            TodoStep(title: "Topological sort"),
            TodoStep(title: "Write up notes")
        ]
        let walk = TodoItem(
            title: "30 minute walk",
            priority: .normal,
            category: .health
        )
        walk.isCompleted = true
        walk.myDayDate = calendar.startOfDay(for: now)
        walk.completedAt = calendar.date(byAdding: .hour, value: -1, to: now) ?? now
        let trainTickets = TodoItem(
            title: "Book train tickets",
            notes: "Window seat if there is one",
            dueDate: tomorrowMorning,
            priority: .normal,
            category: .personal
        )
        let reviseNotes = TodoItem(title: "Revise DSA notes", priority: .normal, category: .study)
        reviseNotes.myDayDate = calendar.startOfDay(for: now)
        let callHome = TodoItem(title: "Call home", priority: .normal, category: .personal)
        callHome.myDayDate = calendar.startOfDay(for: now)
        for todo in [graphProblems, reviseNotes, callHome, walk, trainTickets] {
            modelContext.insert(todo)
        }

        // DSA for 10 days, started four days ago: days 1-4 done, today is
        // day 5 and still open, so the streak reads 4 and Today shows.
        let startDate = calendar.date(byAdding: .day, value: -4, to: calendar.startOfDay(for: now)) ?? now
        let plan = TrackerPlan(
            title: "DSA",
            totalDays: 10,
            startDate: startDate,
            colorName: AppColorOption.orange.rawValue,
            iconName: "chevron.left.forwardslash.chevron.right",
            reminderEnabled: false,
            reminderHour: 20,
            reminderMinute: 0
        )
        plan.minimumVersion = "One problem, even an easy one"
        modelContext.insert(plan)
        for dayNumber in 1...10 {
            let date = calendar.date(byAdding: .day, value: dayNumber - 1, to: startDate) ?? startDate
            let day = TrackerDay(dayNumber: dayNumber, date: date, plan: plan)
            if dayNumber <= 4 {
                day.isCompleted = true
                day.completedAt = date
            }
            if dayNumber == 3 {
                day.note = "Graphs: BFS and DFS finally clicked."
            }
            modelContext.insert(day)
            plan.days.append(day)
        }

        try? modelContext.save()
    }
}
