import Foundation
import SwiftData
import SwiftUI

enum TodoPriority: Int, CaseIterable, Identifiable {
    case low = 0
    case normal = 1
    case high = 2

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .low: return "Low"
        case .normal: return "Normal"
        case .high: return "High"
        }
    }

    var icon: String {
        switch self {
        case .low: return "arrow.down.circle"
        case .normal: return "minus.circle"
        case .high: return "exclamationmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .low: return Color(red: 0.498, green: 0.612, blue: 0.478) // sage
        case .normal: return Color(red: 0.333, green: 0.404, blue: 0.478) // slate
        case .high: return .ember
        }
    }
}

enum TodoCategory: String, CaseIterable, Identifiable {
    case personal = "Personal"
    case study = "Study"
    case work = "Work"
    case health = "Health"
    case home = "Home"
    case other = "Other"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .personal: return "person.fill"
        case .study: return "book.fill"
        case .work: return "briefcase.fill"
        case .health: return "heart.fill"
        case .home: return "house.fill"
        case .other: return "tray.fill"
        }
    }

    // Muted earthy tones, used for the category dot and icon only.
    var color: Color {
        switch self {
        case .personal: return Color(red: 0.706, green: 0.396, blue: 0.353) // clay rose
        case .study: return Color(red: 0.333, green: 0.404, blue: 0.478) // slate
        case .work: return Color(red: 0.478, green: 0.333, blue: 0.408) // plum
        case .health: return Color(red: 0.373, green: 0.478, blue: 0.243) // moss
        case .home: return Color(red: 0.651, green: 0.486, blue: 0.239) // ochre brown
        case .other: return Color(red: 0.541, green: 0.482, blue: 0.388) // taupe
        }
    }
}

enum AppColorOption: String, CaseIterable, Identifiable {
    case indigo
    case violet
    case teal
    case orange
    case pink
    case green

    var id: String { rawValue }

    // Raw values stay as originally stored; only the displayed names and
    // colors changed, to muted earthy tones.
    var title: String {
        switch self {
        case .indigo: return "Slate"
        case .violet: return "Plum"
        case .teal: return "Sage"
        case .orange: return "Ember"
        case .pink: return "Clay"
        case .green: return "Moss"
        }
    }

    var color: Color {
        switch self {
        case .indigo: return Color(red: 0.333, green: 0.404, blue: 0.478) // slate
        case .violet: return Color(red: 0.478, green: 0.333, blue: 0.408) // plum
        case .teal: return Color(red: 0.306, green: 0.478, blue: 0.431) // sage-teal
        case .orange: return .ember
        case .pink: return Color(red: 0.706, green: 0.396, blue: 0.353) // clay rose
        case .green: return Color(red: 0.373, green: 0.478, blue: 0.243) // moss
        }
    }

    static func named(_ name: String) -> AppColorOption {
        AppColorOption(rawValue: name) ?? .indigo
    }
}

@Model
final class TodoItem {
    var id: UUID
    var title: String
    var notes: String
    var createdAt: Date
    var dueDate: Date?
    var isCompleted: Bool
    var completedAt: Date?
    var priorityRaw: Int
    var categoryRaw: String
    var reminderEnabled: Bool

    init(
        title: String,
        notes: String = "",
        dueDate: Date? = nil,
        priority: TodoPriority = .normal,
        category: TodoCategory = .personal,
        reminderEnabled: Bool = false
    ) {
        self.id = UUID()
        self.title = title
        self.notes = notes
        self.createdAt = Date()
        self.dueDate = dueDate
        self.isCompleted = false
        self.completedAt = nil
        self.priorityRaw = priority.rawValue
        self.categoryRaw = category.rawValue
        self.reminderEnabled = reminderEnabled
    }

    var priority: TodoPriority {
        get { TodoPriority(rawValue: priorityRaw) ?? .normal }
        set { priorityRaw = newValue.rawValue }
    }

    var category: TodoCategory {
        get { TodoCategory(rawValue: categoryRaw) ?? .personal }
        set { categoryRaw = newValue.rawValue }
    }

    var isOverdue: Bool {
        guard let dueDate, !isCompleted else { return false }
        return dueDate < Date()
    }

    var isDueToday: Bool {
        guard let dueDate else { return false }
        return Calendar.current.isDateInToday(dueDate)
    }
}

@Model
final class TrackerPlan {
    var id: UUID
    var title: String
    var totalDays: Int
    var startDate: Date
    var createdAt: Date
    var colorName: String
    var iconName: String
    var reminderEnabled: Bool
    var reminderHour: Int
    var reminderMinute: Int

    @Relationship(deleteRule: .cascade, inverse: \TrackerDay.plan)
    var days: [TrackerDay]

    init(
        title: String,
        totalDays: Int,
        startDate: Date,
        colorName: String,
        iconName: String,
        reminderEnabled: Bool,
        reminderHour: Int,
        reminderMinute: Int
    ) {
        self.id = UUID()
        self.title = title
        self.totalDays = max(1, totalDays)
        self.startDate = Calendar.current.startOfDay(for: startDate)
        self.createdAt = Date()
        self.colorName = colorName
        self.iconName = iconName
        self.reminderEnabled = reminderEnabled
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.days = []
    }

    var colorOption: AppColorOption { AppColorOption.named(colorName) }

    var sortedDays: [TrackerDay] {
        days.sorted { $0.dayNumber < $1.dayNumber }
    }

    var completedCount: Int {
        days.filter(\.isCompleted).count
    }

    var progress: Double {
        guard totalDays > 0 else { return 0 }
        return min(1, Double(completedCount) / Double(totalDays))
    }

    var percentComplete: Int {
        Int((progress * 100).rounded())
    }

    var isComplete: Bool {
        totalDays > 0 && completedCount >= totalDays
    }

    var completedDates: [Date] {
        days.filter(\.isCompleted).map(\.date)
    }

    var currentStreak: Int {
        StreakEngine.currentStreak(completedDates: completedDates, today: Date())
    }

    var bestStreak: Int {
        StreakEngine.bestStreak(completedDates: completedDates)
    }

    var todayDay: TrackerDay? {
        sortedDays.first { Calendar.current.isDateInToday($0.date) }
    }

    var nextIncompleteDay: TrackerDay? {
        sortedDays.first { !$0.isCompleted }
    }

    var endDate: Date {
        Calendar.current.date(byAdding: .day, value: max(0, totalDays - 1), to: startDate) ?? startDate
    }
}

@Model
final class TrackerDay {
    var id: UUID
    var dayNumber: Int
    var date: Date
    var isCompleted: Bool
    var completedAt: Date?
    var note: String
    var plan: TrackerPlan?

    init(dayNumber: Int, date: Date, plan: TrackerPlan? = nil) {
        self.id = UUID()
        self.dayNumber = dayNumber
        self.date = Calendar.current.startOfDay(for: date)
        self.isCompleted = false
        self.completedAt = nil
        self.note = ""
        self.plan = plan
    }

    var isToday: Bool { Calendar.current.isDateInToday(date) }
    var isFuture: Bool { date > Calendar.current.startOfDay(for: Date()) }
    var isPast: Bool { date < Calendar.current.startOfDay(for: Date()) }
}
