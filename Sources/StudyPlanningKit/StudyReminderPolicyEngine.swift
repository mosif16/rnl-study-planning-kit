import Foundation

public struct StudyReminderPolicyConfiguration: Equatable, Sendable {
    public var reviewOffsetsWithoutLastStudy: [TimeInterval]
    public var reviewOffsetsWithLastStudy: [TimeInterval]
    public var reviewMinimumInactivityAfterStudy: TimeInterval
    public var reviewMinimumInactivityAfterContent: TimeInterval
    public var creationOffset: TimeInterval
    public var minimumCardFloor: Int
    public var noteToCardFactor: Int
    public var quizToCardFactor: Int
    public var quietHoursStart: Int
    public var quietHoursEnd: Int
    public var minimumFireLeadTime: TimeInterval
    public var minimumTriggerInterval: TimeInterval

    public init(
        reviewOffsetsWithoutLastStudy: [TimeInterval] = [6 * 3_600, 24 * 3_600, 72 * 3_600],
        reviewOffsetsWithLastStudy: [TimeInterval] = [2 * 3_600, 24 * 3_600, 72 * 3_600],
        reviewMinimumInactivityAfterStudy: TimeInterval = 24 * 3_600,
        reviewMinimumInactivityAfterContent: TimeInterval = 6 * 3_600,
        creationOffset: TimeInterval = 36 * 3_600,
        minimumCardFloor: Int = 12,
        noteToCardFactor: Int = 4,
        quizToCardFactor: Int = 3,
        quietHoursStart: Int = 22,
        quietHoursEnd: Int = 8,
        minimumFireLeadTime: TimeInterval = 10 * 60,
        minimumTriggerInterval: TimeInterval = 5 * 60
    ) {
        self.reviewOffsetsWithoutLastStudy = reviewOffsetsWithoutLastStudy
        self.reviewOffsetsWithLastStudy = reviewOffsetsWithLastStudy
        self.reviewMinimumInactivityAfterStudy = reviewMinimumInactivityAfterStudy
        self.reviewMinimumInactivityAfterContent = reviewMinimumInactivityAfterContent
        self.creationOffset = creationOffset
        self.minimumCardFloor = minimumCardFloor
        self.noteToCardFactor = noteToCardFactor
        self.quizToCardFactor = quizToCardFactor
        self.quietHoursStart = quietHoursStart
        self.quietHoursEnd = quietHoursEnd
        self.minimumFireLeadTime = minimumFireLeadTime
        self.minimumTriggerInterval = minimumTriggerInterval
    }
}

public struct StudyReminderPolicyEngine: Sendable {
    public var configuration: StudyReminderPolicyConfiguration
    public var calendar: Calendar

    public init(
        configuration: StudyReminderPolicyConfiguration = StudyReminderPolicyConfiguration(),
        calendar: Calendar = .autoupdatingCurrent
    ) {
        self.configuration = configuration
        self.calendar = calendar
    }

    public func makeRequests(
        from snapshot: StudyReminderSnapshot,
        now: Date,
        isStreakAtRisk: Bool,
        identifierPrefix: String = "study-reminder"
    ) -> [ReminderPolicyRequest] {
        var requests: [ReminderPolicyRequest] = []
        requests.append(contentsOf: buildReviewRequests(from: snapshot, now: now, isStreakAtRisk: isStreakAtRisk, identifierPrefix: identifierPrefix))

        if let creation = buildCreationRequest(from: snapshot, now: now, identifierPrefix: identifierPrefix) {
            requests.append(creation)
        }

        return requests.sorted {
            if $0.fireDate == $1.fireDate {
                return $0.id < $1.id
            }
            return $0.fireDate < $1.fireDate
        }
    }

    private func buildReviewRequests(
        from snapshot: StudyReminderSnapshot,
        now: Date,
        isStreakAtRisk: Bool,
        identifierPrefix: String
    ) -> [ReminderPolicyRequest] {
        guard shouldScheduleReview(for: snapshot, now: now), let target = makeReviewTarget(from: snapshot, now: now) else {
            return []
        }

        let offsets = reviewCadenceOffsets(lastStudy: snapshot.lastStudy)
        let anchorDate = snapshot.lastStudy ?? snapshot.latestContentDate ?? now

        return offsets.enumerated().compactMap { index, offset in
            let fireDate = resolvedFireDate(anchorDate: anchorDate, offset: offset, now: now)
            let interval = fireDate.timeIntervalSince(now)
            guard interval >= configuration.minimumTriggerInterval else {
                return nil
            }

            return ReminderPolicyRequest(
                id: "\(identifierPrefix).review.\(index)",
                fireDate: fireDate,
                focus: target.focus,
                kind: .review,
                cadenceStep: index,
                destination: target.destination,
                idleHours: target.idleHours,
                template: .reviewChallenge,
                templateContext: ReminderTemplateContext(
                    contentTitle: target.title,
                    streakAtRisk: isStreakAtRisk
                )
            )
        }
    }

