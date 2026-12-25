import XCTest
@testable import Dayloop

final class StreakEngineTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    func testCurrentStreakEndingToday() {
        let completed = [date(2026, 12, 22), date(2026, 12, 23), date(2026, 12, 24)]
        XCTAssertEqual(
            StreakEngine.currentStreak(completedDates: completed, today: date(2026, 12, 24), calendar: calendar),
            3
        )
    }

    func testCurrentStreakHasYesterdayGrace() {
        let completed = [date(2026, 12, 22), date(2026, 12, 23)]
        XCTAssertEqual(
            StreakEngine.currentStreak(completedDates: completed, today: date(2026, 12, 24), calendar: calendar),
            2
        )
    }

    func testCurrentStreakBreaksAfterMissedDay() {
        let completed = [date(2026, 12, 20), date(2026, 12, 21)]
        XCTAssertEqual(
            StreakEngine.currentStreak(completedDates: completed, today: date(2026, 12, 24), calendar: calendar),
            0
        )
    }

    func testCurrentStreakIgnoresDuplicatesAndFutureOnly() {
        let completed = [date(2026, 12, 25), date(2026, 12, 25), date(2026, 12, 26)]
        XCTAssertEqual(
            StreakEngine.currentStreak(completedDates: completed, today: date(2026, 12, 24), calendar: calendar),
            0
        )
    }

    func testBestStreakFindsLongestRun() {
        let completed = [
            date(2026, 12, 1), date(2026, 12, 2),
            date(2026, 12, 5), date(2026, 12, 6), date(2026, 12, 7), date(2026, 12, 8),
            date(2026, 12, 20)
        ]
        XCTAssertEqual(StreakEngine.bestStreak(completedDates: completed, calendar: calendar), 4)
    }

    func testBestStreakEmpty() {
        XCTAssertEqual(StreakEngine.bestStreak(completedDates: [], calendar: calendar), 0)
    }

    func testCompletionPercent() {
        XCTAssertEqual(StreakEngine.completionPercent(completed: 1, total: 10), 10)
        XCTAssertEqual(StreakEngine.completionPercent(completed: 10, total: 10), 100)
        XCTAssertEqual(StreakEngine.completionPercent(completed: 0, total: 0), 0)
        XCTAssertEqual(StreakEngine.completionPercent(completed: 99, total: 10), 100)
    }

    func testMilestones() {
        XCTAssertTrue(StreakEngine.isMilestone(7))
        XCTAssertTrue(StreakEngine.isMilestone(30))
        XCTAssertFalse(StreakEngine.isMilestone(8))
    }
}

extension StreakEngineTests {
    func testCoveredDayBridgesStreakWithoutIncrementing() {
        let completed = [date(2026, 12, 21), date(2026, 12, 22), date(2026, 12, 24)]
        let covered = [date(2026, 12, 23)]
        XCTAssertEqual(
            StreakEngine.currentStreak(
                completedDates: completed,
                coveredDates: covered,
                today: date(2026, 12, 24),
                calendar: calendar
            ),
            3
        )
    }

    func testNextMilestone() {
        XCTAssertEqual(StreakEngine.nextMilestone(after: 0), 3)
        XCTAssertEqual(StreakEngine.nextMilestone(after: 6), 7)
        XCTAssertEqual(StreakEngine.nextMilestone(after: 7), 14)
        XCTAssertNil(StreakEngine.nextMilestone(after: 365))
    }

    func testQuickAddParsesTomorrowTimeAndStar() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 10))!
        let parsed = QuickAddParser.parse(
            "Call home tomorrow 6pm !important",
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(parsed.title, "Call home")
        XCTAssertTrue(parsed.isStarred)
        XCTAssertEqual(
            parsed.dueDate,
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 18))
        )
    }

    func testQuickAddParsesRepeatAndTag() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 24, hour: 10))!
        let parsed = QuickAddParser.parse(
            "Revise graphs every day #dsa",
            now: now,
            calendar: calendar
        )
        XCTAssertEqual(parsed.title, "Revise graphs #dsa")
        XCTAssertEqual(parsed.repeatRule, .daily)
        XCTAssertEqual(parsed.tags, ["dsa"])
        XCTAssertNotNil(parsed.dueDate)
    }

    func testQuickAddPlainTitleUntouched() {
        let parsed = QuickAddParser.parse("Buy 2 tickets", calendar: calendar)
        XCTAssertEqual(parsed.title, "Buy 2 tickets")
        XCTAssertNil(parsed.dueDate)
        XCTAssertFalse(parsed.isStarred)
    }

    // Reverse year countdown for the widget: 365 on 1 Jan, minus one a day.
    func testYearCountdownStartsAt365() {
        XCTAssertEqual(
            YearCountdown.daysRemainingInYear(on: date(2026, 1, 1), calendar: calendar),
            365
        )
        XCTAssertEqual(
            YearCountdown.daysRemainingInYear(on: date(2026, 1, 2), calendar: calendar),
            364
        )
        XCTAssertEqual(
            YearCountdown.daysRemainingInYear(on: date(2026, 1, 3), calendar: calendar),
            363
        )
    }

    func testYearCountdownEndsAtOne() {
        XCTAssertEqual(
            YearCountdown.daysRemainingInYear(on: date(2026, 12, 31), calendar: calendar),
            1
        )
        XCTAssertEqual(
            YearCountdown.daysRemainingInYear(on: date(2026, 12, 25), calendar: calendar),
            7
        )
    }

    func testYearCountdownLabelHasNoYear() {
        XCTAssertEqual(
            YearCountdown.label(on: date(2026, 12, 25), calendar: calendar),
            "7 days left"
        )
        XCTAssertEqual(
            YearCountdown.label(on: date(2026, 12, 31), calendar: calendar),
            "1 day left"
        )
    }

    func testYearCountdownLeapYear() {
        XCTAssertEqual(
            YearCountdown.daysRemainingInYear(on: date(2028, 1, 1), calendar: calendar),
            366
        )
        XCTAssertEqual(
            YearCountdown.daysRemainingInYear(on: date(2028, 2, 29), calendar: calendar),
            307
        )
        XCTAssertEqual(
            YearCountdown.daysRemainingInYear(on: date(2028, 12, 31), calendar: calendar),
            1
        )
    }
}
