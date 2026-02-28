import XCTest
@testable import StudyPlanningKit

final class StudyPlanGeneratorTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    func testPlanGenerationIsDeterministicForSameSeed() {
        let generator = StudyPlanGenerator(calendar: calendar)
        let semesterStart = makeDate(year: 2026, month: 1, day: 5, hour: 0)
        let semesterEnd = makeDate(year: 2026, month: 1, day: 19, hour: 0)
        let createdAt = makeDate(year: 2026, month: 1, day: 1, hour: 12)

        let courses = [
            StudyCourse(id: UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA")!, name: "Biology", priority: .high),
            StudyCourse(id: UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB")!, name: "Math", priority: .critical)
        ]

        let examEvents = [
            ExamEvent(id: "exam-1", title: "Biology Midterm", date: makeDate(year: 2026, month: 1, day: 14, hour: 10))
        ]

        let first = generator.generatePlan(
            semesterStart: semesterStart,
            semesterEnd: semesterEnd,
            courses: courses,
            examEvents: examEvents,
            createdAt: createdAt,
            seed: 42
        )

        let second = generator.generatePlan(
            semesterStart: semesterStart,
            semesterEnd: semesterEnd,
            courses: courses,
            examEvents: examEvents,
            createdAt: createdAt,
            seed: 42
        )

        XCTAssertEqual(first, second)
    }

    func testRegularWeekSkipsWeekendAndUsesTwoTasksPerDay() {
        let generator = StudyPlanGenerator(calendar: calendar)
        let semesterStart = makeDate(year: 2026, month: 1, day: 5, hour: 0)
        let semesterEnd = makeDate(year: 2026, month: 1, day: 12, hour: 0)

        let courses = [
            StudyCourse(id: UUID(uuidString: "CCCCCCCC-CCCC-CCCC-CCCC-CCCCCCCCCCCC")!, name: "Chemistry", priority: .medium)
        ]

        let plan = generator.generatePlan(
            semesterStart: semesterStart,
            semesterEnd: semesterEnd,
            courses: courses,
            examEvents: [],
            createdAt: semesterStart,
            seed: 7
        )

        let tasks = plan.weeklySchedule.flatMap(\.dailyTasks)
        XCTAssertEqual(tasks.count, 10)

        for task in tasks {
            let weekday = calendar.component(.weekday, from: task.date)
            XCTAssertFalse(weekday == 1 || weekday == 7)
        }
    }

    func testPreExamWeekIncludesWeekendAndUsesThreeTasksPerDay() {
        let generator = StudyPlanGenerator(calendar: calendar)
        let semesterStart = makeDate(year: 2026, month: 1, day: 5, hour: 0)
        let semesterEnd = makeDate(year: 2026, month: 1, day: 12, hour: 0)

        let courses = [
            StudyCourse(id: UUID(uuidString: "DDDDDDDD-DDDD-DDDD-DDDD-DDDDDDDDDDDD")!, name: "Physics", priority: .high)
        ]

        let examEvents = [
            ExamEvent(id: "exam-2", title: "Physics Quiz", date: makeDate(year: 2026, month: 1, day: 8, hour: 9))
        ]

        let plan = generator.generatePlan(
            semesterStart: semesterStart,
            semesterEnd: semesterEnd,
            courses: courses,
            examEvents: examEvents,
            createdAt: semesterStart,
            seed: 99
        )

        let tasks = plan.weeklySchedule.flatMap(\.dailyTasks)
        XCTAssertEqual(tasks.count, 21)

        let hasWeekendTask = tasks.contains { task in
            let weekday = calendar.component(.weekday, from: task.date)
            return weekday == 1 || weekday == 7
        }
        XCTAssertTrue(hasWeekendTask)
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
