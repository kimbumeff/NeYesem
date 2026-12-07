import Foundation

/// Counters the App Store review prompt decision is based on. Value type: every `recording…`
/// call returns a new copy, so the app can persist it as one JSON blob.
public struct ReviewPromptState: Codable, Hashable, Sendable {
    /// First launch that knew about review prompts (≈ install date for new users).
    public let installDate: Date
    /// Foreground sessions, counted at most once per `ReviewPromptPolicy.sessionGap`.
    public let sessionCount: Int
    /// Recipes the user finished cooking.
    public let cookedCount: Int
    public let lastSessionDate: Date?
    public let lastPromptDate: Date?
    /// Last time something visibly failed (AI error, sync error…). Never ask right after one.
    public let lastErrorDate: Date?

    public init(
        installDate: Date,
        sessionCount: Int = 0,
        cookedCount: Int = 0,
        lastSessionDate: Date? = nil,
        lastPromptDate: Date? = nil,
        lastErrorDate: Date? = nil
    ) {
        self.installDate = installDate
        self.sessionCount = max(0, sessionCount)
        self.cookedCount = max(0, cookedCount)
        self.lastSessionDate = lastSessionDate
        self.lastPromptDate = lastPromptDate
        self.lastErrorDate = lastErrorDate
    }

    /// Counts a new session unless the previous one started less than `minimumGap` ago
    /// (quick app switches are the same session).
    public func recordingSession(at date: Date, minimumGap: TimeInterval = ReviewPromptPolicy.sessionGap) -> ReviewPromptState {
        if let last = lastSessionDate, date.timeIntervalSince(last) < minimumGap, date >= last {
            return self
        }
        return copy(sessionCount: sessionCount + 1, lastSessionDate: .some(date))
    }

    public func recordingCook() -> ReviewPromptState {
        copy(cookedCount: cookedCount + 1)
    }

    public func recordingPrompt(at date: Date) -> ReviewPromptState {
        copy(lastPromptDate: .some(date))
    }

    public func recordingError(at date: Date) -> ReviewPromptState {
        copy(lastErrorDate: .some(date))
    }

    private func copy(
        sessionCount: Int? = nil,
        cookedCount: Int? = nil,
        lastSessionDate: Date?? = nil,
        lastPromptDate: Date?? = nil,
        lastErrorDate: Date?? = nil
    ) -> ReviewPromptState {
        ReviewPromptState(
            installDate: installDate,
            sessionCount: sessionCount ?? self.sessionCount,
            cookedCount: cookedCount ?? self.cookedCount,
            lastSessionDate: lastSessionDate ?? self.lastSessionDate,
            lastPromptDate: lastPromptDate ?? self.lastPromptDate,
            lastErrorDate: lastErrorDate ?? self.lastErrorDate
        )
    }
}

/// When to ask for an App Store rating: only after the app has clearly been useful
/// (≥ 3 cooked recipes or ≥ 5 sessions) and the user has had it for ≥ 3 days; at most once
/// every 120 days; never within a few minutes of an error. Apple additionally caps the system
/// prompt at 3 times a year, so this is the polite layer on top.
public struct ReviewPromptPolicy: Sendable {
    public static let sessionGap: TimeInterval = 30 * 60

    public let minimumCooked: Int
    public let minimumSessions: Int
    public let minimumDaysSinceInstall: Int
    public let cooldownDays: Int
    public let errorQuietPeriod: TimeInterval

    public init(
        minimumCooked: Int = 3,
        minimumSessions: Int = 5,
        minimumDaysSinceInstall: Int = 3,
        cooldownDays: Int = 120,
        errorQuietPeriod: TimeInterval = 10 * 60
    ) {
        self.minimumCooked = minimumCooked
        self.minimumSessions = minimumSessions
        self.minimumDaysSinceInstall = minimumDaysSinceInstall
        self.cooldownDays = cooldownDays
        self.errorQuietPeriod = errorQuietPeriod
    }

    private static let day: TimeInterval = 24 * 60 * 60

    public func shouldAsk(_ state: ReviewPromptState, now: Date) -> Bool {
        let engaged = state.cookedCount >= minimumCooked || state.sessionCount >= minimumSessions
        guard engaged else { return false }

        let installedFor = now.timeIntervalSince(state.installDate)
        guard installedFor >= Double(minimumDaysSinceInstall) * Self.day else { return false }

        if let lastPrompt = state.lastPromptDate,
           now.timeIntervalSince(lastPrompt) < Double(cooldownDays) * Self.day {
            return false
        }
        if let lastError = state.lastErrorDate {
            let sinceError = now.timeIntervalSince(lastError)
            if sinceError >= 0, sinceError < errorQuietPeriod { return false }
        }
        return true
    }
}
