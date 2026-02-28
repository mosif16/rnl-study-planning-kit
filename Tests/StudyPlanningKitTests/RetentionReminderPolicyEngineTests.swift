import XCTest
@testable import StudyPlanningKit

final class RetentionReminderPolicyEngineTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    func testWeekOneRetentionScheduleIsDeterministic() {
        let engine = RetentionReminderPolicyEngine(calendar: calendar)
        let signupDate = makeDate(year: 2026, month: 2, day: 1, hour: 8)
        let now = makeDate(year: 2026, month: 2, day: 1, hour: 8)

        let first = engine.makeWeekOneRequests(signupDate: signupDate, now: now)
        let second = engine.makeWeekOneRequests(signupDate: signupDate, now: now)

        XCTAssertEqual(first, second)
        XCTAssertEqual(first.count, 5)
        XCTAssertEqual(first[1].fireDate, makeDate(year: 2026, month: 2, day: 3, hour: 19))
    }

    private func makeDate(year: Int, month: Int, day: Int, hour: Int) -> Date {
        var components = DateComponents()
        components.calendar = calendar
        components.timeZone = TimeZone(secondsFromGMT: 0)
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = 0
        components.second = 0
        return components.date!
    }
}
