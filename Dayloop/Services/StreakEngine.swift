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

// MARK: - Forgiving streaks

extension StreakEngine {
    /// Current streak where rest/freeze-covered days bridge the chain
    /// without incrementing it: the count is days actually shown up,
    /// in an unbroken rhythm. Today/yesterday grace still applies.
    static func currentStreak(
        completedDates: [Date],
        coveredDates: [Date],
        today: Date,
        calendar: Calendar = .current
    ) -> Int {
        let completed = Set(completedDates.map { calendar.startOfDay(for: $0) })
        let covered = Set(coveredDates.map { calendar.startOfDay(for: $0) })
        let todayStart = calendar.startOfDay(for: today)

        func isAlive(_ day: Date) -> Bool {
            completed.contains(day) || covered.contains(day)
        }

        var anchor: Date?
        if isAlive(todayStart) {
            anchor = todayStart
        } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: todayStart),
                  isAlive(yesterday) {
            anchor = yesterday
        }
        guard var cursor = anchor else { return 0 }

        var streak = 0
        while isAlive(cursor) {
            if completed.contains(cursor) { streak += 1 }
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else {
                break
            }
            cursor = previous
        }
        return streak
    }

    static func nextMilestone(after streak: Int) -> Int? {
        [3, 7, 14, 30, 60, 100, 180, 365].first { $0 > streak }
    }
}

// MARK: - Quick add parsing

/// Deterministic natural-language parsing for quick add, in the spirit of
/// Todoist but deliberately small: today, tomorrow, weekday names,
/// "next <weekday>", a time like 5pm or 17:30, every day / weekdays /
/// every week, #tag (kept in the title), and !important / star.
struct ParsedQuickAdd: Equatable {
    var title: String
    var dueDate: Date?
    var isStarred: Bool = false
    var repeatRule: TodoRepeat = .none
    var tags: [String] = []
}

enum QuickAddParser {
    static func parse(
        _ input: String,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> ParsedQuickAdd {
        var words = input.split(separator: " ").map(String.init)
        var result = ParsedQuickAdd(title: input.trimmingCharacters(in: .whitespaces))
        var dueDay: Date?
        var dueHour: Int?
        var dueMinute = 0
        var removeIndexes = Set<Int>()

        let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

        var index = 0
        while index < words.count {
            let word = words[index].lowercased()
            let next = index + 1 < words.count ? words[index + 1].lowercased() : ""

            if word == "today" {
                dueDay = calendar.startOfDay(for: now)
                removeIndexes.insert(index)
            } else if word == "tomorrow" {
                dueDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
                removeIndexes.insert(index)
            } else if word == "next", let target = weekdays.firstIndex(of: next) {
                dueDay = nextWeekday(target + 1, after: now, calendar: calendar, strictlyNextWeek: true)
                removeIndexes.insert(index)
                removeIndexes.insert(index + 1)
                index += 1
            } else if let target = weekdays.firstIndex(of: word) {
                dueDay = nextWeekday(target + 1, after: now, calendar: calendar, strictlyNextWeek: false)
                removeIndexes.insert(index)
            } else if word == "every", next == "day" || next == "daily" {
                result.repeatRule = .daily
                removeIndexes.insert(index)
                removeIndexes.insert(index + 1)
                index += 1
            } else if word == "every", next == "week" || next == "weekly" {
                result.repeatRule = .weekly
                removeIndexes.insert(index)
                removeIndexes.insert(index + 1)
                index += 1
            } else if word == "weekdays" {
                result.repeatRule = .weekdays
                removeIndexes.insert(index)
            } else if word == "!important" || word == "star" || word == "starred" {
                result.isStarred = true
                removeIndexes.insert(index)
            } else if word.hasPrefix("#"), word.count > 1 {
                result.tags.append(String(word.dropFirst()))
            } else if let time = parseTime(word) {
                dueHour = time.hour
                dueMinute = time.minute
                removeIndexes.insert(index)
            }
            index += 1
        }

        words = words.enumerated().compactMap { removeIndexes.contains($0.offset) ? nil : $0.element }
        result.title = words.joined(separator: " ").trimmingCharacters(in: .whitespaces)
        if result.title.isEmpty {
            result.title = input.trimmingCharacters(in: .whitespaces)
            result.dueDate = nil
            return result
        }

        if dueDay != nil || dueHour != nil {
            let base = dueDay ?? calendar.startOfDay(for: now)
            if let hour = dueHour {
                result.dueDate = calendar.date(
                    bySettingHour: hour, minute: dueMinute, second: 0, of: base
                )
            } else {
                result.dueDate = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: base)
            }
        }
        if result.repeatRule != .none, result.dueDate == nil {
            result.dueDate = calendar.date(
                bySettingHour: 9, minute: 0, second: 0,
                of: calendar.startOfDay(for: now)
            )
        }
        return result
    }

