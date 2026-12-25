import Foundation
import WidgetKit

/// Builds the widget snapshot from live app data and asks WidgetKit to
/// refresh. Called on launch and whenever todos or trackers change.
enum WidgetSnapshotWriter {
    static func refresh(todos: [TodoItem], plans: [TrackerPlan]) {
        let calendar = Calendar.current

        let trackerItems = plans
            .sorted { $0.createdAt < $1.createdAt }
            .compactMap { plan -> WidgetSnapshot.Item? in
                guard let today = plan.todayDay else { return nil }
                return WidgetSnapshot.Item(
                    id: plan.id.uuidString,
                    title: plan.title,
                    isDone: today.isCompleted || today.isRest || today.isFrozen
                )
            }

        let todoItems = todos
            .filter { todo in
                guard !todo.isTrashed else { return false }
                if todo.isInMyDay { return true }
                if let dueDate = todo.dueDate, calendar.isDateInToday(dueDate) {
                    return true
                }
                return false
            }
            .sorted { lhs, rhs in
                if lhs.isCompleted != rhs.isCompleted {
                    return !lhs.isCompleted
                }
                return lhs.sortOrder < rhs.sortOrder
            }
            .prefix(8)
            .map {
                WidgetSnapshot.Item(
                    id: $0.id.uuidString,
                    title: $0.title,
                    isDone: $0.isCompleted
                )
            }

        let snapshot = WidgetSnapshot(
            streakDays: plans.map(\.currentStreak).max() ?? 0,
            bestStreak: plans.map(\.bestStreak).max() ?? 0,
            trackerItems: Array(trackerItems.prefix(8)),
            todoItems: Array(todoItems),
            updatedAt: Date()
        )
        snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
