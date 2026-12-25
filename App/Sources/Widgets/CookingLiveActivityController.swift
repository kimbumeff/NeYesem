import ActivityKit
import Foundation
import os

/// One cooking-mode timer as the Live Activity sees it (mapped from `CookingTimer` by the caller).
struct CookingLiveTimer: Equatable, Sendable {
    let stepIndex: Int
    let stepText: String
    /// Set while running.
    let endDate: Date?
    /// Seconds left while paused.
    let pausedRemaining: Int
    let isFinished: Bool
}

/// Starts, updates and ends the cooking timer Live Activity (roadmap #57). At most one activity
/// at a time; every call is a no-op when Live Activities are off or under UI tests.
@MainActor
final class CookingLiveActivityController {
    static let shared = CookingLiveActivityController()

    /// Long step texts are cut so the Lock Screen stays readable.
    private static let maxStepTextLength = 90
    /// A finished timer stays on the Lock Screen this long.
    private static let finishedLinger: TimeInterval = 5 * 60

    private let isEnabled: Bool
    private let logger = Logger(subsystem: "com.neyesem.app", category: "CookingLiveActivity")
    private var activity: Activity<CookingTimerAttributes>?
    private var lastState: CookingTimerAttributes.ContentState?

    init(isEnabled: Bool = !ProcessInfo.processInfo.arguments.contains("-uiTesting")) {
        self.isEnabled = isEnabled
    }

    var isActive: Bool { activity != nil }

    // MARK: Primitives

    /// Shows a running countdown. Replaces an activity left over from an earlier session.
    func start(recipeTitle: String, step: String, endDate: Date, stepLabel: String = "", recipeID: String = "") {
        guard isEnabled, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        endAll()
        let state = Self.state(.running, label: stepLabel, text: step, endDate: endDate, paused: 0)
        do {
            activity = try Activity.request(
                attributes: CookingTimerAttributes(recipeTitle: recipeTitle, recipeID: recipeID),
                content: ActivityContent(state: state, staleDate: endDate),
                pushType: nil
            )
            lastState = state
        } catch {
            logger.error("Live Activity start failed: \(String(describing: error), privacy: .private)")
        }
    }

    /// Updates the running activity (`pausedRemaining` set = paused). No-op without one.
    func update(step: String, endDate: Date, pausedRemaining: Int? = nil, stepLabel: String = "") {
        let state = pausedRemaining.map {
            Self.state(.paused, label: stepLabel, text: step, endDate: endDate, paused: $0)
        } ?? Self.state(.running, label: stepLabel, text: step, endDate: endDate, paused: 0)
        push(state)
    }

    /// Ends the activity; `showFinished` keeps a "Bitti" card on the Lock Screen for a few minutes.
    func end(showFinished: Bool = false) {
        guard let activity else { return }
        self.activity = nil
        let finalState = lastState.map { previous -> CookingTimerAttributes.ContentState in
            var state = previous
            state.phase = .finished
            state.pausedRemaining = 0
            return state
        }
        lastState = nil
        let policy: ActivityUIDismissalPolicy = showFinished
            ? .after(Date().addingTimeInterval(Self.finishedLinger))
            : .immediate
        let content = finalState.map { ActivityContent(state: $0, staleDate: nil) }
        Task {
            await activity.end(content, dismissalPolicy: policy)
        }
    }

    // MARK: Cooking mode sync

    /// Mirrors cooking-mode timers: the running timer that ends first wins, else a paused one;
    /// with none left the activity ends (showing "Bitti" if one just finished).
    func sync(recipeTitle: String, recipeID: String, totalSteps: Int, timers: [CookingLiveTimer]) {
        guard isEnabled else { return }
        let running = timers
            .filter { !$0.isFinished && $0.endDate != nil }
            .min { ($0.endDate ?? .distantFuture) < ($1.endDate ?? .distantFuture) }
        let paused = timers.first { !$0.isFinished && $0.endDate == nil && $0.pausedRemaining > 0 }

        guard let current = running ?? paused else {
            if activity != nil {
                end(showFinished: timers.contains(where: \.isFinished))
            }
            return
        }
        let label = String(appLocalized: "Adım \(current.stepIndex + 1) / \(Int(max(totalSteps, current.stepIndex + 1)))")
        let text = Self.shortened(current.stepText)
        let endDate = current.endDate ?? Date().addingTimeInterval(TimeInterval(current.pausedRemaining))
        if activity == nil {
            guard current.endDate != nil else { return } // only a running timer starts one
            start(recipeTitle: recipeTitle, step: text, endDate: endDate, stepLabel: label, recipeID: recipeID)
        } else {
            update(
                step: text,
                endDate: endDate,
                pausedRemaining: current.endDate == nil ? current.pausedRemaining : nil,
                stepLabel: label
            )
        }
    }

    /// Ends any activity this app left running (e.g. after a crash), when cooking mode is not open.
    func endAll() {
        activity = nil
        lastState = nil
        for leftover in Activity<CookingTimerAttributes>.activities {
            Task {
                await leftover.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    // MARK: Helpers

    private func push(_ newState: CookingTimerAttributes.ContentState) {
        guard let activity else { return }
        if let lastState, Self.looksTheSame(lastState, newState) { return }
        var state = newState
        // Keep the countdown's start while the same timer keeps running.
        if let lastState, lastState.phase == .running, state.phase == .running, lastState.endDate == state.endDate {
            state.startDate = lastState.startDate
        }
        lastState = state
        let staleDate: Date? = state.phase == .running ? state.endDate : nil
        Task {
            await activity.update(ActivityContent(state: state, staleDate: staleDate))
        }
    }

    private static func state(
        _ phase: CookingTimerAttributes.ContentState.Phase,
        label: String,
        text: String,
        endDate: Date,
        paused: Int
    ) -> CookingTimerAttributes.ContentState {
        CookingTimerAttributes.ContentState(
            phase: phase,
            stepLabel: label,
            stepText: shortened(text),
            startDate: Date(),
            endDate: endDate,
            pausedRemaining: paused
        )
    }

    /// Same on screen: start/end dates only matter while running, paused seconds only while paused.
    private static func looksTheSame(
        _ lhs: CookingTimerAttributes.ContentState,
        _ rhs: CookingTimerAttributes.ContentState
    ) -> Bool {
        guard lhs.phase == rhs.phase, lhs.stepLabel == rhs.stepLabel, lhs.stepText == rhs.stepText else { return false }
        switch lhs.phase {
        case .running: return lhs.endDate == rhs.endDate
        case .paused: return lhs.pausedRemaining == rhs.pausedRemaining
        case .finished: return true
        }
    }

    private static func shortened(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxStepTextLength else { return trimmed }
        return String(trimmed.prefix(maxStepTextLength - 1)) + "…"
    }
}
