import AudioToolbox
import NeYesemCore
import SwiftUI
import UIKit

/// One step at a time, large type, optional timer; keeps the screen awake while open.
struct CookingModeView: View {
    @Environment(\.dismiss) private var dismiss
    let recipe: Recipe
    @State private var index = 0
    @State private var remainingSeconds: Int?
    @State private var timerTask: Task<Void, Never>?
    /// Wall-clock end of the running timer, so time spent in the background still counts.
    @State private var timerEnd: Date?
    @State private var timerFinished = false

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
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle(recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Kapat") { dismiss() }
                        .foregroundStyle(Color.ink)
                }
            }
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
        .sensoryFeedback(.success, trigger: timerFinished) { _, finished in finished }
    }

    private func stepContent(_ step: RecipeStep) -> some View {
            VStack(alignment: .leading, spacing: 24) {
                progress
                Text("Adım \(index + 1) / \(recipe.steps.count)")
                    .font(.eyebrow)
                    .monospacedDigit()
                    .foregroundStyle(Color.tomato)
                ScrollView {
                    Text(step.instruction)
                        .font(.display(32, weight: .semibold))
                        .lineSpacing(4)
                        .foregroundStyle(Color.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .id(index)
                        .transition(.opacity.combined(with: .offset(y: 8)))
                }
                if let seconds = step.timerSeconds {
                    timerView(total: seconds)
                }
                navigationButtons
            }
            .padding(20)
            .animation(.easeOut(duration: 0.2), value: index)
    }

    /// One segment per step, filled up to the current one.
    private var progress: some View {
        HStack(spacing: 4) {
            ForEach(recipe.steps.indices, id: \.self) { position in
                Capsule()
                    .fill(position <= index ? Color.tomato : Color.rule)
                    .frame(height: 4)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Adım \(index + 1) / \(recipe.steps.count)")
    }

    private func timerView(total: Int) -> some View {
        let seconds = remainingSeconds ?? total
        let isRunning = timerTask != nil
        return HStack(spacing: 16) {
            Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
                .font(.system(.largeTitle, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Color.ink)
                .contentTransition(.numericText(countsDown: true))
                .accessibilityLabel("\(seconds / 60) dakika \(seconds % 60) saniye")
            Spacer()
            Button {
                isRunning ? stopTimer() : startTimer(from: seconds > 0 ? seconds : total)
            } label: {
                Label(isRunning ? "Durdur" : "Başlat", systemImage: isRunning ? "pause.fill" : "play.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(isRunning ? Color.ink : Color.paper)
                    .padding(.horizontal, 18)
                    .frame(height: 44)
                    .background(isRunning ? Color.card : Color.ink, in: Capsule())
                    .overlay(Capsule().strokeBorder(isRunning ? Color.rule : Color.clear))
            }
            .buttonStyle(PressableCardStyle())
        }
        .padding(16)
        .cardSurface()
    }

    private var navigationButtons: some View {
        HStack(spacing: 12) {
            Button {
                index -= 1
            } label: {
                Label("Geri", systemImage: "chevron.left")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(index == 0)

            Button {
                if isLast { dismiss() } else { index += 1 }
            } label: {
                Label(isLast ? "Afiyet olsun!" : "İleri", systemImage: isLast ? "checkmark" : "chevron.right")
            }
            .buttonStyle(PrimaryButtonStyle(color: isLast ? .olive : .tomato))
            .accessibilityIdentifier("cooking_next")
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
