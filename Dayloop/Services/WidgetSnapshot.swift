import Foundation

/// Snapshot shared between the app and the home-screen widget through the
/// App Group. The app writes it whenever its data changes; the widget only
/// ever reads it, so the SwiftData store itself is never shared.
struct WidgetSnapshot: Codable, Equatable {
    struct Item: Codable, Equatable, Identifiable {
        var id: String
        var title: String
        var isDone: Bool
    }

    var streakDays: Int
    var bestStreak: Int
    var trackerItems: [Item]
    var todoItems: [Item]
    var updatedAt: Date

    static let empty = WidgetSnapshot(
        streakDays: 0,
        bestStreak: 0,
        trackerItems: [],
        todoItems: [],
        updatedAt: .distantPast
    )

    static let appGroupID = "group.com.tarush.dayloop"
    static let defaultsKey = "dayloop.widget.snapshot.v1"

    /// Items for the longer widgets: today's tracker items first, then
    /// today's todos, then nothing (the widget prompts to get started).
    var todayItems: [Item] {
        trackerItems.isEmpty ? todoItems : trackerItems
    }

    var showsTrackerItems: Bool { !trackerItems.isEmpty }

    static func load() -> WidgetSnapshot {
        guard let defaults = UserDefaults(suiteName: appGroupID),
              let data = defaults.data(forKey: defaultsKey),
              let snapshot = try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
        else {
            return .empty
        }
        return snapshot
    }

    func save() {
        guard let defaults = UserDefaults(suiteName: Self.appGroupID),
              let data = try? JSONEncoder().encode(self)
        else {
            return
        }
        defaults.set(data, forKey: Self.defaultsKey)
    }
}

/// Reverse year countdown: days remaining in the year, counting today.
/// 1 January reads 365 (366 in a leap year), 31 December reads 1, and the
/// number drops by one every day.
enum YearCountdown {
    static func daysRemainingInYear(
        on date: Date = Date(),
        calendar: Calendar = .current
    ) -> Int {
        let startOfDay = calendar.startOfDay(for: date)
        let year = calendar.component(.year, from: startOfDay)
        guard let startOfYear = calendar.date(
            from: DateComponents(year: year, month: 1, day: 1)
        ),
        let startOfNextYear = calendar.date(
            from: DateComponents(year: year + 1, month: 1, day: 1)
        ) else {
            return 1
        }
        let daysInYear = calendar.dateComponents(
            [.day], from: startOfYear, to: startOfNextYear
        ).day ?? 365
        let dayOfYear = calendar.dateComponents(
            [.day], from: startOfYear, to: startOfDay
        ).day ?? 0
        return max(1, daysInYear - dayOfYear)
    }

    static func label(
        on date: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        let remaining = daysRemainingInYear(on: date, calendar: calendar)
        let year = calendar.component(.year, from: date)
        return "\(remaining) days left in \(year)"
    }
}
