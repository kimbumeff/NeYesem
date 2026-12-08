import NeYesemCore
import SwiftUI

/// "Sesle Ekle": hold the mic and say "iki kilo domates, bir litre süt ve on yumurta"; the
/// sentence is parsed on device (`SpokenPantryParser`) into the tray, then "Dolaba ekle".
/// Typing the same sentence works too. Push it inside an existing `NavigationStack`.
///
/// - Parameter onDone: called after the tray was added to the pantry; pops this screen when `nil`.
struct VoiceAddView: View {
    @Environment(KitchenStore.self) private var store
    @Environment(AppAnalytics.self) private var analytics
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let onDone: (() -> Void)?

    @State private var transcriber = SpeechTranscriber()
    @State private var tray = PantryTray()
    @State private var typed = ""
    @State private var lastHeard: String?
    @State private var notice: String?
    @State private var isHolding = false
    @State private var didInjectMock = false
    @State private var confirmingLeave = false
    @State private var addTick = 0
    @State private var missTick = 0
    @FocusState private var typingFocused: Bool

    init(onDone: (() -> Void)? = nil) {
        self.onDone = onDone
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                intro
                micSection
                typeSection
                PantryTrayList(
                    tray: tray,
                    emptyHint: String(localized: "Söylediklerin burada listelenir. Yanlış duyduysak − / + ile düzelt ya da basılı tutup çıkar."),
                    onStep: { id, steps in tray = tray.stepping(id, by: steps) },
                    onRemove: { id in tray = tray.removing(id) }
                )
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.interactively)
        .readableContentWidth()
        .background(PaperBackdrop().ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            PantryTrayCommitBar(count: tray.count, action: commit)
                .readableContentWidth()
        }
        .navigationTitle("Sesle Ekle")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(!tray.isEmpty)
        .toolbar {
            if !tray.isEmpty {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { confirmingLeave = true }
                        .accessibilityIdentifier("voice_close")
                }
            }
        }
        .confirmationDialog("Söylediklerin henüz dolabında değil", isPresented: $confirmingLeave, titleVisibility: .visible) {
            Button("\(tray.count) ürünü ekle ve kapat", action: commit)
            Button("Eklemeden kapat", role: .destructive, action: finish)
            Button("Vazgeç", role: .cancel) {}
        }
        .sensoryFeedback(.start, trigger: isHolding) { _, holding in holding }
        .sensoryFeedback(.success, trigger: addTick)
        .sensoryFeedback(.warning, trigger: missTick)
        .onChange(of: transcriber.finishCount) { _ = ingest(transcriber.finishedTranscript) }
        .onDisappear { transcriber.cancel() }
        .task {
            if !didInjectMock, let mock = PantryInputLaunchHooks.mockVoice {
                didInjectMock = true
                ingest(mock)
                return
            }
            guard !PantryInputLaunchHooks.isUITesting else { return }
            await transcriber.prepare()
        }
    }

    // MARK: Sections

    private var intro: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Söyle, biz yazalım")
                .font(.display(28))
                .foregroundStyle(Color.ink)
            Text("Mikrofona basılı tut ve aldıklarını say. Örneğin:")
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
            Text("“iki kilo domates, bir litre süt ve on yumurta”")
                .font(.system(.subheadline, design: .serif).italic())
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.saffron.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    private var micSection: some View {
        VStack(spacing: 14) {
            micButton
            Text(micCaption)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(transcriber.isListening ? Color.tomato : Color.inkSoft)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("voice_status")
            if transcriber.isListening || transcriber.state == .finishing, !transcriber.transcript.isEmpty {
                Text(transcriber.transcript)
                    .font(.body)
                    .foregroundStyle(Color.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .cardSurface()
                    .accessibilityIdentifier("voice_live_transcript")
            } else if let lastHeard {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Duyduğumuz")
                        .font(.eyebrow)
                        .foregroundStyle(Color.inkSoft)
                    Text(lastHeard)
                        .font(.body)
                        .foregroundStyle(Color.ink)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(Color.well, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("voice_last_heard")
            }
            if let notice {
                Label(notice, systemImage: "ear.trianglebadge.exclamationmark")
                    .font(.footnote)
                    .foregroundStyle(Color.tomato)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var micCaption: String {
        switch transcriber.state {
        case .listening: return String(localized: "Dinliyorum… bırakınca eklerim")
        case .finishing: return String(localized: "Bir saniye…")
        case .denied: return String(localized: "Mikrofon ya da konuşma izni kapalı. Ayarlar > Ne Yesem? bölümünden açabilir ya da aşağıya yazabilirsin.")
        case .unavailable: return String(localized: "Ses tanıma şu an kullanılamıyor. Aşağıya yazabilirsin.")
        case .idle: return String(localized: "Basılı tut ve konuş")
        }
    }

    private var micEnabled: Bool {
        !PantryInputLaunchHooks.isUITesting && transcriber.state != .denied && transcriber.state != .unavailable
    }

    private var micButton: some View {
        let listening = transcriber.isListening
        return ZStack {
            if listening && !reduceMotion {
                Circle()
                    .fill(Color.tomato.opacity(0.18))
                    .frame(width: 150, height: 150)
                    .phaseAnimator([0.9, 1.08]) { content, scale in
                        content.scaleEffect(scale)
                    } animation: { _ in .easeInOut(duration: 0.7) }
            }
            Circle()
                .fill(Theme.tomatoGradient)
                .frame(width: 112, height: 112)
                .shadow(color: Color.tomato.opacity(0.35), radius: 16, x: 0, y: 8)
            Image(systemName: listening ? "waveform" : "mic.fill")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(Color.onTomato)
                .symbolEffect(.variableColor.iterative, isActive: listening && !reduceMotion)
        }
        .frame(width: 160, height: 160)
        .scaleEffect(isHolding && !reduceMotion ? 0.94 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isHolding)
        .opacity(micEnabled ? 1 : 0.45)
        .contentShape(Circle())
        .gesture(holdGesture, including: micEnabled ? .all : .none)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(listening ? "Dinlemeyi bitir" : "Konuşmaya başla")
        .accessibilityHint("Konuşmak için basılı tut. VoiceOver ile bir kez dokunarak başlatıp tekrar dokunarak bitirebilirsin.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { toggleListening() }
        .accessibilityIdentifier("voice_mic")
    }

    private var holdGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { _ in
                guard !isHolding else { return }
                isHolding = true
                notice = nil
                transcriber.start()
            }
            .onEnded { _ in
                isHolding = false
                transcriber.stop()
            }
    }

    private var typeSection: some View {
        HStack(spacing: 8) {
            Image(systemName: "keyboard")
                .foregroundStyle(Color.inkSoft)
                .accessibilityHidden(true)
            TextField("ya da yaz: 2 kilo domates, 1 litre süt", text: $typed)
                .focused($typingFocused)
                .submitLabel(.done)
                .onSubmit(submitTyped)
                .accessibilityIdentifier("voice_text_field")
            Button("Ekle", action: submitTyped)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.tomato)
                .disabled(typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityIdentifier("voice_text_submit")
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .background(Color.well, in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
    }

    // MARK: Actions

    private func toggleListening() {
        guard micEnabled else { return }
        if transcriber.isListening {
            transcriber.stop()
        } else {
            notice = nil
            transcriber.start()
        }
    }

    private func submitTyped() {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if ingest(text) {
            typed = ""
            typingFocused = false
        }
    }

    /// Parses a sentence into the tray. Returns false when nothing usable was heard.
    @discardableResult
    private func ingest(_ sentence: String) -> Bool {
        let text = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            notice = String(localized: "Bir şey duyamadık. Biraz daha yakından, tane tane söyler misin?")
            missTick += 1
            return false
        }
        lastHeard = text
        let items = SpokenPantryParser.parse(text)
        guard !items.isEmpty else {
            notice = String(localized: "Ürünleri seçemedik. “2 kilo domates ve süt” gibi söylemeyi dene.")
            missTick += 1
            return false
        }
        notice = nil
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            tray = tray.adding(items.map {
                PantryTrayItem(name: $0.name, quantity: $0.quantity, unit: $0.unit, category: $0.category)
            })
        }
        addTick += 1
        return true
    }

    private func commit() {
        guard !tray.isEmpty else { return }
        let added = store.addInventoryBatch(tray.additions)
        analytics.log(.pantryItemAdded(count: added, source: "voice"))
        tray = PantryTray()
        finish()
    }

    private func finish() {
        transcriber.cancel()
        if let onDone {
            onDone()
        } else {
            dismiss()
        }
    }
}
