import Foundation
import Testing
@testable import NeYesemCore

private let reviewInstall = Date(timeIntervalSince1970: 1_800_000_000)
private let reviewDay: TimeInterval = 24 * 60 * 60

private func daysAfterInstall(_ days: Double) -> Date {
    reviewInstall.addingTimeInterval(days * reviewDay)
}

@Suite("ReviewPromptPolicy")
struct ReviewPromptPolicyTests {
    private let policy = ReviewPromptPolicy()

    @Test("A fresh install is never asked")
    func freshInstall() {
        let state = ReviewPromptState(installDate: reviewInstall)
        #expect(!policy.shouldAsk(state, now: daysAfterInstall(30)))
    }

    @Test("Three cooked recipes are enough, but only after three days")
    func cookedThreshold() {
        let state = ReviewPromptState(installDate: reviewInstall).recordingCook().recordingCook().recordingCook()
        #expect(state.cookedCount == 3)
        #expect(!policy.shouldAsk(state, now: daysAfterInstall(2.9)))
        #expect(policy.shouldAsk(state, now: daysAfterInstall(3)))
    }

    @Test("Five sessions also qualify; four do not")
    func sessionThreshold() {
        let four = ReviewPromptState(installDate: reviewInstall, sessionCount: 4)
        let five = ReviewPromptState(installDate: reviewInstall, sessionCount: 5)
        #expect(!policy.shouldAsk(four, now: daysAfterInstall(10)))
        #expect(policy.shouldAsk(five, now: daysAfterInstall(10)))
    }

    @Test("Never more than once per 120 days")
    func cooldown() {
        let asked = ReviewPromptState(installDate: reviewInstall, cookedCount: 5)
            .recordingPrompt(at: daysAfterInstall(10))
        #expect(!policy.shouldAsk(asked, now: daysAfterInstall(10 + 119)))
        #expect(policy.shouldAsk(asked, now: daysAfterInstall(10 + 120)))
    }

    @Test("Never right after an error")
    func afterError() {
        let now = daysAfterInstall(10)
        let state = ReviewPromptState(installDate: reviewInstall, cookedCount: 5)
            .recordingError(at: now.addingTimeInterval(-5 * 60))
        #expect(!policy.shouldAsk(state, now: now))
        #expect(policy.shouldAsk(state, now: now.addingTimeInterval(6 * 60)))
    }

    @Test("Sessions closer than 30 minutes count once")
    func sessionGap() {
        let start = daysAfterInstall(1)
        let state = ReviewPromptState(installDate: reviewInstall)
            .recordingSession(at: start)
            .recordingSession(at: start.addingTimeInterval(10 * 60))
            .recordingSession(at: start.addingTimeInterval(45 * 60))
        #expect(state.sessionCount == 2)
        #expect(state.lastSessionDate == start.addingTimeInterval(45 * 60))
    }

    @Test("Recording returns new values and leaves the original untouched")
    func immutability() {
        let original = ReviewPromptState(installDate: reviewInstall)
        let cooked = original.recordingCook()
        #expect(original.cookedCount == 0)
        #expect(cooked.cookedCount == 1)
        #expect(cooked.installDate == original.installDate)
    }

    @Test("State survives a JSON round trip")
    func codable() throws {
        let state = ReviewPromptState(installDate: reviewInstall, sessionCount: 3, cookedCount: 2)
            .recordingPrompt(at: daysAfterInstall(4))
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(ReviewPromptState.self, from: data) == state)
    }
}
