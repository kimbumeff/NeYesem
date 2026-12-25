import Foundation
import NeYesemCore
import Observation
import os
import StoreKit
import SwiftUI

/// Keeps the review-prompt counters (UserDefaults, one JSON blob) and decides via
/// `ReviewPromptPolicy` whether now is a good moment. Inert under `-uiTesting`.
@MainActor
@Observable
final class ReviewPromptCoordinator {
    static let shared = ReviewPromptCoordinator(
        isEnabled: !ProcessInfo.processInfo.arguments.contains("-uiTesting")
    )
    static let storageKey = "growth.reviewPrompt.v1"

    private(set) var state: ReviewPromptState
    @ObservationIgnored let isEnabled: Bool
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let policy: ReviewPromptPolicy
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let logger = Logger(subsystem: "com.neyesem.app", category: "ReviewPrompt")

    init(
        isEnabled: Bool,
        defaults: UserDefaults = .standard,
        policy: ReviewPromptPolicy = ReviewPromptPolicy(),
        now: @escaping () -> Date = Date.init
    ) {
        self.isEnabled = isEnabled
        self.defaults = defaults
        self.policy = policy
        self.now = now
        self.state = ReviewPromptState(installDate: now())
        if isEnabled {
            if let stored = Self.load(from: defaults) {
                state = stored
            } else {
                persist(state)
            }
        }
    }

    /// Call when the app becomes active (sessions closer than 30 minutes count once).
    func recordSession() { update(state.recordingSession(at: now())) }

    /// Call when a recipe is finished cooking.
    func recordCooked() { update(state.recordingCook()) }

    /// Call when something visibly failed (AI error, sync error…).
    func recordError() { update(state.recordingError(at: now())) }

    /// `true` (and remembers the prompt) when the policy allows asking right now.
    func consumeOpportunity() -> Bool {
        guard isEnabled else { return false }
        let date = now()
        guard policy.shouldAsk(state, now: date) else { return false }
        update(state.recordingPrompt(at: date))
        return true
    }

    private func update(_ newState: ReviewPromptState) {
        guard newState != state else { return }
        state = newState
        guard isEnabled else { return }
        persist(newState)
    }

    private func persist(_ value: ReviewPromptState) {
        do {
            defaults.set(try JSONEncoder().encode(value), forKey: Self.storageKey)
        } catch {
            logger.error("Review prompt state save failed: \(String(describing: error), privacy: .private)")
        }
    }

    private static func load(from defaults: UserDefaults) -> ReviewPromptState? {
        guard let data = defaults.data(forKey: storageKey) else { return nil }
        do {
            return try JSONDecoder().decode(ReviewPromptState.self, from: data)
        } catch {
            Logger(subsystem: "com.neyesem.app", category: "ReviewPrompt")
                .error("Review prompt state unreadable, starting over: \(String(describing: error), privacy: .private)")
            return nil
        }
    }
}

/// Asks for an App Store rating after `trigger` changes (and `condition` accepts the new value),
/// if `ReviewPromptCoordinator` says the moment is right. Waits a beat so any celebration or
/// dismissal animation finishes first.
private struct ReviewPromptOpportunity<Trigger: Equatable>: ViewModifier {
    let trigger: Trigger
    let condition: (Trigger) -> Bool
    let delay: Duration

    @Environment(\.requestReview) private var requestReview

    func body(content: Content) -> some View {
        content.onChange(of: trigger) { _, newValue in
            guard condition(newValue) else { return }
            guard ReviewPromptCoordinator.shared.consumeOpportunity() else { return }
            Task { @MainActor in
                try? await Task.sleep(for: delay)
                requestReview()
            }
        }
    }
}

extension View {
    /// e.g. `.reviewPromptOpportunity(trigger: isCooking, when: { !$0 })` — consider asking
    /// when the cooking cover closes.
    func reviewPromptOpportunity<Trigger: Equatable>(
        trigger: Trigger,
        when condition: @escaping (Trigger) -> Bool = { _ in true },
        delay: Duration = .seconds(1.5)
    ) -> some View {
        modifier(ReviewPromptOpportunity(trigger: trigger, condition: condition, delay: delay))
    }
}
