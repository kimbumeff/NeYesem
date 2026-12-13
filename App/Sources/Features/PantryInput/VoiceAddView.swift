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
            VStack(alignment: .leading, spacing: Space.s6) {
                intro
                micSection
                typeSection
                PantryTrayList(
                    tray: tray,
                    emptyHint: String(appLocalized: "Söylediklerin burada listelenir. Yanlış duyduysak − / + ile düzelt ya da basılı tutup çıkar."),
                    onStep: { id, steps in tray = tray.stepping(id, by: steps) },
                    onRemove: { id in tray = tray.removing(id) }
                )
            }
            .screenMargin()
            .padding(.vertical, Space.s5)
        }
        .scrollDismissesKeyboard(.interactively)
        .readableContentWidth()
        .background(Color.paper.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            PantryTrayCommitBar(count: tray.count, action: commit)
                .readableContentWidth()
        }
        .navigationTitle("Sesle Ekle")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(!tray.isEmpty)
        // Swiping the sheet down would drop the tray without the "Kapat" question.
        .interactiveDismissDisabled(!tray.isEmpty)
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
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("Söyle, biz yazalım")
                .typeStyle(.title1)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text("Mikrofona basılı tut ve aldıklarını say. Örneğin:")
                .typeStyle(.reading)
                .foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Text("“iki kilo domates, bir litre süt ve on yumurta”")
                .italic()
                .typeStyle(.reading)
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var micSection: some View {
        VStack(spacing: Space.s4) {
            micButton
            Text(micCaption)
                .typeStyle(.meta)
                .foregroundStyle(transcriber.isListening ? Color.ink : Color.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("voice_status")
            if transcriber.isListening || transcriber.state == .finishing, !transcriber.transcript.isEmpty {
                Text(transcriber.transcript)
                    .typeStyle(.reading)
                    .foregroundStyle(Color.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("voice_live_transcript")
            } else if let lastHeard {
                VStack(alignment: .leading, spacing: Space.s1) {
                    Kicker(String(appLocalized: "Duyduğumuz"))
                    Text(lastHeard)
                        .typeStyle(.reading)
                        .foregroundStyle(Color.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("voice_last_heard")
            }
            if let notice {
                Label(notice, systemImage: "exclamationmark.circle")
                    .typeStyle(.footnote)
                    .foregroundStyle(Color.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var micCaption: String {
        switch transcriber.state {
        case .listening: return String(appLocalized: "Dinliyorum… bırakınca eklerim")
        case .finishing: return String(appLocalized: "Bir saniye…")
        case .denied: return String(appLocalized: "Mikrofon ya da konuşma izni kapalı. Ayarlar > Ne Yesem? bölümünden açabilir ya da aşağıya yazabilirsin.")
        case .unavailable: return String(appLocalized: "Ses tanıma şu an kullanılamıyor. Aşağıya yazabilirsin.")
        case .idle: return String(appLocalized: "Basılı tut ve konuş")
        }
    }

    private var micEnabled: Bool {
        !PantryInputLaunchHooks.isUITesting && transcriber.state != .denied && transcriber.state != .unavailable
    }

    /// Mic diameter (≥ 88pt) and the listening ring around it.
    private static let micDiameter: CGFloat = 96
    private static let ringDiameter: CGFloat = 116
    /// The disc sinks a little while held.
    private static let pressedScale: CGFloat = 0.94
    /// One turn of the listening line, in seconds.
    private static let ringPeriod: Double = 1.2

    /// v3: a tomato disc with a warm glow, pressed in while held; one tomato line turns around it
    /// while listening (Reduce Motion: the status text says "Dinliyorum…" instead). Without
    /// microphone access it is a flat `rule` disc.
    private var micButton: some View {
        let listening = transcriber.isListening
        let active = listening || isHolding
        return ZStack {
            if listening && !reduceMotion {
                TimelineView(.animation) { context in
                    let seconds = context.date.timeIntervalSinceReferenceDate
                    let turn = seconds.truncatingRemainder(dividingBy: Self.ringPeriod) / Self.ringPeriod
                    Circle()
                        .trim(from: 0, to: 0.2)
                        .stroke(Color.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .frame(width: Self.ringDiameter, height: Self.ringDiameter)
                        .rotationEffect(.degrees(turn * 360))
                }
            }
            Circle()
                .fill(micEnabled ? Color.accent : Color.rule)
                .frame(width: Self.micDiameter, height: Self.micDiameter)
                .shadow(
                    color: micEnabled ? Color.accent.opacity(active ? 0.45 : 0.3) : .clear,
                    radius: active ? 18 : 12,
                    y: 6
                )
                .scaleEffect(active ? Self.pressedScale : 1)
            Image(systemName: listening ? "waveform" : "mic.fill")
                .font(.title)
                .fontWeight(.semibold)
                .foregroundStyle(micEnabled ? Color.onAccent : Color.inkSoft)
        }
        .frame(width: Self.ringDiameter, height: Self.ringDiameter)
        .motion(.state, value: active)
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
        HStack(spacing: Space.s2) {
            TextField("ya da yaz: 2 kilo domates, 1 litre süt", text: $typed)
                .typeStyle(.body)
                .focused($typingFocused)
                .submitLabel(.done)
                .onSubmit(submitTyped)
                .accessibilityIdentifier("voice_text_field")
            Button("Ekle", action: submitTyped)
                .buttonStyle(TextButtonStyle())
                .disabled(typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .padding(.trailing, Space.s3)
                .accessibilityIdentifier("voice_text_submit")
        }
        .shelfFieldSurface()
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
            notice = String(appLocalized: "Bir şey duyamadık. Biraz daha yakından, tane tane söyler misin?")
            missTick += 1
            return false
        }
        lastHeard = text
        let items = SpokenPantryParser.parse(text)
        guard !items.isEmpty else {
            notice = String(appLocalized: "Ürünleri seçemedik. “2 kilo domates ve süt” gibi söylemeyi dene.")
            missTick += 1
            return false
        }
        notice = nil
        withAnimation(Motion.settle.animation(reduceMotion: reduceMotion)) {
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
