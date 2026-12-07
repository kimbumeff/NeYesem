import AudioToolbox
import NeYesemCore
import SwiftUI
import UIKit

/// One step at a time, large type, the ingredients this step needs, an optional ring timer;
/// keeps the screen awake while open.
struct CookingModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let recipe: Recipe
    @State private var index = 0
    @State private var isForward = true
    @State private var remainingSeconds: Int?
    @State private var timerTask: Task<Void, Never>?
    /// Wall-clock end of the running timer, so time spent in the background still counts.
    @State private var timerEnd: Date?
    @State private var timerFinished = false
    @State private var showsIngredients = false

    /// `nil` only for a recipe without steps (never crash on bad AI or remote data).
    private var step: RecipeStep? { recipe.steps.indices.contains(index) ? recipe.steps[index] : nil }
    private var isLast: Bool { index >= recipe.steps.count - 1 }

    var body: some View {
        NavigationStack {
            Group {
                if let step {
                    stepContent(step)
                } else {
                    EmptyStateView(
                        symbol: "list.bullet.rectangle",
                        title: "Bu tarifin adımları yok",
                        message: "Malzemelere bakarak kendi yöntemini izleyebilirsin."
                    )
                }
            }
            .background(PaperBackdrop().ignoresSafeArea())
            .navigationTitle(recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .sheet(isPresented: $showsIngredients) {
            CookingIngredientsSheet(recipe: recipe)
                .presentationDetents([.medium, .large])
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            stopTimer()
        }
        .onChange(of: index) {
            stopTimer()
            remainingSeconds = nil
            timerFinished = false
        }
        .sensoryFeedback(.selection, trigger: index)
        .sensoryFeedback(.success, trigger: timerFinished) { _, finished in finished }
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
            ScrollView {
                stepBody(step)
                    .id(index)
                    .transition(stepTransition)
            }
            .scrollBounceBehavior(.basedOnSize)
            if let seconds = step.timerSeconds {
                timerCard(total: seconds)
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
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

    private func timerCard(total: Int) -> some View {
        let seconds = remainingSeconds ?? total
        let isRunning = timerTask != nil
        return HStack(spacing: 18) {
            TimerRing(total: total, remaining: seconds, isFinished: timerFinished)
                .frame(width: 96, height: 96)
            VStack(alignment: .leading, spacing: 10) {
                Text(timerFinished ? "Süre doldu!" : (isRunning ? "Pişiyor…" : "Zamanlayıcı"))
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(timerFinished ? Color.tomato : Color.ink)
                Button {
                    isRunning ? stopTimer() : startTimer(from: seconds > 0 ? seconds : total)
                } label: {
                    Label(isRunning ? "Durdur" : "Başlat", systemImage: isRunning ? "pause.fill" : "play.fill")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(isRunning ? Color.ink : Color.white)
                        .contentTransition(.symbolEffect(.replace))
                        .padding(.horizontal, 18)
                        .frame(height: 44)
                        .background {
                            if isRunning {
                                Capsule().fill(Color.well)
                            } else {
                                Capsule().fill(Theme.tomatoGradient)
                            }
                        }
                }
                .buttonStyle(PressableCardStyle())
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .cardSurface()
    }

    private var navigationButtons: some View {
        HStack(spacing: 12) {
            Button {
                move(by: -1)
            } label: {
                Label("Geri", systemImage: "chevron.left")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(index == 0)

            Button {
                if isLast { dismiss() } else { move(by: 1) }
            } label: {
                Label(isLast ? "Afiyet olsun!" : "İleri", systemImage: isLast ? "checkmark" : "chevron.right")
            }
            .buttonStyle(PrimaryButtonStyle(color: isLast ? .olive : .tomato))
            .accessibilityIdentifier("cooking_next")
        }
    }

    private func move(by offset: Int) {
        let target = index + offset
        guard recipe.steps.indices.contains(target) else { return }
        isForward = offset > 0
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.86)) {
            index = target
        }
    }

    private func startTimer(from seconds: Int) {
        guard seconds > 0 else { return }
        timerTask?.cancel()
        timerFinished = false
        remainingSeconds = seconds
        let end = Date.now.addingTimeInterval(TimeInterval(seconds))
        timerEnd = end
        timerTask = Task { @MainActor in
            while !Task.isCancelled {
                let left = max(0, Int(end.timeIntervalSinceNow.rounded(.up)))
                withAnimation { remainingSeconds = left }
                if left == 0 { break }
                try? await Task.sleep(for: .milliseconds(250))
            }
            guard !Task.isCancelled else { return }
            timerTask = nil
            timerEnd = nil
            remainingSeconds = nil
            timerFinished = true
            AudioServicesPlaySystemSound(SystemSoundID(1005))
        }
    }

    /// Pauses: keeps the remaining time so "Başlat" resumes from it.
    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
        timerEnd = nil
    }
}
