import Foundation
import UserNotifications

/// Local notification scheduling for tracker streak reminders and todo due dates.
/// Everything is on-device; Dayloop has no backend.
enum NotificationManager {
    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            do {
                return try await center.requestAuthorization(options: [.alert, .sound, .badge])
            } catch {
                return false
            }
        @unknown default:
            return false
        }
    }

    private static func trackerIdentifier(for planID: UUID) -> String {
        "dayloop.tracker.\(planID.uuidString)"
    }

    private static func todoIdentifier(for todoID: UUID) -> String {
        "dayloop.todo.\(todoID.uuidString)"
    }

    /// Schedules (or replaces) the daily streak reminder for a tracker plan.
    /// Call after creating/editing a plan, and after checking off today so the
    /// copy can celebrate instead of nagging.
    @MainActor
    static func scheduleTrackerReminder(for plan: TrackerPlan) async {
        let center = UNUserNotificationCenter.current()
        let identifier = trackerIdentifier(for: plan.id)
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        guard plan.reminderEnabled, !plan.isComplete else { return }
        if let today = plan.todayDay, today.isRest || today.isFrozen {
            return
        }
        guard await requestPermission() else { return }

        let content = UNMutableNotificationContent()
        content.title = "\(plan.title): one box keeps today alive"
        if let today = plan.todayDay, today.isCompleted {
            content.body = "Today is already checked off. Tomorrow, we go again."
        } else if let milestone = plan.nextMilestone,
                  milestone - plan.currentStreak == 1, plan.currentStreak > 0 {
            content.body = "One check-in reaches \(milestone) days."
        } else if plan.currentStreak > 0 {
            content.body = "Your \(plan.currentStreak)-day streak is alive. \(plan.minimumVersion.isEmpty ? "One small check keeps the loop going." : plan.minimumVersion)"
        } else {
            content.body = "Yesterday was a gap, not the end. One box today restarts the rhythm."
        }
        content.sound = .default
        content.threadIdentifier = "dayloop.trackers"

        var components = DateComponents()
        components.hour = plan.reminderHour
        components.minute = plan.reminderMinute
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        do {
            try await center.add(request)
        } catch {
            // Reminders are best-effort; the app remains fully usable without them.
        }
    }

    static func cancelTrackerReminder(for planID: UUID) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [trackerIdentifier(for: planID)])
    }

    @MainActor
    static func scheduleTodoReminder(for todo: TodoItem) async {
        let center = UNUserNotificationCenter.current()
        let identifier = todoIdentifier(for: todo.id)
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        guard todo.reminderEnabled, !todo.isCompleted,
              let dueDate = todo.dueDate, dueDate > Date() else { return }
        guard await requestPermission() else { return }

        let content = UNMutableNotificationContent()
        content.title = "Dayloop reminder"
        content.body = todo.title
        content.sound = .default
        content.threadIdentifier = "dayloop.todos"

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: dueDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        do {
            try await center.add(request)
        } catch {
            // Best-effort, as above.
        }
    }

    static func cancelTodoReminder(for todoID: UUID) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [todoIdentifier(for: todoID)])
    }
}
