import XCTest
@testable import StudyPlanningKit

final class StudyReminderPolicyEngineTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    func testReminderRequestsAreDeterministicForSameSnapshotAndNow() {
        let engine = StudyReminderPolicyEngine(calendar: calendar)
        let now = makeDate(year: 2026, month: 2, day: 1, hour: 12)

        let snapshot = StudyReminderSnapshot(
            decks: [FlashcardDeckReminderItem(
                id: UUID(uuidString: "AAAAAAAA-1111-1111-1111-111111111111")!,
                title: "Biology Deck",
                createdAt: makeDate(year: 2026, month: 1, day: 20, hour: 12),
                cardCount: 30
            )],
            quizzes: [QuizReminderItem(
                id: UUID(uuidString: "BBBBBBBB-2222-2222-2222-222222222222")!,
                title: "Chemistry Quiz",
                createdAt: makeDate(year: 2026, month: 1, day: 21, hour: 12)
            )],
            notes: [],
            lastStudy: makeDate(year: 2026, month: 1, day: 29, hour: 11)
        )

        let first = engine.makeRequests(from: snapshot, now: now, isStreakAtRisk: true)
        let second = engine.makeRequests(from: snapshot, now: now, isStreakAtRisk: true)

        XCTAssertEqual(first, second)
        XCTAssertEqual(first.filter { $0.kind == .review }.count, 3)
    }

    func testRecentlyActiveLearnerGetsNoReviewRequests() {
        let engine = StudyReminderPolicyEngine(calendar: calendar)
        let now = makeDate(year: 2026, month: 2, day: 1, hour: 12)

        let snapshot = StudyReminderSnapshot(
            decks: [FlashcardDeckReminderItem(
                id: UUID(uuidString: "CCCCCCCC-3333-3333-3333-333333333333")!,
                title: "Physics Deck",
                createdAt: makeDate(year: 2026, month: 1, day: 31, hour: 8),
                cardCount: 25
            )],
            quizzes: [],
            notes: [],
            lastStudy: makeDate(year: 2026, month: 2, day: 1, hour: 10)
        )

        let requests = engine.makeRequests(from: snapshot, now: now, isStreakAtRisk: false)
        XCTAssertTrue(requests.isEmpty)
    }

    func testQuietHoursAdjustmentAppliesToReviewFireDate() {
        let engine = StudyReminderPolicyEngine(calendar: calendar)
        let now = makeDate(year: 2026, month: 2, day: 1, hour: 3)

        let snapshot = StudyReminderSnapshot(
            decks: [],
            quizzes: [],
            notes: [NoteReminderItem(
                id: UUID(uuidString: "DDDDDDDD-4444-4444-4444-444444444444")!,
                title: "Lecture Summary",
                createdAt: makeDate(year: 2026, month: 1, day: 31, hour: 21)
            )],
            lastStudy: nil
        )

        let requests = engine.makeRequests(from: snapshot, now: now, isStreakAtRisk: false)
        let firstReview = requests.first { $0.kind == .review }

        XCTAssertNotNil(firstReview)
        XCTAssertEqual(firstReview?.fireDate, makeDate(year: 2026, month: 2, day: 1, hour: 8))
    }

    func testCreationRequestUsesNoteAsDestinationWhenCardsAreLow() {
        let engine = StudyReminderPolicyEngine(calendar: calendar)
        let now = makeDate(year: 2026, month: 2, day: 1, hour: 12)

        let noteID = UUID(uuidString: "EEEEEEEE-5555-5555-5555-555555555555")!

        let snapshot = StudyReminderSnapshot(
            decks: [FlashcardDeckReminderItem(
                id: UUID(uuidString: "FFFFFFFF-6666-6666-6666-666666666666")!,
                title: "Small Deck",
                createdAt: makeDate(year: 2026, month: 1, day: 31, hour: 12),
                cardCount: 3
            )],
            quizzes: [QuizReminderItem(
                id: UUID(uuidString: "77777777-7777-7777-7777-777777777777")!,
                title: "Quiz",
                createdAt: makeDate(year: 2026, month: 2, day: 1, hour: 8)
            )],
            notes: [NoteReminderItem(
                id: noteID,
                title: "AI Notes",
                createdAt: makeDate(year: 2026, month: 2, day: 1, hour: 9)
            )],
            lastStudy: makeDate(year: 2026, month: 1, day: 31, hour: 10)
        )

        let requests = engine.makeRequests(from: snapshot, now: now, isStreakAtRisk: false)
        let creation = requests.first { $0.kind == .creation }

        XCTAssertNotNil(creation)
        XCTAssertEqual(creation?.template, .createFlashcardsFromContent)
        XCTAssertEqual(creation?.destination, .note(noteID))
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
