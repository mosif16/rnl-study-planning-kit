import Foundation

public struct StudyPlanGeneratorOptions: Equatable, Sendable {
    public var fallbackWeekCount: Int
    public var preExamWindowDays: Int
    public var tasksPerRegularDay: Int
    public var tasksPerPreExamDay: Int
    public var skipWeekendsWhenNoUpcomingExams: Bool
    public var regularTaskMinutes: Int
    public var preExamTaskMinutes: Int
    public var taskMinuteJitterRange: ClosedRange<Int>
    public var taskTypes: [StudyTaskType]

    public init(
        fallbackWeekCount: Int = 12,
        preExamWindowDays: Int = 14,
        tasksPerRegularDay: Int = 2,
        tasksPerPreExamDay: Int = 3,
        skipWeekendsWhenNoUpcomingExams: Bool = true,
        regularTaskMinutes: Int = 30,
        preExamTaskMinutes: Int = 45,
        taskMinuteJitterRange: ClosedRange<Int> = -10...10,
        taskTypes: [StudyTaskType] = [.reviewFlashcards, .practiceQuiz, .readNotes, .watchRecording]
    ) {
        self.fallbackWeekCount = fallbackWeekCount
        self.preExamWindowDays = preExamWindowDays
        self.tasksPerRegularDay = tasksPerRegularDay
        self.tasksPerPreExamDay = tasksPerPreExamDay
        self.skipWeekendsWhenNoUpcomingExams = skipWeekendsWhenNoUpcomingExams
        self.regularTaskMinutes = regularTaskMinutes
        self.preExamTaskMinutes = preExamTaskMinutes
        self.taskMinuteJitterRange = taskMinuteJitterRange
        self.taskTypes = taskTypes
    }
}

public struct StudyPlanGenerator: Sendable {
    public var options: StudyPlanGeneratorOptions
    public var calendar: Calendar

    public init(
        options: StudyPlanGeneratorOptions = StudyPlanGeneratorOptions(),
        calendar: Calendar = .autoupdatingCurrent
    ) {
        self.options = options
        self.calendar = calendar
    }

    public func generatePlan(
        semesterStart: Date,
        semesterEnd: Date,
        courses: [StudyCourse],
        examEvents: [ExamEvent],
        createdAt: Date = Date(),
        seed: UInt64
    ) -> StudyPlan {
        let totalWeeks = calendar.dateComponents([.weekOfYear], from: semesterStart, to: semesterEnd).weekOfYear
            ?? options.fallbackWeekCount

        var random = SeededRandomNumberGenerator(seed: seed)
        var weeklySchedule: [StudyWeekPlan] = []
        var totalPlannedHours: Double = 0

        for weekIndex in 0..<totalWeeks {
            guard let weekStart = calendar.date(byAdding: .weekOfYear, value: weekIndex, to: semesterStart),
                  let weekEnd = calendar.date(byAdding: .day, value: 6, to: weekStart)
            else {
                continue
            }

            let dailyTasks = generateWeeklyTasks(
                weekStart: weekStart,
                courses: courses,
                examEvents: examEvents,
                random: &random
            )

            totalPlannedHours += dailyTasks.reduce(0) { $0 + $1.estimatedHours }

            weeklySchedule.append(
                StudyWeekPlan(
                    id: random.nextUUID(),
                    weekNumber: weekIndex + 1,
                    startDate: weekStart,
                    endDate: weekEnd,
                    dailyTasks: dailyTasks
                )
            )
        }

        return StudyPlan(
            id: random.nextUUID(),
            createdAt: createdAt,
            semesterStart: semesterStart,
            semesterEnd: semesterEnd,
            courses: courses,
            weeklySchedule: weeklySchedule,
            totalPlannedHours: totalPlannedHours
        )
    }

