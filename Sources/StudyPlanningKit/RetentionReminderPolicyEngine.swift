import Foundation

public enum RetentionReminderType: String, CaseIterable, Codable, Sendable {
    case firstRecording = "retention_first_recording"
    case dayTwoEvening = "retention_day_2_evening"
    case dayThreeMorning = "retention_day_3_morning"
    case dayFiveEvening = "retention_day_5_evening"
    case weekOneMorning = "retention_week_1_morning"

    public var timeOffset: TimeInterval {
        switch self {
        case .firstRecording:
            return 2 * 3_600
        case .dayTwoEvening:
            return 43 * 3_600
        case .dayThreeMorning:
            return 57 * 3_600
        case .dayFiveEvening:
            return 115 * 3_600
        case .weekOneMorning:
            return 153 * 3_600
        }
    }

    public var preferredHour: Int? {
        switch self {
        case .firstRecording:
            return nil
        case .dayTwoEvening, .dayFiveEvening:
            return 19
        case .dayThreeMorning, .weekOneMorning:
            return 9
        }
    }

    public var template: ReminderTemplate {
        switch self {
        case .firstRecording:
            return .retentionFirstRecording
        case .dayTwoEvening:
            return .retentionDayTwoEvening
        case .dayThreeMorning:
            return .retentionDayThreeMorning
        case .dayFiveEvening:
            return .retentionDayFiveEvening
        case .weekOneMorning:
            return .retentionWeekOneMorning
        }
    }
}

public enum RetentionUserAction: Sendable {
    case madeFirstRecording
    case studiedFlashcards
    case completedQuiz
}

public struct RetentionReminderPolicyEngine: Sendable {
    public var calendar: Calendar

    public init(calendar: Calendar = .autoupdatingCurrent) {
        self.calendar = calendar
    }

    public func makeWeekOneRequests(
        signupDate: Date,
        now: Date,
        identifierPrefix: String = "retention"
    ) -> [ReminderPolicyRequest] {
        RetentionReminderType.allCases.enumerated().compactMap { index, type in
            makeRequest(type: type, signupDate: signupDate, now: now, identifierPrefix: identifierPrefix, cadenceStep: index)
        }
    }

    public func makeRescheduledRequests(
        signupDate: Date,
        now: Date,
        daysLimit: Int = 7,
        identifierPrefix: String = "retention"
    ) -> [ReminderPolicyRequest] {
        let daysSinceSignup = calendar.dateComponents([.day], from: signupDate, to: now).day ?? 0
        guard daysSinceSignup <= daysLimit else { return [] }

        return RetentionReminderType.allCases.enumerated().compactMap { index, type in
            makeRequest(type: type, signupDate: signupDate, now: now, identifierPrefix: identifierPrefix, cadenceStep: index)
        }
    }

    public func identifiersToCancel(
        for action: RetentionUserAction,
        identifierPrefix: String = "retention"
    ) -> [String] {
        switch action {
        case .madeFirstRecording:
            return [identifier(for: .firstRecording, prefix: identifierPrefix)]
        case .studiedFlashcards:
            return [
                identifier(for: .dayTwoEvening, prefix: identifierPrefix),
                identifier(for: .dayFiveEvening, prefix: identifierPrefix)
            ]
        case .completedQuiz:
            return RetentionReminderType.allCases.map { identifier(for: $0, prefix: identifierPrefix) }
        }
    }

    private func makeRequest(
        type: RetentionReminderType,
        signupDate: Date,
        now: Date,
        identifierPrefix: String,
        cadenceStep: Int
    ) -> ReminderPolicyRequest? {
        let baseFireDate = signupDate.addingTimeInterval(type.timeOffset)
        let fireDate = adjustToPreferredTime(date: baseFireDate, preferredHour: type.preferredHour)

        guard fireDate > now else { return nil }

        return ReminderPolicyRequest(
            id: identifier(for: type, prefix: identifierPrefix),
            fireDate: fireDate,
            focus: .onboarding,
            kind: .retention,
            cadenceStep: cadenceStep,
            destination: .none,
            idleHours: max(now.timeIntervalSince(signupDate) / 3_600, 0),
            template: type.template,
            templateContext: ReminderTemplateContext()
        )
    }

    private func adjustToPreferredTime(date: Date, preferredHour: Int?) -> Date {
        guard let preferredHour else { return date }

        var components = calendar.dateComponents([.year, .month, .day], from: date)
        components.hour = preferredHour
        components.minute = 0
        components.second = 0
        return calendar.date(from: components) ?? date
    }

    private func identifier(for type: RetentionReminderType, prefix: String) -> String {
        "\(prefix).\(type.rawValue)"
    }
}
