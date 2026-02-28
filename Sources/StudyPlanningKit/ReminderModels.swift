import Foundation

public struct FlashcardDeckReminderItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var createdAt: Date
    public var cardCount: Int

    public init(id: UUID, title: String, createdAt: Date, cardCount: Int) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.cardCount = cardCount
    }
}

public struct QuizReminderItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var createdAt: Date

    public init(id: UUID, title: String, createdAt: Date) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
    }
}

public struct NoteReminderItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    public var createdAt: Date

    public init(id: UUID, title: String, createdAt: Date) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
    }
}

public struct StudyReminderSnapshot: Codable, Equatable, Sendable {
    public var decks: [FlashcardDeckReminderItem]
    public var quizzes: [QuizReminderItem]
    public var notes: [NoteReminderItem]
    public var lastStudy: Date?

    public init(
        decks: [FlashcardDeckReminderItem],
        quizzes: [QuizReminderItem],
        notes: [NoteReminderItem],
        lastStudy: Date?
    ) {
        self.decks = decks
        self.quizzes = quizzes
        self.notes = notes
        self.lastStudy = lastStudy
    }

    public var hasContent: Bool {
        !decks.isEmpty || !quizzes.isEmpty || !notes.isEmpty
    }

    public var totalCards: Int {
        decks.reduce(0) { $0 + $1.cardCount }
    }

    public var latestDeck: FlashcardDeckReminderItem? {
        decks.max(by: { $0.createdAt < $1.createdAt })
    }

    public var latestQuiz: QuizReminderItem? {
        quizzes.max(by: { $0.createdAt < $1.createdAt })
    }

    public var latestNote: NoteReminderItem? {
        notes.max(by: { $0.createdAt < $1.createdAt })
    }

    public var latestContentDate: Date? {
        [latestDeck?.createdAt, latestQuiz?.createdAt, latestNote?.createdAt]
            .compactMap { $0 }
            .max()
    }
}

public enum ReminderFocus: String, Codable, Equatable, Sendable {
    case flashcards
    case quizzes
    case aiNotes = "ai_notes"
    case onboarding
}

public enum ReminderKind: String, Codable, Equatable, Sendable {
    case review
    case creation
    case retention
}

public struct ReminderDestination: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Equatable, Sendable {
        case deck
        case quiz
        case note
        case none
    }

    public var kind: Kind
    public var targetID: UUID?

    public init(kind: Kind, targetID: UUID? = nil) {
        self.kind = kind
        self.targetID = targetID
    }

    public static func deck(_ id: UUID) -> ReminderDestination {
        ReminderDestination(kind: .deck, targetID: id)
    }

    public static func quiz(_ id: UUID) -> ReminderDestination {
        ReminderDestination(kind: .quiz, targetID: id)
    }

    public static func note(_ id: UUID) -> ReminderDestination {
        ReminderDestination(kind: .note, targetID: id)
    }

    public static var none: ReminderDestination {
        ReminderDestination(kind: .none, targetID: nil)
    }
}

public enum ReminderTemplate: String, Codable, Equatable, Sendable {
    case reviewChallenge
    case createFlashcardsFromContent
    case retentionFirstRecording
    case retentionDayTwoEvening
    case retentionDayThreeMorning
    case retentionDayFiveEvening
    case retentionWeekOneMorning
}

public struct ReminderTemplateContext: Codable, Equatable, Sendable {
    public var contentTitle: String?
    public var streakAtRisk: Bool

    public init(contentTitle: String? = nil, streakAtRisk: Bool = false) {
        self.contentTitle = contentTitle
        self.streakAtRisk = streakAtRisk
    }
}

public struct ReminderPolicyRequest: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var fireDate: Date
    public var focus: ReminderFocus
    public var kind: ReminderKind
    public var cadenceStep: Int
    public var destination: ReminderDestination
    public var idleHours: Double
    public var template: ReminderTemplate
    public var templateContext: ReminderTemplateContext

    public init(
        id: String,
        fireDate: Date,
        focus: ReminderFocus,
        kind: ReminderKind,
        cadenceStep: Int,
        destination: ReminderDestination,
        idleHours: Double,
        template: ReminderTemplate,
        templateContext: ReminderTemplateContext = ReminderTemplateContext()
    ) {
        self.id = id
        self.fireDate = fireDate
        self.focus = focus
        self.kind = kind
        self.cadenceStep = cadenceStep
        self.destination = destination
        self.idleHours = idleHours
        self.template = template
        self.templateContext = templateContext
    }

    public var userInfoPayload: [String: String] {
        var payload: [String: String] = [
            "study_reminder_id": id,
            "study_reminder_focus": focus.rawValue,
            "study_reminder_kind": kind.rawValue,
            "study_reminder_cadence": String(cadenceStep),
            "study_reminder_destination": destination.kind.rawValue,
            "study_reminder_template": template.rawValue
        ]

        if let targetID = destination.targetID {
            payload["study_reminder_target_id"] = targetID.uuidString
        }

        if let contentTitle = templateContext.contentTitle {
            payload["study_reminder_content_title"] = contentTitle
        }

        payload["study_reminder_streak_risk"] = templateContext.streakAtRisk ? "true" : "false"
        return payload
    }
}

public struct NotificationMessage: Equatable, Sendable {
    public var title: String
    public var body: String
    public var userInfo: [String: String]

    public init(title: String, body: String, userInfo: [String: String] = [:]) {
        self.title = title
        self.body = body
        self.userInfo = userInfo
    }
}

public struct ScheduledNotification: Equatable, Sendable {
    public var identifier: String
    public var fireDate: Date
    public var message: NotificationMessage

    public init(identifier: String, fireDate: Date, message: NotificationMessage) {
        self.identifier = identifier
        self.fireDate = fireDate
        self.message = message
    }
}

public protocol ReminderNotificationContentAdapter: Sendable {
    func message(for request: ReminderPolicyRequest) -> NotificationMessage
}

public protocol ReminderNotificationSchedulingAdapter: Sendable {
    func schedule(_ notifications: [ScheduledNotification]) async throws
    func cancel(identifiers: [String]) async
}

public struct ReminderNotificationDispatcher {
    private let schedulingAdapter: any ReminderNotificationSchedulingAdapter
    private let contentAdapter: any ReminderNotificationContentAdapter

    public init(
        schedulingAdapter: any ReminderNotificationSchedulingAdapter,
        contentAdapter: any ReminderNotificationContentAdapter
    ) {
        self.schedulingAdapter = schedulingAdapter
        self.contentAdapter = contentAdapter
    }

    public func dispatch(_ requests: [ReminderPolicyRequest]) async throws {
        let notifications = requests.map { request in
            var message = contentAdapter.message(for: request)
            message.userInfo.merge(request.userInfoPayload) { current, _ in current }
            return ScheduledNotification(identifier: request.id, fireDate: request.fireDate, message: message)
        }
        try await schedulingAdapter.schedule(notifications)
    }

    public func cancel(_ requests: [ReminderPolicyRequest]) async {
        await schedulingAdapter.cancel(identifiers: requests.map(\.id))
    }
}