    private func generateWeeklyTasks(
        weekStart: Date,
        courses: [StudyCourse],
        examEvents: [ExamEvent],
        random: inout SeededRandomNumberGenerator
    ) -> [StudyTask] {
        guard !courses.isEmpty else { return [] }

        var tasks: [StudyTask] = []

        let upcomingExams = examEvents.filter { exam in
            let daysUntilExam = calendar.dateComponents([.day], from: weekStart, to: exam.date).day ?? Int.max
            return daysUntilExam >= 0 && daysUntilExam <= options.preExamWindowDays
        }

        for dayOffset in 0..<7 {
            guard let date = calendar.date(byAdding: .day, value: dayOffset, to: weekStart) else {
                continue
            }

            let weekday = calendar.component(.weekday, from: date)
            let isWeekend = weekday == 1 || weekday == 7
            if isWeekend && options.skipWeekendsWhenNoUpcomingExams && upcomingExams.isEmpty {
                continue
            }

            let tasksPerDay = upcomingExams.isEmpty ? options.tasksPerRegularDay : options.tasksPerPreExamDay

            for _ in 0..<tasksPerDay {
                let course = courses[random.nextInt(upperBound: courses.count)]
                tasks.append(
                    generateTask(
                        course: course,
                        date: date,
                        isPreExam: !upcomingExams.isEmpty,
                        random: &random
                    )
                )
            }
        }

        return tasks.sorted {
            if $0.date == $1.date {
                return $0.id.uuidString < $1.id.uuidString
            }
            return $0.date < $1.date
        }
    }

    private func generateTask(
        course: StudyCourse,
        date: Date,
        isPreExam: Bool,
        random: inout SeededRandomNumberGenerator
    ) -> StudyTask {
        let taskType = options.taskTypes[random.nextInt(upperBound: options.taskTypes.count)]
        let baseMinutes = isPreExam ? options.preExamTaskMinutes : options.regularTaskMinutes
        let jitter = random.nextInt(in: options.taskMinuteJitterRange)
        let estimatedMinutes = max(5, baseMinutes + jitter)

        let (title, details) = taskCopy(for: taskType, courseName: course.name)

        return StudyTask(
            id: random.nextUUID(),
            date: date,
            title: title,
            details: details,
            courseID: course.id,
            estimatedMinutes: estimatedMinutes,
            taskType: taskType
        )
    }

    private func taskCopy(for taskType: StudyTaskType, courseName: String) -> (String, String) {
        switch taskType {
        case .reviewFlashcards:
            return (
                "Review \(courseName) Flashcards",
                "Go through flashcards to reinforce key concepts"
            )
        case .practiceQuiz:
            return (
                "Practice \(courseName) Quiz",
                "Test your knowledge with practice questions"
            )
        case .readNotes:
            return (
                "Read \(courseName) Notes",
                "Review and summarize lecture notes"
            )
        case .watchRecording:
            return (
                "Watch \(courseName) Lecture",
                "Review recorded lecture material"
            )
        case .createMaterials:
            return (
                "Create \(courseName) Study Materials",
                "Generate new flashcards or notes"
            )
        case .generalStudy:
            return (
                "Study \(courseName)",
                "General study session"
            )
        }
    }
}

struct SeededRandomNumberGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }

    mutating func nextInt(upperBound: Int) -> Int {
        precondition(upperBound > 0, "upperBound must be greater than zero")
        return Int(next() % UInt64(upperBound))
    }

    mutating func nextInt(in range: ClosedRange<Int>) -> Int {
        precondition(range.lowerBound <= range.upperBound, "range is invalid")
        let distance = range.upperBound - range.lowerBound + 1
        return range.lowerBound + nextInt(upperBound: distance)
    }

    mutating func nextUUID() -> UUID {
        var bytes = [UInt8](repeating: 0, count: 16)
        for index in stride(from: 0, to: 16, by: 8) {
            let value = next()
            for offset in 0..<8 {
                let shift = UInt64((7 - offset) * 8)
                bytes[index + offset] = UInt8((value >> shift) & 0xFF)
            }
        }

        bytes[6] = (bytes[6] & 0x0F) | 0x40
        bytes[8] = (bytes[8] & 0x3F) | 0x80

        return UUID(
            uuid: (
                bytes[0], bytes[1], bytes[2], bytes[3],
                bytes[4], bytes[5], bytes[6], bytes[7],
                bytes[8], bytes[9], bytes[10], bytes[11],
                bytes[12], bytes[13], bytes[14], bytes[15]
            )
        )
    }
}
