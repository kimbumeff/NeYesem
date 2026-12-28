import NeYesemCore
import SwiftUI
import UIKit

/// Cooking mode (docs/design/screens/cooking-mode.md): always on the dark "Ocak" surface, one step
/// at a time — giant Archivo step number, New York step text with quantities in coral, the
/// step's ingredients on small plates, an inline cobalt timer — and a pinned Geri / İleri bar.
/// Timers keep running across steps; the screen stays awake. After the last step a finish screen
/// offers "Pişirdim", which reviews and applies the pantry deduction.
struct CookingModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(AppAnalytics.self) private var analytics
    @Environment(WatchSyncService.self) private var watchSync
    let recipe: Recipe
    @State private var index: Int
    @State private var timers = CookingTimers()
    @State private var showsIngredients = false
    @State private var isFinished = false
    @State private var showsCookReview = false
    @State private var didSaveCook = false
    @State private var showsCelebration = false
    @State private var isConfirmingClose = false
    /// Width of the step area, for "tap the right half = İleri".
    @State private var stepAreaWidth: CGFloat = 0
    /// Read each step aloud when it appears (remembered across recipes).
    @AppStorage("cooking.readAloud") private var readsAloud = false
    @State private var speaker = StepSpeaker()
    /// Hands-free: "ileri", "geri", "tekrar" move the steps (roadmap #71). Off by default.
    @State private var listensForCommands = false
    @State private var transcriber = SpeechTranscriber()
    /// True while a step is read aloud: listening pauses so the app never hears itself.
    @State private var isReading = false
    /// The pending permission request started by the mic button; cancelled when the mode goes off.
    @State private var voiceSetup: Task<Void, Never>?
    /// Shown when voice commands had to switch off (no permission / recognizer unavailable).
    @State private var isShowingVoiceProblem = false
    @State private var voiceProblemText = ""
    /// When listening restarted lately: a recognizer that fails at once must not spin in a loop.
    @State private var listenRestarts: [Date] = []
    private static let restartPause: Duration = .milliseconds(500)
    private static let restartWindow: TimeInterval = 10
    private static let maxRestartsInWindow = 6
    /// `cookingStarted` once per cooking session, not on every re-appear.
    @State private var didLogStart = false
    /// One picture per step (cooking-step-visuals.md), parsed once.
    private let visuals: [StepVisual]

    /// Horizontal swipe that changes the step (pt), and how much more horizontal than vertical.
    private static let swipeDistance: CGFloat = 60
    private static let swipeDominance: CGFloat = 1.5
    /// "İleri" is taller than the standard button (≥ 60pt, cooking-mode.md ⑦).
    private static let nextButtonHeight: CGFloat = Space.s12 + Space.s3
    /// Step picture: at most this side, and at most this share of the visible height on phones
    /// (it sits under the step text there).
    private static let visualSide: CGFloat = 280
    private static let visualHeightShare: CGFloat = 0.42

    /// `startStep` opens the recipe at that step (detail: tapping a step).
    init(recipe: Recipe, startStep: Int = 0) {
        self.recipe = recipe
        self.visuals = StepVisualParser.visuals(for: recipe)
        let last = max(recipe.steps.count - 1, 0)
        _index = State(initialValue: min(max(startStep, 0), last))
    }

    /// `nil` only for a recipe without steps (never crash on bad AI or remote data).
    private var step: RecipeStep? { recipe.steps.indices.contains(index) ? recipe.steps[index] : nil }
    private var isLast: Bool { index >= recipe.steps.count - 1 }

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .readableContentWidth()
                .background(Color.paper.ignoresSafeArea())
                .navigationTitle(recipe.displayTitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbarContent }
                .toolbarBackground(Color.paper, for: .navigationBar)
                .toolbarColorScheme(.dark, for: .navigationBar)
                .safeAreaInset(edge: .bottom) { bottomBar.readableContentWidth() }
                .confirmationDialog(
                    "Zamanlayıcılar duracak. Çıkılsın mı?",
                    isPresented: $isConfirmingClose,
                    titleVisibility: .visible
                ) {
                    Button("Çık", role: .destructive) { dismiss() }
                    Button("Devam et", role: .cancel) {}
                }
        }
        // The stove surface is dark in light mode too (SYSTEM.md §1.1). Sheets presented below
        // keep the app's own appearance.
        .environment(\.colorScheme, .dark)
        .celebration(isPresented: $showsCelebration, message: String(appLocalized: "Eline sağlık."))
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
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            if !didLogStart {
                didLogStart = true
                analytics.log(.cookingStarted(id: recipe.id))
            }
            speaker.onFinish = {
                isReading = false
                if listensForCommands { transcriber.start() }
            }
            if readsAloud { readCurrentStep() }
        }
        .onChange(of: index) { _, _ in
            if readsAloud { readCurrentStep() }
        }
        .onChange(of: transcriber.transcript) { _, text in
            guard listensForCommands, !isReading, let command = CookingVoiceCommand.latest(in: text) else { return }
            apply(command)
            restartListening()
        }
        .onChange(of: transcriber.state) { _, state in
            // Recognition ends on its own after silence; keep listening while the mode is on.
            guard listensForCommands else { return }
            switch state {
            case .idle: if !isReading { restartAfterPause() }
            case .denied, .unavailable:
                showVoiceProblem(permission: state == .denied)
            case .listening, .finishing: break
            }
        }
        .alert("Sesli komutlar açılamadı", isPresented: $isShowingVoiceProblem) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(verbatim: voiceProblemText)
        }
        .onDisappear {
            speaker.onFinish = nil
            listensForCommands = false
            voiceSetup?.cancel()
            voiceSetup = nil
            transcriber.cancel()
            speaker.stop()
            UIApplication.shared.isIdleTimerDisabled = false
            timers.stopAll()
            CookingLiveActivityController.shared.end()
            watchSync.publishCookingTimers([], recipeTitle: recipe.displayTitle)
        }
        .onChange(of: timers.timers) { _, all in
            watchSync.publishCookingTimers(all, recipeTitle: recipe.displayTitle)
            CookingLiveActivityController.shared.sync(
                recipeTitle: recipe.displayTitle,
                recipeID: recipe.id,
                totalSteps: recipe.steps.count,
                timers: all.map { timer in
                    CookingLiveTimer(
                        stepIndex: timer.id,
                        stepText: recipe.displayInstruction(at: timer.id),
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

    @ViewBuilder
    private var content: some View {
        if isFinished {
            finishContent
                .transition(.opacity)
        } else if let step {
            stepContent(step)
        } else {
            ScrollView {
                RecipeEmptyBlock(
                    title: String(appLocalized: "Bu tarifin adımları yok"),
                    message: String(appLocalized: "Malzemelere bakarak kendi yöntemini izleyebilirsin.")
                )
                .screenMargin()
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Kapat") {
                // Paused timers are removed on close too, so they also need the question.
                if timers.timers.contains(where: { !$0.isFinished }) {
                    isConfirmingClose = true
                } else {
                    dismiss()
                }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                listensForCommands.toggle()
                voiceSetup?.cancel()
                voiceSetup = nil
                if listensForCommands {
                    voiceSetup = Task {
                        await transcriber.prepare()
                        // The user may have switched it off or left while the permission prompt was up.
                        guard !Task.isCancelled, listensForCommands else { return }
                        if transcriber.state == .denied || transcriber.state == .unavailable {
                            showVoiceProblem(permission: transcriber.state == .denied)
                        } else if !isReading {
                            transcriber.start()
                        }
                    }
                } else {
                    transcriber.cancel()
                }
            } label: {
                Image(systemName: listensForCommands ? "mic.fill" : "mic.slash")
            }
            .buttonStyle(IconButtonStyle())
            .accessibilityLabel(listensForCommands ? "Sesli komutları kapat" : "Sesle yönet: ileri, geri, tekrar")
            .accessibilityIdentifier("cooking_voice_commands")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                readsAloud.toggle()
                if readsAloud { readCurrentStep() } else { speaker.stop() }
            } label: {
                Image(systemName: readsAloud ? "speaker.wave.2.fill" : "speaker.slash")
            }
            .buttonStyle(IconButtonStyle())
            .accessibilityLabel(readsAloud ? "Sesli okumayı kapat" : "Adımları sesli oku")
            .accessibilityIdentifier("cooking_read_aloud")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                showsIngredients = true
            } label: {
                Image(systemName: "list.bullet")
            }
            .buttonStyle(IconButtonStyle())
            .accessibilityLabel("Malzemeler")
        }
    }

    private func apply(_ command: CookingVoiceCommand) {
        switch command {
        case .next: advance()
        case .previous: move(by: -1)
        case .repeatStep: readCurrentStep()
        }
    }

    private func showVoiceProblem(permission: Bool) {
        listensForCommands = false
        voiceProblemText = permission
            ? String(appLocalized: "Mikrofon ve konuşma tanıma izni gerekiyor. Ayarlar > Ne Yesem? bölümünden açabilirsin.")
            : String(appLocalized: "Konuşma tanıma şu an kullanılamıyor. Biraz sonra tekrar dene.")
        isShowingVoiceProblem = true
    }

    /// Recognition ends on its own after silence; start again after a short pause, and give up
    /// (with a message) when it keeps ending right away.
    private func restartAfterPause() {
        let now = Date()
        listenRestarts = listenRestarts.filter { now.timeIntervalSince($0) < Self.restartWindow } + [now]
        guard listenRestarts.count <= Self.maxRestartsInWindow else {
            listenRestarts = []
            transcriber.cancel()
            showVoiceProblem(permission: false)
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: Self.restartPause)
            guard listensForCommands, !isReading, transcriber.state == .idle else { return }
            transcriber.start()
        }
    }

    /// A fresh recognition session, so the command just used is not read again.
    private func restartListening() {
        transcriber.cancel()
        if listensForCommands, !isReading { transcriber.start() }
    }

    /// "Adım 2 / 7. Domatesleri doğra…" for the step on screen.
    private func readCurrentStep() {
        guard let step else { return }
        let label: String = String(appLocalized: "Adım \(index + 1) / \(recipe.steps.count)")
        isReading = true
        transcriber.cancel()
        speaker.speak(label + ". " + recipe.displayInstruction(at: index))
    }

    // MARK: Steps

    private func stepContent(_ step: RecipeStep) -> some View {
        let others = timers.timers.filter { $0.id != index }
        return VStack(alignment: .leading, spacing: Space.s4) {
            CookingStepProgress(current: index, total: recipe.steps.count)
            if !others.isEmpty {
                RunningTimersStrip(timers: others, now: timers.now, currentStep: index) { target in
                    jump(to: target)
                }
                .transition(.opacity)
            }
            ScrollView {
                stepBody(step)
                    .id(index)
                    .transition(stepTransition)
            }
            .scrollBounceBehavior(.basedOnSize)
            .simultaneousGesture(swipeGesture)
            if let seconds = step.timerSeconds, seconds > 0 {
                VStack(alignment: .leading, spacing: Space.s3) {
                    Rule(.hair)
                    timerView(seconds: seconds)
                }
                .transition(.opacity)
            }
        }
        .screenMargin()
        .padding(.top, Space.s2)
        .padding(.bottom, Space.s4)
    }

    private func stepBody(_ step: RecipeStep) -> some View {
        let visual = currentVisual
        return VStack(alignment: .leading, spacing: Space.s5) {
            CookingStepNumber(number: index + 1, total: recipe.steps.count)
                .countTransition(value: index)
                .padding(.horizontal, Space.s3)
                .padding(.vertical, Space.s1)
                .overlay { Capsule().strokeBorder(Color.accent.opacity(0.35)) }
                .frame(maxWidth: .infinity, alignment: .leading)
                .modifier(StepTapArea(width: $stepAreaWidth, isEnabled: !voiceOverEnabled, onAdvance: advance))
            if let visual, horizontalSizeClass == .regular, !typeSize.isAccessibilitySize {
                // iPad: the picture sits beside the text.
                HStack(alignment: .top, spacing: Space.s6) {
                    stepVisual(visual)
                        .frame(width: Self.visualSide)
                    stepDetails(step)
                }
            } else {
                // Phones and accessibility text: the instruction comes before the picture so the whole step text is
                // readable without scrolling (QA 2026-12-09 #5: it was cut off below the picture).
                stepDetails(step)
                if let visual {
                    stepVisual(visual)
                        .containerRelativeFrame(.vertical) { length, _ in
                            min(length * Self.visualHeightShare, Self.visualSide)
                        }
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { stepAreaWidth = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, width in stepAreaWidth = width }
            }
        }
    }

    private var currentVisual: StepVisual? {
        guard visuals.indices.contains(index), StepVisualView.hasContent(visuals[index], in: recipe) else { return nil }
        return visuals[index]
    }

    private func stepVisual(_ visual: StepVisual) -> some View {
        StepVisualView(visual: visual, recipe: recipe, timerProgress: timerProgress)
    }

    /// 0…1 while this step's timer has started; `nil` before.
    private var timerProgress: Double? {
        guard let timer = timers.timer(for: index), timer.total > 0 else { return nil }
        let remaining = Double(timer.remaining(at: timers.now))
        return 1 - remaining / Double(timer.total)
    }

    @ViewBuilder
    private func stepDetails(_ step: RecipeStep) -> some View {
        let used = StepIngredientMatcher.ingredients(for: step, in: recipe)
        VStack(alignment: .leading, spacing: Space.s5) {
            if !used.isEmpty {
                VStack(alignment: .leading, spacing: Space.s2) {
                    Kicker(String(appLocalized: "Bu adımda"))
                    StepIngredientStrip(ingredients: used)
                }
            }
            Text(StepTextHighlighter.attributed(recipe.displayInstruction(at: index), color: .accent))
                .typeStyle(.readingLarge)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                .modifier(StepTapArea(width: $stepAreaWidth, isEnabled: !voiceOverEnabled, onAdvance: advance))
        }
    }

    /// Step change: opacity + a short rise; opacity only under Reduce Motion (cooking-mode.md).
    private var stepTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .opacity.combined(with: .offset(y: Motion.appearRise))
    }

    /// Swipe left = İleri, swipe right = Geri. Off while VoiceOver runs (buttons are enough).
    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: Space.s8)
            .onEnded { value in
                guard !voiceOverEnabled else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > Self.swipeDistance, abs(dx) > abs(dy) * Self.swipeDominance else { return }
                if dx < 0 {
                    advance()
                } else {
                    move(by: -1)
                }
            }
    }

    // MARK: Timer

    private func timerView(seconds: Int) -> some View {
        let timer = timers.timer(for: index)
        let isRunning = timer?.isRunning ?? false
        let isTimerFinished = timer?.isFinished ?? false
        let step = index
        return InlineTimer(
            total: timer?.total ?? seconds,
            remaining: timers.remaining(for: index, total: seconds),
            isRunning: isRunning,
            isFinished: isTimerFinished,
            canReset: timer != nil && !isRunning,
            onToggle: {
                if isRunning {
                    timers.pause(step: step)
                } else {
                    timers.start(step: step, total: seconds, recipeTitle: recipe.displayTitle)
                }
            },
            onReset: {
                timers.reset(step: step)
            },
            onAddMinute: timer == nil ? nil : {
                timers.addMinute(step: step, recipeTitle: recipe.displayTitle)
            }
        )
    }

    // MARK: Bottom bar

    @ViewBuilder
    private var bottomBar: some View {
        if isFinished {
            barContainer {
                VStack(alignment: .leading, spacing: Space.s2) {
                    Button("Pişirdim") {
                        showsCookReview = true
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("cooking_cooked")

                    Button("Adımlara dön") {
                        withAnimation(Motion.appear.animation(reduceMotion: reduceMotion)) { isFinished = false }
                    }
                    .buttonStyle(TextButtonStyle())
                    .accessibilityIdentifier("cooking_back_to_steps")
                }
            }
        } else if step != nil {
            barContainer {
                AdaptiveStack(spacing: Space.s3) {
                    Button {
                        move(by: -1)
                    } label: {
                        Label("Geri", systemImage: "chevron.left")
                            .frame(minHeight: Self.nextButtonHeight)
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(index == 0)

                    Button(action: advance) {
                        Label(isLast ? "Bitir" : "İleri", systemImage: isLast ? "checkmark" : "chevron.right")
                            .frame(minHeight: Self.nextButtonHeight)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("cooking_next")
                }
            }
        } else {
            barContainer {
                Button("Pişirdim") {
                    showsCookReview = true
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    private func barContainer<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) {
            Rule(.hair)
            content()
                .screenMargin()
                .padding(.vertical, Space.s3)
        }
        .background(Color.paper.ignoresSafeArea())
    }

    // MARK: Navigation

    private func advance() {
        if isLast {
            finishCooking()
        } else {
            move(by: 1)
        }
    }

    private func move(by offset: Int) {
        jump(to: index + offset)
    }

    private func jump(to target: Int) {
        guard recipe.steps.indices.contains(target), target != index else { return }
        withAnimation(Motion.appear.animation(reduceMotion: reduceMotion)) {
            index = target
        }
    }

    private func finishCooking() {
        analytics.log(.cookingFinished(id: recipe.id))
        withAnimation(Motion.appear.animation(reduceMotion: reduceMotion)) { isFinished = true }
        showsCelebration = true
    }

    // MARK: Finish

    private var finishContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s5) {
                PlateImage(recipe: recipe, size: .l)
                Text("Afiyet olsun!")
                    .typeStyle(.display)
                    .foregroundStyle(Color.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("Pişirdiysen kullandığın malzemeleri dolabından düşelim, yemeği de pişirdiklerine ekleyelim.")
                    .typeStyle(.reading)
                    .foregroundStyle(Color.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: Theme.readingWidth, alignment: .leading)
                if !timers.timers.isEmpty {
                    RunningTimersStrip(timers: timers.timers, now: timers.now, currentStep: index) { target in
                        withAnimation(Motion.appear.animation(reduceMotion: reduceMotion)) { isFinished = false }
                        jump(to: target)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .screenMargin()
            .padding(.top, Space.s6)
        }
    }
}

/// "Tap the right half = İleri" on the step number and text (cooking-mode.md). Off under
/// VoiceOver so it never competes with the buttons.
private struct StepTapArea: ViewModifier {
    @Binding var width: CGFloat
    let isEnabled: Bool
    let onAdvance: () -> Void

    func body(content: Content) -> some View {
        if isEnabled {
            content
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { location in
                    guard width > 0, location.x > width / 2 else { return }
                    onAdvance()
                }
        } else {
            content
        }
    }
}
