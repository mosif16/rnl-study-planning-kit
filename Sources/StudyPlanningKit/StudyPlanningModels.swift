import Foundation

public enum StudyCoursePriority: String, Codable, Equatable, Sendable {
    case low
    case medium
    case high
    case critical
}

public struct StudyCourse: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var examDate: Date?
    public var priority: StudyCoursePriority

    public init(
        id: UUID,
        name: String,
        examDate: Date? = nil,
        priority: StudyCoursePriority
    ) {
        self.id = id
        self.name = name
        self.examDate = examDate
        self.priority = priority
    }
}

public enum StudyTaskType: String, Codable, Equatable, CaseIterable, Sendable {
    case reviewFlashcards
    case practiceQuiz
    case readNotes
    case watchRecording
    case createMaterials
    case generalStudy
}

public struct StudyTask: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var date: Date
    public var title: String
    public var details: String
    public var courseID: UUID?
    public var estimatedMinutes: Int
    public var taskType: StudyTaskType
    public var isCompleted: Bool
    public var completedAt: Date?

    public init(
        id: UUID,
        date: Date,
        title: String,
        details: String,
        courseID: UUID?,
        estimatedMinutes: Int,
        taskType: StudyTaskType,
        isCompleted: Bool = false,
        completedAt: Date? = nil
    ) {
        self.id = id
        self.date = date
        self.title = title
        self.details = details
        self.courseID = courseID
        self.estimatedMinutes = estimatedMinutes
        self.taskType = taskType
        self.isCompleted = isCompleted
        self.completedAt = completedAt
    }

    public var estimatedHours: Double {
        Double(estimatedMinutes) / 60.0
    }
}

public struct StudyWeekPlan: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var weekNumber: Int
    public var startDate: Date
    public var endDate: Date
    public var dailyTasks: [StudyTask]

    public init(
        id: UUID,
        weekNumber: Int,
        startDate: Date,
        endDate: Date,
        dailyTasks: [StudyTask]
    ) {
        self.id = id
        self.weekNumber = weekNumber
        self.startDate = startDate
        self.endDate = endDate
        self.dailyTasks = dailyTasks
    }
}

public struct StudyPlan: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var createdAt: Date
    public var semesterStart: Date
    public var semesterEnd: Date
    public var courses: [StudyCourse]
    public var weeklySchedule: [StudyWeekPlan]
    public var totalPlannedHours: Double

    public init(
        id: UUID,
        createdAt: Date,
        semesterStart: Date,
        semesterEnd: Date,
        courses: [StudyCourse],
        weeklySchedule: [StudyWeekPlan],
        totalPlannedHours: Double
    ) {
        self.id = id
        self.createdAt = createdAt
        self.semesterStart = semesterStart
        self.semesterEnd = semesterEnd
        self.courses = courses
        self.weeklySchedule = weeklySchedule
        self.totalPlannedHours = totalPlannedHours
    }

    public var allTasks: [StudyTask] {
        weeklySchedule.flatMap(\.dailyTasks)
    }
}

public struct ExamEvent: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var date: Date
    public var course: String?
    public var notes: String?
    public var isAllDay: Bool

    public init(
        id: String,
        title: String,
        date: Date,
        course: String? = nil,
        notes: String? = nil,
        isAllDay: Bool = false
    ) {
        self.id = id
        self.title = title
        self.date = date
        self.course = course
        self.notes = notes
        self.isAllDay = isAllDay
    }
}
