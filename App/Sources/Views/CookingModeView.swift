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

    private var step: RecipeStep { recipe.steps[index] }
    private var isLast: Bool { index == recipe.steps.count - 1 }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                ProgressView(value: Double(index + 1), total: Double(recipe.steps.count))
                    .accessibilityLabel("Adım \(index + 1) / \(recipe.steps.count)")
                Text("Adım \(index + 1) / \(recipe.steps.count)")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                ScrollView {
                    Text(step.instruction)
                        .font(.system(.largeTitle, design: .rounded).weight(.semibold))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                if let seconds = step.timerSeconds {
                    timerView(total: seconds)
                }
                navigationButtons
            }
            .padding()
            .navigationTitle(recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Kapat") { dismiss() }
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
        }
    }

    private func timerView(total: Int) -> some View {
        let seconds = remainingSeconds ?? total
        return HStack(spacing: 16) {
            Text(String(format: "%02d:%02d", seconds / 60, seconds % 60))
                .font(.system(size: 44, weight: .bold, design: .monospaced))
                .accessibilityLabel("\(seconds / 60) dakika \(seconds % 60) saniye")
            Button(timerTask == nil ? "Başlat" : "Durdur") {
                timerTask == nil ? startTimer(from: seconds) : stopTimer()
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }

    private var navigationButtons: some View {
        HStack(spacing: 16) {
            Button {
                index -= 1
            } label: {
                Label("Geri", systemImage: "chevron.left").frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .disabled(index == 0)

            Button {
                if isLast { dismiss() } else { index += 1 }
            } label: {
                Label(isLast ? "Afiyet olsun!" : "İleri", systemImage: isLast ? "checkmark" : "chevron.right")
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("cooking_next")
        }
        .controlSize(.large)
    }

    private func startTimer(from seconds: Int) {
        remainingSeconds = seconds
        timerTask = Task { @MainActor in
            while let remaining = remainingSeconds, remaining > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                remainingSeconds = remaining - 1
            }
            timerTask = nil
        }
    }

    private func stopTimer() {
        timerTask?.cancel()
        timerTask = nil
        if remainingSeconds == 0 { remainingSeconds = nil }
    }
}
