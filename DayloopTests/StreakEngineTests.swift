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
