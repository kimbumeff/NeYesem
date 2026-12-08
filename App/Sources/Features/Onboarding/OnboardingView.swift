import NeYesemCore
import SwiftUI

/// Onboarding steps, in order.
enum OnboardingPage: Int, CaseIterable {
    case welcome, preferences, pantry, reminders

    var next: OnboardingPage? { OnboardingPage(rawValue: rawValue + 1) }
    var previous: OnboardingPage? { OnboardingPage(rawValue: rawValue - 1) }
}

/// First-launch flow: value prop → allergies & diet → starter pantry → optional reminders.
struct OnboardingView: View {
    let onFinish: () -> Void

    @Environment(KitchenStore.self) private var store
    @Environment(AppAnalytics.self) private var analytics
    @Environment(ReminderScheduler.self) private var reminders
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var page: OnboardingPage = .welcome
    @State private var isMovingForward = true
    @State private var selectedStaples: Set<String> = StarterPack.suggestedNames
    /// Staples already put in the pantry, so going back and forward never adds them twice.
    @State private var addedStaples: Set<String> = []
    @State private var isEnablingReminders = false

    private var pendingStaples: Set<String> { selectedStaples.subtracting(addedStaples) }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ZStack {
                pageContent
                    .id(page)
                    .transition(pageTransition)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            bottomBar
        }
        .readableContentWidth()
        .background(PaperBackdrop().ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: page)
    }

    // MARK: Pages

    @ViewBuilder
    private var pageContent: some View {
        switch page {
        case .welcome:
            OnboardingWelcomePage()
        case .preferences:
            OnboardingPreferencesPage()
        case .pantry:
            OnboardingPantryPage(selection: $selectedStaples)
        case .reminders:
            OnboardingRemindersPage()
        }
    }

    private var pageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .move(edge: isMovingForward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: isMovingForward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    // MARK: Chrome

    private var topBar: some View {
        HStack {
            Button {
                if let previous = page.previous { go(to: previous) }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .frame(width: 44, height: 44)
            }
            .opacity(page.previous == nil ? 0 : 1)
            .disabled(page.previous == nil)
            .accessibilityHidden(page.previous == nil)
            .accessibilityLabel("Geri")
            .accessibilityIdentifier("onboarding_back")

            Spacer()
            OnboardingPageIndicator(current: page.rawValue, total: OnboardingPage.allCases.count)
            Spacer()

            Button("Geç", action: finish)
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(Color.inkSoft)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel("Tanıtımı geç")
                .accessibilityIdentifier("onboarding_skip")
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    private var bottomBar: some View {
        VStack(spacing: 10) {
            Button(action: advance) {
                HStack(spacing: 8) {
                    if isEnablingReminders {
                        ProgressView().tint(Color.onTomato)
                    }
                    Text(primaryTitle)
                    if page != .reminders {
                        Image(systemName: "arrow.right")
                            .accessibilityHidden(true)
                    }
                }
            }
            .accessibilityLabel(primaryTitle)
            .buttonStyle(PrimaryButtonStyle())
            .disabled(isEnablingReminders)
            .accessibilityIdentifier("onboarding_next")

            if page == .reminders {
                Button("Şimdi değil", action: finish)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.inkSoft)
                    .frame(minHeight: 44)
                    .disabled(isEnablingReminders)
                    .accessibilityIdentifier("onboarding_later")
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 12)
    }

    private var primaryTitle: String {
        switch page {
        case .welcome:
            return String(localized: "Başlayalım")
        case .preferences:
            return String(localized: "Devam")
        case .pantry:
            let count = pendingStaples.count
            return count == 0 ? String(localized: "Devam") : String(localized: "\(count) ürünü dolabıma ekle")
        case .reminders:
            return String(localized: "Hatırlatmaları aç")
        }
    }

    // MARK: Actions

    private func advance() {
        switch page {
        case .welcome, .preferences:
            if let next = page.next { go(to: next) }
        case .pantry:
            addStaples()
            if let next = page.next { go(to: next) }
        case .reminders:
            enableRemindersAndFinish()
        }
    }

    private func go(to target: OnboardingPage) {
        isMovingForward = target.rawValue > page.rawValue
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.86)) {
            page = target
        }
    }

    private func addStaples() {
        let picked = StarterPack.items(named: pendingStaples)
        guard !picked.isEmpty else { return }
        let additions = picked.map { item in
            PantryAddition(name: item.name, quantity: item.quantity, unit: item.unit, category: item.category)
        }
        let added = store.addInventoryBatch(additions)
        addedStaples.formUnion(picked.map(\.name))
        if added > 0 {
            analytics.log(.pantryBatchAdded(count: added))
        }
    }

    /// Turns on the "Bunları bitirelim" reminder; the system permission prompt appears here, once.
    private func enableRemindersAndFinish() {
        isEnablingReminders = true
        Task { @MainActor in
            await reminders.setEnabled(.finishUp, true)
            isEnablingReminders = false
            finish()
        }
    }

    private func finish() {
        analytics.log(.onboardingCompleted)
        onFinish()
    }
}

/// Dots under the top bar; the current page is a wider tomato capsule.
private struct OnboardingPageIndicator: View {
    let current: Int
    let total: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { index in
                Capsule()
                    .fill(index == current ? Color.tomato : Color.inkSoft.opacity(0.25))
                    .frame(width: index == current ? 22 : 8, height: 8)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Adım \(current + 1) / \(total)")
        .accessibilityIdentifier("onboarding_page_indicator")
    }
}
