import Foundation

/// Pure streak calculations, kept separate from SwiftData so they can be unit tested.
enum StreakEngine {
    /// Current streak with a one-day grace period: if today is not checked yet,
    /// a streak ending yesterday still counts as current.
    static func currentStreak(
        completedDates: [Date],
        today: Date,
        calendar: Calendar = .current
    ) -> Int {
        let completed = Set(completedDates.map { calendar.startOfDay(for: $0) })
        let todayStart = calendar.startOfDay(for: today)

        var anchor: Date?
        if completed.contains(todayStart) {
            anchor = todayStart
        } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: todayStart),
                  completed.contains(yesterday) {
            anchor = yesterday
        }

        guard var cursor = anchor else { return 0 }

        var streak = 0
        while completed.contains(cursor) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else {
                break
            }
            cursor = previous
        }
        return streak
    }

    static func bestStreak(
        completedDates: [Date],
        calendar: Calendar = .current
    ) -> Int {
        let days = Array(Set(completedDates.map { calendar.startOfDay(for: $0) })).sorted()
        guard !days.isEmpty else { return 0 }

        var best = 1
        var run = 1
        for index in 1..<days.count {
            let expected = calendar.date(byAdding: .day, value: 1, to: days[index - 1])
            if expected == days[index] {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
        }
        return best
    }

    static func completionPercent(completed: Int, total: Int) -> Int {
        guard total > 0 else { return 0 }
        let clamped = min(max(completed, 0), total)
        return Int((Double(clamped) / Double(total) * 100).rounded())
    }

    static let milestones: Set<Int> = [3, 7, 14, 21, 30, 50, 100]

    static func isMilestone(_ streak: Int) -> Bool {
        milestones.contains(streak)
    }
}