    private func buildCreationRequest(
        from snapshot: StudyReminderSnapshot,
        now: Date,
        identifierPrefix: String
    ) -> ReminderPolicyRequest? {
        let adaptiveThreshold = max(
            configuration.minimumCardFloor,
            snapshot.notes.count * configuration.noteToCardFactor + snapshot.quizzes.count * configuration.quizToCardFactor
        )

        guard snapshot.totalCards < adaptiveThreshold,
              let reference = creationReference(from: snapshot, now: now)
        else {
            return nil
        }

        let anchorDate = snapshot.lastStudy ?? snapshot.latestContentDate ?? now
        let fireDate = resolvedFireDate(anchorDate: anchorDate, offset: configuration.creationOffset, now: now)

        return ReminderPolicyRequest(
            id: "\(identifierPrefix).flashcards",
            fireDate: fireDate,
            focus: .flashcards,
            kind: .creation,
            cadenceStep: 0,
            destination: reference.destination,
            idleHours: reference.idleHours,
            template: .createFlashcardsFromContent,
            templateContext: ReminderTemplateContext(contentTitle: reference.title, streakAtRisk: false)
        )
    }

    private func shouldScheduleReview(for snapshot: StudyReminderSnapshot, now: Date) -> Bool {
        guard snapshot.hasContent else { return false }

        if let lastStudy = snapshot.lastStudy {
            return now.timeIntervalSince(lastStudy) >= configuration.reviewMinimumInactivityAfterStudy
        }

        if let latestContent = snapshot.latestContentDate {
            return now.timeIntervalSince(latestContent) >= configuration.reviewMinimumInactivityAfterContent
        }

        return false
    }

    private func reviewCadenceOffsets(lastStudy: Date?) -> [TimeInterval] {
        if lastStudy == nil {
            return configuration.reviewOffsetsWithoutLastStudy
        }
        return configuration.reviewOffsetsWithLastStudy
    }

    private func makeReviewTarget(from snapshot: StudyReminderSnapshot, now: Date) -> ReminderTarget? {
        var candidates: [ReminderTarget] = []

        if snapshot.totalCards > 0, let deck = snapshot.latestDeck ?? snapshot.decks.first {
            candidates.append(
                ReminderTarget(
                    focus: .flashcards,
                    title: deck.title,
                    destination: .deck(deck.id),
                    idleHours: max(now.timeIntervalSince(deck.createdAt) / 3_600, 0)
                )
            )
        }

        if let quiz = snapshot.latestQuiz ?? snapshot.quizzes.first {
            candidates.append(
                ReminderTarget(
                    focus: .quizzes,
                    title: quiz.title,
                    destination: .quiz(quiz.id),
                    idleHours: max(now.timeIntervalSince(quiz.createdAt) / 3_600, 0)
                )
            )
        }

        if let note = snapshot.latestNote ?? snapshot.notes.first {
            candidates.append(
                ReminderTarget(
                    focus: .aiNotes,
                    title: note.title,
                    destination: .note(note.id),
                    idleHours: max(now.timeIntervalSince(note.createdAt) / 3_600, 0)
                )
            )
        }

        return candidates.max {
            if $0.idleHours == $1.idleHours {
                return $0.focus.rawValue < $1.focus.rawValue
            }
            return $0.idleHours < $1.idleHours
        }
    }

    private func creationReference(from snapshot: StudyReminderSnapshot, now: Date) -> ReminderTarget? {
        if let note = snapshot.latestNote {
            return ReminderTarget(
                focus: .aiNotes,
                title: note.title,
                destination: .note(note.id),
                idleHours: max(now.timeIntervalSince(note.createdAt) / 3_600, 0)
            )
        }

        if let quiz = snapshot.latestQuiz {
            return ReminderTarget(
                focus: .quizzes,
                title: quiz.title,
                destination: .quiz(quiz.id),
                idleHours: max(now.timeIntervalSince(quiz.createdAt) / 3_600, 0)
            )
        }

        return nil
    }

    private func resolvedFireDate(anchorDate: Date, offset: TimeInterval, now: Date) -> Date {
        let anchored = anchorDate.addingTimeInterval(offset)
        var adjusted = applyQuietHours(to: anchored)

        if adjusted.timeIntervalSince(now) < configuration.minimumFireLeadTime {
            let fallbackBase = now.addingTimeInterval(configuration.minimumFireLeadTime)
            let fallbackQuiet = applyQuietHours(to: fallbackBase)
            adjusted = fallbackQuiet.timeIntervalSince(now) >= configuration.minimumFireLeadTime ? fallbackQuiet : fallbackBase
        }

        return adjusted
    }

    private func applyQuietHours(to date: Date) -> Date {
        let hour = calendar.component(.hour, from: date)

        if hour >= configuration.quietHoursStart {
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: date),
                  let nextMorning = calendar.date(bySettingHour: configuration.quietHoursEnd, minute: 0, second: 0, of: nextDay)
            else {
                return date
            }
            return nextMorning
        }

        if hour < configuration.quietHoursEnd {
            guard let morning = calendar.date(bySettingHour: configuration.quietHoursEnd, minute: 0, second: 0, of: date) else {
                return date
            }
            return morning
        }

        return date
    }
}

private struct ReminderTarget {
    var focus: ReminderFocus
    var title: String
    var destination: ReminderDestination
    var idleHours: Double
}