    private static func nextWeekday(
        _ weekday: Int,
        after now: Date,
        calendar: Calendar,
        strictlyNextWeek: Bool
    ) -> Date {
        let today = calendar.startOfDay(for: now)
        let current = calendar.component(.weekday, from: today)
        var delta = (weekday - current + 7) % 7
        if delta == 0 { delta = 7 }
        if strictlyNextWeek && delta < 7 { delta += 7 }
        return calendar.date(byAdding: .day, value: delta, to: today) ?? today
    }

    private static func parseTime(_ word: String) -> (hour: Int, minute: Int)? {
        var text = word
        var meridiem: String?
        if text.hasSuffix("am") || text.hasSuffix("pm") {
            meridiem = String(text.suffix(2))
            text = String(text.dropLast(2))
        }
        let parts = text.split(separator: ":")
        guard parts.count == 1 || parts.count == 2,
              let hourValue = Int(parts[0]),
              (0...23).contains(hourValue) else { return nil }
        // A bare number is only a time with am/pm, e.g. 5pm.
        if parts.count == 1 && meridiem == nil { return nil }
        var hour = hourValue
        var minute = 0
        if parts.count == 2 {
            guard let minuteValue = Int(parts[1]), (0...59).contains(minuteValue) else {
                return nil
            }
            minute = minuteValue
        }
        if meridiem == "pm", hour < 12 { hour += 12 }
        if meridiem == "am", hour == 12 { hour = 0 }
        guard (0...23).contains(hour) else { return nil }
        return (hour, minute)
    }
}

// MARK: - Streak care: freezes and repair

/// Forgiveness mechanics, applied on app open. A missed yesterday that
/// would break a live streak is covered automatically by a freeze, if one
/// is left. The freeze preserves rhythm, it never fills the day's work.
enum StreakCare {
    @MainActor
    static func applyAutoFreezeIfNeeded(to plan: TrackerPlan) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
              let missed = plan.sortedDays.first(where: {
                  calendar.isDate($0.date, inSameDayAs: yesterday)
              }),
              !missed.isCompleted, !missed.isRest, !missed.isFrozen,
              plan.freezesAvailable > 0 else {
            return
        }
        // Only spend a freeze when there is a streak worth saving:
        // the day before yesterday must have been alive.
        guard let dayBefore = calendar.date(byAdding: .day, value: -2, to: today),
              plan.sortedDays.contains(where: {
                  calendar.isDate($0.date, inSameDayAs: dayBefore)
                      && ($0.isCompleted || $0.isRest || $0.isFrozen)
              }) else {
            return
        }
        missed.stateRaw = "frozen"
        plan.freezesAvailable -= 1
    }

    /// A streak that broke recently can be repaired by checking today.
    /// Paused, not lost: best and total check-ins remain.
    static func needsRepair(plan: TrackerPlan) -> Bool {
        guard plan.currentStreak == 0, plan.bestStreak >= 3,
              let today = plan.todayDay, !today.isCompleted else {
            return false
        }
        let calendar = Calendar.current
        guard let yesterday = calendar.date(
            byAdding: .day, value: -1, to: calendar.startOfDay(for: Date())
        ) else { return false }
        return plan.sortedDays.contains {
            calendar.isDate($0.date, inSameDayAs: yesterday)
                && !$0.isCompleted && !$0.isRest && !$0.isFrozen
        }
    }
}
