import ActivityKit
import Foundation

// Compiled into BOTH the app (which starts/updates the activity) and the widget extension
// (which draws it on the Lock Screen and in the Dynamic Island). See project.yml.

/// Live Activity for a running cooking-mode timer (roadmap #57).
struct CookingTimerAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        enum Phase: String, Codable, Hashable {
            case running, paused, finished
        }

        var phase: Phase
        /// "Adım 2 / 5"
        var stepLabel: String
        /// The step's instruction (already shortened by the app).
        var stepText: String
        /// When the countdown started (or resumed); the lower bound of `Text(timerInterval:)`.
        var startDate: Date
        /// When the timer reaches zero while running.
        var endDate: Date
        /// Seconds left while paused.
        var pausedRemaining: Int

        /// Never an inverted range, whatever the clocks say.
        var countdownRange: ClosedRange<Date> {
            startDate...max(startDate, endDate)
        }
    }

    var recipeTitle: String
    var recipeID: String
}
