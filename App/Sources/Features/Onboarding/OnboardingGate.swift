import NeYesemCore
import SwiftUI

/// Shows the onboarding once, as a full-screen cover over the app, until the user finishes it.
///
/// Under UI tests (`-uiTesting`) it stays hidden so existing tests start on the tab bar, unless
/// the test also passes `-showOnboarding` (then it shows on every launch).
struct OnboardingGate: ViewModifier {
    static let completedKey = "onboarding.completed"

    @AppStorage(OnboardingGate.completedKey) private var isCompleted = false
    @Environment(LanguageSettings.self) private var language
    @State private var isPresented: Bool

    init(arguments: [String] = ProcessInfo.processInfo.arguments, defaults: UserDefaults = .standard) {
        let completed = defaults.bool(forKey: OnboardingGate.completedKey)
        _isPresented = State(initialValue: OnboardingGate.shouldShow(isCompleted: completed, arguments: arguments))
    }

    static func shouldShow(isCompleted: Bool, arguments: [String]) -> Bool {
        if arguments.contains("-uiTesting") {
            return arguments.contains("-showOnboarding")
        }
        return !isCompleted
    }

    func body(content: Content) -> some View {
        // Read here, not only inside the cover closure, so a language switch re-runs this body
        // and the cover content is rebuilt in the new language.
        let current = language.language
        return content
            .fullScreenCover(isPresented: $isPresented) {
                OnboardingView(onFinish: {
                    isCompleted = true
                    isPresented = false
                })
                // Picking a language on the first page redraws the onboarding in it.
                .id(current)
                .environment(\.locale, AppLocale.locale)
                .interactiveDismissDisabled()
            }
    }
}

extension View {
    /// First-launch onboarding. Apply directly on the root view, inside the `.environment(...)`
    /// chain, so the cover sees the store, analytics and reminder scheduler.
    func onboardingGate() -> some View {
        modifier(OnboardingGate())
    }
}
