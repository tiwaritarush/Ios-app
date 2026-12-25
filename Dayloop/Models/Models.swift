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
    // Added in the research redefinition; defaults keep SwiftData
    // lightweight migration safe for existing stores.
    var isStarred: Bool = false
    var myDayDate: Date? = nil
    var sortOrder: Double = 0
    var stepsJSON: String = "[]"
    var repeatRaw: String = ""
    // Soft-delete flag. Named isTrashed, not isDeleted: isDeleted is
    // reserved by PersistentModel / NSManagedObject.
    var isTrashed: Bool = false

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

    var isInMyDay: Bool {
        guard let myDayDate else { return false }
        return Calendar.current.isDateInToday(myDayDate)
    }

    var repeatRule: TodoRepeat {
        get { TodoRepeat(rawValue: repeatRaw) ?? .none }
        set { repeatRaw = newValue.rawValue }
    }

    var steps: [TodoStep] {
        get {
            guard let data = stepsJSON.data(using: .utf8),
                  let decoded = try? JSONDecoder().decode([TodoStep].self, from: data)
            else { return [] }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue),
               let text = String(data: data, encoding: .utf8) {
                stepsJSON = text
            }
        }
    }

    var completedStepCount: Int { steps.filter(\.isDone).count }

    var tags: [String] {
        title.split(separator: " ").compactMap { word in
            word.hasPrefix("#") && word.count > 1 ? String(word.dropFirst()) : nil
        }
    }
}

enum TodoRepeat: String, CaseIterable, Identifiable {
    case none = ""
    case daily
    case weekdays
    case weekly

    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: return "Never"
        case .daily: return "Every day"
        case .weekdays: return "Weekdays"
        case .weekly: return "Every week"
        }
    }

    func nextDate(after date: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .none: return nil
        case .daily: return calendar.date(byAdding: .day, value: 1, to: date)
        case .weekly: return calendar.date(byAdding: .day, value: 7, to: date)
        case .weekdays:
            var next = calendar.date(byAdding: .day, value: 1, to: date) ?? date
            while calendar.isDateInWeekend(next) {
                next = calendar.date(byAdding: .day, value: 1, to: next) ?? next
            }
            return next
        }
    }
}

struct TodoStep: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var title: String
    var isDone: Bool = false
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
    var freezesAvailable: Int = 2
    var minimumVersion: String = ""
    var cadenceRaw: String = "daily"
    var weeklyTarget: Int = 7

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

    var coveredDates: [Date] {
        days.filter { $0.isRest || $0.isFrozen }.map(\.date)
    }

    var currentStreak: Int {
        StreakEngine.currentStreak(
            completedDates: completedDates,
            coveredDates: coveredDates,
            today: Date()
        )
    }

    var totalCheckIns: Int { completedCount }

    var nextMilestone: Int? {
        StreakEngine.nextMilestone(after: currentStreak)
    }

    var forecastFinishDate: Date? {
        let remaining = totalDays - completedCount
        guard remaining > 0 else { return nil }
        return Calendar.current.date(byAdding: .day, value: remaining - 1, to: Date())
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
    var stateRaw: String = ""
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

    var isRest: Bool { stateRaw == "rest" }
    var isFrozen: Bool { stateRaw == "frozen" }
    var isRepaired: Bool { stateRaw == "repaired" }
    var isToday: Bool { Calendar.current.isDateInToday(date) }
    var isFuture: Bool { date > Calendar.current.startOfDay(for: Date()) }
    var isPast: Bool { date < Calendar.current.startOfDay(for: Date()) }
}
