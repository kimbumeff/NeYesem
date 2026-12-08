import NeYesemCore
import SwiftUI
import UIKit

/// One step at a time, large type, the ingredients this step needs, ring timers that keep running
/// across steps; keeps the screen awake while open. After the last step a finish screen offers
/// "Pişirdim", which reviews and applies the pantry deduction.
struct CookingModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppAnalytics.self) private var analytics
    @Environment(WatchSyncService.self) private var watchSync
    let recipe: Recipe
    @State private var index = 0
    @State private var isForward = true
    @State private var timers = CookingTimers()
    @State private var showsIngredients = false
    @State private var isFinished = false
    @State private var showsCookReview = false
    @State private var didSaveCook = false
    @State private var showsCelebration = false

    /// `nil` only for a recipe without steps (never crash on bad AI or remote data).
    private var step: RecipeStep? { recipe.steps.indices.contains(index) ? recipe.steps[index] : nil }
    private var isLast: Bool { index >= recipe.steps.count - 1 }

    var body: some View {
        NavigationStack {
            Group {
                if isFinished {
                    finishContent
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97)))
                } else if let step {
                    stepContent(step)
                } else {
                    EmptyStateView(
                        symbol: "list.bullet.rectangle",
                        title: String(localized: "Bu tarifin adımları yok"),
                        message: String(localized: "Malzemelere bakarak kendi yöntemini izleyebilirsin."),
                        actionTitle: String(localized: "Pişirdim"),
                        action: { showsCookReview = true }
                    )
                }
            }
            .readableContentWidth()
            .background(PaperBackdrop().ignoresSafeArea())
            .navigationTitle(recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .celebration(isPresented: $showsCelebration, message: String(localized: "Afiyet olsun! Harika iş çıkardın 🎉"))
        .sheet(isPresented: $showsIngredients) {
            CookingIngredientsSheet(recipe: recipe)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showsCookReview) {
            CookReviewSheet(recipe: recipe) {
                didSaveCook = true
            }
            .presentationDetents([.large])
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            timers.stopAll()
            CookingLiveActivityController.shared.end()
            watchSync.publishCookingTimers([], recipeTitle: recipe.title)
        }
        .onChange(of: timers.timers) { _, all in
            watchSync.publishCookingTimers(all, recipeTitle: recipe.title)
            CookingLiveActivityController.shared.sync(
                recipeTitle: recipe.title,
                recipeID: recipe.id,
                totalSteps: recipe.steps.count,
                timers: all.map { timer in
                    CookingLiveTimer(
                        stepIndex: timer.id,
                        stepText: recipe.steps.indices.contains(timer.id) ? recipe.steps[timer.id].instruction : "",
                        endDate: timer.endDate,
                        pausedRemaining: timer.pausedRemaining,
                        isFinished: timer.isFinished
                    )
                }
            )
        }
        .onChange(of: didSaveCook) { _, saved in
            // Close cooking mode once the review sheet has gone away.
            guard saved else { return }
            ReviewPromptCoordinator.shared.recordCooked()
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                dismiss()
            }
        }
        .sensoryFeedback(.selection, trigger: index)
        .sensoryFeedback(.success, trigger: timers.finishedCount)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Kapat") { dismiss() }
                .foregroundStyle(Color.ink)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                showsIngredients = true
            } label: {
                Image(systemName: "basket")
                    .foregroundStyle(Color.tomato)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Malzemeler")
        }
    }

    // MARK: Steps

    private func stepContent(_ step: RecipeStep) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 12) {
                CookingProgressBar(current: index, total: recipe.steps.count)
                Text("Adım \(index + 1) / \(recipe.steps.count)")
                    .font(.eyebrow)
                    .monospacedDigit()
                    .foregroundStyle(Color.tomato)
                    .contentTransition(.numericText())
            }
            if !timers.timers.isEmpty {
                timerStrip
            }
            ScrollView {
                stepBody(step)
                    .id(index)
                    .transition(stepTransition)
            }
            .scrollBounceBehavior(.basedOnSize)
            if let seconds = step.timerSeconds, seconds > 0 {
                timerCard(total: seconds)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.95)))
            }
            navigationButtons
        }
        .padding(20)
    }

    private func stepBody(_ step: RecipeStep) -> some View {
        let used = StepIngredientMatcher.ingredients(for: step, in: recipe)
        return VStack(alignment: .leading, spacing: 18) {
            if !used.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Bu adımda")
                        .font(.eyebrow)
                        .foregroundStyle(Color.inkSoft)
                    StepIngredientStrip(ingredients: used)
                }
            }
            Text(step.instruction)
                .font(.display(32, weight: .semibold))
                .lineSpacing(6)
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Next slides in from the trailing edge, back from the leading edge; a plain fade under Reduce Motion.
    private var stepTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let insertion: Edge = isForward ? .trailing : .leading
        let removal: Edge = isForward ? .leading : .trailing
        return .asymmetric(
            insertion: .move(edge: insertion).combined(with: .opacity),
            removal: .move(edge: removal).combined(with: .opacity)
        )
    }

    // MARK: Timers

    private var timerStrip: some View {
        RunningTimersStrip(timers: timers.timers, now: timers.now, currentStep: index) { target in
            jump(to: target)
        }
        .transition(.opacity)
    }

    private func timerCard(total: Int) -> some View {
        let timer = timers.timer(for: index)
        let isRunning = timer?.isRunning ?? false
        let isTimerFinished = timer?.isFinished ?? false
        let remaining = timers.remaining(for: index, total: total)
        return StepTimerCard(
            total: total,
            remaining: remaining,
            isRunning: isRunning,
            isFinished: isTimerFinished,
            canReset: timer != nil && !isRunning,
            onToggle: {
                withAnimation(.easeOut(duration: 0.2)) {
                    if isRunning {
                        timers.pause(step: index)
                    } else {
                        timers.start(step: index, total: total, recipeTitle: recipe.title)
                    }
                }
            },
            onReset: {
                withAnimation(.easeOut(duration: 0.2)) { timers.reset(step: index) }
            }
        )
    }

    // MARK: Navigation

    private var navigationButtons: some View {
        // Stacked at accessibility text sizes so the labels are not cut off.
        AdaptiveStack(spacing: 12) {
            Button {
                move(by: -1)
            } label: {
                Label("Geri", systemImage: "chevron.left")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(index == 0)

            Button {
                if isLast { finishCooking() } else { move(by: 1) }
            } label: {
                Label(isLast ? "Afiyet olsun!" : "İleri", systemImage: isLast ? "checkmark" : "chevron.right")
            }
            .buttonStyle(PrimaryButtonStyle(color: isLast ? .olive : .tomato))
            .accessibilityIdentifier("cooking_next")
        }
    }

    private func move(by offset: Int) {
        jump(to: index + offset)
    }

    private func jump(to target: Int) {
        guard recipe.steps.indices.contains(target), target != index else { return }
        isForward = target > index
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.86)) {
            index = target
        }
    }

    private func finishCooking() {
        analytics.log(.cookingFinished(id: recipe.id))
        withAnimation(.easeOut(duration: 0.25)) { isFinished = true }
        showsCelebration = true
    }

    // MARK: Finish

    private var finishContent: some View {
        VStack(spacing: 22) {
            Spacer(minLength: 0)
            Image(systemName: "fork.knife.circle.fill")
                .font(.system(size: 72, weight: .semibold))
                .foregroundStyle(Color.olive)
                .symbolEffect(.bounce, value: isFinished)
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                Text("Afiyet olsun!")
                    .font(.display(32))
                    .foregroundStyle(Color.ink)
                Text("Pişirdiysen kullandığın malzemeleri dolabından düşelim, yemeği de pişirdiklerine ekleyelim.")
                    .font(.subheadline)
                    .foregroundStyle(Color.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !timers.timers.isEmpty {
                timerStrip
            }
            Spacer(minLength: 0)
            VStack(spacing: 12) {
                Button {
                    showsCookReview = true
                } label: {
                    Label("Pişirdim", systemImage: "checkmark.circle.fill")
                }
                .buttonStyle(PrimaryButtonStyle(color: .olive))
                .accessibilityIdentifier("cooking_cooked")

                Button {
                    withAnimation(.easeOut(duration: 0.25)) { isFinished = false }
                } label: {
                    Label("Adımlara dön", systemImage: "chevron.left")
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("cooking_back_to_steps")
            }
        }
        .padding(20)
    }
}
