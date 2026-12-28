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
                    .transition(.opacity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            bottomBar
        }
        .readableContentWidth()
        .background(Color.paper.ignoresSafeArea())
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

    // MARK: Chrome

    /// Back (hidden on page 1), "1 / 4" numeral, "Geç" text button.
    private var topBar: some View {
        HStack(spacing: Space.s2) {
            Button {
                if let previous = page.previous { go(to: previous) }
            } label: {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(IconButtonStyle())
            .opacity(page.previous == nil ? 0 : 1)
            .disabled(page.previous == nil)
            .accessibilityHidden(page.previous == nil)
            .accessibilityLabel("Geri")
            .accessibilityIdentifier("onboarding_back")

            Spacer(minLength: Space.s2)
            OnboardingPageIndicator(current: page.rawValue, total: OnboardingPage.allCases.count)
            Spacer(minLength: Space.s2)

            Button("Geç", action: finish)
                .buttonStyle(TextButtonStyle())
                .frame(minWidth: Theme.minHit)
                .accessibilityLabel("Tanıtımı geç")
                .accessibilityIdentifier("onboarding_skip")
        }
        .padding(.horizontal, Space.s3)
        .padding(.top, Space.s1)
    }

    /// Pinned bar: hairline, the page's one coral primary, optional "Şimdi değil".
    private var bottomBar: some View {
        VStack(spacing: Space.s2) {
            Rule(.hair)
            Button(action: advance) {
                Text(primaryTitle)
            }
            .buttonStyle(PrimaryButtonStyle(isLoading: isEnablingReminders))
            .disabled(isEnablingReminders)
            .accessibilityLabel(primaryTitle)
            .accessibilityIdentifier("onboarding_next")
            .padding(.top, Space.s2)
            .screenMargin()

            if page == .reminders {
                Button("Şimdi değil", action: finish)
                    .buttonStyle(TextButtonStyle())
                    .disabled(isEnablingReminders)
                    .accessibilityIdentifier("onboarding_later")
            }
        }
        .padding(.bottom, Space.s3)
        .background(Color.paper)
    }

    private var primaryTitle: String {
        switch page {
        case .welcome:
            return String(appLocalized: "Başlayalım")
        case .preferences:
            return String(appLocalized: "Devam")
        case .pantry:
            let count = pendingStaples.count
            return count == 0 ? String(appLocalized: "Devam") : String(appLocalized: "\(count) ürünü dolabıma ekle")
        case .reminders:
            return String(appLocalized: "Hatırlatmaları aç")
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
        withAnimation(Motion.appear.animation(reduceMotion: reduceMotion)) {
            page = target
        }
    }

    private func addStaples() {
        let picked = StarterPack.items(named: pendingStaples)
        guard !picked.isEmpty else { return }
        // The user filled the pantry here: no separate "first fill" celebration afterwards.
        UserDefaults.standard.set(true, forKey: CelebrationMoments.firstPantryFillKey)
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

/// v3: one capsule per page, done and current ones in tomato; VoiceOver reads "Adım 1 / 4".
private struct OnboardingPageIndicator: View {
    let current: Int
    let total: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let segmentWidth: CGFloat = 16
    private static let segmentHeight: CGFloat = 4

    var body: some View {
        HStack(spacing: Space.s1) {
            ForEach(0..<total, id: \.self) { index in
                Capsule()
                    .fill(index <= current ? Color.accent : Color.rule)
                    .frame(width: index == current ? Self.segmentWidth * 2 : Self.segmentWidth,
                           height: Self.segmentHeight)
            }
        }
        .animation(Motion.state.animation(reduceMotion: reduceMotion), value: current)
        .frame(minHeight: Theme.minHit)
        .accessibilityElement(children: .ignore)
            .accessibilityLabel("Adım \(current + 1) / \(total)")
            .accessibilityIdentifier("onboarding_page_indicator")
    }
}
